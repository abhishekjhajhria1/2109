package com.constellation.constellation

import android.app.Activity
import android.content.ClipboardManager
import android.content.Context
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * The host side of catching what was made elsewhere on the phone (ADR-0080),
 * which since ADR-0083 means **the clipboard, and only the clipboard**.
 *
 * ## Screenshots are shared now, not noticed
 *
 * This class used to start `Noticing`, a foreground service watching
 * `MediaStore` for new screenshots, behind `READ_MEDIA_IMAGES`. Google Play
 * grants that permission to apps whose core function is photos and to nobody
 * else, and the owner chose the messaging-app way instead: a screenshot reaches
 * Nogging because the reader shared it, through *Keep in Nogging* in the share sheet's
 * first row (`MainActivity.publishKeep`). No permission, no background work.
 *
 * So this host answers `screenshot: false` - the same as the iOS host always
 * has - and the Dart side, which was written to draw only what the host can
 * do, draws no screenshot switch at all. A reader whose log still holds a
 * screenshot grant has a grant that governs nothing; nothing here reads it.
 *
 * ## Why the clipboard is foreground-only, and it is not our choice
 *
 * Android 10 restricted `getPrimaryClip` to the app currently in front and the
 * default keyboard. Everything else reads null, always. So *"the clipboard of
 * the whole phone"* is not a thing the platform sells: what is available is the
 * clipboard, read at a moment the reader chose by opening this app - which is
 * still whatever they copied anywhere on it.
 *
 * ## Nothing here records anything
 *
 * The clipboard string is handed to Dart, offered, and dropped if the reader
 * says no. No op is minted on this side of the channel and nothing is written
 * to disk.
 */
class Catching(private val activity: Activity, private val channel: MethodChannel) {

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            // **What this phone can do at all.** Screenshots false since
            // ADR-0083: they arrive by share, which needs no switch.
            "able" -> result.success(
                mapOf("screenshot" to false, "clipboard" to true),
            )

            // Nothing to hold for the clipboard. The restriction is *when* it
            // can be read, not whether, and no permission exists to ask for.
            "permitted" -> result.success(call.arguments == "clipboard")

            // Answering rather than pretending to ask keeps the Dart side's
            // two paths identical.
            "ask" -> result.success(call.arguments == "clipboard")

            // There is no watcher to start. The clipboard is read on demand,
            // which is the only thing the platform permits, and screenshots
            // are no longer watched at all.
            "watch" -> result.success(null)

            "copied" -> result.success(copied())

            else -> result.notImplemented()
        }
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

    /** Nothing outstanding to answer any more; kept so the activity's teardown reads the same. */
    fun close() {}
}
