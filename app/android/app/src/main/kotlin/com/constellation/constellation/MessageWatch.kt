package com.constellation.constellation

import android.app.Notification
import android.app.PendingIntent
import android.app.RemoteInput
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import java.io.File
import java.util.concurrent.ConcurrentHashMap
import org.json.JSONArray
import org.json.JSONObject

/**
 * Messages while the reader is busy (ADR-0182).
 *
 * Android hands this service every notification once the reader has turned on
 * Saekhi's notification access in Android's own settings. **It reads almost
 * none of them.** It looks at one only when all of these hold:
 *
 * - the log holds `SignalAllowed { messages }` (the core's answer, mirrored
 *   here by the app as `read`);
 * - the reader is busy right now - a stretch the core named (a class, the gym,
 *   a busy calendar hour, their sleep hours), or Study mode or a practice clock
 *   running;
 * - it is from a messaging app on the short list below.
 *
 * Anything else is dropped unread. A message read is kept, with who sent it,
 * in `noBackupFilesDir` for a day, for Today to tell the reader afterwards -
 * never backed up, never sent, never an op. **Login codes never arrive**:
 * Android 15 hides them from listeners like this one.
 *
 * ## The one thing sent without a tap
 *
 * With `ActingAllowed { busy_replies }` too (`reply`), a message from someone
 * the reader picked, not in a group, gets the reader's busy sentence - the
 * core's words for this stretch - through the notification's own Reply
 * button, **once per person per busy stretch**. What the message says is never
 * used to decide anything: nobody can text this service into acting.
 */
class MessageWatch : NotificationListenerService() {

    companion object {
        internal const val PREFS = "messages"
        internal const val READ = "read"
        internal const val REPLY = "reply"
        internal const val WINDOWS = "windows"
        internal const val OPEN = "open"
        internal const val PEOPLE = "people"
        private const val REPLIED = "replied"

        /** A day: long enough to be told, short enough not to be a record. */
        private const val KEEP_MS = 24L * 60 * 60 * 1000

        /** The messaging apps this reads, and the names it shows for them. */
        internal val APPS = mapOf(
            "com.whatsapp" to "WhatsApp",
            "com.whatsapp.w4b" to "WhatsApp Business",
            "com.google.android.apps.messaging" to "Messages",
            "com.samsung.android.messaging" to "Messages",
            "org.telegram.messenger" to "Telegram",
            "org.thoughtcrime.securesms" to "Signal",
            "com.instagram.android" to "Instagram",
            "com.facebook.orca" to "Messenger",
            "com.discord" to "Discord",
        )

        /**
         * The newest Reply button of each person who wrote while busy, held
         * while this service lives, so a reply the reader picks on Today goes
         * back the same way. Never written down: a pending intent is the other
         * app's, and lives only as long as its notification.
         */
        internal val answers = ConcurrentHashMap<String, Notification.Action>()

        internal fun file(context: Context) = File(context.noBackupFilesDir, "busy-messages.jsonl")

        /** The messages kept, newer than a day. Torn lines are skipped. */
        @Synchronized
        internal fun caught(context: Context): List<JSONObject> {
            val file = file(context)
            if (!file.exists()) return emptyList()
            val since = System.currentTimeMillis() - KEEP_MS
            return file.readLines().mapNotNull {
                try {
                    JSONObject(it).takeIf { o -> o.optLong("at_ms") > since }
                } catch (_: Exception) {
                    null
                }
            }
        }

        @Synchronized
        internal fun keep(context: Context, line: JSONObject) {
            val kept = caught(context) + line
            file(context).writeText(kept.joinToString("") { it.toString() + "\n" })
        }

        /** Sends [words] through [action]'s reply box. False if it would not take them. */
        internal fun send(context: Context, action: Notification.Action, words: String): Boolean {
            val inputs = action.remoteInputs ?: return false
            if (inputs.none { it.allowFreeFormInput }) return false
            val results = Bundle()
            for (input in inputs) results.putCharSequence(input.resultKey, words)
            val intent = Intent()
            RemoteInput.addResultsToIntent(inputs, intent, results)
            return try {
                action.actionIntent.send(context, 0, intent)
                true
            } catch (_: PendingIntent.CanceledException) {
                false
            }
        }

        /** A name as a person types it: lower case, letters and digits only. */
        internal fun plain(name: String): String =
            name.lowercase().filter { it.isLetterOrDigit() }

        /** The last ten digits of a phone number, or empty. */
        internal fun digits(number: String): String =
            number.filter { it.isDigit() }.takeLast(10)
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        try {
            look(sbn)
        } catch (thrown: Throwable) {
            // A listener that throws is unbound by the system; one message
            // missed is better than every message after it.
            android.util.Log.e("11x", "a notification was not looked at", thrown)
        }
    }

