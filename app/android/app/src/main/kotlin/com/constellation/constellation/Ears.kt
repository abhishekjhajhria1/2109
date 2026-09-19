package com.constellation.constellation

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Handler
import android.os.Looper
import dev.ffmpegkit.whisper.Whisper
import dev.ffmpegkit.whisper.WhisperConfig
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.RandomAccessFile
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

/**
 * A room, turned into words on this device (ADR-0072).
 *
 * The other half of the perception boundary from [Speech]: that one is a
 * sentence dictated into a field, this one is a lecture or a conversation
 * recorded and transcribed afterwards. Both produce **words and nothing else** —
 * every decision about what the words mean belongs to the Rust core.
 *
 * ## What this is not
 *
 * **Not call recording.** Android has given no third-party app access to call
 * audio since 10, Play's policy closed the accessibility route in 2022, and iOS
 * exposes nothing at all. This records the microphone, which is a room.
 *
 * ## The audio does not survive the transcript
 *
 * The recording goes to the cache directory, is read once, and is deleted the
 * moment the words exist — including when transcription fails. ADR-0051 said
 * the transcript is the capture and there is no recording to leak; this keeps
 * that true for a form of capture that must briefly write one down.
 *
 * ## The model is data, downloaded once
 *
 * Never bundled: it is tens of megabytes and most readers will never ask for
 * it. It is fetched on demand, **verified against a SHA-256 the app knows
 * before it asks**, and stored in the app's own files. A model file is data; an
 * app that downloaded executable code would be a different and much worse
 * thing.
 */
class Ears(private val activity: Activity, private val channel: MethodChannel) {

    companion object {
        /** Whisper wants 16 kHz mono, and recording it directly avoids a resample. */
        private const val RATE = 16_000

        /** Anything unique; the framework only compares it back to us. */
        const val MICROPHONE = 4802

        /** The one file, whichever size the reader chose. */
        private const val MODEL = "voice-model.bin"
    }

    private val main = Handler(Looper.getMainLooper())
    private val work = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    private var recorder: AudioRecord? = null
    private var recording: Thread? = null

    @Volatile
    private var listening = false

    /** Where the current take is being written. */
    private var take: File? = null

    private val model: File
        get() = File(activity.filesDir, MODEL)

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            // Whether the words can be made at all: a model on disk, and how big.
            "model" -> result.success(
                mapOf("present" to model.exists(), "bytes" to model.length()),
            )

            // Fetch it. `sha256` is known before the request is made, so a
            // truncated download or a swapped file is refused rather than run.
            "fetch" -> {
                val from = call.argument<String>("url")
                val sha256 = call.argument<String>("sha256")
                if (from.isNullOrBlank() || sha256.isNullOrBlank()) {
                    result.error("no-url", "fetching a model needs a url and a hash", null)
                } else {
                    fetch(from, sha256.lowercase(), result)
                }
            }

            "forget" -> {
                model.delete()
                result.success(true)
            }

            // Whether the recording notice will actually appear. From Android
            // 13 a foreground service still runs without `POST_NOTIFICATIONS`
            // — its notice is simply **hidden**, which would leave somebody
            // recording with nothing on screen saying so and no way back into
            // the app. The sheet says so rather than pretending.
            "notices" -> result.success(noticed())

            "start" -> {
                val missing = missing()
                if (missing.isNotEmpty()) {
                    // Both at once, so a reader answers one run of dialogs
                    // rather than being interrupted again a second later.
                    activity.requestPermissions(missing.toTypedArray(), MICROPHONE)
                    result.success("asking")
                } else {
                    result.success(if (record()) "listening" else "failed")
                }
            }

            // Stop is not cancel: it keeps the take and hands back its path.
            "stop" -> result.success(stop()?.absolutePath)

            "cancel" -> {
                stop()?.delete()
                // Thrown away, so the claim goes with it. Nothing is going to
                // call `transcribe` and reach the place that normally ends it.
                Listening.end(activity)
                result.success(null)
            }

            "transcribe" -> {
                val path = call.argument<String>("path")
                val language = call.argument<String>("language") ?: "en"
                if (path.isNullOrBlank()) {
                    result.error("no-audio", "there is nothing to transcribe", null)
                } else {
                    transcribe(File(path), language, result)
                }
            }

