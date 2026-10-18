package com.constellation.constellation

import android.content.ComponentName
import android.content.Intent
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognitionService
import android.speech.SpeechRecognizer

/**
 * The speech recognizer an assistant must name, passing everything through to
 * the phone's own (ADR-0114 §5).
 *
 * Android will not list an assistant that names no `recognitionService`, and
 * when the reader makes Nogging the assistant it may make this the phone's
 * default recognizer. A recognizer that refused would break voice input in
 * every app that asks the default. So this one hands each request to another
 * recognizer on the phone - the on-device one where there is one, otherwise
 * the first that is not this app's - and forwards every answer back. Nothing
 * is heard, kept or sent by Nogging here.
 *
 * With nothing to forward to it says `ERROR_CLIENT`, and never pretends to
 * listen.
 */
class Hearing : RecognitionService() {

    private var forwarding: SpeechRecognizer? = null

    override fun onStartListening(intent: Intent?, listener: Callback?) {
        if (listener == null) return
        stop()
        val recognizer = try {
            other()
        } catch (thrown: Throwable) {
            android.util.Log.e("11x", "no recognizer to pass speech to", thrown)
            null
        }
        if (recognizer == null) {
            answer { listener.error(SpeechRecognizer.ERROR_CLIENT) }
            return
        }
        forwarding = recognizer
        recognizer.setRecognitionListener(Forward(listener))
        recognizer.startListening(intent ?: Intent())
    }

    override fun onStopListening(listener: Callback?) {
        forwarding?.stopListening()
    }

    override fun onCancel(listener: Callback?) {
        stop()
    }

    override fun onDestroy() {
        stop()
        super.onDestroy()
    }

    private fun stop() {
        forwarding?.cancel()
        forwarding?.destroy()
        forwarding = null
    }

    /** The phone's on-device recognizer, or the first other recognizer installed. */
    private fun other(): SpeechRecognizer? {
        if (SpeechRecognizer.isOnDeviceRecognitionAvailable(this)) {
            return SpeechRecognizer.createOnDeviceSpeechRecognizer(this)
        }
        val elsewhere = packageManager
            .queryIntentServices(Intent(SERVICE_INTERFACE), 0)
            .map { it.serviceInfo }
            .firstOrNull { it.packageName != packageName }
            ?: return null
        return SpeechRecognizer.createSpeechRecognizer(
            this,
            ComponentName(elsewhere.packageName, elsewhere.name),
        )
    }

    /** A callback to an app that may have gone away is not this app's crash. */
    private fun answer(call: () -> Unit) {
        try {
            call()
        } catch (_: Exception) {
        }
    }

    /** Every answer from the real recognizer, handed back unchanged. */
    private inner class Forward(private val back: Callback) : RecognitionListener {
        override fun onReadyForSpeech(params: Bundle?) = answer { back.readyForSpeech(params ?: Bundle()) }
        override fun onBeginningOfSpeech() = answer { back.beginningOfSpeech() }
        override fun onRmsChanged(rmsdB: Float) = answer { back.rmsChanged(rmsdB) }
        override fun onBufferReceived(buffer: ByteArray?) = answer { buffer?.let { back.bufferReceived(it) } }
        override fun onEndOfSpeech() = answer { back.endOfSpeech() }
        override fun onError(error: Int) = answer { back.error(error) }
        override fun onResults(results: Bundle?) = answer { back.results(results ?: Bundle()) }
        override fun onPartialResults(partialResults: Bundle?) =
            answer { back.partialResults(partialResults ?: Bundle()) }
        override fun onSegmentResults(segmentResults: Bundle) = answer { back.segmentResults(segmentResults) }
        override fun onEndOfSegmentedSession() = answer { back.endOfSegmentedSession() }
        override fun onEvent(eventType: Int, params: Bundle?) {}
    }
}
