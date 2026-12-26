package com.yules.app

import android.app.KeyguardManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.util.TypedValue
import android.widget.RemoteViews
import android.widget.Toast
import org.json.JSONArray
import org.json.JSONObject

/** One tap on a face, in a notification or in the widget. The answer is written down at once and sent ten seconds later, so that she can take it back. */
object CheckIn {
    /** In the order of the page. */
    val moods = listOf("happy", "energetic", "calm", "sensitive", "irritated", "tired")
    private val faces = listOf(R.id.face1, R.id.face2, R.id.face3, R.id.face4, R.id.face5, R.id.face6)
    private val names = listOf(R.id.name1, R.id.name2, R.id.name3, R.id.name4, R.id.name5, R.id.name6)
    private val cells = listOf(R.id.cell1, R.id.cell2, R.id.cell3, R.id.cell4, R.id.cell5, R.id.cell6)
    const val UNDO = "undo"
    const val FROM_NEWS = "fromNews"

    /** Gives six faces in a layout their picture, name and tap. */
    fun fill(context: Context, views: RemoteViews, ink: Int, fromNews: Boolean, size: Float? = null) = views.apply {
        moods.forEachIndexed { i, mood ->
            val name = Cast.look(false, mood).name
            setImageViewResource(faces[i], Cast.picture(false, mood))
            setTextViewText(names[i], name)
            setTextColor(names[i], ink)
            if (size != null) setTextViewTextSize(names[i], TypedValue.COMPLEX_UNIT_SP, size)
            setContentDescription(cells[i], name)
            setOnClickPendingIntent(cells[i], tapping(context, mood, fromNews))
        }
    }

    /** The address makes each of them different, otherwise Android would hand out the same one again. */
    fun tapping(context: Context, what: String, fromNews: Boolean): PendingIntent =
        PendingIntent.getBroadcast(
            context, 0,
            Intent(context, TapReceiver::class.java).setData(Uri.parse("yules:$what/$fromNews")).putExtra(FROM_NEWS, fromNews),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    fun answer(context: Context, what: String, fromNews: Boolean) {
        val plan = Store.plan(context)?.takeIf { it.mayAsk } ?: return
        val outbox = Sync.outbox(context)
        if (what == UNDO) {
            val held = outbox.untap() ?: return settle(context)
            wear(context, held.opt("was") as? String, null)
            Courier.unsay(context)
        } else if (what in moods) {
            val change = outbox.tap(what, plan.today?.mood, plan.sharesWith != null) ?: return
            Sync.soon(context)
            wear(context, what, change.getLong("hold"))
            if (fromNews) Courier.say(context, plan, what)
        }
    }

    /** She can no longer take it back: "Undo" goes away. */
    fun settle(context: Context) {
        Store.plan(context)?.takeIf { it.held > 0 && !it.canUndo } ?: return
        Store.change(context) { it?.json?.apply { if (!it.canUndo) remove("held") } }
        Courier.unsay(context)
        MoodWidget.redraw(context)
    }

    /** Pip changes in the widget, and today's question goes away or comes back. */
    private fun wear(context: Context, mood: String?, until: Long?) {
        Store.change(context) { plan ->
            val json = plan?.json ?: return@change null
            val days = json.optJSONArray("days") ?: JSONArray().also { json.put("days", it) }
            val today = (0 until days.length()).map { days.getJSONObject(it) }.firstOrNull { it.getString("day") == Plan.key() } ?: JSONObject().put("day", Plan.key()).also { days.put(it) }
            today.put("mood", mood ?: JSONObject.NULL)
            if (until == null) json.remove("held") else json.put("held", until)
            json
        }
        Courier.arrange(context)
    }
}

class TapReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val what = intent.data?.schemeSpecificPart?.substringBefore('/') ?: return
        // With Yules locked, nobody else can answer for her while the phone is locked.
        if (Store.read(context, "lock") == "true" && context.getSystemService(KeyguardManager::class.java).isDeviceLocked) {
            return Toast.makeText(context, "Unlock your phone first", Toast.LENGTH_SHORT).show()
        }
        CheckIn.answer(context, what, intent.getBooleanExtra(CheckIn.FROM_NEWS, false))
    }
}
