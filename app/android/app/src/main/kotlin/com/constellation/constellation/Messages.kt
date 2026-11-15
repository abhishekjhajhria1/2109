package com.constellation.constellation

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.app.role.RoleManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.ContactsContract
import android.provider.Settings
import android.telephony.SmsManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

/**
 * The phone's side of messages while the reader is busy, and of messaging
 * someone they asked Saekhi to (ADR-0182). Decides nothing: when the reader
 * is busy and what a reply says are the core's, handed in by the app
 * (`configure`); who may get a busy reply is the reader's own list, kept here
 * on the phone and never in the log.
 *
 * ## Sending a text without the messaging app
 *
 * Only while Saekhi is the phone's **assistant** (the role the reader gives
 * it in Android's settings, ADR-0114) - Play allows an SMS send for an
 * assistant and for nothing else this app is - with Android's *SMS*
 * permission asked at a tap, and the log's `ActingAllowed { send_sms }`. In
 * every other case a message opens in the reader's own app, written, for
 * them to send.
 */
class Messages(private val activity: Activity, private val channel: MethodChannel) {

    companion object {
        /** Anything unique; the framework only compares them back to us. */
        const val PICK = 4817
        const val SMS = 4818
    }

    private val prefs
        get() = activity.getSharedPreferences(MessageWatch.PREFS, Context.MODE_PRIVATE)

    private val listener = ComponentName(activity, MessageWatch::class.java)

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            // Whether the reader turned on Saekhi's notification access in
            // Android's own settings. The log's grant is the core's to say.
            "access" -> result.success(
                activity.getSystemService(NotificationManager::class.java)
                    ?.isNotificationListenerAccessGranted(listener) == true,
            )

