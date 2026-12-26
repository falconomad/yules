package com.yules.app

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import org.json.JSONTokener
import java.net.HttpURLConnection
import java.net.URL
import java.util.UUID
import kotlin.concurrent.thread

/**
 * The changes that wait for the server, and her login. `web/outbox.js` does the same in a browser and explains the rules; keep the two alike.
 * It knows nothing about Android, so it can be tested on its own. `Sync` connects it to the phone.
 */
class Outbox(
    private val load: (String) -> String?,
    /** False if the phone couldn't keep it. */
    private val save: (String, String?) -> Boolean,
    /** Null if there is no connection. */
    private val post: (path: String, token: String?, body: JSONObject) -> Answer?,
    private val now: () -> Long,
    private val today: () -> String,
) {
    class Answer(val status: Int, val text: String) {
        val isOk get() = status in 200..299
        /** Busy or ill: that passes. */
        val passes get() = status >= 500 || status == 408 || status == 425 || status == 429
        val data: Any? get() = runCatching { JSONTokener(text).nextValue() }.getOrNull()
    }

    private val list = Any()
    private val round = Any()
    private val login = Any()

    fun box() = JSONArray(items())
    private fun items(): List<JSONObject> = load("outbox")?.let { runCatching { JSONArray(it).items() }.getOrNull() } ?: emptyList()
    private fun session(): JSONObject? = load("session")?.let { runCatching { JSONObject(it) }.getOrNull() }
    private fun edit(how: (List<JSONObject>) -> List<JSONObject>): JSONArray? = synchronized(list) { JSONArray(how(items())).takeIf { save("outbox", it.toString()) } }
    private fun JSONArray.items() = (0 until length()).mapNotNull { optJSONObject(it) }
    private fun JSONArray.words() = (0 until length()).map { getString(it) }.toSet()

    /** Null: the phone couldn't save it. Then the page says so. */
    fun queue(order: JSONObject): JSONArray? {
        val drop = order.optJSONArray("drop")?.words() ?: emptySet()
        val again = order.optJSONArray("again")?.words() ?: emptySet()
        val how = order.opt("drop") as? String
        return edit { box ->
            val stay = if (how == "all") emptyList() else box.filter { if (how == "old") it.has("id") else it.optString("id") !in drop }
            stay.onEach { if (it.optString("id") in again) it.remove("no") } + (order.optJSONArray("add")?.items() ?: emptyList())
        }
    }

    // One tap on a face

    private fun isHeld(change: JSONObject) = change.has("hold") && change.getLong("hold") - now() in 1..60_000

    /**
     * Writes down one mood for today and holds it back for a moment. Null: there is nothing new, or the phone couldn't save it.
     * Another tap in time changes the answer. `known`: what is already written down for today. `tell`: he is told once it is sent.
     */
    fun tap(mood: String, known: String?, tell: Boolean): JSONObject? = synchronized(list) {
        val who = session()?.optString("id") ?: return null
        val box = items()
        val old = box.firstOrNull { it.has("quick") && it.optString("who") == who && isHeld(it) }
        if (mood == (old?.getJSONObject("set")?.getString("mood") ?: known)) return null
        val rest = box.filter { it !== old }
        val change = JSONObject().put("id", UUID.randomUUID().toString()).put("do", "log").put("who", who).put("at", maxOf(now(), (rest.maxOfOrNull { it.optLong("at") } ?: 0) + 1))
            .put("day", today()).put("set", JSONObject().put("mood", mood)).put("tell", tell).put("hold", now() + GRACE).put("quick", true)
            .put("was", if (old == null) known else old.opt("was"))
        change.takeIf { save("outbox", JSONArray(rest + change).toString()) }
    }

    /** Takes the tap back, as long as it is held. Null: too late. */
    fun untap(): JSONObject? = synchronized(list) {
        val held = items().firstOrNull { it.has("quick") && isHeld(it) } ?: return null
        held.takeIf { edit { box -> box.filter { it.optString("id") != held.getString("id") } } != null }
    }

    companion object {
        /** How long she can take a tap back before anything is sent. */
        const val GRACE = 10_000L
    }

    fun isWaiting() = items().any { it.has("id") && !it.has("no") }

    /** Sends what is waiting. Something only leaves the list after the server has said "ok" to it. Never call this on the main thread. */
    fun sync(): JSONObject = synchronized(round) { send() }

    private fun send(): JSONObject {
        var told: String? = null
        var stale: String? = null
        fun end(state: String) = JSONObject().put("state", state).put("told", told ?: JSONObject.NULL).put("box", box())
        while (true) {
            val who = session()?.optString("id") ?: return end("signedout")
            // What she may still take back is held, and everything after it waits too, so that the order stays.
            val some = items().filter { it.has("id") && it.optString("who") == who && !it.has("no") }.takeWhile { !isHeld(it) }.take(50)
            if (some.isEmpty()) return end("ok")
            val key = token(stale)
            if (key.getString("state") != "ok") return end(key.getString("state"))
            if (key.getString("id") != who) continue
            val access = key.getString("access")
            val answer = post("/rest/v1/rpc/apply_changes", access, JSONObject().put("p_changes", JSONArray(some)).put("p_now", now()))
            if (answer?.status == 401 && stale == null) { // the key ran out early, for example because the clock is wrong
                stale = access
                continue
            }
            stale = null
            val said = (answer?.takeIf { it.isOk }?.data as? JSONArray)?.items()?.associate { it.optString("id") to it.optString("state") } ?: emptyMap()
            if (some.none { it.getString("id") in said }) return end("offline")
            // The list may have grown meanwhile, so it is read again.
            edit { box -> box.filter { said[it.optString("id")] != "ok" }.onEach { if (said[it.optString("id")] == "rejected") it.put("no", true) } } ?: return end("offline")
            val day = today()
            if (some.any { it.optBoolean("tell") && it.optString("day") == day && said[it.getString("id")] == "ok" }) {
                told = (post("/functions/v1/tell-partner", access, JSONObject().put("today", day))?.data as? JSONObject)?.optString("state")?.ifEmpty { null } ?: "failed"
            }
        }
    }

    /** Hands out her key, and renews it when needed. Only here, because each refresh key works once. `stale`: a key the server has just refused. */
    fun token(stale: String?): JSONObject = synchronized(login) {
        fun say(state: String) = JSONObject().put("state", state)
        val s = session() ?: return say("signedout")
        val access = s.getString("access")
        val id = s.getString("id")
        if (access != stale && s.optDouble("until", 0.0) - now() > 60_000) return say("ok").put("access", access).put("id", id)
        val answer = post("/auth/v1/token?grant_type=refresh_token", null, JSONObject().put("refresh_token", s.getString("refresh")))
        val isSame = session()?.optString("refresh") == s.getString("refresh") // she may have signed out meanwhile
        if (answer == null || answer.passes) return say("offline")
        if (answer.isOk) {
            val a = answer.data as? JSONObject
            if (a == null || !a.has("access_token") || !a.has("refresh_token")) return say("offline")
            if (!isSame) return say("signedout")
            val fresh = a.getString("access_token")
            save("session", JSONObject().put("access", fresh).put("refresh", a.getString("refresh_token")).put("until", now() + a.optLong("expires_in", 3600) * 1000).put("id", id).toString())
            return say("ok").put("access", fresh).put("id", id)
        }
        if (isSame) save("session", null)
        say("signedout")
    }
}

