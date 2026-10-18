package com.constellation.constellation

import android.app.assist.AssistStructure
import android.app.assist.AssistStructure.ViewNode
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.service.voice.VoiceInteractionService
import android.service.voice.VoiceInteractionSession
import android.service.voice.VoiceInteractionSessionService
import android.text.InputType
import android.view.View
import org.json.JSONArray
import org.json.JSONObject

/**
 * Nogging as the phone's assistant (ADR-0114).
 *
 * When the reader has chosen Nogging in Android's *Digital assistant app*
 * setting, a long press of the power button - or a swipe from a corner - opens
 * an [Assist] session over whatever app they are in, and Android hands it that
 * screen: its text with where each line sits, and a screenshot, each only if
 * the reader's *Assist* settings allow it. This is the route Play allows for
 * what ADR-0109's accessibility service would have done.
 *
 * Nothing here runs without the press, and nothing is written by it: the lines
 * go to the screenshot's own review (ADR-0083), and only *Keep* writes.
 */
class Assisting : VoiceInteractionService()

/** Makes one [Assist] per press. */
class AssistingSessions : VoiceInteractionSessionService() {
    override fun onNewSession(args: Bundle?): VoiceInteractionSession = Assist(this)
}

/**
 * One press: read the screen once, hand it to the app, and go.
 *
 * It draws nothing of its own. Android delivers the screen's structure (one
 * call per window) and then a screenshot, in an order it does not promise, so
 * the session waits for both or for [WAIT_MS], whichever comes first.
 */
class Assist(context: Context) : VoiceInteractionSession(context) {

    companion object {
        /** The longest a press waits for Android to hand the screen over. */
        private const val WAIT_MS = 1_500L

        /** At most this many lines are read from one screen. */
        private const val MOST_LINES = 800

        /**
         * The lines of the last press, waiting for the app to take them.
         *
         * **In memory, never in an intent** (ADR-0114 §4): this session runs
         * in the app's own process, so the activity it opens finds them here,
         * and an intent from another app naming the same action finds nothing.
         */
        @Volatile
        private var handed: String? = null

        /** The lines of the last press, once: asking clears them. */
        fun take(): String? {
            val lines = handed
            handed = null
            return lines
        }
    }

    private val main = Handler(Looper.getMainLooper())
    private val lines = JSONArray()
    private var screenshot: Bitmap? = null
    private var structured = false
    private var shot = false
    private var decided = false

    override fun onShow(args: Bundle?, showFlags: Int) {
        super.onShow(args, showFlags)
        main.postDelayed({ decide() }, WAIT_MS)
    }

    override fun onHandleAssist(state: AssistState) {
        super.onHandleAssist(state)
        state.assistStructure?.let { read(it) }
        if (state.index >= state.count - 1) {
            structured = true
            if (shot) decide()
        }
    }

    override fun onHandleScreenshot(screenshot: Bitmap?) {
        super.onHandleScreenshot(screenshot)
        this.screenshot = screenshot
        shot = true
        if (structured) decide()
    }

    override fun onHide() {
        main.removeCallbacksAndMessages(null)
        super.onHide()
    }

    /** The screen as lines, or the screenshot, or the three ways in. */
    private fun decide() {
        if (decided) return
        decided = true
        main.removeCallbacksAndMessages(null)
        try {
            val frame = screenshot
            when {
                lines.length() > 0 -> {
                    handed = lines.toString()
                    open(Intent(context, MainActivity::class.java).setAction(MainActivity.ASSIST_SCREEN))
                }
                // No structure - a secure window, or *Use text from screen*
                // off - but a picture: read as a kept screen is (ADR-0112).
                frame != null -> {
                    val file = ScreenKeeper.write(context, frame)
                    open(
                        Intent(context, MainActivity::class.java)
                            .setAction(MainActivity.KEEP_SCREEN)
                            .putExtra(MainActivity.KEPT_PATH, file.absolutePath),
                    )
                }
                // Nothing to read: the press still means "something to keep".
                else -> open(Intent(context, MainActivity::class.java).setAction(MainActivity.CAPTURE))
            }
        } catch (thrown: Throwable) {
            // A press that does nothing beats a crash over somebody else's app
            // (ADR-0084).
            android.util.Log.e("11x", "the assistant could not open the app", thrown)
        }
        hide()
    }

    /**
     * Opens the app in its own task, as the tile does. A system-bound
     * `VoiceInteractionService` is one of the services Android lets start an
     * activity from the background; `startAssistantActivity` is not used,
     * because it always makes a new task, and a second copy of the app is a
     * second core writing the same log.
     */
    private fun open(intent: Intent) {
        context.startActivity(
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
        )
    }

    /** Every window's text, as `scan_json` lines: the shape OCR produces. */
    private fun read(structure: AssistStructure) {
        for (index in 0 until structure.windowNodeCount) {
            val window = structure.getWindowNodeAt(index)
            val root = window.rootViewNode ?: continue
            walk(root, window.left, window.top)
        }
    }

    /**
     * A node and everything under it. [x] and [y] are where its parent's
     * content starts on screen, already less the parent's scroll.
     */
    private fun walk(node: ViewNode, x: Int, y: Int) {
        if (lines.length() >= MOST_LINES) return
        if (node.visibility != View.VISIBLE || node.isAssistBlocked) return
        val left = x + node.left
        val top = y + node.top

        val text = node.text?.toString()?.trim()
        if (!text.isNullOrEmpty() && !secret(node)) {
            // A node holding several lines becomes several, each with its
            // share of the box, so the core can rebuild paragraphs from lines
            // as it does for OCR.
            val parts = text.lines().map(String::trim).filter(String::isNotEmpty)
            val height = maxOf(node.height, 1)
            for ((at, part) in parts.withIndex()) {
                if (lines.length() >= MOST_LINES) return
                val from = top + height * at / parts.size
                val to = top + height * (at + 1) / parts.size
                lines.put(
                    JSONObject()
                        .put("text", part)
                        .put("left", left)
                        .put("top", from)
                        .put("right", left + node.width)
                        .put("bottom", maxOf(to, from + 1)),
                )
            }
        }

        for (child in 0 until node.childCount) {
            walk(node.getChildAt(child), left - node.scrollX, top - node.scrollY)
        }
    }

    /** A password field is never read, whatever the app on screen allowed. */
    private fun secret(node: ViewNode): Boolean {
        val variation = node.inputType and InputType.TYPE_MASK_VARIATION
        val text = node.inputType and InputType.TYPE_MASK_CLASS == InputType.TYPE_CLASS_TEXT
        val number = node.inputType and InputType.TYPE_MASK_CLASS == InputType.TYPE_CLASS_NUMBER
        return (text && variation in setOf(
            InputType.TYPE_TEXT_VARIATION_PASSWORD,
            InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD,
            InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD,
        )) || (number && variation == InputType.TYPE_NUMBER_VARIATION_PASSWORD)
    }
}
