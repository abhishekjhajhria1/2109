package com.constellation.constellation

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Sound into words, and nothing else.
 *
 * The other half of the perception boundary (ADR-0027). `MainActivity` turns
 * pixels into lines; this turns speech into a transcript. Neither decides what
 * any of it *means*: which concepts a sentence names, what it should read like
 * once the disfluencies are gone, and what op it becomes are all `brain_heard`
 * and `brain_polish` in the Rust core, where they are already tested and where
 * three surfaces can agree about them.
 *
 * ## Why this is Kotlin rather than Dart
 *
 * Flutter has no speech recognition and cannot: it needs a microphone and a
 * recogniser, both of which live on the platform. There is no way to do it "in
 * Flutter" that is not exactly this file with a package wrapped round it — and
 * this file is a hundred lines that we can read, against a dependency whose
 * lifecycle handling we could not.
 *
 * ## On-device, and how hard that is actually held
 *
 * From Android 12 (API 31) `createOnDeviceSpeechRecognizer` is a guarantee:
 * audio never leaves the phone. Below that there is no such call, so we ask for
 * [RecognizerIntent.EXTRA_PREFER_OFFLINE] and take what we are given — a
 * request, not a promise, and the app says so rather than claiming otherwise.
 *
 * **The audio is never kept, on any version.** The transcript is the capture.
 * There is no recording to leak, to sync, or to have to explain.
 *
 * ## The permission is asked for at the moment it is used
 *
 * Never at launch. A microphone permission requested by an app you have not yet
 * asked to listen is a permission most people refuse, and rightly.
 */
class Speech(private val activity: Activity, private val channel: MethodChannel) {

    private var recogniser: SpeechRecognizer? = null

    /** Set while a request is out, so the grant can resume what asked for it. */
    private var waitingToStart = false

    /**
     * Words this reader is likely to say, from their own syllabus.
     *
     * A general recogniser has never heard of *Thevenin* or *conditional
     * probability*, and guesses something ordinary instead. From Android 13 it
     * will take a list of strings to expect, which costs nothing and is the one
     * thing that makes a technical vocabulary land. Held here because the
     * permission dialog can outlive the call that set them.
     */
    private var bias: List<String> = emptyList()

    companion object {
        /** Anything unique; the framework only compares it back to us. */
        const val MICROPHONE = 4801
    }

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            // Whether this phone can do it at all. A device with no recogniser
            // is a real state, and the app draws the absence rather than a
            // button that does nothing.
            "available" -> result.success(
                SpeechRecognizer.isRecognitionAvailable(activity),
            )

            "start" -> {
                bias = call.argument<List<String>>("bias").orEmpty()
                if (!granted()) {
                    waitingToStart = true
                    activity.requestPermissions(
                        arrayOf(Manifest.permission.RECORD_AUDIO),
                        MICROPHONE,
                    )
                    // Not an error: the answer arrives in `onPermission`, and
                    // the surface is told to wait rather than told it failed.
                    result.success("asking")
                } else {
                    listen()
                    result.success("listening")
                }
            }

            // **Stop is not cancel.** Stopping asks the recogniser for its final
            // answer, which is what "release to read it back" means. Cancelling
            // throws the utterance away.
            "stop" -> {
                recogniser?.stopListening()
                result.success(null)
            }

            "cancel" -> {
                release()
                result.success(null)
            }

