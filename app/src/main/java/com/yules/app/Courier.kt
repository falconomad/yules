package com.yules.app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.BitmapFactory
import android.graphics.Color
import android.os.Build
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar
import kotlin.concurrent.thread

/** Delivers the messages: one each morning on both phones, and one to him when she says how she really feels. */
object Courier {
    private const val CHANNEL = "messages"
    private const val QUIET = "answers"
    private const val MORNING = 1
    private const val SAVED = 9_001

    /** Sets the alarm for the next message, keeps his phone looking for news, and redraws the widgets. */
    fun arrange(context: Context) {
        val plan = Store.plan(context)
        val now = System.currentTimeMillis()
        val next = plan?.let { p -> p.bells.map { it.time }.filter { it > now }.minOrNull() }
        val alarms = context.getSystemService(AlarmManager::class.java)
        val intent = PendingIntent.getBroadcast(context, 1, Intent(context, MorningReceiver::class.java).setAction(MorningReceiver.DUE).putExtra("time", next ?: 0L), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        if (next == null) alarms.cancel(intent) else alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, intent)

        // At midnight the widget forgets yesterday's mood. This wakes nobody: a sleeping phone does it when it is next used.
        val midnight = PendingIntent.getBroadcast(context, 2, Intent(context, MorningReceiver::class.java).setAction(MorningReceiver.MIDNIGHT), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        if (plan == null) alarms.cancel(midnight) else alarms.set(AlarmManager.RTC, Calendar.getInstance().apply { add(Calendar.DAY_OF_MONTH, 1); set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 1) }.timeInMillis, midnight)

        val jobs = context.getSystemService(JobScheduler::class.java)
        if (plan?.isHis != true) {
            jobs.cancel(NewsJob.ID)
        } else if (jobs.allPendingJobs.none { it.id == NewsJob.ID }) {
            NewsJob.next(context)
        }
        if (plan == null) context.getSystemService(NotificationManager::class.java).cancelAll()
        // Once she has said how she is, today's question goes away.
        else if (plan.mayAsk && plan.today?.mood != null) context.getSystemService(NotificationManager::class.java).cancel(MORNING)
        MoodWidget.redraw(context)
    }

    private fun title(plan: Plan, mood: String?) = if (!plan.isHis || plan.hidden || mood == null) "Yules" else "${plan.name} is ${Cast.look(true, mood).name.lowercase()}"

    private fun words(plan: Plan, line: Plan.Line) = if (plan.hidden) (if (plan.isHis) "Bo has something for you." else "Pip has something for you.") else line.text

    /** What he was told last. The day and her words, so that the same news never rings twice, whoever hears it first. */
    private fun mark(plan: Plan) = JSONObject.quote("${Plan.key()}|${plan.sign}")

    /** She has said something new: he hears it once. The page, the regular look for news and the instant message all come here. */
    @Synchronized
    fun tellHim(context: Context) {
        val plan = Store.plan(context)?.takeIf { it.isHis && it.isFromHer } ?: return
        val today = plan.today?.takeIf { it.mood != null } ?: return // without a mood it is yesterday's plan: nothing was learned today
        if (Store.read(context, "told") != mark(plan)) show(context, plan, today, true)
    }

    /** He has just opened Yules and sees it there: an instant message that comes in late stays silent. */
    @Synchronized
    fun hasSeen(context: Context) {
        Store.plan(context)?.takeIf { it.isHis && it.isFromHer }?.let { Store.write(context, "told", mark(it)) }
    }

    @Synchronized
    fun show(context: Context, plan: Plan, line: Plan.Line, isNews: Boolean = false) {
        val text = words(plan, line) ?: return
        if (plan.isHis && plan.isFromHer && line.mood != null && line.day == Plan.key()) Store.write(context, "told", mark(plan))
        if (plan.mayAsk && line in plan.days) return context.getSystemService(NotificationManager::class.java).notify(MORNING, question(context, plan, line))
        val manager = context.getSystemService(NotificationManager::class.java)
        // At night her news waits quietly for him.
        val isNight = isNews && Calendar.getInstance().get(Calendar.HOUR_OF_DAY) !in 7..21
        val note = if (isNight) quietly(context, manager, "night", "At night, without a sound", NotificationManager.IMPORTANCE_LOW)
        else if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(NotificationChannel(CHANNEL, "Messages from Pip and Bo", NotificationManager.IMPORTANCE_DEFAULT))
            Notification.Builder(context, CHANNEL)
        } else {
            @Suppress("DEPRECATION") Notification.Builder(context).setDefaults(Notification.DEFAULT_ALL)
        }
        val open = PendingIntent.getActivity(context, 0, Intent(context, Page::class.java), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        note.setSmallIcon(R.drawable.ic_note)
            .setColor(Color.rgb(176, 0, 74))
            .setContentTitle(title(plan, line.mood))
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setContentIntent(open)
            .setAutoCancel(true)
            // Android then shows only "Contents hidden" on a lock screen that hides private things.
            .setVisibility(Notification.VISIBILITY_PRIVATE)
        if (!plan.hidden) note.setLargeIcon(BitmapFactory.decodeResource(context.resources, Cast.picture(plan.isHis, line.mood)))
        // Two reminders may be due at the same minute. Each has its own place, and tomorrow's takes the place of today's.
        manager.notify(if (line in plan.days) null else line.text, if (line.mood == null) line.hour * 60 + line.minute + 2 else MORNING, note.build())
    }

