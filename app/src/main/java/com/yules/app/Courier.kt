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
import android.graphics.BitmapFactory
import android.graphics.Color
import android.os.Build
import org.json.JSONObject
import kotlin.concurrent.thread

/** Delivers the messages: one each morning on both phones, and one to him when she says how she really feels. */
object Courier {
    private const val CHANNEL = "messages"

    /** Sets the alarm for the next message, keeps his phone looking for news, and redraws the widgets. */
    fun arrange(context: Context) {
        val plan = Store.plan(context)
        val now = System.currentTimeMillis()
        val next = plan?.let { p -> p.bells.map { it.time }.filter { it > now }.minOrNull() }
        val alarms = context.getSystemService(AlarmManager::class.java)
        val intent = PendingIntent.getBroadcast(context, 1, Intent(context, MorningReceiver::class.java).setAction(MorningReceiver.DUE).putExtra("time", next ?: 0L), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        if (next == null) alarms.cancel(intent) else alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, intent)

        val jobs = context.getSystemService(JobScheduler::class.java)
        if (plan?.isHis != true) {
            jobs.cancel(NewsJob.ID)
        } else if (jobs.allPendingJobs.none { it.id == NewsJob.ID }) {
            NewsJob.next(context)
        }
        if (plan == null) context.getSystemService(NotificationManager::class.java).cancelAll()
        MoodWidget.redraw(context)
    }

    /** "Probably", as long as she hasn't said it herself. */
    private fun title(plan: Plan, mood: String?): String {
        if (plan.hidden || mood == null) return "Yules"
        val name = Cast.look(plan.isHis, mood).name.lowercase()
        return if (!plan.isHis) "Today: probably $name" else plan.name + (if (plan.isFromHer) " is " else " is probably ") + name
    }

    private fun words(plan: Plan, line: Plan.Line) = if (plan.hidden) (if (plan.isHis) "Bo has something for you." else "Pip has something for you.") else line.text

    /** What he was told last. The day and her words, so that the same news never rings twice, whoever hears it first. */
    private fun mark(plan: Plan) = JSONObject.quote("${Plan.key()}|${plan.sign}")

    /** She has said something new: he hears it once. The page, the regular look for news and the instant message all come here. */
    @Synchronized
    fun tellHim(context: Context) {
        val plan = Store.plan(context)?.takeIf { it.isHis && it.isFromHer } ?: return
        val today = plan.today?.takeIf { it.mood != null } ?: return // without a mood it is yesterday's plan: nothing was learned today
        if (Store.read(context, "told") != mark(plan)) show(context, plan, today)
    }

    /** He has just opened Yules and sees it there: an instant message that comes in late stays silent. */
    @Synchronized
    fun hasSeen(context: Context) {
        Store.plan(context)?.takeIf { it.isHis && it.isFromHer }?.let { Store.write(context, "told", mark(it)) }
    }

    @Synchronized
    fun show(context: Context, plan: Plan, line: Plan.Line) {
        val text = words(plan, line) ?: return
        if (plan.isHis && plan.isFromHer && line.mood != null && line.day == Plan.key()) Store.write(context, "told", mark(plan))
        val manager = context.getSystemService(NotificationManager::class.java)
        val note = if (Build.VERSION.SDK_INT >= 26) {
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
        manager.notify(if (line.mood == null) line.hour * 60 + line.minute + 2 else 1, note.build())
    }
}

/** Morning has come, or the phone has restarted. */
class MorningReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val due = if (intent.action == DUE) intent.getLongExtra("time", 0L) else 0L
        val wait = goAsync()
        thread {
            try {
                if (due > 0) {
                    Server.renew(context) // his phone: has she said something since?
                    Store.plan(context)?.let { plan -> plan.bells.filter { it.time == due }.forEach { Courier.show(context, plan, it) } }
                }
                Courier.arrange(context)
            } finally {
                wait.finish()
            }
        }
    }

    companion object {
        const val DUE = "com.yules.app.DUE"
    }
}

/** His phone looks for news every few minutes while it is in use, less often while it sleeps. Android decides the exact moment. */
class NewsJob : JobService() {
    override fun onStartJob(params: JobParameters): Boolean {
        thread {
            val isNews = Server.renew(this)
            if (isNews) Courier.tellHim(this)
            Postman.register(this)
            Courier.arrange(this)
            jobFinished(params, false)
            if (Store.plan(this)?.isHis == true) next(this)
        }
        return true
    }

    override fun onStopJob(params: JobParameters) = false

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
