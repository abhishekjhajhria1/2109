package com.constellation.constellation

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

/**
 * The day's nudges, set as alarms (ADR-0103).
 *
 * **When, and what each one says, is the core's** - `brain_day` answers the
 * instants the reader asked to hear from the app today, already worded, and
 * never one in quiet hours. This sets an alarm for each and posts the
 * notification when it fires. It chooses nothing.
 *
 * ## Replaced whole, every time
 *
 * The plan changes as the day does, so the Dart side hands over the whole list
 * whenever it changes and every alarm set last time is cancelled first. Only
 * how many were set is remembered - delivery mechanics, not a copy of the plan.
 *
 * ## Within ten minutes, and why not exact
 *
 * `setWindow` with a ten-minute window. An exact alarm needs a permission
 * Android 14 withholds from apps that are not clocks or calendars, and a
 * nudge to start reviewing is not worth asking for one. **Not
 * `setAndAllowWhileIdle`**, which was tried first: its window is about three
 * quarters of the wait, so on the emulator a nudge an hour away was allowed to
 * arrive 46 minutes late, and one eight hours away could arrive six hours late.
 * The cost of `setWindow` is Doze: a phone that has lain still and dark for a
 * long while hears it at its next maintenance window instead.
 *
 * ## A reboot
 *
 * A reboot clears every alarm. The last list handed over is kept beside the
 * count - the instants and the two lines, nothing about the plan behind them -
 * and [NudgesAfterBoot] sets the ones still ahead again when the phone starts.
 *
 * ## Heard, for the limit (ADR-0138)
 *
 * Each nudge carries its kind. When one fires, its kind and instant are kept
 * here; when the reader opens the app from it, that is kept beside it. The
 * Dart side drains both on the next open and writes `NudgeHeard`, which is
 * what lets the core send more of a kind the reader answers and stop one they
 * never do. Nothing about the reader is read to do it.
 */
class Nudges(private val context: Context) {

    companion object {
        const val CHANNEL = "day"
        const val TITLE = "title"
        const val SAID = "said"
        const val WHICH = "which"
        const val KIND = "kind"
        const val AT = "at"

        /** On the activity's intent: which nudge opened it. */
        const val OPENED_KIND = "nudge_kind"
        const val OPENED_AT = "nudge_at"

        private const val PREFS = "nudges"
        private const val COUNT = "count"
        private const val LIST = "list"
        private const val FIRED = "fired"

        /** Kept fired nudges, at most: well over a day's worth. */
        private const val MOST_FIRED = 40

        /** A nudge not opened within this long counts as not opened. */
        private const val ANSWER_WITHIN = 2L * 60L * 60_000L

        /** Keeps that a nudge fired. Called by [NudgeReceiver]. */
        fun fired(context: Context, kind: String, at: Long) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val list = runCatching { JSONArray(prefs.getString(FIRED, "[]")) }
                .getOrDefault(JSONArray())
            list.put(JSONObject().put("kind", kind).put("sent_ms", at).put("opened", false))
            while (list.length() > MOST_FIRED) list.remove(0)
            prefs.edit().putString(FIRED, list.toString()).apply()
        }

