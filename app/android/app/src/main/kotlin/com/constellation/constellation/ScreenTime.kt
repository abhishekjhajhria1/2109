package com.constellation.constellation

import android.Manifest
import android.app.Activity
import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Process
import android.provider.Settings
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.time.LocalDate
import java.time.ZoneId

/**
 * Today's screen time, as one number (ADR-0103 section 4).
 *
 * The edge half: it reads how long the screen has been on and in use since the
 * reader's midnight, and hands over minutes. **It decides nothing** - what a
 * long day on screens should change about the plan is `brain_day` in the core.
 *
 * ## Two consents, and both are checked
 *
 * *Usage access* is the system's switch, and the reader turns it on in the
 * system's own settings - no app can grant it to itself. `WatchingAllowed` is
 * the log's, and the Dart side asks the core for it before calling here. A
 * system permission means this *can* be read; only the op means the reader
 * agreed it *should* be (rule 4 in `AGENTS.md`).
 *
 * ## Only the total, and nothing kept
 *
 * The usage-event stream also says which apps were opened. This reads the two
 * events that say when the screen turned interactive and when it stopped, and
 * skips every other one without looking at it. Which apps were used never
 * leaves this function, and the total is not stored - it is asked for again
 * the next time the app opens, like the nights in [Rest].
 */
class ScreenTime(private val activity: Activity) {

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "granted" -> result.success(granted())

            // The system's own screen, scrolled to this app where the phone
            // supports that. The answer comes back as the app resuming, which
            // is when the Dart side asks again.
            "ask" -> {
                val here = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
                    .setData(Uri.parse("package:${activity.packageName}"))
                try {
                    activity.startActivity(here)
                } catch (_: Exception) {
                    activity.startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                }
                result.success(null)
            }

            "today" -> result.success(if (granted()) minutesToday() else null)

            else -> result.notImplemented()
        }
    }

    private fun granted(): Boolean {
        val ops = activity.getSystemService(AppOpsManager::class.java) ?: return false
        val mode = ops.unsafeCheckOpNoThrow(
            AppOpsManager.OPSTR_GET_USAGE_STATS,
            Process.myUid(),
            activity.packageName,
        )
        // Some builds answer "default" and leave the decision to the
        // permission itself.
        return if (mode == AppOpsManager.MODE_DEFAULT) {
            activity.checkSelfPermission(Manifest.permission.PACKAGE_USAGE_STATS) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            mode == AppOpsManager.MODE_ALLOWED
        }
    }

    /**
     * Minutes the screen has been on and in use since local midnight.
     *
     * A screen already on at midnight is counted from midnight: the first event
     * of the day is then its turning off.
     */
    private fun minutesToday(): Int? {
        val usage = activity.getSystemService(UsageStatsManager::class.java) ?: return null
        val start = LocalDate.now().atStartOfDay(ZoneId.systemDefault()).toInstant().toEpochMilli()
        val now = System.currentTimeMillis()
        val events = usage.queryEvents(start, now) ?: return null

        val event = UsageEvents.Event()
        var on: Long? = null
        var seen = false
        var total = 0L
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            when (event.eventType) {
                UsageEvents.Event.SCREEN_INTERACTIVE -> {
                    if (on == null) on = event.timeStamp
                    seen = true
                }
                UsageEvents.Event.SCREEN_NON_INTERACTIVE -> {
                    val from = on ?: if (!seen) start else null
                    if (from != null) total += event.timeStamp - from
                    on = null
                    seen = true
                }
                // Every other event names an app. Not read.
            }
        }
        total += when {
            on != null -> now - on
            !seen -> now - start
            else -> 0L
        }
        return (total / 60_000L).toInt()
    }
}