            else -> result.notImplemented()
        }
    }

    /**
     * The reply to the runtime permission dialog.
     *
     * **A grant does not start listening**, and that is not an oversight. The
     * dialog goes up while a finger is on the button and is answered after that
     * finger has lifted, so starting here would open the microphone with nobody
     * holding anything down and no way on screen to stop it. The reader presses
     * again; the first press asks, the second one talks.
     */
    fun onPermission(requestCode: Int, results: IntArray) {
        if (requestCode != MICROPHONE) return
        val asked = waitingToStart
        waitingToStart = false
        if (!asked) return
        if (results.isNotEmpty() && results[0] == PackageManager.PERMISSION_GRANTED) {
            channel.invokeMethod("granted", null)
        } else {
            channel.invokeMethod("refused", null)
        }
    }

    /** Called when the activity goes away, so the recogniser does too. */
    fun release() {
        recogniser?.cancel()
        recogniser?.destroy()
        recogniser = null
    }

    private fun granted(): Boolean =
        activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED

    private fun listen() {
        release()

        // **On-device, and now unconditionally** (ADR-0075). This is a
        // guarantee that the audio never leaves the phone, rather than the
        // request `EXTRA_PREFER_OFFLINE` makes. It arrived in Android 12 and
        // minSdk is 33, so the hedge below it is gone.
        val speech = SpeechRecognizer.createOnDeviceSpeechRecognizer(activity)
        recogniser = speech
        speech.setRecognitionListener(listener)

        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(
                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM,
            )
            // **The whole feature.** Without partials there is no transcript
            // arriving as somebody speaks, and no concept lighting up while
            // they are still talking — which is the moment the product explains
            // itself. A recogniser without this is a dictaphone.
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
            putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, activity.packageName)

            // The reader's own syllabus, as words to expect. Android 13 and
            // up, which since ADR-0075 is every phone this ships to — so
            // *Thevenin* comes back as itself for everybody rather than for
            // the lucky.
            if (bias.isNotEmpty()) {
                putStringArrayListExtra(
                    RecognizerIntent.EXTRA_BIASING_STRINGS,
                    ArrayList(bias),
                )
            }
        }
        speech.startListening(intent)
    }

    /**
     * Everything the recogniser says, forwarded and not interpreted.
     *
     * **The whole partial travels every time, never the tail.** Recognisers
     * revise: `bays` becomes `Bayes` two words later, and a matcher fed only the
     * new words would have missed it and would never look again. Re-scanning a
     * sentence costs nothing at the length a person speaks in one breath.
     */
    private val listener = object : RecognitionListener {
        override fun onReadyForSpeech(params: Bundle?) =
            channel.invokeMethod("ready", null)

        override fun onBeginningOfSpeech() {}

        /** Loudness, 0..10ish, for something on screen that moves. */
        override fun onRmsChanged(rms: Float) =
            channel.invokeMethod("level", rms.toDouble())

        override fun onBufferReceived(buffer: ByteArray?) {}

        override fun onEndOfSpeech() = channel.invokeMethod("ended", null)

        override fun onPartialResults(partial: Bundle?) {
            val said = best(partial) ?: return
            channel.invokeMethod("partial", said)
        }

        override fun onResults(results: Bundle?) {
            channel.invokeMethod("said", best(results) ?: "")
            release()
        }

        override fun onError(code: Int) {
            channel.invokeMethod("failed", reason(code))
            release()
        }

        override fun onEvent(type: Int, params: Bundle?) {}
    }

    private fun best(results: Bundle?): String? = results
        ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
        ?.firstOrNull()

    /**
     * The error, in words a reader can act on.
     *
     * Worded here rather than in Dart because the codes are Android's and this
     * is the only file that should know them. Every one of these is a state
     * somebody can actually be in, and "something went wrong" for all of them
     * would be the app refusing to say which.
     */
    private fun reason(code: Int): String = when (code) {
        SpeechRecognizer.ERROR_AUDIO -> "the microphone could not be read"
        SpeechRecognizer.ERROR_CLIENT -> "the recogniser stopped"
        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS ->
            "this app does not have permission to listen"
        SpeechRecognizer.ERROR_NETWORK,
        SpeechRecognizer.ERROR_NETWORK_TIMEOUT ->
            "your phone wanted to send the audio away, and was not allowed to"
        SpeechRecognizer.ERROR_NO_MATCH -> "nothing was said"
        SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "the recogniser was busy"
        SpeechRecognizer.ERROR_SERVER -> "the recogniser refused"
        SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "nothing was said"
        // The one worth naming properly: there is no offline model for this
        // language on this phone, and the fix is in the system settings rather
        // than anywhere in this app.
        SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED,
        SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE ->
            "this phone has no offline speech model for your language"
        else -> "the recogniser stopped"
    }
}
