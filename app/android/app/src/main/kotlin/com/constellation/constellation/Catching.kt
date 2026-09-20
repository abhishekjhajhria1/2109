package com.constellation.constellation

import android.Manifest
import android.app.Activity
import android.content.ClipboardManager
import android.content.Context
import android.content.pm.PackageManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * The host side of catching what was made elsewhere on the phone (ADR-0080).
 *
 * Two sources, two separate grants, two entirely different mechanisms:
 *
 * - **A screenshot** is noticed by [Noticing], a service watching `MediaStore`,
 *   which offers it as a notification and never involves Dart at all until the
 *   reader taps *Keep*. This class only starts and stops that service.
 * - **The clipboard** is read here, synchronously, when Dart asks — which it
 *   does when the app comes to the front and at no other time.
 *
 * ## Why the clipboard is foreground-only, and it is not our choice
 *
 * Android 10 restricted `getPrimaryClip` to the app currently in front and the
 * default keyboard. Everything else reads null, always. So *"the clipboard of
 * the whole phone"* is not a thing the platform sells: what is available is the
 * clipboard, read at a moment the reader chose by opening this app — which is
 * still whatever they copied anywhere on it.
 *
 * ## Nothing here records anything
 *
 * The clipboard string is handed to Dart, offered, and dropped if the reader
 * says no. No op is minted on this side of the channel and nothing is written
 * to disk. See [Noticing] for the same promise about screenshots and for what
 * would break it.
 */
class Catching(private val activity: Activity, private val channel: MethodChannel) {

    companion object {
        /** Anything unique; the framework only compares it back to us. */
        private const val LIBRARY = 4805
    }

    /** Answered once the permission dialog closes. */
    private var asking: MethodChannel.Result? = null

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            // **What this phone can do at all**, which is not what iOS can do.
            // Both true here; the iOS half of this channel answers false for
            // screenshots, because Apple ships no API by which an app can learn
            // that one was taken outside itself.
            "able" -> result.success(
                mapOf("screenshot" to true, "clipboard" to true),
            )

            "permitted" -> result.success(permitted(call.arguments as? String))

            "ask" -> ask(call.arguments as? String, result)

            "watch" -> {
                val source = call.argument<String>("source")
                val on = call.argument<Boolean>("on") ?: false
                if (source == "screenshot") {
                    if (on) Noticing.begin(activity) else Noticing.end(activity)
                }
                // The clipboard has no watcher to start. It is read on demand,
                // which is the only thing the platform permits.
                result.success(null)
            }

            "copied" -> result.success(copied())

            else -> result.notImplemented()
        }
    }

    /**
     * Whether the system currently allows this source.
     *
     * **Asked every time rather than remembered**: the reader can revoke a
     * permission in Android's settings at any moment, and a switch still drawn
     * as on would be this app lying about what it can see.
     */
    private fun permitted(source: String?): Boolean = when (source) {
        "screenshot" -> granted(Manifest.permission.READ_MEDIA_IMAGES)
        // Nothing to hold. The restriction is *when* it can be read, not
        // whether, and no permission exists to ask for.
        "clipboard" -> true
        else -> false
    }

    private fun granted(permission: String): Boolean =
        activity.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    /**
     * Asks for what a source needs, at the moment the reader turned it on.
     *
     * **Never at launch**, and always after the grant is already in the log
     * from a screen that said in words what would happen. A reader who allows
     * it here and then refuses the phone gets a row saying the phone is not
     * allowing it — rather than a feature that is silently dead, which is what
     * every one of these looks like when it is wired the other way round.
     *
     * Two permissions for screenshots, asked in one run of dialogs: the photo
     * library, which is required, and notifications, which are not. A refused
     * notification permission means the watcher runs and **its offers are never
     * posted** — the feature working perfectly and appearing to do nothing.
     */
    private fun ask(source: String?, result: MethodChannel.Result) {
        if (source != "screenshot") {
            // The clipboard needs nothing. Answering true rather than
            // pretending to ask keeps the Dart side's two paths identical.
            result.success(permitted(source))
            return
        }

        val missing = buildList {
            if (!granted(Manifest.permission.READ_MEDIA_IMAGES)) {
                add(Manifest.permission.READ_MEDIA_IMAGES)
            }
            if (!granted(Manifest.permission.POST_NOTIFICATIONS)) {
                add(Manifest.permission.POST_NOTIFICATIONS)
            }
        }

        if (missing.isEmpty()) {
            result.success(true)
            return
        }

        // One outstanding ask at a time. A second dialog stacked on the first
        // would strand the first `Result`, and answering a `Result` twice is a
        // crash rather than a warning.
        asking?.success(false)
        asking = result
        activity.requestPermissions(missing.toTypedArray(), LIBRARY)
    }

    /** The permission dialog's answer, routed from the activity. */
    fun onPermission(requestCode: Int) {
        if (requestCode != LIBRARY) return
        val waiting = asking ?: return
        asking = null
        // **Re-read rather than indexing the results array.** This request
        // carries one permission or two depending on what was already granted,
        // so `results[0]` would be the library only by luck. The library is
        // what decides: a refused notification is a worse feature, not a dead
        // one, and the settings row says which happened.
        waiting.success(granted(Manifest.permission.READ_MEDIA_IMAGES))
    }

    /**
     * Whatever is on the clipboard, if it is text.
     *
     * Null for an empty clipboard, an image, or a read the system refused
     * because this app was not in front. **Reading is not keeping**: this
     * string is offered and dropped unless the reader says yes.
     */
    private fun copied(): String? {
        val clipboard = activity.getSystemService(Context.CLIPBOARD_SERVICE)
            as? ClipboardManager ?: return null
        val clip = clipboard.primaryClip ?: return null
        if (clip.itemCount == 0) return null
        // `coerceToText` rather than `text`: a copy out of a browser arrives as
        // styled HTML with the plain text beside it, and the plain reading is
        // the one worth offering.
        val said = clip.getItemAt(0).coerceToText(activity)?.toString()
        return said?.takeIf { it.isNotBlank() }
    }

    /** Stops the watcher when the activity goes, leaving the grant in the log. */
    fun close() {
        asking?.success(false)
        asking = null
    }
}
