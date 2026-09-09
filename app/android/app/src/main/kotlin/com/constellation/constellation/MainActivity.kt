package com.constellation.constellation

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

/**
 * The edge of the perception boundary (ADR-0027).
 *
 * This file turns pixels into lines of text with geometry, and stops there. It
 * decides nothing about what the text *means* — no concept matching, no
 * classification, no sorting. All of that is `brain_read_shot` in the Rust
 * core, which is where it belongs and where it is already tested.
 *
 * Two jobs:
 *
 * 1. **Be a share target.** A screenshot shared into this app arrives as an
 *    `ACTION_SEND` with an image mime type. That press is the explicit user
 *    action rule 4 in `AGENTS.md` requires — nothing is read from the screen,
 *    nothing runs in the background, and no permission is held. The system
 *    asked, and the person chose us.
 * 2. **Recognise text on the device.** ML Kit's Latin recogniser is bundled
 *    with the app and runs offline, so a screenshot never leaves the phone to
 *    become text. That matters more here than in most apps: a screenshot is
 *    whatever was on somebody's screen.
 *
 * The third job — turning speech into a transcript — lives next door in
 * [Speech], for the same reason and on the same boundary.
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null

    /** Sound into words. See [Speech]. */
    private var speech: Speech? = null

    /** The image the app was opened with, if it was opened by a share. */
    private var shared: Uri? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        shared = imageFrom(intent)
    }

    /** A share arriving while the app is already open. */
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val uri = imageFrom(intent) ?: return
        shared = uri
        channel?.invokeMethod("shared", uri.toString())
    }

    private fun imageFrom(intent: Intent?): Uri? {
        if (intent == null) return null
        if (intent.action != Intent.ACTION_SEND) return null
        if (intent.type?.startsWith("image/") != true) return null
        @Suppress("DEPRECATION")
        return intent.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        val channel = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/shot",
        )
        this.channel = channel

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                // What the app was opened with. Null is the ordinary case — the
                // app was launched from its icon.
                "pending" -> {
                    result.success(shared?.toString())
                    shared = null
                }

                "read" -> {
                    val uri = call.arguments as? String
                    if (uri == null) {
                        result.error("no-uri", "read needs an image uri", null)
                    } else {
                        recognise(Uri.parse(uri), result)
                    }
                }

                else -> result.notImplemented()
            }
        }

        // The voice channel. Separate from the shot channel because they are
        // separate perceptions with separate lifetimes: a share arrives once at
        // launch, and a recogniser is started and stopped by a finger.
        val voice = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/voice",
        )
        val speech = Speech(this, voice)
        this.speech = speech
        voice.setMethodCallHandler { call, result -> speech.handle(call, result) }
    }

    /** The reply to the microphone dialog, which only [Speech] asks for. */
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        results: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, results)
        speech?.onPermission(requestCode, results)
    }

    /**
     * **The recogniser is released with the activity, not left running.**
     * A `SpeechRecognizer` holds the microphone, and one that outlives the
     * screen that started it is an app quietly listening — which is the exact
     * thing this product refuses to do.
     */
    override fun onDestroy() {
        speech?.release()
        speech = null
        super.onDestroy()
    }

    /**
     * Pixels to lines, with the box each line sat in.
     *
     * **The geometry travels and is not thrown away.** The core uses it to
     * rebuild paragraphs from lines and to recognise the status bar and
     * navigation as furniture rather than content — neither of which is
     * possible from a flat string. Sending only the text would move that
     * problem to a place with less information.
     */
    private fun recognise(uri: Uri, result: MethodChannel.Result) {
        val image = try {
            InputImage.fromFilePath(this, uri)
        } catch (e: Exception) {
            result.error("unreadable", "that image could not be opened", e.message)
            return
        }

        TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
            .process(image)
            .addOnSuccessListener { text ->
                val lines = JSONArray()
                for (block in text.textBlocks) {
                    for (line in block.lines) {
                        val box = line.boundingBox ?: continue
                        lines.put(
                            JSONObject()
                                .put("text", line.text)
                                .put("left", box.left)
                                .put("top", box.top)
                                .put("right", box.right)
                                .put("bottom", box.bottom),
                        )
                    }
                }
                result.success(lines.toString())
            }
            .addOnFailureListener { e ->
                result.error("ocr-failed", "text could not be read", e.message)
            }
    }
}
