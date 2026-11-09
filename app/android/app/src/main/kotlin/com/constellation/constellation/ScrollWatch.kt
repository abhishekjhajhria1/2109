package com.constellation.constellation

import android.Manifest
import android.app.AlarmManager
import android.app.AppOpsManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Process
import android.os.SystemClock
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import java.util.Calendar

/**
 * Stop the scroll (ADR-0157): a word when the reader has been in one app
 * they named for longer than they said they wanted to be.
 *
 * ## The reader asked for it, twice
 *
 * `ScrollWatchSet` in the log is the reader's yes - which apps, how many
 * minutes - and Usage access in the system's settings is the phone's. The
 * Dart side hands over the core's answer on every reread, and this does
 * nothing at all without both: no alarm is set while the op says off, and a
 * check that finds Usage access withdrawn returns without reading.
 *
 * ## What is read, and what is kept
 *
 * Every quarter of an hour, roughly (an inexact repeating alarm, which
 * Android batches with others and never wakes a sleeping phone for), the
 * last three hours of the usage-event stream are read to find **which app is
 * in front now and since when**. If it is one the reader named and it has
 * been in front, unbroken by the screen going off, for their minutes, one
 * notification says so. The only thing kept is the start of the stretch
 * already spoken about, so the same stretch is never spoken about twice. No
 * list of apps used is written anywhere, and nothing goes to the core.
 *
 * ## Never in the quiet hours
 *
 * Bedtime to waking, as the core works it out from what the reader said or
 * their nights, is handed over with the rest. Nothing is said in it.
 */
class ScrollWatch(private val context: Context) {