            else -> result.notImplemented()
        }
    }

    /** Whether a notice this service posts would be seen. */
    private fun noticed(): Boolean =
        activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED

    /**
     * What has to be asked for before a recording can start *well*.
     *
     * The microphone is required; the notice is not, and a refused notice is a
     * worse recording rather than no recording. Both are asked for at the tap
     * and never at launch.
     */
    private fun missing(): List<String> = buildList {
        if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            add(Manifest.permission.RECORD_AUDIO)
        }
        if (!noticed()) add(Manifest.permission.POST_NOTIFICATIONS)
    }

    /** The permission dialog's answer, routed from the activity. */
    fun onPermission(requestCode: Int) {
        if (requestCode != MICROPHONE) return
        // **Re-read rather than indexing the results array.** This request
        // carries one permission or two depending on what was already granted,
        // so `results[0]` was only the microphone by luck.
        val granted = activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
        // Granted is not the same as recording: the microphone can still be
        // held by something else, and saying "listening" then would leave a
        // screen that thinks it is hearing somebody.
        val going = granted && record()
        channel.invokeMethod(if (going) "listening" else "refused", null)
    }

    // ---- the microphone ----

    private fun record(): Boolean {
        release()

        val smallest = AudioRecord.getMinBufferSize(
            RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
        )
        if (smallest <= 0) return false

        val buffer = smallest * 4
        val device = try {
            AudioRecord(
                MediaRecorder.AudioSource.MIC,
                RATE,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                buffer,
            )
        } catch (e: SecurityException) {
            return false
        }
        if (device.state != AudioRecord.STATE_INITIALIZED) {
            device.release()
            return false
        }

        val file = File(activity.cacheDir, "take-${System.currentTimeMillis()}.wav")
        take = file
        recorder = device
        listening = true

        // **Before the first sample, and this is not optional** (ADR-0074).
        // Without a foreground service of type `microphone`, Android hands this
        // app silence the moment it stops being what is on screen — no error,
        // no stop, just a correctly-sized WAV full of nothing. Putting the
        // phone down is the main way this feature gets used.
        Listening.begin(activity, Listening.ROOM)

        device.startRecording()

        recording = Thread {
            file.outputStream().use { out ->
                out.write(ByteArray(44)) // The header is written at the end.
                val chunk = ByteArray(buffer)
                while (listening) {
                    val read = device.read(chunk, 0, chunk.size)
                    if (read > 0) {
                        out.write(chunk, 0, read)
                        // Something for the screen to move to, so a reader can
                        // see that it is hearing them.
                        main.post { channel.invokeMethod("level", loudness(chunk, read)) }
                    }
                }
            }
            header(file)
        }
        recording?.start()
        return true
    }

    private fun stop(): File? {
        listening = false
        recording?.join(2_000)
        recording = null
        release()
        val file = take
        take = null
        return file?.takeIf { it.exists() && it.length() > 44 }
    }

    private fun release() {
        recorder?.let {
            if (it.state == AudioRecord.STATE_INITIALIZED) it.stop()
            it.release()
        }
        recorder = null
    }

    /** Everything stops with the screen that started it. */
    fun close() {
        listening = false
        recording?.join(500)
        recording = null
        release()
        take?.delete()
        take = null
        // A notice for a recording that no longer exists would be the worst
        // kind: it says the microphone is open when it is not.
        Listening.end(activity)
        work.cancel()
    }

    /** Rough peak, 0..10, for something on screen that moves. */
    private fun loudness(chunk: ByteArray, read: Int): Int {
        var peak = 0
        var i = 0
        while (i + 1 < read) {
            val sample = ((chunk[i + 1].toInt() shl 8) or (chunk[i].toInt() and 0xFF))
            val size = kotlin.math.abs(sample)
            if (size > peak) peak = size
            i += 2
        }
        return (peak * 10 / Short.MAX_VALUE).coerceIn(0, 10)
    }

    /** The 44 bytes a WAV needs, written once the length is known. */
    private fun header(file: File) {
        val audio = file.length() - 44
        if (audio <= 0) return
        RandomAccessFile(file, "rw").use { out ->
            out.seek(0)
            out.writeBytes("RIFF")
            out.write(little((audio + 36).toInt()))
            out.writeBytes("WAVE")
            out.writeBytes("fmt ")
            out.write(little(16))
            out.write(little(1, 2))          // PCM
            out.write(little(1, 2))          // mono
            out.write(little(RATE))
            out.write(little(RATE * 2))      // bytes per second
            out.write(little(2, 2))          // block align
            out.write(little(16, 2))         // bits per sample
            out.writeBytes("data")
            out.write(little(audio.toInt()))
        }
    }

    private fun little(value: Int, width: Int = 4): ByteArray =
        ByteArray(width) { i -> ((value shr (8 * i)) and 0xFF).toByte() }

    // ---- the model ----

    private fun fetch(from: String, sha256: String, result: MethodChannel.Result) {
        work.launch {
            val partial = File(activity.filesDir, "$MODEL.part")
            try {
                val connection = URL(from).openConnection() as HttpURLConnection
                connection.connectTimeout = 20_000
                connection.readTimeout = 60_000
                val total = connection.contentLengthLong
                val digest = MessageDigest.getInstance("SHA-256")

                connection.inputStream.use { input ->
                    partial.outputStream().use { out ->
                        val chunk = ByteArray(64 * 1024)
                        var done = 0L
                        var said = -1
                        while (true) {
                            val read = input.read(chunk)
                            if (read <= 0) break
                            out.write(chunk, 0, read)
                            digest.update(chunk, 0, read)
                            done += read
                            val percent = if (total > 0) (done * 100 / total).toInt() else -1
                            if (percent != said) {
                                said = percent
                                main.post { channel.invokeMethod("fetching", percent) }
                            }
                        }
                    }
                }

                val got = digest.digest().joinToString("") { "%02x".format(it) }
                if (got != sha256) {
                    partial.delete()
                    main.post {
                        result.error(
                            "wrong-model",
                            "that download does not match the model this app expects",
                            null,
                        )
                    }
                    return@launch
                }

                model.delete()
                partial.renameTo(model)
                main.post { result.success(true) }
            } catch (e: Exception) {
                partial.delete()
                main.post { result.error("no-model", "the model could not be fetched: ${e.message}", null) }
            }
        }
    }

    // ---- the words ----

    private fun transcribe(audio: File, language: String, result: MethodChannel.Result) {
        if (!model.exists()) {
            Listening.end(activity)
            result.error("no-model", "there is no voice model on this phone yet", null)
            return
        }

        // The notice stays up and changes what it says. Reading a long take is
        // minutes of CPU on a file that exists nowhere else — a process killed
        // half way through loses it, and the reader gets nothing for having
        // recorded.
        Listening.begin(activity, Listening.READING)

        work.launch {
            try {
                val held = Whisper.loadModel(activity, model.absolutePath)
                try {
                    val said = Whisper.transcribe(
                        held,
                        audio.absolutePath,
                        WhisperConfig(language = language),
                    )
                    main.post { result.success(said.text) }
                } finally {
                    Whisper.releaseModel(held)
                }
            } catch (e: CancellationException) {
                // The scope was cancelled — the screen went away. Swallowing
                // this is how a coroutine becomes uncancellable, so it is
                // rethrown before the catch below can see it.
                throw e
            } catch (e: Throwable) {
                // **`Throwable`, not `Exception`** (ADR-0075). A phone with no
                // `libwhisper.so` for its ABI fails here with an
                // `UnsatisfiedLinkError`, which is an `Error` — so an
                // `Exception` handler let it past and crashed the app instead
                // of saying a sentence. That is fixed by only shipping 64-bit
                // now; this is the belt, because the next missing native
                // library will fail exactly the same way.
                main.post {
                    result.error("not-heard", "that could not be transcribed: ${e.message}", null)
                }
            } finally {
                // **The audio does not outlive the attempt**, successful or not.
                audio.delete()
                // And neither does the claim on the microphone. This is the
                // last place either path arrives at, which is why it is here
                // rather than beside each `result`.
                main.post { Listening.end(activity) }
            }
        }
    }
}
