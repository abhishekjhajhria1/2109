package com.constellation.constellation

import android.app.AlarmManager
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
 *
 * **When a row ends, it leaves on a quiet alarm** (ADR-0204): one `RTC`
 * alarm at the next row's end, or at midnight, re-armed on every redraw.
 * `RTC` never wakes the phone - Android holds it until something else
 * does, which is the moment anyone could look at the widget. The launcher's
 * own period (`updatePeriodMillis`) is 0: Android arms that one with a
 * waking alarm, every half hour, whether anyone looks or not.
 */
class CalendarGlance : AppWidgetProvider() {

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        // Also how Android hands the widget back after a reboot, when the
        // alarm is gone: drawing arms it again.
        redrawAll(context, manager)
    }

    override fun onDisabled(context: Context) {
        // The last calendar widget left the home screen.
        alarms(context)?.cancel(redraw(context))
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
            redrawAll(context, AppWidgetManager.getInstance(context))
        }

        /** Draws every placed calendar widget, then arms the next redraw. */
        private fun redrawAll(context: Context, manager: AppWidgetManager) {
            val ids = manager.getAppWidgetIds(ComponentName(context, CalendarGlance::class.java))
            for (id in ids) drawCalendar(context, manager, id)
            if (ids.isEmpty()) return
            val at = nextChange(context, System.currentTimeMillis()) ?: return
            // RTC, not RTC_WAKEUP: held until the phone wakes for something
            // else. `set` is inexact and needs no permission (ADR-0204).
            alarms(context)?.set(AlarmManager.RTC, at, redraw(context))
        }

        /**
         * When the drawn copy next changes: the end of the first of today's
         * rows still to come, else the coming midnight, when today's copy
         * stops being drawn. Null for a copy that is already not drawn.
         */
        private fun nextChange(context: Context, now: Long): Long? {
            val held = context.getSharedPreferences(Glance.STORE, Context.MODE_PRIVATE)
            val at = held.getLong(AT, 0L)
            if (!sameDay(at, now)) return null
            val answer = runCatching { JSONObject(held.getString(JSON, "") ?: "") }.getOrNull()
                ?: return null
            val zone = java.util.TimeZone.getDefault()
            val local = now + zone.getOffset(now)
            var next = local - Math.floorMod(local, 86_400_000L) + 86_400_000L - zone.getOffset(now)
            val rows = answer.optJSONArray("today")
            if (rows != null) {
                for (i in 0 until rows.length()) {
                    val ends = rows.optJSONObject(i)?.optLong("ends_ms") ?: continue
                    if (ends > now && ends < next) next = ends
                }
            }
            return next
        }

        private fun alarms(context: Context): AlarmManager? =
            context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager

        /** The broadcast that redraws every calendar widget. */
        private fun redraw(context: Context): PendingIntent = PendingIntent.getBroadcast(
            context,
            7,
            Intent(context, CalendarGlance::class.java)
                .setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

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