    companion object {
        const val CHANNEL = "scroll"
        private const val PREFS = "scroll_watch"
        private const val MINUTES = "minutes"
        private const val APPS = "apps"
        private const val QUIET_FROM = "quiet_from"
        private const val QUIET_TO = "quiet_to"
        private const val SPOKEN = "spoken_since"
        private const val CODE = 7600
        private const val NOTICE = 8600

        /** How far back a stretch is looked for. Longer than any choice. */
        private const val LOOK_BACK = 3L * 60L * 60_000L

        fun channel(context: Context) {
            val manager = context.getSystemService(NotificationManager::class.java) ?: return
            if (manager.getNotificationChannel(CHANNEL) != null) return
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL,
                    context.getString(R.string.scroll_channel),
                    NotificationManager.IMPORTANCE_DEFAULT,
                ).apply {
                    description = context.getString(R.string.scroll_channel_description)
                    setShowBadge(false)
                },
            )
        }

        fun usageGranted(context: Context): Boolean {
            val ops = context.getSystemService(AppOpsManager::class.java) ?: return false
            val mode = ops.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                context.packageName,
            )
            return if (mode == AppOpsManager.MODE_DEFAULT) {
                context.checkSelfPermission(Manifest.permission.PACKAGE_USAGE_STATS) ==
                    PackageManager.PERMISSION_GRANTED
            } else {
                mode == AppOpsManager.MODE_ALLOWED
            }
        }

        private fun pending(context: Context): PendingIntent = PendingIntent.getBroadcast(
            context,
            CODE,
            Intent(context, ScrollCheck::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        /** Sets the quarter-hour check again, or clears it, from what was kept. */
        fun restore(context: Context) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val alarms = context.getSystemService(AlarmManager::class.java) ?: return
            alarms.cancel(pending(context))
            if (prefs.getInt(MINUTES, 0) <= 0) return
            alarms.setInexactRepeating(
                AlarmManager.ELAPSED_REALTIME,
                SystemClock.elapsedRealtime() + AlarmManager.INTERVAL_FIFTEEN_MINUTES,
                AlarmManager.INTERVAL_FIFTEEN_MINUTES,
                pending(context),
            )
        }

        /** Whether [minute] (local, after midnight) is in the quiet hours. */
        fun quiet(from: Int, to: Int, minute: Int): Boolean = when {
            from == to -> false
            from < to -> minute in from until to
            else -> minute >= from || minute < to
        }

        /** The check itself, run by [ScrollCheck]. */
        fun check(context: Context) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val minutes = prefs.getInt(MINUTES, 0)
            if (minutes <= 0) return
            if (!usageGranted(context)) return
            if (context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
            ) {
                return
            }
            val now = Calendar.getInstance()
            val minute = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
            if (quiet(prefs.getInt(QUIET_FROM, 23 * 60), prefs.getInt(QUIET_TO, 7 * 60), minute)) return

            val names = runCatching { JSONArray(prefs.getString(APPS, "[]")) }
                .getOrDefault(JSONArray())
            val watched = (0 until names.length())
                .map { names.optString(it).lowercase() }
                .filter { it.isNotBlank() }
                .toSet()
            if (watched.isEmpty()) return

            val (app, since) = inFront(context) ?: return
            val label = labelOf(context, app)
            if (label.lowercase() !in watched) return
            val stretch = System.currentTimeMillis() - since
            if (stretch < minutes * 60_000L) return
            if (prefs.getLong(SPOKEN, 0L) == since) return
            prefs.edit().putLong(SPOKEN, since).apply()
            say(context, label, (stretch / 60_000L).toInt())
        }

        /**
         * The app in front now and when its unbroken stretch began, or null
         * when the screen is off or nothing is. Only the package of the
         * newest resumed activity is followed; the rest are skipped.
         */
        private fun inFront(context: Context): Pair<String, Long>? {
            val usage = context.getSystemService(UsageStatsManager::class.java) ?: return null
            val now = System.currentTimeMillis()
            val events = usage.queryEvents(now - LOOK_BACK, now) ?: return null
            val event = UsageEvents.Event()
            var app: String? = null
            var since = 0L
            while (events.hasNextEvent()) {
                events.getNextEvent(event)
                when (event.eventType) {
                    UsageEvents.Event.ACTIVITY_RESUMED -> {
                        val name = event.packageName ?: continue
                        if (name != app) {
                            app = name
                            since = event.timeStamp
                        }
                    }
                    UsageEvents.Event.SCREEN_NON_INTERACTIVE -> app = null
                }
            }
            val found = app ?: return null
            if (found == context.packageName) return null
            return found to since
        }

        private fun labelOf(context: Context, app: String): String = try {
            val pm = context.packageManager
            pm.getApplicationLabel(pm.getApplicationInfo(app, 0)).toString()
        } catch (_: Exception) {
            app
        }

        private fun say(context: Context, label: String, minutes: Int) {
            channel(context)
            val open = PendingIntent.getActivity(
                context,
                NOTICE,
                Intent(context, MainActivity::class.java)
                    .setFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_NEW_TASK),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            val title = context.getString(R.string.scroll_title, minutes, label)
            val said = context.getString(R.string.scroll_said)
            val notice = Notification.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_day)
                .setContentTitle(title)
                .setContentText(said)
                .setContentIntent(open)
                .setAutoCancel(true)
                .build()
            context.getSystemService(NotificationManager::class.java)?.notify(NOTICE, notice)
        }
    }

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            // The core's answer, whole: minutes 0 (or a missing op) is off.
            "set" -> {
                val minutes = call.argument<Number>("minutes")?.toInt() ?: 0
                val apps = call.argument<List<String>>("apps") ?: emptyList()
                context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                    .putInt(MINUTES, minutes)
                    .putString(APPS, JSONArray(apps).toString())
                    .putInt(QUIET_FROM, call.argument<Number>("quietFrom")?.toInt() ?: 23 * 60)
                    .putInt(QUIET_TO, call.argument<Number>("quietTo")?.toInt() ?: 7 * 60)
                    .apply()
                restore(context)
                result.success(null)
            }

            else -> result.notImplemented()
        }
    }
}

/** Runs the check when the quarter-hour alarm fires. Not exported. */
class ScrollCheck : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        ScrollWatch.check(context)
    }
}
