package com.yules.app

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import org.json.JSONTokener
import java.net.HttpURLConnection
import java.net.URL
import java.util.Calendar
import java.util.Locale

/** What the page wants to keep. Only this app can read it, and it is left out of backups. */
object Store {
    private fun prefs(context: Context) = context.getSharedPreferences("yules", Context.MODE_PRIVATE)
    fun read(context: Context, key: String): String? = prefs(context).getString(key, null)
    /** `isSure`: waits until it is really on the disk. That takes a moment, so only for what must never get lost: a login and a key. */
    fun write(context: Context, key: String, json: String?, isSure: Boolean = key == "session" || key == "token") {
        val edit = prefs(context).edit().apply { if (json == null) remove(key) else putString(key, json) }
        if (isSure) edit.commit() else edit.apply()
    }

    /** Changes the plan in one step. The page, the widget and the look for news all do this, sometimes at the same time. `how` gets null if there is none, and null deletes it. */
    @Synchronized
    fun change(context: Context, how: (Plan?) -> JSONObject?): Plan? {
        write(context, "plan", how(plan(context))?.toString())
        return plan(context)
    }

    fun plan(context: Context): Plan? = read(context, "plan")?.let { runCatching { Plan(JSONObject(it)) }.getOrNull() }
}

/** What the page worked out for the coming days. Notifications and widgets are made from it. */
class Plan(val json: JSONObject) {
    class Line(val day: String, val hour: Int, val minute: Int, val text: String?, val mood: String?, val idea: String? = null) {
        /** When it is due, in this phone's time. */
        val time: Long
            get() {
                val (y, m, d) = day.split("-").map { it.toInt() }
                return Calendar.getInstance().apply { clear(); set(y, m - 1, d, hour, minute) }.timeInMillis
            }
    }

    val isHis = json.optString("role") == "him"
    val name: String = json.optString("name")
    /** Keeps the words out of notifications. On until the person wants them there. */
    val hidden = json.optBoolean("hidden")
    /** Keeps the words out of widgets too. Only if the person asked for it. Plans from before this existed don't have it. */
    val bare = json.optBoolean("bare", hidden)
    val sign: String = json.optString("sign")
    /** `sign` is "mood,from her,symptoms". True once she has said it herself. */
    val isFromHer get() = sign.split(",").getOrNull(1) == "true"
    /** False: no message in the morning. The widget still shows it. */
    val morning = json.optBoolean("morning", true)
    private val hour = json.optInt("hour", 9)
    private val minute = json.optInt("minute", 0)
    /** Minutes after midnight, or null if he wants no message in the morning. */
    val bell get() = if (morning) hour * 60 + minute else null
    val days = lines("days", hour, minute)
    val extra = lines("extra", hour, 0)

    /** These come back every day at the same time, even if the app is never opened: today's and tomorrow's. */
    val daily: List<Line>
        get() {
            val list = json.optJSONArray("daily") ?: return emptyList()
            return (0 until list.length()).map { list.getJSONObject(it) }.flatMap { one -> listOf(0, 1).map { Line(key(it), one.getInt("hour"), one.getInt("minute"), one.text("text"), null) } }
        }

    /** Everything that may ring. */
    val bells get() = ((if (morning) days else emptyList()) + extra + daily).filter { it.text != null }
    /** She can answer with one tap. */
    val mayAsk get() = !isHis && json.optJSONObject("quick") != null
    /** Who sees her answer, if anybody. */
    val sharesWith: String? = json.optJSONObject("quick")?.text("to")
    fun asks(line: Line?) = mayAsk && line?.mood == null
    /** Until when her tap can be taken back. Written by the phone, never by the page. */
    val held = json.optLong("held")
    val canUndo get() = !isHis && held > System.currentTimeMillis()
    val today get() = days.firstOrNull { it.day == key() }

    /** Today's first idea, the same as on the page: a sign she shares comes before the ideas from the server. The words for the signs come from the page. */
    fun firstIdea(symptoms: List<String>, ideas: JSONArray?): String? =
        symptoms.firstNotNullOfOrNull { json.optJSONObject("tips")?.text(it) } ?: ideas?.optString(0)?.ifEmpty { null }

