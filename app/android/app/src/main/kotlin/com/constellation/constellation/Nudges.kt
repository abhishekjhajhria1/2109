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
 * instants the reader asked to hear from the app today, and every time they
 * gave a task on the six days after it (ADR-0189), already worded, and never
 * one in quiet hours. A phone left unopened for days still rings them. This sets an alarm for each and posts the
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
        const val TASK = "task"
        const val LATER = "later"
        const val FOCUS = "focus_until"
        const val ACTION = "action"
        const val COURSE = "course"
        const val MINUTES = "minutes"

        /** On the activity's intent: which nudge opened it. */
        const val OPENED_KIND = "nudge_kind"
        const val OPENED_AT = "nudge_at"

        private const val PREFS = "nudges"
        private const val COUNT = "count"
        private const val LIST = "list"
        private const val FIRED = "fired"

        /**
         * A test reminder the reader rang from Settings (plan gap f): set,
         * posted and shown exactly as a real one, so it proves this phone
         * rings - but kept out of [FIRED], because what the core learns from
         * heard nudges (ADR-0138) is about real ones.
         */
        const val TEST = "test"
        private const val TEST_RANG = "test_rang"

        /** Kept fired nudges, at most: well over a day's worth. */
        private const val MOST_FIRED = 40

        /** A nudge not opened within this long counts as not opened. */
        private const val ANSWER_WITHIN = 2L * 60L * 60_000L

        /** Keeps that a nudge fired. Called by [NudgeReceiver]. */
        fun fired(context: Context, kind: String, at: Long) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            if (kind == TEST) {
                prefs.edit().putLong(TEST_RANG, System.currentTimeMillis()).apply()
                return
            }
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

        /**
         * Alarms set at most. **What rings is the core's** - it holds the
         * helpful nudges to a few a day (ADR-0138) - and since ADR-0189 the
         * list also carries the times the reader gave tasks on the six days
         * after today, so the cap is a guard against a runaway list, not a
         * daily limit: eight a day for today and those six. **Keep it under
         * 100**: each nudge's alarm, notification and actions take request
         * codes a hundred apart (7100, 8100, 9100 ... 9900, plus `which`).
         */
        private const val MOST = 56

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

            // ADR-0122: whether a reminder may ring at its exact minute, and
            // the system's own switch for it. Asked only where the reader
            // just gave a task a time.
            "exactAllowed" -> result.success(exactAllowed(context))
            "askExact" -> {
                try {
                    context.startActivity(
                        Intent(android.provider.Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM)
                            .setData(android.net.Uri.parse("package:${context.packageName}"))
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                    )
                } catch (_: Exception) {
                    // A phone with no such screen keeps the window.
                }
                result.success(null)
            }

            // What has been heard and can be told: opened, or left long
            // enough that it will not be. Handed over once, then forgotten.
            "heard" -> result.success(drainHeard())

            // When the last test reminder was posted, or 0 when none has been.
            "rang" -> result.success(
                context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getLong(TEST_RANG, 0L),
            )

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
                    .put("kind", nudge["kind"] as? String ?: "task")
                    .put("exact", nudge["exact"] == true)
                    .put("task", nudge["task"] as? String ?: "")
                    .put("later_ms", (nudge["later_ms"] as? Number)?.toLong() ?: 0L)
                    .put("focus_until_ms", (nudge["focus_until_ms"] as? Number)?.toLong() ?: 0L)
                    .put("course", nudge["course"] as? String ?: "")
                    .put("minutes", (nudge["minutes"] as? Number)?.toInt() ?: 0),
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
                "exact" to o.optBoolean("exact"),
                "task" to o.optString("task").ifEmpty { null },
                "later_ms" to o.optLong("later_ms").takeIf { it > 0 },
                "focus_until_ms" to o.optLong("focus_until_ms").takeIf { it > 0 },
                "course" to o.optString("course").ifEmpty { null },
                "minutes" to o.optInt("minutes").takeIf { it > 0 },
            )
        }
        schedule(nudges)
    }

    private fun schedule(nudges: List<Map<String, Any?>>) {
        val alarms = context.getSystemService(AlarmManager::class.java) ?: return
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

        for (i in 0 until prefs.getInt(COUNT, 0)) {
            alarms.cancel(pending(i, null, null, null, 0L, null, 0L))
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
            val task = nudge["task"] as? String
            val later = (nudge["later_ms"] as? Number)?.toLong() ?: 0L
            val focus = (nudge["focus_until_ms"] as? Number)?.toLong() ?: 0L
            val course = nudge["course"] as? String
            val minutes = (nudge["minutes"] as? Number)?.toInt() ?: 0
            val intent = pending(set, title, said, kind, at, task, later, focus, course, minutes)
            // **Exactly, only for a time the reader gave a task**, and only
            // with the reader's grant (ADR-0122). Everything else keeps the
            // window, so the app's own suggestions never wake a phone to the
            // second.
            if (nudge["exact"] == true && exactAllowed(context)) {
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
            } else {
                alarms.setWindow(AlarmManager.RTC_WAKEUP, at, WINDOW, intent)
            }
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
        task: String?,
        later: Long,
        focus: Long = 0L,
        course: String? = null,
        minutes: Int = 0,
    ): PendingIntent {
        val intent = Intent(context, NudgeReceiver::class.java)
            .putExtra(WHICH, which)
        if (title != null) {
            intent.putExtra(TITLE, title).putExtra(SAID, said)
                .putExtra(KIND, kind).putExtra(AT, at)
                .putExtra(TASK, task).putExtra(LATER, later)
                .putExtra(FOCUS, focus)
                .putExtra(COURSE, course)
                .putExtra(MINUTES, minutes)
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
        val builder = Notification.Builder(context, Nudges.CHANNEL)
            .setSmallIcon(R.drawable.ic_day)
            .setContentTitle(title)
            .setContentText(said)
            .setStyle(Notification.BigTextStyle().bigText(said))
            .setContentIntent(open)
            .setAutoCancel(true)
        // **Two answers on a reminder, and only on a reminder** (ADR-0124):
        // Done and Later, Later's time the core's. The day's other nudges
        // stay one tap - the app's suggestions do not get buttons.
        val task = intent.getStringExtra(Nudges.TASK)
        val later = intent.getLongExtra(Nudges.LATER, 0L)
        if (kind == "task" && task != null && later > 0L) {
            fun answer(action: String, code: Int) = PendingIntent.getBroadcast(
                context,
                code + which,
                Intent(context, NudgeAction::class.java)
                    .putExtra(Nudges.ACTION, action)
                    .putExtra(Nudges.TASK, task)
                    .putExtra(Nudges.LATER, later)
                    .putExtra(Nudges.WHICH, which)
                    .putExtra(Nudges.TITLE, title)
                    .putExtra(Nudges.SAID, said),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            builder.addAction(
                Notification.Action.Builder(null, context.getString(R.string.nudge_done), answer("done", 9300)).build(),
            )
            builder.addAction(
                Notification.Action.Builder(null, context.getString(R.string.nudge_later), answer("later", 9400)).build(),
            )
        }
        // **The reader's own week answers from here** (ADR-0146): today's
        // session is Done or skipped, and a class just ended is marked, each
        // one tap that goes to the [Inbox] for the core on the next open.
        val course = intent.getStringExtra(Nudges.COURSE)
        val minutes = intent.getIntExtra(Nudges.MINUTES, 0)
        fun week(action: String, code: Int) = PendingIntent.getBroadcast(
            context,
            code + which,
            Intent(context, WeekAction::class.java)
                .putExtra(Nudges.ACTION, action)
                .putExtra(Nudges.COURSE, course)
                .putExtra(Nudges.MINUTES, minutes)
                .putExtra(Nudges.WHICH, which),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        if (kind == "exercise") {
            builder.addAction(
                Notification.Action.Builder(null, context.getString(R.string.nudge_exercise_done), week("exercise_done", 9600)).build(),
            )
            builder.addAction(
                Notification.Action.Builder(null, context.getString(R.string.nudge_exercise_skip), week("exercise_skipped", 9700)).build(),
            )
        }
        if (kind == "class" && !course.isNullOrEmpty()) {
            builder.addAction(
                Notification.Action.Builder(null, context.getString(R.string.nudge_class_attended), week("class_attended", 9800)).build(),
            )
            builder.addAction(
                Notification.Action.Builder(null, context.getString(R.string.nudge_class_missed), week("class_missed", 9900)).build(),
            )
        }
        // **Study mode, offered on the study nudge** (ADR-0128): the core put
        // the block's end here only when the reader allowed it; the tap is
        // the start, and without Android's access there is no button.
        val focus = intent.getLongExtra(Nudges.FOCUS, 0L)
        if (kind == "study" && focus > System.currentTimeMillis() && Focus.access(context)) {
            val start = PendingIntent.getBroadcast(
                context,
                9500 + which,
                Intent(context, FocusStart::class.java)
                    .putExtra(FocusStart.UNTIL, focus)
                    .putExtra(FocusStart.WHICH, which),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            builder.addAction(
                Notification.Action.Builder(null, context.getString(R.string.focus_start), start).build(),
            )
        }
        val notification = builder.build()
        context.getSystemService(NotificationManager::class.java)
            ?.notify(8100 + which, notification)
    }
}

/**
 * *Done* or *Later* on a reminder (ADR-0124), answered without opening the
 * app: the tap goes to the [Inbox] for the core to record on the next open,
 * the notification goes, and *Later* rings again at the core's time.
 */
class NudgeAction : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val task = intent.getStringExtra(Nudges.TASK) ?: return
        val action = intent.getStringExtra(Nudges.ACTION) ?: return
        val which = intent.getIntExtra(Nudges.WHICH, 0)
        val later = intent.getLongExtra(Nudges.LATER, 0L)
        val now = System.currentTimeMillis()
        Inbox.add(
            context,
            JSONObject()
                .put("kind", if (action == "done") "task_done" else "task_later")
                .put("task", task)
                .put("at_ms", now)
                .put("later_ms", later)
                .toString(),
        )
        context.getSystemService(NotificationManager::class.java)?.cancel(8100 + which)
        if (action == "later" && later > now) {
            val again = Intent(context, NudgeReceiver::class.java)
                .putExtra(Nudges.WHICH, 50 + which)
                .putExtra(Nudges.TITLE, intent.getStringExtra(Nudges.TITLE))
                .putExtra(Nudges.SAID, intent.getStringExtra(Nudges.SAID))
                .putExtra(Nudges.KIND, "task")
                .putExtra(Nudges.AT, later)
                .putExtra(Nudges.TASK, task)
                .putExtra(Nudges.LATER, 0L)
            val pending = PendingIntent.getBroadcast(
                context,
                7300 + which,
                again,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val alarms = context.getSystemService(AlarmManager::class.java) ?: return
            if (exactAllowed(context)) {
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, later, pending)
            } else {
                alarms.setWindow(AlarmManager.RTC_WAKEUP, later, 10L * 60_000L, pending)
            }
        }
    }
}

/**
 * *Done* or *Skip today* on the session's nudge, *I was there* or *Missed it*
 * on a class's (ADR-0146): kept in the [Inbox] for the core to record on the
 * next open, and the notification goes. Nothing else is done here - the core
 * writes every op (rule 3).
 */
class WeekAction : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.getStringExtra(Nudges.ACTION) ?: return
        val which = intent.getIntExtra(Nudges.WHICH, 0)
        val line = JSONObject()
            .put("kind", action)
            .put("at_ms", System.currentTimeMillis())
        intent.getStringExtra(Nudges.COURSE)?.let { line.put("course", it) }
        intent.getIntExtra(Nudges.MINUTES, 0).takeIf { it > 0 }?.let { line.put("minutes", it) }
        Inbox.add(context, line.toString())
        context.getSystemService(NotificationManager::class.java)?.cancel(8100 + which)
    }
}

/**
 * The exact-alarm grant changed (ADR-0122): set the last list again, so a
 * reminder moves to its exact minute the moment the reader allows it.
 */
class ExactAlarmsChanged : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED) return
        Nudges(context).restore()
    }
}

/** Whether this app may ring a reminder at its exact minute (ADR-0122). */
fun exactAllowed(context: Context): Boolean =
    context.getSystemService(AlarmManager::class.java)?.canScheduleExactAlarms() == true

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
        // And the scroll watch's quarter-hour check, if it was on (ADR-0157).
        ScrollWatch.restore(context)
    }
}

/** The request code the notification permission is asked with. */
const val NUDGE_PERMISSION = 4807

/** Asks for the notification permission from [activity]. */
fun askToNotify(activity: Activity) {
    activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), NUDGE_PERMISSION)
}
