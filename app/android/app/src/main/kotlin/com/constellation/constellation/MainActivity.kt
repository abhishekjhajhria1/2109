package com.constellation.constellation

import android.app.StatusBarManager
import android.content.ComponentName
import android.content.Intent
import android.graphics.drawable.Icon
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

    companion object {
        /** Anything unique; the framework only compares it back to us. */
        private const val SLEEP_PERMISSION = 4803

        /**
         * The four ways something outside the app can ask it to capture
         * (ADR-0076) — three launcher shortcuts and the Quick Settings tile.
         *
         * **Distinct actions rather than one action and an extra.** A static
         * shortcut carries its action reliably; extras are the part that varies
         * by launcher, and a capture that silently became the wrong kind of
         * capture is worse than no shortcut at all.
         */
        const val SAY = "com.constellation.constellation.SAY"
        const val ROOM = "com.constellation.constellation.ROOM"
        const val WRITE = "com.constellation.constellation.WRITE"
        const val CAPTURE = "com.constellation.constellation.CAPTURE"

        /** The wire word for an action, or null when the intent was not one. */
        fun opening(action: String?): String? = when (action) {
            SAY -> "say"
            ROOM -> "room"
            WRITE -> "write"
            CAPTURE -> "capture"
            else -> null
        }
    }

    private var channel: MethodChannel? = null

    /** Sound into words. See [Speech]. */
    private var speech: Speech? = null

    /** A room into words. See [Ears]. */
    private var ears: Ears? = null

    /** The phone's health store. See [Rest]. */
    private var rest: Rest? = null

    /** What is made elsewhere on the phone. See [Catching] and [Noticing]. */
    private var catching: Catching? = null

    /**
     * The sleep permission, asked the old way.
     *
     * `FlutterActivity` extends a plain `Activity`, not `ComponentActivity`, so
     * `registerForActivityResult` does not exist here. The contract still does
     * all the work — it knows the intent to send and how to read the answer —
     * and this drives it by hand.
     */
    private val sleepContract = sleepPermissionContract()

    /** The image the app was opened with, if it was opened by a share. */
    private var shared: Uri? = null

    /** What the app was opened to *do*, if a shortcut or the tile opened it. */
    private var opened: String? = null

    /** Where an opening is reported. See [Capturing] and `res/xml/shortcuts.xml`. */
    private var openings: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        shared = imageFrom(intent)
        opened = opening(intent.action)
    }

    /** A share, a shortcut or the tile, arriving while the app is already open. */
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)

        // An opening carries no payload — only an intention — so it is reported
        // and not held. The app is already on screen; there is nothing to wait
        // for.
        opening(intent.action)?.let { what ->
            opened = what
            openings?.invokeMethod("opened", what)
        }

        val uri = imageFrom(intent) ?: return
        shared = uri
        channel?.invokeMethod("shared", uri.toString())
    }

    /**
     * Whether this phone has the service that can offer the tile.
     *
     * **It cannot say whether the tile is already there** — Android exposes no
     * way to ask. Offering one that exists is harmless: the system answers
     * `TILE_ALREADY_ADDED` without troubling the reader with a dialog.
     */
    private fun tileOfferable(): Boolean =
        getSystemService(StatusBarManager::class.java) != null

    /**
     * Asks the system to offer the Quick Settings tile (ADR-0076).
     *
     * The dialog is the platform's own and the answer is the reader's. This app
     * cannot add a tile by itself, which is exactly right for something that
     * would otherwise be an app putting a button on somebody's phone.
     */
    private fun offerTile(result: MethodChannel.Result) {
        val bar = getSystemService(StatusBarManager::class.java)
        if (bar == null) {
            result.success(false)
            return
        }
        bar.requestAddTileService(
            ComponentName(this, Capturing::class.java),
            getString(R.string.tile_capture),
            Icon.createWithResource(this, R.drawable.ic_listening),
            { it.run() },
            { answer ->
                // **Back on the platform thread.** A `MethodChannel.Result`
                // answered from anywhere else is undefined behaviour, and the
                // system picks the thread here, not us.
                runOnUiThread {
                    result.success(
                        answer == StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ADDED ||
                            answer == StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ALREADY_ADDED,
                    )
                }
            },
        )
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
        // A room, recorded and transcribed here (ADR-0072). Separate from the
        // voice channel because it is a different perception with a different
        // lifetime: dictation is a finger held down, this is minutes of audio
        // and a model on disk.
        val ears = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/ears",
        )
        val listening = Ears(this, ears)
        this.ears = listening
        ears.setMethodCallHandler { call, result -> listening.handle(call, result) }

        // The nights behind the reviews (ADR-0073). Read, never stored.
        val nights = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/rest",
        )
        val sleep = Rest(this, nights)
        sleep.ask = {
            startActivityForResult(
                sleepContract.createIntent(this, setOf(Rest.READ_SLEEP)),
                SLEEP_PERMISSION,
            )
        }
        this.rest = sleep
        nights.setMethodCallHandler { call, result -> sleep.handle(call, result) }

        // What the app was opened to do (ADR-0076). Separate from the shot
        // channel because a share carries a payload to be read, recognised and
        // kept, and an opening carries only an intention — different things
        // with different lifetimes that merely arrive the same way.
        val openings = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/opening",
        )
        this.openings = openings
        openings.setMethodCallHandler { call, result ->
            when (call.method) {
                // **Asking clears it.** An opening happened once, and a rebuild
                // that re-read it would reopen the recorder every time the
                // theme changed.
                "pending" -> {
                    result.success(opened)
                    opened = null
                }

                "tileOfferable" -> result.success(tileOfferable())

                "offerTile" -> offerTile(result)

                else -> result.notImplemented()
            }
        }

        val voice = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/voice",
        )
        val speech = Speech(this, voice)
        this.speech = speech
        voice.setMethodCallHandler { call, result -> speech.handle(call, result) }

        // The keyring. A third channel rather than a method on one of the
        // others, because it is a different kind of thing entirely: no
        // permission, no lifecycle, no perception - just the keystore holding
        // the one secret this app has (ADR-0070).
        val keyring = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/secrets",
        )
        val secrets = Secrets(this)
        keyring.setMethodCallHandler { call, result -> secrets.handle(call, result) }

        // The home screen (ADR-0078). One way only: the app hands over what is
        // true and asks for a redraw. Nothing here is ever asked anything back,
        // because a widget update is not allowed to take 200 ms and replaying
        // an op log is not a thing to do on the launcher thread.
        val glance = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/glance",
        )
        val home = Glance()
        glance.setMethodCallHandler { call, result -> home.handle(this, call, result) }

        // What the reader makes elsewhere on the phone (ADR-0080). Its own
        // channel, not a method on the shot channel, because the two are
        // opposite ends of the same pipe: that one carries an image somebody
        // chose to hand over, this one is the noticing that offers to.
        //
        // **It records nothing.** A caught screenshot becomes a capture by
        // arriving at the shot channel as an ordinary share - see [Noticing].
        val caught = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/catching",
        )
        val catching = Catching(this, caught)
        this.catching = catching
        caught.setMethodCallHandler { call, result -> catching.handle(call, result) }
    }

    /** The reply to the microphone dialog, which only [Speech] asks for. */
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        results: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, results)
        speech?.onPermission(requestCode, results)
        // The recorder reads the grants back off the activity rather than out
        // of this array: its request carries one permission or two.
        ears?.onPermission(requestCode)
        // And so does the photo library, for the same reason.
        catching?.onPermission(requestCode)
    }

    /** The health permission's answer, whatever it was. */
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: android.content.Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == SLEEP_PERMISSION) {
            rest?.onAnswer(sleepContract.parseResult(resultCode, data))
        }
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
        ears?.close()
        ears = null
        rest?.close()
        rest = null
        // **The watcher is deliberately not stopped here.** It is a foreground
        // service with a standing notice, started because the reader asked for
        // it, and ending it when they close the app would mean the feature only
        // worked while the app was open - which is every screenshot it cannot
        // help with. The grant in the log is what keeps it running, and one tap
        // in You is what ends it.
        catching?.close()
        catching = null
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
