package com.constellation.constellation

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * The running practice clock, in the notification shade (ADR-0159, from
 * Goated): while a session runs, an ongoing, silent notification shows the
 * skill and the time counting up, so practice is timed with the app closed.
 * A tap opens Saekhi, where the session is stopped and kept.
 *
 * Nothing is recorded here. The session is written once, whole, when the
 * reader stops it in the app (`Practised`); until then its start lives in
 * `practice-clock.json`, and this notification only draws it. The system's
 * own chronometer counts, so nothing wakes the phone each second.
 */
class PracticeTimer(private val context: Context) {

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "show" -> {
                val name = call.argument<String>("name") ?: ""
                val since = (call.argument<Number>("since_ms") ?: System.currentTimeMillis()).toLong()
                show(name, since)
                result.success(null)
            }
            "hide" -> {
                context.getSystemService(NotificationManager::class.java)?.cancel(ID)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun show(name: String, since: Long) {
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
        val notification = Notification.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_day)
            .setContentTitle(context.getString(R.string.practice_running, name))
            .setContentText(context.getString(R.string.practice_running_text))
            .setUsesChronometer(true)
            .setWhen(since)
            .setShowWhen(true)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(open)
            .build()
        try {
            manager.notify(ID, notification)
        } catch (_: SecurityException) {
            // Notifications not allowed: the clock still runs in the app.
        }
    }

    companion object {
        private const val CHANNEL = "practice"
        private const val ID = 7300
    }
}