    private fun lines(name: String, hour: Int, minute: Int): List<Line> {
        val list = json.optJSONArray(name) ?: JSONArray()
        return (0 until list.length()).map { list.getJSONObject(it) }.map { Line(it.getString("day"), it.optInt("hour", hour), it.optInt("minute", minute), it.text("text"), it.text("mood"), it.text("idea")) }
    }

    companion object {
        fun key(ahead: Int = 0): String = Calendar.getInstance().apply { add(Calendar.DAY_OF_MONTH, ahead) }.let { String.format(Locale.ROOT, "%04d-%02d-%02d", it.get(Calendar.YEAR), it.get(Calendar.MONTH) + 1, it.get(Calendar.DAY_OF_MONTH)) }
        fun JSONObject.text(name: String): String? = if (isNull(name)) null else optString(name)
    }
}

/** What his phone asks and tells the server while the page is closed. Never call this on the main thread. */
object Server {
    private const val BASE = "https://zxsysxgihnlxcgnanhbu.supabase.co/rest/v1/rpc/"
    private const val KEY = "sb_publishable_c8yKtoC_rlskNOnyUYsvkQ_C9H5QW61"

    /** Asks and stores. True if she has said something new herself. */
    fun renew(context: Context): Boolean {
        val old = Store.plan(context)?.takeIf { it.isHis } ?: return false
        val token = token(context) ?: return false
        val answer = call("partner_view", JSONObject().put("p_token", token).put("p_today", Plan.key())) ?: return false
        if (answer.trim() == "null") { // she has removed him. Or he has a new key since, and then the next look will tell
            Store.change(context) { now -> now?.takeUnless { token(context) == token }?.json }
            return false
        }
        return runCatching {
            val view = JSONObject(answer)
            val symptoms = view.getJSONArray("symptoms").let { list -> (0 until list.length()).map { list.getString(it) } }
            val mood = with(Plan) { view.text("mood") }
            val week = view.getJSONArray("week")
            for (i in 0 until week.length()) week.getJSONObject(i).put("mood", if (i > 0) JSONObject.NULL else if ("flirty" in symptoms) "flirty" else mood ?: JSONObject.NULL)
            old.firstIdea(symptoms, view.optJSONArray("ideas"))?.let { week.optJSONObject(0)?.put("idea", it) }
            // The same text as `sign` in screens.js.
            val sign = listOf(mood ?: "", view.getBoolean("from_her").toString(), symptoms.joinToString(",")).joinToString(",")
            // He may have changed a setting or left while the answer was on its way.
            val name = view.getString("name")
            Store.change(context) { now -> now?.takeIf { it.isHis }?.json?.put("name", name)?.put("days", week)?.put("sign", sign) ?: now?.json }
            view.getBoolean("from_her") && (sign != old.sign || old.days.firstOrNull()?.day != Plan.key())
        }.getOrDefault(false)
    }

    /** His long key, once he has joined. */
    fun token(context: Context): String? = Store.read(context, "token")?.let { runCatching { JSONTokener(it).nextValue() as? String }.getOrNull() }

    /** Tells the server where this phone can be reached at once. */
    fun register(token: String, push: String, hidden: Boolean, zone: String, morning: Int?) =
        call("partner_device", JSONObject().put("p_token", token).put("p_kind", "fcm").put("p_push", push).put("p_hidden", hidden).put("p_zone", zone).put("p_morning", morning ?: JSONObject.NULL)) != null

    /** The answer as text, or null if there was none. */
    private fun call(name: String, body: JSONObject): String? {
        val line = runCatching { URL(BASE + name).openConnection() as HttpURLConnection }.getOrNull() ?: return null
        return try {
            line.connectTimeout = 10_000
            line.readTimeout = 10_000
            line.requestMethod = "POST"
            line.doOutput = true
            line.setRequestProperty("apikey", KEY)
            line.setRequestProperty("Content-Type", "application/json")
            line.outputStream.use { it.write(body.toString().toByteArray()) }
            if (line.responseCode in 200..299) line.inputStream.bufferedReader().use { it.readText() } else null
        } catch (e: java.io.IOException) {
            null
        } finally {
            line.disconnect()
        }
    }
}