    @Suppress("DEPRECATION")
    private fun quietly(context: Context, manager: NotificationManager, id: String, name: String, weight: Int): Notification.Builder {
        val note = if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(NotificationChannel(id, name, weight))
            Notification.Builder(context, id)
        } else Notification.Builder(context)
        return note.setSmallIcon(R.drawable.ic_note).setColor(Color.rgb(176, 0, 74)).setAutoCancel(true)
            .setContentIntent(PendingIntent.getActivity(context, 0, Intent(context, Page::class.java), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
    }

    /** "How are you today?" with six faces. The words of the day only show if she wants words in notifications, and never on a locked phone that hides private things. */
    private fun question(context: Context, plan: Plan, line: Plan.Line): Notification {
        val manager = context.getSystemService(NotificationManager::class.java)
        val ink = if (context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES) Color.WHITE else Color.DKGRAY
        fun note(words: String?) = quietly(context, manager, CHANNEL, "Messages from Pip and Bo", NotificationManager.IMPORTANCE_DEFAULT)
            .setContentTitle(ASK)
            .setContentText(words)
            .setStyle(Notification.DecoratedCustomViewStyle())
            .setCustomContentView(CheckIn.fill(context, RemoteViews(context.packageName, R.layout.ask_news), ink, true))
            .setCustomBigContentView(CheckIn.fill(context, RemoteViews(context.packageName, R.layout.ask_news_big), ink, true).apply {
                setTextViewText(R.id.title, ASK)
                setTextViewText(R.id.text, words ?: "")
                setViewVisibility(R.id.text, if (words == null) View.GONE else View.VISIBLE)
            })
        val open = note(null).setVisibility(Notification.VISIBILITY_PUBLIC).build()
        return if (plan.hidden) open else note(line.text).setVisibility(Notification.VISIBILITY_PRIVATE).setPublicVersion(open).build()
    }

    /** Says what happens with her answer, without a sound, for as long as she can take it back. */
    fun say(context: Context, plan: Plan, mood: String) = context.getSystemService(NotificationManager::class.java).notify(SAVED, receipt(context, plan, mood))

    private fun receipt(context: Context, plan: Plan, mood: String): Notification {
        val manager = context.getSystemService(NotificationManager::class.java)
        val to = plan.sharesWith
        val note = quietly(context, manager, QUIET, "Your answers", NotificationManager.IMPORTANCE_LOW)
            .setContentTitle(if (plan.hidden) "Saved" else "Saved: ${Cast.look(false, mood).name}")
            .setContentText(if (to == null) "Only you can see it." else if (plan.hidden) "Shared in ten seconds." else "$to sees it in ten seconds.")
            .setVisibility(if (plan.hidden) Notification.VISIBILITY_PUBLIC else Notification.VISIBILITY_PRIVATE)
            .addAction(Notification.Action.Builder(null, context.getString(R.string.undo), CheckIn.tapping(context, CheckIn.UNDO, true)).build())
        if (Build.VERSION.SDK_INT >= 26) note.setTimeoutAfter(Outbox.GRACE)
        return note.build()
    }

    fun unsay(context: Context) = context.getSystemService(NotificationManager::class.java).cancel(SAVED)

    private const val ASK = "How are you today?"
}

/** For work nobody is looking at. If it fails, it is tried again next time. It must never close the app. */
internal fun quietly(work: () -> Unit) {
    runCatching(work).onFailure { Log.w("Yules", "Not now: ${it.javaClass.simpleName}") }
}

/** Morning has come, or the phone has restarted. */
class MorningReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val due = if (intent.action == DUE) intent.getLongExtra("time", 0L) else 0L
        val wait = goAsync()
        thread {
            quietly {
                if (due > 0) {
                    Server.renew(context) // his phone: has she said something since?
                    Store.plan(context)?.let { plan -> plan.bells.filter { it.time == due && !(plan.mayAsk && it.mood != null) }.forEach { Courier.show(context, plan, it) } }
                }
                Courier.arrange(context)
            }
            wait.finish()
        }
    }

    companion object {
        const val MIDNIGHT = "com.yules.app.MIDNIGHT"
        const val DUE = "com.yules.app.DUE"
    }
}

/** His phone looks for news every few minutes while it is in use, less often while it sleeps. Android decides the exact moment. */
class NewsJob : JobService() {
    override fun onStartJob(params: JobParameters): Boolean {
        thread {
            quietly {
                val isNews = Server.renew(this)
                if (isNews) Courier.tellHim(this)
                Postman.register(this)
                Courier.arrange(this)
            }
            jobFinished(params, false)
            if (Store.plan(this)?.isHis == true) next(this)
        }
        return true
    }

    /** Android has cut it short, for example because the connection is gone: again later, or he would never hear anything any more. */
    override fun onStopJob(params: JobParameters) = true

    companion object {
        const val ID = 7

        fun next(context: Context) {
            context.getSystemService(JobScheduler::class.java).schedule(
                JobInfo.Builder(ID, ComponentName(context, NewsJob::class.java))
                    .setMinimumLatency(5 * 60 * 1000L)
                    .setOverrideDeadline(15 * 60 * 1000L)
                    .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                    .setPersisted(true)
                    .build(),
            )
        }
    }
}