/** Connects the `Outbox` to this phone, so that what she wrote down is also sent while Yules is closed. */
object Sync {
    private const val HOME = "https://zxsysxgihnlxcgnanhbu.supabase.co"
    private const val KEY = "sb_publishable_c8yKtoC_rlskNOnyUYsvkQ_C9H5QW61"
    private var one: Outbox? = null

    @Synchronized
    fun outbox(context: Context): Outbox {
        val app = context.applicationContext
        return one ?: Outbox(
            { Store.read(app, it) },
            { key, json -> app.getSharedPreferences("yules", Context.MODE_PRIVATE).edit().run { if (json == null) remove(key) else putString(key, json) }.commit() },
            ::post, System::currentTimeMillis, { Plan.key() },
        ).also { one = it }
    }

    private fun post(path: String, token: String?, body: JSONObject): Outbox.Answer? {
        val line = runCatching { URL(HOME + path).openConnection() as HttpURLConnection }.getOrNull() ?: return null
        return try {
            line.connectTimeout = 15_000
            line.readTimeout = 15_000
            line.requestMethod = "POST"
            line.doOutput = true
            line.setRequestProperty("apikey", KEY)
            line.setRequestProperty("Content-Type", "application/json")
            if (token != null) line.setRequestProperty("Authorization", "Bearer $token")
            line.outputStream.use { it.write(body.toString().toByteArray()) }
            val status = line.responseCode
            Outbox.Answer(status, (if (status < 400) line.inputStream else line.errorStream)?.bufferedReader()?.use { it.readText() } ?: "")
        } catch (e: java.io.IOException) {
            null
        } finally {
            line.disconnect()
        }
    }

    /** Right after she can no longer take her tap back. Without a connection it goes on like `later`. */
    fun soon(context: Context) {
        context.getSystemService(JobScheduler::class.java).schedule(
            JobInfo.Builder(SyncJob.ID, ComponentName(context, SyncJob::class.java))
                .setMinimumLatency(Outbox.GRACE)
                .setOverrideDeadline(Outbox.GRACE + 2_000)
                .setPersisted(true)
                .build(),
        )
    }

    /** Android runs this once there is a connection, also after a restart. Usually the open page was faster, and then nothing is left to do. */
    fun later(context: Context) {
        context.getSystemService(JobScheduler::class.java).schedule(
            JobInfo.Builder(SyncJob.ID, ComponentName(context, SyncJob::class.java))
                .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                .setMinimumLatency(30_000)
                .setBackoffCriteria(30_000, JobInfo.BACKOFF_POLICY_EXPONENTIAL)
                .setPersisted(true)
                .build(),
        )
    }
}

class SyncJob : JobService() {
    override fun onStartJob(params: JobParameters): Boolean {
        thread {
            quietly { CheckIn.settle(this) }
            val state = runCatching { Sync.outbox(this).sync().getString("state") }.getOrDefault("offline")
            // The first try after a tap doesn't wait for a connection. The next ones do, with growing pauses.
            if (params.isOverrideDeadlineExpired && state == "offline") Sync.later(this)
            jobFinished(params, state == "offline" && !params.isOverrideDeadlineExpired)
        }
        return true
    }

    override fun onStopJob(params: JobParameters) = true

    companion object {
        const val ID = 8
    }
}