    private fun look(sbn: StatusBarNotification) {
        val prefs = getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(READ, false)) return
        val app = APPS[sbn.packageName] ?: return
        val n = sbn.notification
        if (sbn.isOngoing || n.flags and Notification.FLAG_GROUP_SUMMARY != 0) return
        val now = System.currentTimeMillis()
        val busy = busyNow(prefs, now) ?: return

        val extras = n.extras
        val conversation = extras.getCharSequence(Notification.EXTRA_CONVERSATION_TITLE)?.toString()
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim().orEmpty()
        val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim().orEmpty()
        val group = extras.getBoolean(Notification.EXTRA_IS_GROUP_CONVERSATION, false) ||
            !conversation.isNullOrBlank()
        val who = (conversation?.takeIf { it.isNotBlank() } ?: title).trim()
        // A summary ("5 new messages"), the app's own name, or the reader's
        // own message echoed back after a reply: not someone writing.
        if (who.isEmpty() || text.isEmpty() || who.equals(app, ignoreCase = true)) return
        if (fromTheReader(extras) || text == busy.second) return

        val reply = replyAction(n)
        if (reply != null && !group) answers[who] = reply

        var replied = false
        if (prefs.getBoolean(REPLY, false) && !group && reply != null && picked(prefs, who)) {
            val key = "${plain(who)}|${busy.first}"
            val done = prefs.getStringSet(REPLIED, emptySet()) ?: emptySet()
            if (key !in done && send(this, reply, busy.second)) {
                replied = true
                // Only this stretch's keys are kept: the set never grows.
                val stretch = "|${busy.first}"
                prefs.edit()
                    .putStringSet(REPLIED, done.filter { it.endsWith(stretch) }.toSet() + key)
                    .apply()
            }
        }
        keep(
            this,
            JSONObject()
                .put("who", who.take(60))
                .put("app", app)
                .put("text", text.take(500))
                .put("at_ms", now)
                .put("replied", replied)
                .put("group", group),
        )
    }

    /**
     * The busy stretch on now - its start, as a key, and the core's reply for
     * it - or null when the reader is not busy. The core's stretches first;
     * then Study mode and a running practice clock, which only the phone knows.
     */
    private fun busyNow(prefs: android.content.SharedPreferences, now: Long): Pair<String, String>? {
        val windows = try {
            JSONArray(prefs.getString(WINDOWS, "[]"))
        } catch (_: Exception) {
            JSONArray()
        }
        for (i in 0 until windows.length()) {
            val w = windows.optJSONObject(i) ?: continue
            if (w.optLong("starts_ms") <= now && now < w.optLong("ends_ms")) {
                return w.optLong("starts_ms").toString() to w.optString("words")
            }
        }
        val open = prefs.getString(OPEN, null) ?: return null
        val focusUntil = getSharedPreferences("focus", Context.MODE_PRIVATE).getLong("until", 0L)
        if (focusUntil > now) return "focus-$focusUntil" to open
        val practising = try {
            activeNotifications.any { it.packageName == packageName && it.id == 7300 }
        } catch (_: Exception) {
            false
        }
        return if (practising) "practice" to open else null
    }

    /** Whether the newest message in a conversation is the reader's own. */
    private fun fromTheReader(extras: Bundle): Boolean {
        @Suppress("DEPRECATION")
        val messages = extras.getParcelableArray(Notification.EXTRA_MESSAGES) ?: return false
        val last = messages.lastOrNull() as? Bundle ?: return false
        return last.getCharSequence("sender") == null && last.get("sender_person") == null
    }

    /** The notification's reply button: one that takes free text. */
    private fun replyAction(n: Notification): Notification.Action? {
        val all = (n.actions?.toList() ?: emptyList()) +
            Notification.WearableExtender(n).actions
        return all.firstOrNull { a -> a.remoteInputs?.any { it.allowFreeFormInput } == true }
    }

    /** Whether [who] is one of the people the reader picked: by name, or by number. */
    private fun picked(prefs: android.content.SharedPreferences, who: String): Boolean {
        val people = try {
            JSONArray(prefs.getString(PEOPLE, "[]"))
        } catch (_: Exception) {
            return false
        }
        val name = plain(who)
        val number = digits(who)
        for (i in 0 until people.length()) {
            val p = people.optJSONObject(i) ?: continue
            if (name.isNotEmpty() && plain(p.optString("name")) == name) return true
            val theirs = digits(p.optString("number"))
            if (number.length >= 7 && theirs == number) return true
        }
        return false
    }
}