            "openAccess" -> {
                val detail = Intent(Settings.ACTION_NOTIFICATION_LISTENER_DETAIL_SETTINGS)
                    .putExtra(Settings.EXTRA_NOTIFICATION_LISTENER_COMPONENT_NAME, listener.flattenToString())
                result.success(open(detail) || open(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)))
            }

            // What the core and the log say, handed over for the listener to
            // follow while the app is closed. Turning reading off deletes
            // every message kept.
            "configure" -> {
                val read = call.argument<Boolean>("read") == true
                prefs.edit()
                    .putBoolean(MessageWatch.READ, read)
                    .putBoolean(MessageWatch.REPLY, read && call.argument<Boolean>("reply") == true)
                    .putString(MessageWatch.WINDOWS, call.argument<String>("windows") ?: "[]")
                    .putString(MessageWatch.OPEN, call.argument<String>("open"))
                    .apply()
                if (!read) {
                    MessageWatch.file(activity).delete()
                    MessageWatch.answers.clear()
                }
                result.success(true)
            }

            "people" -> result.success(prefs.getString(MessageWatch.PEOPLE, "[]"))

            // The reader's own busy sentence, `{until}` where the time goes.
            // Kept here with the list, not in the log; the core words it.
            "words" -> result.success(prefs.getString("words", "") ?: "")
            "setWords" -> {
                prefs.edit().putString("words", (call.argument<String>("words") ?: "").take(160)).apply()
                result.success(true)
            }

            // Android's contact picker: the reader chooses one person, and
            // only that person's name and number come back - no permission
            // to read the contacts. The answer arrives as `picked`.
            "pick" -> {
                val pick = Intent(Intent.ACTION_PICK, ContactsContract.CommonDataKinds.Phone.CONTENT_URI)
                try {
                    activity.startActivityForResult(pick, PICK)
                    result.success(true)
                } catch (_: Exception) {
                    result.success(false)
                }
            }

            "forget" -> {
                val name = call.argument<String>("name") ?: ""
                val kept = JSONArray()
                val people = JSONArray(prefs.getString(MessageWatch.PEOPLE, "[]"))
                for (i in 0 until people.length()) {
                    val p = people.optJSONObject(i) ?: continue
                    if (p.optString("name") != name) kept.put(p)
                }
                prefs.edit().putString(MessageWatch.PEOPLE, kept.toString()).apply()
                result.success(kept.toString())
            }

            // What was caught while the reader was busy, for the core's digest.
            "caught" -> result.success(
                JSONArray(MessageWatch.caught(activity)).toString(),
            )

            "clear" -> {
                MessageWatch.file(activity).delete()
                result.success(true)
            }

            // A reply the reader picked, back through the conversation's own
            // Reply button, while the listener still holds it.
            "reply" -> {
                val who = call.argument<String>("who") ?: ""
                val words = call.argument<String>("words") ?: ""
                val action = MessageWatch.answers[who]
                result.success(action != null && words.isNotBlank() && MessageWatch.send(activity, action, words))
            }

            "assistant" -> result.success(assistant())

            "smsReady" -> result.success(assistant() && smsGranted())

            "askSms" -> {
                if (!assistant()) {
                    result.success(false)
                } else if (smsGranted()) {
                    result.success(true)
                } else {
                    activity.requestPermissions(arrayOf(Manifest.permission.SEND_SMS), SMS)
                    result.success(false)
                }
            }

            // A text the reader asked for, sent by Saekhi itself - only as
            // the phone's assistant, with the permission. Never otherwise.
            "sms" -> {
                val number = call.argument<String>("number") ?: ""
                val words = call.argument<String>("words") ?: ""
                if (!assistant() || !smsGranted() || number.count { it.isDigit() } < 7 || words.isBlank()) {
                    result.success(false)
                    return
                }
                try {
                    val sms = activity.getSystemService(SmsManager::class.java)
                    sms.sendMultipartTextMessage(number, null, sms.divideMessage(words), null, null)
                    result.success(true)
                } catch (_: Exception) {
                    result.success(false)
                }
            }

            // The reader's own app, written and addressed, for them to send.
            "openChat" -> {
                val number = (call.argument<String>("number") ?: "").filter { it.isDigit() || it == '+' }
                val words = call.argument<String>("words") ?: ""
                val viaSms = call.argument<String>("app") == "sms"
                result.success(openChat(number, words, viaSms))
            }

            else -> result.notImplemented()
        }
    }

    private fun assistant(): Boolean =
        activity.getSystemService(RoleManager::class.java)?.isRoleHeld(RoleManager.ROLE_ASSISTANT) == true

    private fun smsGranted(): Boolean =
        activity.checkSelfPermission(Manifest.permission.SEND_SMS) == PackageManager.PERMISSION_GRANTED

    private fun open(intent: Intent): Boolean = try {
        activity.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        true
    } catch (_: Exception) {
        false
    }

    /**
     * WhatsApp's chat with [number] and the words in its box, or the SMS
     * app's when it is asked for or WhatsApp is not there. A number WhatsApp
     * needs in full, with its country code: a ten-digit Indian number is
     * given +91, the country this is built for first.
     */
    private fun openChat(number: String, words: String, viaSms: Boolean): Boolean {
        val digits = number.filter { it.isDigit() }
        if (!viaSms && digits.isNotEmpty()) {
            val full = if (digits.length == 10 && !number.startsWith("+")) "91$digits" else digits
            val wa = Intent(Intent.ACTION_VIEW, Uri.parse("https://wa.me/$full?text=${Uri.encode(words)}"))
                .setPackage("com.whatsapp")
            if (open(wa)) return true
        }
        val sms = Intent(Intent.ACTION_SENDTO, Uri.parse("smsto:${Uri.encode(number)}"))
            .putExtra("sms_body", words)
        return open(sms)
    }

    /** The contact picker's answer: the one person chosen, added to the list. */
    fun onResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != PICK) return
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            channel.invokeMethod("picked", null)
            return
        }
        try {
            activity.contentResolver.query(
                uri,
                arrayOf(
                    ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
                    ContactsContract.CommonDataKinds.Phone.NUMBER,
                ),
                null,
                null,
                null,
            )?.use { row ->
                if (!row.moveToFirst()) return@use
                val name = row.getString(0)?.trim().orEmpty()
                val number = row.getString(1)?.trim().orEmpty()
                if (name.isEmpty()) return@use
                val people = JSONArray(prefs.getString(MessageWatch.PEOPLE, "[]"))
                val kept = JSONArray()
                for (i in 0 until people.length()) {
                    val p = people.optJSONObject(i) ?: continue
                    if (p.optString("name") != name) kept.put(p)
                }
                // A short list: the people a reader would want told.
                if (kept.length() < 20) kept.put(JSONObject().put("name", name).put("number", number))
                prefs.edit().putString(MessageWatch.PEOPLE, kept.toString()).apply()
            }
        } catch (_: Exception) {
            // The picker's answer could not be read: nothing is added.
        }
        channel.invokeMethod("picked", prefs.getString(MessageWatch.PEOPLE, "[]"))
    }

    /** The SMS permission's answer. */
    fun onPermission(requestCode: Int) {
        if (requestCode != SMS) return
        channel.invokeMethod("smsPermission", smsGranted())
    }
}
