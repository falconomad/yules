package com.yules.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews

/** Pip on her phone, Bo on his. */
class MoodWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = ids.forEach { draw(context, manager, it) }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) = draw(context, manager, id)

    companion object {
        fun redraw(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            manager.getAppWidgetIds(ComponentName(context, MoodWidget::class.java)).forEach { draw(context, manager, it) }
        }

        private fun draw(context: Context, manager: AppWidgetManager, id: Int) {
            val size = manager.getAppWidgetOptions(id)
            if (Build.VERSION.SDK_INT >= 31) {
                @Suppress("DEPRECATION")
                val sizes = size.getParcelableArrayList<SizeF>(AppWidgetManager.OPTION_APPWIDGET_SIZES)
                if (!sizes.isNullOrEmpty()) {
                    // Upright and on its side.
                    manager.updateAppWidget(id, RemoteViews(sizes.take(2).associateWith { views(context, it.width, it.height) }))
                    return
                }
            }
            val w = size.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH).takeIf { it > 0 } ?: 150
            val h = size.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT).takeIf { it > 0 } ?: 150
            manager.updateAppWidget(id, views(context, w.toFloat(), h.toFloat()))
        }

        private fun views(context: Context, w: Float, h: Float): RemoteViews {
            val plan = Store.plan(context)
            val day = plan?.today
            val isHis = plan?.isHis == true
            val look = Cast.look(isHis, day?.mood)
            val isWide = w >= 220 && w > h * 1.2f
            if (plan != null && plan.asks(day)) return ask(context, look, w, w > h * 2.6f)
            val screen = context.resources.displayMetrics.density
            val views = RemoteViews(context.packageName, if (isWide) R.layout.widget_wide else R.layout.widget_small)
            views.setInt(R.id.root, "setBackgroundResource", look.background)

            // The character's place has to be a square, or it would be stretched.
            val words = (if (isHis) 38 else 23) * context.resources.configuration.fontScale + (if (plan?.canUndo == true && !isWide) 46 else 12)
            val side = (if (isWide) minOf(h - 12, w * 0.42f) else minOf(w - 8, h - words - 4)).coerceAtLeast(24f)
            val left = if (isWide) 8f else (w - side) / 2
            val top = if (isWide) (h - side) / 2 else 4 + (h - words - 4 - side) / 2
            fun px(dp: Float) = (dp * screen).toInt().coerceAtLeast(0)
            views.setViewPadding(R.id.spot, px(left), px(top), px(w - left - side), px(h - top - side))
            views.removeAllViews(R.id.spot)
            views.addView(
                R.id.spot,
                if (mayMove(context)) RemoteViews(context.packageName, Cast.live(isHis, day?.mood))
                else RemoteViews(context.packageName, R.layout.still).apply { setImageViewResource(R.id.picture, Cast.picture(isHis, day?.mood)) },
            )

            views.setTextViewText(R.id.title, if (day?.mood == null) (if (isHis) "Good morning" else "Yules") else look.name)
            views.setTextColor(R.id.title, look.ink)
            views.setTextViewText(R.id.name, plan?.name ?: "")
            views.setTextColor(R.id.name, look.ink)
            views.setViewVisibility(R.id.name, if (isHis) View.VISIBLE else View.GONE)
            if (isWide) {
                views.setViewPadding(R.id.words, px(left + side + 6), 0, px(14f), 0)
                views.setTextViewText(R.id.text, if (plan?.bare == true) "" else day?.idea ?: day?.text ?: "")
                views.setTextColor(R.id.text, look.ink)
            }
            val canUndo = plan?.canUndo == true
            views.setViewVisibility(R.id.undo, if (canUndo) View.VISIBLE else View.GONE)
            views.setTextColor(R.id.undo, look.ink)
            views.setOnClickPendingIntent(R.id.undo, CheckIn.tapping(context, CheckIn.UNDO, false))
            views.setOnClickPendingIntent(R.id.root, PendingIntent.getActivity(context, 0, Intent(context, Page::class.java), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
            return views
        }

        /** Six faces: one tap is the whole answer. A tap beside them opens Yules. */
        private fun ask(context: Context, look: Cast.Look, w: Float, isFlat: Boolean) =
            CheckIn.fill(context, RemoteViews(context.packageName, if (isFlat) R.layout.ask_wide else R.layout.ask_small), look.ink, false, if (w < 150) 9f else 11f).apply {
                setInt(R.id.root, "setBackgroundResource", look.background)
                setTextViewText(R.id.title, if (w >= 220) "How are you today?" else "How are you?")
                setTextColor(R.id.title, look.ink)
                setOnClickPendingIntent(R.id.root, PendingIntent.getActivity(context, 0, Intent(context, Page::class.java), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
            }

        /** Still while the phone saves power, or when its animations are switched off. */
        private fun mayMove(context: Context) =
            !context.getSystemService(PowerManager::class.java).isPowerSaveMode &&
                Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) > 0f
    }
}