        /** Keeps that the reader opened the app from the nudge fired at [at]. */
        fun opened(context: Context, kind: String, at: Long) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val list = runCatching { JSONArray(prefs.getString(FIRED, "[]")) }
                .getOrDefault(JSONArray())
            for (i in 0 until list.length()) {
                val o = list.optJSONObject(i) ?: continue
                if (o.optString("kind") == kind && o.optLong("sent_ms") == at) o.put("opened", true)
            }
            prefs.edit().putString(FIRED, list.toString()).apply()
        }

        /** Request codes 7100 onwards. Anything unique to this app will do. */
        private const val CODES = 7100

        /** More than this in one day is not a plan, it is nagging. */
        private const val MOST = 8

        /** How late a nudge may arrive: ten minutes. */
        private const val WINDOW = 10L * 60_000L

        fun channel(context: Context) {
            val manager = context.getSystemService(NotificationManager::class.java) ?: return
            if (manager.getNotificationChannel(CHANNEL) != null) return
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL,
                    context.getString(R.string.nudge_channel),
                    NotificationManager.IMPORTANCE_DEFAULT,
                ).apply {
                    description = context.getString(R.string.nudge_channel_description)
                    setShowBadge(false)
                },
            )
        }
    }

    /** Set by the activity, because only an activity can ask for a permission. */
    var ask: (() -> Unit)? = null

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "set" -> {
                @Suppress("UNCHECKED_CAST")
                val nudges = call.arguments as? List<Map<String, Any?>> ?: emptyList()
                set(nudges)
                result.success(null)
            }

            "allowed" -> result.success(allowed())

            // What has been heard and can be told: opened, or left long
            // enough that it will not be. Handed over once, then forgotten.
            "heard" -> result.success(drainHeard())

            "ask" -> {
                if (allowed()) {
                    result.success(true)
                } else {
                    ask?.invoke()
                    result.success(false)
                }
            }

            else -> result.notImplemented()
        }
    }

    private fun drainHeard(): List<Map<String, Any?>> {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val list = runCatching { JSONArray(prefs.getString(FIRED, "[]")) }
            .getOrDefault(JSONArray())
        val now = System.currentTimeMillis()
        val told = mutableListOf<Map<String, Any?>>()
        val kept = JSONArray()
        for (i in 0 until list.length()) {
            val o = list.optJSONObject(i) ?: continue
            val sent = o.optLong("sent_ms")
            val opened = o.optBoolean("opened")
            if (opened || now - sent > ANSWER_WITHIN) {
                told.add(mapOf("kind" to o.optString("kind"), "sent_ms" to sent, "opened" to opened))
            } else {
                kept.put(o)
            }
        }
        prefs.edit().putString(FIRED, kept.toString()).apply()
        return told
    }

    private fun allowed(): Boolean =
        context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED

    private fun set(nudges: List<Map<String, Any?>>) {
        val kept = JSONArray()
        for (nudge in nudges) {
            val at = (nudge["at_ms"] as? Number)?.toLong() ?: continue
            val title = nudge["title"] as? String ?: continue
            kept.put(
                JSONObject()
                    .put("at_ms", at)
                    .put("title", title)
                    .put("said", nudge["said"] as? String ?: "")
                    .put("kind", nudge["kind"] as? String ?: "task"),
            )
        }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putString(LIST, kept.toString()).apply()
        schedule(nudges)
    }

    /** The list as it was last handed over, for [NudgesAfterBoot]. */
    fun restore() {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(LIST, null) ?: return
        val list = runCatching { JSONArray(raw) }.getOrNull() ?: return
        val nudges = (0 until list.length()).mapNotNull { i ->
            val o = list.optJSONObject(i) ?: return@mapNotNull null
            mapOf<String, Any?>(
                "at_ms" to o.optLong("at_ms"),
                "title" to o.optString("title"),
                "said" to o.optString("said"),
                "kind" to o.optString("kind", "task"),
            )
        }
        schedule(nudges)
    }

    private fun schedule(nudges: List<Map<String, Any?>>) {
        val alarms = context.getSystemService(AlarmManager::class.java) ?: return
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

        for (i in 0 until prefs.getInt(COUNT, 0)) {
            alarms.cancel(pending(i, null, null, null, 0L))
        }

        val now = System.currentTimeMillis()
        var set = 0
        for (nudge in nudges) {
            if (set == MOST) break
            val at = (nudge["at_ms"] as? Number)?.toLong() ?: continue
            if (at <= now) continue
            val title = nudge["title"] as? String ?: continue
            val said = nudge["said"] as? String ?: ""
            val kind = nudge["kind"] as? String ?: "task"
            alarms.setWindow(
                AlarmManager.RTC_WAKEUP, at, WINDOW, pending(set, title, said, kind, at),
            )
            set += 1
        }
        prefs.edit().putInt(COUNT, set).apply()
    }

    private fun pending(
        which: Int,
        title: String?,
        said: String?,
        kind: String?,
        at: Long,
    ): PendingIntent {
        val intent = Intent(context, NudgeReceiver::class.java)
            .putExtra(WHICH, which)
        if (title != null) {
            intent.putExtra(TITLE, title).putExtra(SAID, said)
                .putExtra(KIND, kind).putExtra(AT, at)
        }
        return PendingIntent.getBroadcast(
            context,
            CODES + which,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}

/**
 * Posts one nudge when its alarm fires. Not exported: only this app's own
 * alarms reach it.
 */
class NudgeReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val title = intent.getStringExtra(Nudges.TITLE) ?: return
        val said = intent.getStringExtra(Nudges.SAID) ?: ""
        // Turned off in the system's settings since the alarm was set: then
        // nothing is shown, and nothing complains about it.
        if (context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return
        }
        Nudges.channel(context)
        val which = intent.getIntExtra(Nudges.WHICH, 0)
        val kind = intent.getStringExtra(Nudges.KIND) ?: "task"
        val at = intent.getLongExtra(Nudges.AT, System.currentTimeMillis())
        Nudges.fired(context, kind, at)

        // One request code per nudge, and the extras updated, so tapping
        // this morning's brief says it was the brief and not the last one set.
        val open = PendingIntent.getActivity(
            context,
            9100 + which,
            Intent(context, MainActivity::class.java)
                .setFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_NEW_TASK)
                .putExtra(Nudges.OPENED_KIND, kind)
                .putExtra(Nudges.OPENED_AT, at),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val notification = Notification.Builder(context, Nudges.CHANNEL)
            .setSmallIcon(R.drawable.ic_day)
            .setContentTitle(title)
            .setContentText(said)
            .setStyle(Notification.BigTextStyle().bigText(said))
            .setContentIntent(open)
            .setAutoCancel(true)
            .build()
        context.getSystemService(NotificationManager::class.java)
            ?.notify(8100 + which, notification)
    }
}

/**
 * Sets the day's nudges again after the phone starts - a reboot clears every
 * alarm. Exported because the system sends it; `BOOT_COMPLETED` is a
 * protected broadcast no other app can send, and all this does is set again
 * what the app itself last set.
 */
class NudgesAfterBoot : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED) return
        Nudges(context).restore()
    }
}

/** The request code the notification permission is asked with. */
const val NUDGE_PERMISSION = 4807

/** Asks for the notification permission from [activity]. */
fun askToNotify(activity: Activity) {
    activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), NUDGE_PERMISSION)
}
