package com.constellation.constellation

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Typeface
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.text.style.StyleSpan
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject

/**
 * The calendar widget (ADR-0146): today's plan from now on, then the dated
 * things in the week ahead.
 *
 * The same two halves as [Glance]: the app, while open, hands over the core's
 * answer (`brain_calendar_with`) as one JSON string; the launcher, later,
 * draws it. **The redraw asks the core nothing.** It drops each row of today
 * whose time has passed, and a copy from an earlier day is not drawn at all -
 * the widget shows its name and asks to be opened, which is true.
 */
class CalendarGlance : AppWidgetProvider() {

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) drawCalendar(context, manager, id)
    }

    companion object {
        private const val JSON = "calendar.json"
        private const val AT = "calendar.at"

        /** Keeps the core's answer, then redraws every placed calendar widget. */
        fun write(context: Context, json: String, at: Long) {
            context.getSharedPreferences(Glance.STORE, Context.MODE_PRIVATE).edit()
                .putString(JSON, json)
                .putLong(AT, at)
                .apply()
            val manager = AppWidgetManager.getInstance(context)
            for (id in manager.getAppWidgetIds(ComponentName(context, CalendarGlance::class.java))) {
                drawCalendar(context, manager, id)
            }
        }

        /** Whether the copy was made on the same local day as now. */
        private fun sameDay(at: Long, now: Long): Boolean {
            val zone = java.util.TimeZone.getDefault()
            val day = { t: Long -> (t + zone.getOffset(t)) / 86_400_000L }
            return at > 0 && day(at) == day(now)
        }

        private fun drawCalendar(context: Context, manager: AppWidgetManager, id: Int) {
            val held = context.getSharedPreferences(Glance.STORE, Context.MODE_PRIVATE)
            val now = System.currentTimeMillis()
            val at = held.getLong(AT, 0L)
            val views = RemoteViews(context.packageName, R.layout.glance_calendar)
            val answer = runCatching { JSONObject(held.getString(JSON, "") ?: "") }.getOrNull()

            if (answer == null || !sameDay(at, now)) {
                views.setTextViewText(R.id.calendar_date, context.getString(R.string.app_name))
                views.setTextViewText(R.id.calendar_today, context.getString(R.string.glance_calendar_empty))
                views.setViewVisibility(R.id.calendar_ahead_label, View.GONE)
                views.setViewVisibility(R.id.calendar_ahead, View.GONE)
            } else {
                views.setTextViewText(R.id.calendar_date, answer.optString("date"))
                val today = SpannableStringBuilder()
                val rows = answer.optJSONArray("today")
                if (rows != null) {
                    for (i in 0 until rows.length()) {
                        val row = rows.optJSONObject(i) ?: continue
                        if (row.optLong("ends_ms") <= now) continue
                        if (today.isNotEmpty()) today.append('\n')
                        val start = today.length
                        today.append(row.optString("time"))
                        today.setSpan(
                            ForegroundColorSpan(0xFF9B9DA4.toInt()),
                            start,
                            today.length,
                            Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
                        )
                        today.append("  ")
                        val title = today.length
                        today.append(row.optString("title"))
                        if (row.optString("kind") == "class" || row.optString("kind") == "exercise") {
                            today.setSpan(
                                StyleSpan(Typeface.BOLD),
                                title,
                                today.length,
                                Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
                            )
                        }
                    }
                }
                views.setTextViewText(
                    R.id.calendar_today,
                    if (today.isEmpty()) answer.optString("said", "Nothing more planned today.") else today,
                )
                val ahead = SpannableStringBuilder()
                val coming = answer.optJSONArray("ahead")
                if (coming != null) {
                    for (i in 0 until coming.length()) {
                        val row = coming.optJSONObject(i) ?: continue
                        if (ahead.isNotEmpty()) ahead.append('\n')
                        val start = ahead.length
                        ahead.append(row.optString("when"))
                        ahead.setSpan(
                            ForegroundColorSpan(0xFF9B9DA4.toInt()),
                            start,
                            ahead.length,
                            Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
                        )
                        ahead.append("  ")
                        ahead.append(row.optString("title"))
                    }
                }
                val any = ahead.isNotEmpty()
                views.setViewVisibility(R.id.calendar_ahead_label, if (any) View.VISIBLE else View.GONE)
                views.setViewVisibility(R.id.calendar_ahead, if (any) View.VISIBLE else View.GONE)
                views.setTextViewText(R.id.calendar_ahead, ahead)
            }

            val open = PendingIntent.getActivity(
                context,
                6,
                Intent(context, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(android.R.id.background, open)
            manager.updateAppWidget(id, views)
        }
    }
}
