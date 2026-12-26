package com.yules.app

import android.app.AlarmManager
import android.app.Application
import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationManager
import android.app.job.JobScheduler
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Bundle
import android.view.View
import android.view.View.MeasureSpec.EXACTLY
import android.view.View.MeasureSpec.makeMeasureSpec
import android.widget.RemoteViews
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import org.robolectric.shadows.ShadowLooper
import java.io.File

/** Taps on the real notification and the real widget, on a simulated phone. Yules is never opened. */
@Suppress("DEPRECATION")
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35], application = Application::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class OneTapTest {
    private val phone: Context = RuntimeEnvironment.getApplication()
    private val news = phone.getSystemService(NotificationManager::class.java)
    private val notes get() = shadowOf(news)
    private val box get() = JSONArray(Store.read(phone, "outbox") ?: "[]")
    private val mood get() = Store.plan(phone)?.today?.mood
    private val jobs get() = phone.getSystemService(JobScheduler::class.java).allPendingJobs

    private fun plan(mood: String? = null, to: String? = "Tom", hidden: Boolean = true, more: JSONObject.() -> Unit = {}) {
        val day = JSONObject().put("day", Plan.key()).put("text", "Main character energy.").put("mood", mood ?: JSONObject.NULL)
        Store.write(phone, "plan", JSONObject().put("role", "her").put("name", "Ana").put("hour", 9).put("minute", 0).put("morning", true).put("hidden", hidden).put("bare", false).put("sign", "")
            .put("days", JSONArray(listOf(day))).put("extra", JSONArray()).put("daily", JSONArray()).put("quick", JSONObject().put("to", to ?: JSONObject.NULL)).apply(more).toString())
    }

    @Before fun start() {
        Sync::class.java.getDeclaredField("one").apply { isAccessible = true }.set(null, null) // each test has a phone of its own
        Store.write(phone, "session", JSONObject().put("access", "a").put("refresh", "r").put("until", 9_000_000_000_000_000).put("id", "u1").toString())
        plan()
    }

    /** What the widget or notification really shows, as a view that can be tapped. */
    private fun show(views: RemoteViews): View {
        // On this simulated phone only views that belong to a widget pass their taps on.
        val manager = AppWidgetManager.getInstance(phone)
        val id = shadowOf(manager).createWidget(MoodWidget::class.java, views.layoutId)
        manager.updateAppWidget(id, views)
        return shadowOf(manager).getViewFor(id)
    }
    private fun widget(w: Int = 170, h: Int = 170): View {
        val manager = AppWidgetManager.getInstance(phone)
        val id = shadowOf(manager).createWidget(MoodWidget::class.java, R.layout.widget_small)
        manager.updateAppWidgetOptions(id, Bundle().apply { putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, w); putInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, h) })
        MoodWidget.redraw(phone)
        return shadowOf(manager).getViewFor(id)
    }
    private fun tap(view: View, id: Int) { assertTrue("nothing happens", view.findViewById<View>(id).performClick()); ShadowLooper.idleMainLooper() }
    private fun ask(): Notification { val p = Store.plan(phone)!!; Courier.show(phone, p, p.today!!); return notes.allNotifications.single() }
    private fun faces(note: Notification) = show(note.contentView)
    private fun saved() = notes.allNotifications.firstOrNull { it.extras.getCharSequence(Notification.EXTRA_TITLE).toString().startsWith("Saved") }
    private fun hurry() { // the ten seconds are over
        Store.write(phone, "outbox", JSONArray((0 until box.length()).map { box.getJSONObject(it).put("hold", 1) }).toString())
        Store.write(phone, "plan", Store.plan(phone)!!.json.put("held", 1).toString())
    }
    private fun keep(view: View, w: Int, h: Int, name: String) {
        val dir = System.getenv("YULES_PICTURES") ?: return
        val one = phone.resources.displayMetrics.density
        val (x, y) = (w * one).toInt() to (h * one).toInt()
        view.measure(makeMeasureSpec(x, EXACTLY), makeMeasureSpec(y, EXACTLY)); view.layout(0, 0, x, y)
        val picture = Bitmap.createBitmap(x, y, Bitmap.Config.ARGB_8888).also { view.draw(Canvas(it).apply { drawColor(-1) }) }
        File(dir, "$name.png").outputStream().use { picture.compress(Bitmap.CompressFormat.PNG, 100, it) }
    }

    @Test fun oneTapInTheWidget() {
        val view = widget()
        tap(view, R.id.cell6)
        assertEquals("tired", box.getJSONObject(0).getJSONObject("set").getString("mood"))
        assertTrue(box.getJSONObject(0).getBoolean("tell"))
        assertEquals("tired", mood)
        assertEquals("it is not sent by itself", listOf(SyncJob.ID), jobs.map { it.id })
        assertTrue("it must not wait for a connection to be tried", jobs.single().isPersisted && jobs.single().maxExecutionDelayMillis in 10_000..15_000)
        assertNull("the widget shows it already", saved())
        assertNull("she opened nothing", shadowOf(phone as Application).nextStartedActivity)
    }

    @Test fun oneTapInTheNotification() {
        val note = ask()
        for (views in listOf(note.contentView, note.bigContentView)) assertEquals("Tired", show(views).findViewById<View>(R.id.cell6).contentDescription)
        tap(faces(note), R.id.cell6)
        assertEquals(1, box.length())
        assertEquals("Shared in ten seconds.", saved()!!.extras.getString(Notification.EXTRA_TEXT))
        assertEquals("the question stays", 1, notes.size())
    }

    @Test fun aDoubleTapCountsOnce() {
        val view = faces(ask())
        tap(view, R.id.cell6); tap(view, R.id.cell6)
        assertEquals(1, box.length())
        tap(view, R.id.cell1)
        assertEquals(1, box.length())
        assertEquals("happy", mood)
    }

    @Test fun undoInBothPlaces() {
        tap(faces(ask()), R.id.cell6)
        assertEquals("Undo", saved()!!.actions.single().title)
        saved()!!.actions.single().actionIntent.send(); ShadowLooper.idleMainLooper()
        assertEquals(0, box.length())
        assertNull(mood)
        assertNull(saved())
        tap(widget(), R.id.cell2)
        val after = widget()
        assertEquals(View.VISIBLE, after.findViewById<View>(R.id.undo).visibility)
        assertEquals("Buzzing", after.findViewById<TextView>(R.id.title).text)
        tap(after, R.id.undo)
        assertEquals(0, box.length())
        assertNotNull("the faces are back", widget().findViewById<View>(R.id.cell1))
    }

    @Test fun undoIsGoneAfterTenSeconds() {
        tap(widget(), R.id.cell6)
        val old = widget()
        hurry()
        tap(old, R.id.undo) // a widget that hasn't been redrawn yet
        assertEquals("it may be on its way already", 1, box.length())
        assertEquals("tired", mood)
        assertEquals(View.GONE, widget().findViewById<View>(R.id.undo).visibility)
    }

    @Test fun aLockedPhone() {
        shadowOf(phone.getSystemService(KeyguardManager::class.java)).setIsDeviceLocked(true)
        val note = ask()
        assertEquals(Notification.VISIBILITY_PUBLIC, note.visibility)
        tap(faces(note), R.id.cell6)
        assertEquals("a locked phone may answer", 1, box.length())
        Store.write(phone, "outbox", null); plan(); Store.write(phone, "lock", "true")
        tap(faces(note), R.id.cell6)
        assertEquals("but not when she has locked Yules", 0, box.length())
    }

    @Test fun herWordsStayOffTheLockScreen() {
        plan(hidden = false)
        val note = ask()
        assertEquals(Notification.VISIBILITY_PRIVATE, note.visibility)
        assertEquals("Main character energy.", note.extras.getString(Notification.EXTRA_TEXT))
        assertNull(note.publicVersion.extras.getString(Notification.EXTRA_TEXT))
        plan()
        news.cancelAll()
        assertNull(ask().extras.getString(Notification.EXTRA_TEXT))
    }

    @Test fun onlyWhenItMakesSense() {
        plan(to = null)
        tap(widget(), R.id.cell6)
        assertFalse("nobody may be told", box.getJSONObject(0).getBoolean("tell"))
        Store.write(phone, "outbox", null)
        plan(mood = "happy")
        assertNull("she has answered", widget().findViewById<View>(R.id.cell1))
        plan { remove("quick") }
        assertNull("she hasn't agreed", widget().findViewById<View>(R.id.cell1))
        plan { put("role", "him") }
        assertNull("this is his phone", widget().findViewById<View>(R.id.cell1))
        assertNull("his notification has no faces", ask().contentView)
    }

    @Test fun answeredBeforeTheMorning() {
        plan(mood = "happy")
        val due = Store.plan(phone)!!.today!!.time
        MorningReceiver().run { phone.registerReceiver(this, android.content.IntentFilter(MorningReceiver.DUE), Context.RECEIVER_NOT_EXPORTED) }
        phone.sendBroadcast(Intent(MorningReceiver.DUE).putExtra("time", due))
        ShadowLooper.idleMainLooper(); Thread.sleep(300)
        assertEquals("nobody asks again", 0, notes.size())
        assertNotNull(phone.getSystemService(AlarmManager::class.java))
    }

    @Test fun twoRemindersAtTheSameMinute() {
        plan { put("extra", JSONArray().put(JSONObject().put("day", Plan.key()).put("hour", 10).put("minute", 0).put("text", "One.")).put(JSONObject().put("day", Plan.key()).put("hour", 10).put("minute", 0).put("text", "Two."))) }
        val plan = Store.plan(phone)!!
        plan.extra.forEach { Courier.show(phone, plan, it) }
        assertEquals("both are shown", 2, notes.size())
        plan.extra.forEach { Courier.show(phone, plan, it) }
        assertEquals("and don't pile up", 2, notes.size())
    }

    @Test fun theWidgetForgetsYesterday() {
        Courier.arrange(phone)
        val alarms = shadowOf(phone.getSystemService(AlarmManager::class.java)).scheduledAlarms
        val midnight = Plan.Line(Plan.key(1), 0, 0, null, null).time
        assertTrue("nobody redraws it at midnight", alarms.any { it.triggerAtMs in midnight..midnight + 5_000 && it.type == AlarmManager.RTC })
    }

    @Test fun hisWidgetShowsTheIdea() {
        plan { put("role", "him"); getJSONArray("days").getJSONObject(0).put("idea", "Bring her some tea.") }
        assertEquals("Bring her some tea.", widget(360, 170).findViewById<TextView>(R.id.text).text)
        plan { put("role", "him").put("bare", true); getJSONArray("days").getJSONObject(0).put("idea", "Bring her some tea.") }
        assertEquals("", widget(360, 170).findViewById<TextView>(R.id.text).text.toString())
    }

    @Test fun hisFirstIdeaIsTheOneOnThePage() {
        val ideas = JSONArray().put("Bring her some tea.")
        assertEquals("a plan from an older page", "Bring her some tea.", Store.plan(phone)!!.firstIdea(listOf("cramps"), ideas))
        plan { put("role", "him").put("tips", JSONObject().put("cramps", "A warm water bottle?")) }
        val plan = Store.plan(phone)!!
        assertEquals("A warm water bottle?", plan.firstIdea(listOf("flirty", "cramps"), ideas))
        assertEquals("Bring her some tea.", plan.firstIdea(listOf("flirty"), ideas))
        assertNull(plan.firstIdea(emptyList(), null))
    }

    @Test @Config(qualifiers = "xhdpi") fun pictures() {
        keep(widget(), 170, 170, "small"); keep(widget(360, 170), 360, 170, "wide"); keep(widget(360, 120), 360, 120, "flat"); keep(widget(130, 130), 130, 130, "tiny")
        keep(show(ask().contentView), 340, 48, "folded"); plan(hidden = false); news.cancelAll(); keep(show(ask().bigContentView), 340, 130, "open")
        tap(widget(), R.id.cell6); keep(widget(), 170, 170, "small-undo"); keep(widget(360, 170), 360, 170, "wide-undo")
    }
}
