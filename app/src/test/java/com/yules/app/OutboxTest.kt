package com.yules.app

import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.Random
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import kotlin.concurrent.thread

/** The same stories as in tests/web and tests/ios/main.swift. */
class OutboxTest {
    private class Disk(box: List<JSONObject>, session: JSONObject? = login()) {
        val kept = ConcurrentHashMap<String, String>().apply { put("outbox", JSONArray(box).toString()); session?.let { put("session", it.toString()) } }
        @Volatile var isFull = false
        val box get() = JSONArray(kept["outbox"])
        val ids get() = (0 until box.length()).map { box.getJSONObject(it).optString("id") }
    }
    private class Life { @Volatile var isOn = true }

    /** Applies every ID once. */
    private class Desk {
        val arrived: MutableSet<String> = ConcurrentHashMap.newKeySet()
        fun apply(body: JSONObject): String = JSONArray(body.getJSONArray("p_changes").map { c -> arrived.add(c.getString("id")); JSONObject().put("id", c.getString("id")).put("state", "ok") }).toString()
    }

    private fun open(disk: Disk, life: Life = Life(), post: (String, String?, JSONObject) -> Outbox.Answer?) =
        Outbox({ disk.kept[it] }, { key, json -> if (disk.isFull || !life.isOn) false else { if (json == null) disk.kept.remove(key) else disk.kept[key] = json; true } }, post, { 1000L }, { "2026-12-25" })

    private fun ok(text: String) = Outbox.Answer(200, text)
    private fun Outbox.state() = sync().getString("state")

    @Test fun faultsKeepTheEntry() {
        for (status in listOf(400, 404, 408, 425, 429, 500, 503)) {
            val disk = Disk(listOf(entry("1")))
            val desk = Desk()
            var isIll = true
            val outbox = open(disk) { _, _, body -> if (isIll) Outbox.Answer(status, "") else ok(desk.apply(body)) }
            assertEquals("offline", outbox.state())
            assertTrue(disk.box.getJSONObject(0).similar(entry("1")))
            isIll = false
            assertEquals("ok", outbox.state())
            assertEquals(0, disk.box.length())
            assertEquals(setOf("1"), desk.arrived)
        }
    }

    @Test fun aRefusedEntryStaysAndMayTryAgain() {
        val disk = Disk(listOf(entry("1"), entry("2"), entry("3").put("who", "u2"), JSONObject().put("do", "log").put("who", "u1")))
        var isStrict = true
        var calls = 0
        val outbox = open(disk) { _, _, body -> calls++; ok(JSONArray(body.getJSONArray("p_changes").map { JSONObject().put("id", it.getString("id")).put("state", if (isStrict && it.getString("id") == "1") "rejected" else "ok") }).toString()) }
        outbox.sync(); outbox.sync()
        assertEquals(1, calls)
        assertEquals(listOf("1", "3", ""), disk.ids)
        assertTrue(disk.box.getJSONObject(0).getBoolean("no"))
        isStrict = false
        outbox.queue(JSONObject("""{"again":["1"]}""")); outbox.sync()
        assertEquals(listOf("3", ""), disk.ids)
        outbox.queue(JSONObject().put("drop", "old").put("add", JSONArray(listOf(entry("4")))))
        assertEquals(listOf("3", "4"), disk.ids)
        outbox.queue(JSONObject("""{"drop":["4"]}"""))
        assertEquals(listOf("3"), disk.ids)
        outbox.queue(JSONObject("""{"drop":"all"}"""))
        assertEquals(0, disk.box.length())
        disk.isFull = true
        assertNull(outbox.queue(JSONObject().put("add", JSONArray(listOf(entry("5"))))))
    }

    @Test fun herLogin() {
        val next = """{"access_token":"new","refresh_token":"r2","expires_in":3600}"""
        var status = 503
        var renewed = 0
        val disk = Disk(listOf(entry("1").put("tell", true)), login(0))
        val outbox = open(disk) { path, token, body ->
            when {
                "refresh_token" in path -> { renewed++; Thread.sleep(20); Outbox.Answer(status, if (status == 200) next else "") }
                "tell-partner" in path -> ok("""{"state":"sent"}""")
                token == "new" -> ok(Desk().apply(body))
                else -> Outbox.Answer(401, "")
            }
        }
        assertEquals("offline", outbox.state())
        assertTrue("a fault signs her out", disk.kept.containsKey("session"))
        status = 200
        (1..2).map { thread { outbox.token(null) } }.forEach { it.join() }
        assertEquals("renewed twice at once", 2, renewed)
        assertEquals("sent", outbox.sync().getString("told"))
        disk.kept["session"] = login().toString() // looks good, but the server refuses it
        outbox.queue(JSONObject().put("add", JSONArray(listOf(entry("2")))))
        assertEquals("ok", outbox.state())
        status = 400
        disk.kept["session"] = login(0).toString()
        outbox.queue(JSONObject().put("add", JSONArray(listOf(entry("3")))))
        assertEquals("signedout", outbox.state())
        assertNull(disk.kept["session"])
        assertEquals(listOf("3"), disk.ids)
        disk.kept["session"] = login(0).toString()
        val leaving = open(disk) { _, _, _ -> disk.kept.remove("session"); ok(next) }
        assertEquals("signedout", leaving.token(null).getString("state"))
        assertNull(disk.kept["session"])
    }

