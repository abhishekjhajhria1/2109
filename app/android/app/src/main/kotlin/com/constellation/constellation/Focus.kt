package com.constellation.constellation

import android.app.AlarmManager
import android.app.AutomaticZenRule
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.service.notification.Condition
import android.service.notification.ZenPolicy

/**
 * Study mode: a quiet phone for a study block the reader planned (ADR-0128).
 *
 * **Started only by the reader's tap** - *Start* on Today's block, or on the
 * study nudge - and only after `FocusAllowed` in the log and Android's Do Not
 * Disturb access, which the reader grants in Android's own screen. It is an
 * [AutomaticZenRule] of this app's, never the phone's global setting: it
 * shows in Settings under Modes with its name, it ends on its own at the
 * block's end, and an ongoing notification ends it at any moment.
 *
 * Perception and action only: when a block starts and ends, and whether
 * Study mode may be offered at all, are the core's.
 */
object Focus {
    private const val PREFS = "focus"
    private const val RULE = "rule"
    private const val UNTIL = "until"
    private const val SHOWN = 8700
    private const val ENDS = 8701

    /** The rule's condition: one id for the one rule this app owns. */
    private val CONDITION: Uri = Uri.parse("condition://com.constellation.constellation/study")

    private fun manager(context: Context) =
        context.getSystemService(NotificationManager::class.java)

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** Whether Android lets this app make the phone quiet. */
    fun access(context: Context): Boolean =
        manager(context)?.isNotificationPolicyAccessGranted == true

    /** Android's own screen, where the reader grants or revokes the access. */
    fun accessScreen(): Intent =
        Intent(android.provider.Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)

    /** `{access, running, until_ms}`. */
    fun state(context: Context): Map<String, Any> {
        val until = prefs(context).getLong(UNTIL, 0L)
        val running = until > System.currentTimeMillis()
        return mapOf("access" to access(context), "running" to running, "until_ms" to until)
    }

    /** This app's rule, made the first time it is needed. */
    private fun rule(context: Context): String? {
        val nm = manager(context) ?: return null
        prefs(context).getString(RULE, null)?.let { id ->
            if (nm.getAutomaticZenRule(id) != null) return id
        }
        // Calls from starred contacts and repeat callers, and alarms, still
        // come through: a quiet phone, not an unreachable one.
        val policy = ZenPolicy.Builder()
            .allowAlarms(true)
            .allowCalls(ZenPolicy.PEOPLE_TYPE_STARRED)
            .allowRepeatCallers(true)
            .allowMessages(ZenPolicy.PEOPLE_TYPE_NONE)
            .build()
        val rule = AutomaticZenRule(
            context.getString(R.string.focus_rule),
            null,
            ComponentName(context, MainActivity::class.java),
            CONDITION,
            policy,
            NotificationManager.INTERRUPTION_FILTER_PRIORITY,
            true,
        )
        val id = try {
            nm.addAutomaticZenRule(rule)
        } catch (_: Exception) {
            null
        } ?: return null
        prefs(context).edit().putString(RULE, id).apply()
        return id
    }

    /**
     * Makes the phone quiet until [untilMs]. False when Android's access is
     * missing or the time is past; nothing is changed then.
     */
    fun start(context: Context, untilMs: Long): Boolean {
        val now = System.currentTimeMillis()
        if (untilMs <= now || !access(context)) return false
        val nm = manager(context) ?: return false
        val id = rule(context) ?: return false
        try {
            nm.setAutomaticZenRuleState(
                id,
                Condition(CONDITION, context.getString(R.string.focus_on), Condition.STATE_TRUE),
            )
        } catch (_: Exception) {
            return false
        }
        prefs(context).edit().putLong(UNTIL, untilMs).apply()
        context.getSystemService(AlarmManager::class.java)
            ?.setWindow(AlarmManager.RTC_WAKEUP, untilMs, 60_000L, ending(context))
        show(context, untilMs)
        return true
    }

    /** Ends it now: the phone as it was, the notification gone. */
    fun end(context: Context) {
        prefs(context).edit().remove(UNTIL).apply()
        context.getSystemService(AlarmManager::class.java)?.cancel(ending(context))
        val nm = manager(context) ?: return
        nm.cancel(SHOWN)
        val id = prefs(context).getString(RULE, null) ?: return
        try {
            nm.setAutomaticZenRuleState(
                id,
                Condition(CONDITION, context.getString(R.string.focus_off), Condition.STATE_FALSE),
            )
        } catch (_: Exception) {
            // The reader removed it in Settings; there is nothing to end.
        }
    }

    /** Withdrawn: ended, and the rule taken out of Settings > Modes. */
    fun remove(context: Context) {
        end(context)
        val id = prefs(context).getString(RULE, null)
        if (id != null) {
            try {
                manager(context)?.removeAutomaticZenRule(id)
            } catch (_: Exception) {
                // Already gone.
            }
        }
        prefs(context).edit().clear().apply()
    }

    private fun ending(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context,
        ENDS,
        Intent(context, FocusEnd::class.java),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    /** The ongoing notification it always shows, with *End*. */
    private fun show(context: Context, untilMs: Long) {
        Nudges.channel(context)
        val open = PendingIntent.getActivity(
            context,
            SHOWN,
            Intent(context, MainActivity::class.java)
                .setFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val notification = Notification.Builder(context, Nudges.CHANNEL)
            .setSmallIcon(R.drawable.ic_day)
            .setContentTitle(context.getString(R.string.focus_on))
            .setContentText(context.getString(R.string.focus_until))
            .setWhen(untilMs)
            .setShowWhen(true)
            .setUsesChronometer(true)
            .setChronometerCountDown(true)
            .setOngoing(true)
            .setContentIntent(open)
            .addAction(
                Notification.Action.Builder(
                    null,
                    context.getString(R.string.focus_end),
                    ending(context),
                ).build(),
            )
            .build()
        manager(context)?.notify(SHOWN, notification)
    }
}

/** The block's end, or *End* on the notification. Not exported. */
class FocusEnd : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = Focus.end(context)
}

/** *Start Study mode* on the study nudge - the reader's tap. Not exported. */
class FocusStart : BroadcastReceiver() {
    companion object {
        const val UNTIL = "until"
        const val WHICH = "which"
    }

    override fun onReceive(context: Context, intent: Intent) {
        val until = intent.getLongExtra(UNTIL, 0L)
        context.getSystemService(NotificationManager::class.java)
            ?.cancel(8100 + intent.getIntExtra(WHICH, 0))
        Focus.start(context, until)
    }
}
