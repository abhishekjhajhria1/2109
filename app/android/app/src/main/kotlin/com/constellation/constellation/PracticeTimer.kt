package com.constellation.constellation

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

/**
 * The running practice clock, in the notification shade (ADR-0159, from
 * Goated): while a session runs, an ongoing, silent notification shows the
 * skill and the time counting up, so practice is timed with the app closed.
 * A tap opens Saekhi, where the session is stopped and kept with a line
 * about what was worked on.
 *
 * **Stop** (ADR-0162) ends it from the shade: the tap goes to the [Inbox]
 * with the skill and the two instants, and the core writes `Practised` on
 * the next open, as it does for *Done* on a reminder (ADR-0123). Nothing is
 * recorded here (rule 3). Until then the start lives in
 * `practice-clock.json`, and this notification only draws it. The system's
 * own chronometer counts, so nothing wakes the phone each second.
 */
class PracticeTimer(private val context: Context) {

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "show" -> {
                val name = call.argument<String>("name") ?: ""
                val since = (call.argument<Number>("since_ms") ?: System.currentTimeMillis()).toLong()
                show(name, since, call.argument<String>("skill"))
                result.success(null)
            }
            "hide" -> {
                hide(context)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun show(name: String, since: Long, skill: String?) {
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        if (manager.getNotificationChannel(CHANNEL) == null) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL,
                    context.getString(R.string.practice_channel),
                    NotificationManager.IMPORTANCE_LOW,
                ).apply {
                    description = context.getString(R.string.practice_channel_description)
                    setShowBadge(false)
                },
            )
        }
        val open = PendingIntent.getActivity(
            context,
            ID,
            Intent(context, MainActivity::class.java)
                .setFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val builder = Notification.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_day)
            .setContentTitle(context.getString(R.string.practice_running, name))
            .setContentText(
                context.getString(
                    if (skill.isNullOrEmpty()) R.string.practice_running_text
                    else R.string.practice_running_stop_text,
                ),
            )
            .setUsesChronometer(true)
            .setWhen(since)
            .setShowWhen(true)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(open)
        // Stop, only when the app said which skill this is: a line with no
        // skill could not be recorded, so it gets no button.
        if (!skill.isNullOrEmpty()) {
            val stop = PendingIntent.getBroadcast(
                context,
                ID + 1,
                Intent(context, PracticeStop::class.java)
                    .putExtra(PracticeStop.SKILL, skill)
                    .putExtra(PracticeStop.SINCE, since),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            builder.addAction(
                Notification.Action.Builder(null, context.getString(R.string.practice_stop), stop).build(),
            )
        }
        try {
            manager.notify(ID, builder.build())
        } catch (_: SecurityException) {
            // Notifications not allowed: the clock still runs in the app.
        }
    }

    companion object {
        private const val CHANNEL = "practice"
        private const val ID = 7300

        /** Takes the running clock out of the shade. */
        fun hide(context: Context) {
            context.getSystemService(NotificationManager::class.java)?.cancel(ID)
        }
    }
}

/**
 * *Stop* on the running clock (ADR-0162), answered without opening the app:
 * which skill, when it began and when it was stopped go to the [Inbox] for
 * the core to record on the next open, and the notification goes. The
 * minutes are worked out there, not here.
 */
class PracticeStop : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val skill = intent.getStringExtra(SKILL) ?: return
        val since = intent.getLongExtra(SINCE, 0L)
        if (since <= 0L) return
        Inbox.add(
            context,
            JSONObject()
                .put("kind", "practice_stopped")
                .put("skill", skill)
                .put("since_ms", since)
                .put("at_ms", System.currentTimeMillis())
                .toString(),
        )
        PracticeTimer.hide(context)
    }

    companion object {
        const val SKILL = "skill"
        const val SINCE = "since_ms"
    }
}