    @Test fun aThousandBadConnections() {
        val luck = Random()
        repeat(1000) { run ->
            val disk = Disk(emptyList())
            val desk = Desk()
            var isGood = false
            val post = { _: String, _: String?, body: JSONObject ->
                val p = if (isGood) 1.0 else luck.nextDouble()
                if (p < .25) null else if (p < .35) Outbox.Answer(503, "") else desk.apply(body).let { if (p < .6) null else ok(it) }
            }
            var life = Life()
            var outbox = open(disk, life, post)
            val ids = mutableSetOf<String>()
            val rounds = mutableListOf<Thread>()
            repeat(2 + luck.nextInt(7)) {
                val id = UUID.randomUUID().toString()
                ids += id
                assertTrue(outbox.queue(JSONObject().put("add", JSONArray(listOf(entry(id)))))!!.toString().contains(id))
                if (luck.nextBoolean()) {
                    val now = outbox
                    val round = thread { now.sync() }.also { rounds += it }
                    if (luck.nextInt(3) == 0) { // the app is closed: nothing of the old one goes on
                        life.isOn = false
                        round.join()
                        life = Life()
                        outbox = open(disk, life, post)
                    } else if (luck.nextBoolean()) round.join()
                }
            }
            rounds.forEach { it.join() }
            isGood = true
            assertEquals("ok", outbox.state())
            assertEquals("run $run: something is still waiting", 0, disk.box.length())
            assertEquals("run $run", ids, desk.arrived.toSet())
        }
    }

    /** One tap on a face: held back, changed by a second tap, taken back, or sent once. */
    @Test fun aTapCanBeTakenBack() {
        val disk = Disk(emptyList())
        val desk = Desk()
        var clock = 5000L
        var isOnline = false
        var told = 0
        val outbox = Outbox({ disk.kept[it] }, { key, json -> if (disk.isFull) false else { if (json == null) disk.kept.remove(key) else disk.kept[key] = json; true } }, { path, _, body ->
            if (!isOnline) null else if ("tell" in path) { told++; ok("""{"state":"sent"}""") } else ok(desk.apply(body))
        }, { clock }, { "2026-12-25" })
        fun mood() = disk.box.getJSONObject(disk.box.length() - 1).getJSONObject("set").getString("mood")
        outbox.tap("tired", null, true)!!
        assertEquals("tired", mood())
        isOnline = true
        outbox.queue(JSONObject().put("add", JSONArray(listOf(entry("later")))))
        assertEquals("ok", outbox.state())
        assertEquals("sent before she could take it back", 0, desk.arrived.size)
        assertNull("a double tap counts twice", outbox.tap("tired", "tired", true))
        outbox.tap("happy", "tired", true)!!
        assertEquals("happy", mood())
        assertEquals(2, disk.box.length())
        assertTrue(outbox.untap()!!.isNull("was"))
        assertEquals(listOf("later"), disk.ids)
        assertNull(outbox.untap())
        outbox.tap("calm", "tired", true)!!
        clock += Outbox.GRACE
        assertNull("too late", outbox.untap())
        isOnline = false
        assertEquals("offline", outbox.state())
        assertEquals(2, disk.box.length())
        isOnline = true
        assertEquals("sent", outbox.sync().getString("told"))
        assertEquals(1, told)
        assertEquals(0, disk.box.length())
        assertEquals(2, desk.arrived.size)
        disk.isFull = true
        assertNull(outbox.tap("happy", null, true))
        disk.isFull = false
        outbox.tap("happy", null, false)
        clock -= 9_000_000 // the clock was put right: it must not be held for hours
        outbox.sync()
        assertEquals(0, disk.box.length())
        assertEquals(1, told)
        disk.kept.remove("session")
        assertNull(outbox.tap("happy", null, true))
    }

    private companion object {
        fun login(until: Long = 9_000_000_000_000_000) = JSONObject().put("access", "a").put("refresh", "r").put("until", until).put("id", "u1")
        fun entry(id: String) = JSONObject("""{"id":"$id","do":"log","at":1,"day":"2026-12-25","who":"u1","set":{"note":"“my words” 👋","weight":61.5,"mood":null}}""")
        fun <T> JSONArray.map(how: (JSONObject) -> T) = (0 until length()).map { how(getJSONObject(it)) }
    }

    @Test
    fun `a crash report never contains what somebody wrote`() {
        val report = Bare.of(IllegalStateException("note: secret words", org.json.JSONException("Value cramps at mood")))
        val text = java.io.StringWriter().also { report.printStackTrace(java.io.PrintWriter(it)) }.toString()
        assertTrue(text, "IllegalStateException" in text && "JSONException" in text && "OutboxTest" in text)
        assertTrue(text, "secret" !in text && "cramps" !in text)
    }
}
