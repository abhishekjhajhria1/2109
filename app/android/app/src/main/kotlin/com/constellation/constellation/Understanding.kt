package com.constellation.constellation

import android.app.Activity
import android.app.DownloadManager
import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import com.google.ai.edge.litertlm.Backend
import com.google.ai.edge.litertlm.Engine
import com.google.ai.edge.litertlm.EngineConfig
import com.google.ai.edge.litertlm.InputData
import com.google.ai.edge.litertlm.SamplerConfig
import com.google.ai.edge.litertlm.SessionConfig
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.atomic.AtomicBoolean
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

/**
 * The phone's own small model, which understands what Ask's rules did not
 * (ADR-0180).
 *
 * A sentence the rules found nothing in - *"finally wrapped up that chem lab
 * thing"* - is handed to a 270M model trained on Saekhi's own actions, which
 * writes **one call** (`call:task_done{task:chem lab}`). This file runs the
 * model and hands back what it wrote, as text. **It decides nothing**: the
 * Rust core reads the call, looks up the task, words the offer and builds
 * the op, and nothing is written until the reader taps.
 *
 * ## The model is data, chosen and fetched on Wi-Fi
 *
 * About 290 MB, so never in the app: the reader turns it on in Settings, and
 * Android's own download manager fetches it **on an unmetered network only**,
 * in the background, with its own notice. The file is checked against a
 * SHA-256 the app knew before it asked, as the voice model is ([Ears]), and
 * a file that does not match is deleted rather than run.
 *
 * ## Nothing leaves the phone
 *
 * The model runs on the CPU, here. What the reader typed goes into it and a
 * call comes out; neither is written anywhere.
 *
 * ## Memory
 *
 * The engine holds about half a gigabyte while loaded, so it is loaded at
 * the first sentence and let go after a minute and a half of quiet.
 */
class Understanding(private val activity: Activity) {

    companion object {
        /** The model, once checked. */
        private const val MODEL = "understood.litertlm"

        /** The download, before it is checked. */
        private const val PART = "understood.part"

        private const val PREFS = "understanding"
        private const val DOWNLOAD = "download"
        private const val SHA256 = "sha256"
        private const val FAILED = "failed"

        /** The reader said *Not now* to Ask's one offer of the model. */
        private const val DECLINED = "declined"

        /** How long a loaded engine waits for another sentence. */
        private const val IDLE_MS = 90_000L

        /** A sentence and its call fit well inside this. */
        private const val MOST_TOKENS = 512
    }

    private val main = Handler(Looper.getMainLooper())

    /** One thread: one engine, one sentence at a time. */
    @OptIn(ExperimentalCoroutinesApi::class)
    private val work = CoroutineScope(SupervisorJob() + Dispatchers.IO.limitedParallelism(1))

    private var engine: Engine? = null
    private val checking = AtomicBoolean(false)
    private val letGo = Runnable { work.launch { closeEngine() } }

    private val prefs
        get() = activity.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private val downloads: DownloadManager
        get() = activity.getSystemService(DownloadManager::class.java)

    /** App-specific storage: no permission, and gone with the app. */
    private fun file(name: String): File? = activity.getExternalFilesDir(null)?.let { File(it, name) }

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> result.success(answer())

            // *Not now*, to Ask's one offer: it is not offered there again.
            // Settings still has it.
            "decline" -> {
                prefs.edit().putBoolean(DECLINED, true).apply()
                result.success(answer())
            }

            // `sha256` is known before the request is made, so a truncated
            // download, a proxy's error page or a swapped file is refused.
            "fetch" -> {
                val url = call.argument<String>("url")
                val sha256 = call.argument<String>("sha256")
                if (url.isNullOrBlank() || sha256.isNullOrBlank()) {
                    result.error("no-url", "fetching the model needs a url and a hash", null)
                } else {
                    fetch(url, sha256.lowercase())
                    result.success(answer())
                }
            }

            "cancel" -> {
                stopDownload()
                result.success(answer())
            }

            "forget" -> {
                stopDownload()
                work.launch {
                    closeEngine()
                    file(MODEL)?.delete()
                    main.post { result.success(true) }
                }
            }

            // The prompt is the core's (`brain_understood_prompt`): the one
            // the model was trained under.
            "read" -> {
                val prompt = call.argument<String>("prompt")
                if (prompt.isNullOrBlank()) {
                    result.error("no-prompt", "there is nothing to read", null)
                } else {
                    read(prompt, result)
                }
            }

            else -> result.notImplemented()
        }
    }

    /** [status], and whether Ask's one offer was turned down. */
    private fun answer(): Map<String, Any?> =
        status() + ("declined" to prefs.getBoolean(DECLINED, false))

    /**
     * Where the model stands: `none`, `waiting` (for Wi-Fi), `fetching` with
     * a percent, `checking`, `ready`, or `failed` with a reason.
     */
    private fun status(): Map<String, Any?> {
        val model = file(MODEL)
        if (model != null && model.exists()) {
            return mapOf("state" to "ready", "bytes" to model.length())
        }
        if (checking.get()) return mapOf("state" to "checking")
        prefs.getString(FAILED, null)?.let { return mapOf("state" to "failed", "reason" to it) }
        val id = prefs.getLong(DOWNLOAD, -1L)
        if (id < 0) return mapOf("state" to "none")
        downloads.query(DownloadManager.Query().setFilterById(id)).use { row ->
            if (!row.moveToFirst()) {
                prefs.edit().remove(DOWNLOAD).apply()
                return mapOf("state" to "none")
            }
            val state = row.getInt(row.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS))
            val done = row.getLong(row.getColumnIndexOrThrow(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR))
            val total = row.getLong(row.getColumnIndexOrThrow(DownloadManager.COLUMN_TOTAL_SIZE_BYTES))
            val percent = if (total > 0) (done * 100 / total).toInt() else 0
            return when (state) {
                DownloadManager.STATUS_PENDING, DownloadManager.STATUS_PAUSED ->
                    mapOf("state" to "waiting", "percent" to percent)
                DownloadManager.STATUS_RUNNING -> mapOf("state" to "fetching", "percent" to percent)
                DownloadManager.STATUS_SUCCESSFUL -> {
                    check(id)
                    mapOf("state" to "checking")
                }
                else -> {
                    downloads.remove(id)
                    prefs.edit().remove(DOWNLOAD).putString(FAILED, "download").apply()
                    mapOf("state" to "failed", "reason" to "download")
                }
            }
        }
    }

    private fun fetch(url: String, sha256: String) {
        stopDownload()
        prefs.edit().remove(FAILED).apply()
        file(PART)?.delete()
        val request = DownloadManager.Request(Uri.parse(url))
            .setTitle("Saekhi")
            .setDescription("Learning more ways of saying things")
            // **Wi-Fi only**, as the reader was told. A download that finds
            // only mobile data waits rather than spending it.
            .setAllowedOverMetered(false)
            .setAllowedOverRoaming(false)
            .setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE)
            .setDestinationInExternalFilesDir(activity, null, PART)
        val id = downloads.enqueue(request)
        prefs.edit().putLong(DOWNLOAD, id).putString(SHA256, sha256).apply()
    }

    private fun stopDownload() {
        val id = prefs.getLong(DOWNLOAD, -1L)
        if (id >= 0) downloads.remove(id)
        prefs.edit().remove(DOWNLOAD).remove(FAILED).apply()
        file(PART)?.delete()
    }

    /** Hashes the finished download and keeps it only if it is the one expected. */
    private fun check(id: Long) {
        if (!checking.compareAndSet(false, true)) return
        work.launch {
            try {
                val part = file(PART)
                val expected = prefs.getString(SHA256, null)
                val got = part?.takeIf { it.exists() }?.let { sha256(it) }
                if (part != null && expected != null && got == expected) {
                    val model = file(MODEL)!!
                    model.delete()
                    if (!part.renameTo(model)) throw IllegalStateException("could not keep the model")
                    prefs.edit().remove(DOWNLOAD).remove(FAILED).apply()
                } else {
                    part?.delete()
                    prefs.edit().remove(DOWNLOAD).putString(FAILED, "wrong").apply()
                }
                downloads.remove(id)
            } catch (thrown: Throwable) {
                prefs.edit().remove(DOWNLOAD).putString(FAILED, "check").apply()
            } finally {
                checking.set(false)
            }
        }
    }

    private fun sha256(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val chunk = ByteArray(1 shl 16)
            while (true) {
                val read = input.read(chunk)
                if (read <= 0) break
                digest.update(chunk, 0, read)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }

    /** Runs the model on [prompt] and answers what it wrote. */
    private fun read(prompt: String, result: MethodChannel.Result) {
        main.removeCallbacks(letGo)
        work.launch {
            try {
                val model = file(MODEL)
                if (model == null || !model.exists()) {
                    main.post { result.error("no-model", "the model is not on this phone", null) }
                    return@launch
                }
                val loaded = engine ?: Engine(
                    EngineConfig(
                        modelPath = model.absolutePath,
                        backend = Backend.CPU(),
                        maxNumTokens = MOST_TOKENS,
                        cacheDir = activity.cacheDir.path,
                    ),
                ).also {
                    it.initialize()
                    engine = it
                }
                // Greedy: the same sentence gets the same call every time.
                val session = loaded.createSession(
                    SessionConfig(SamplerConfig(topK = 1, topP = 1.0, temperature = 1.0, seed = 0)),
                )
                val written = try {
                    session.generateContent(listOf(InputData.Text(prompt)))
                } finally {
                    session.close()
                }
                main.post { result.success(written) }
            } catch (thrown: Throwable) {
                // An engine that failed to load or to run is let go, so the
                // next sentence starts clean; the reader keeps the rules'
                // answer either way. `Throwable`, because a native library
                // that will not load is an `Error` (ADR-0075).
                closeEngine()
                main.post { result.error("unread", "the model could not read that: ${thrown.message}", null) }
            } finally {
                main.postDelayed(letGo, IDLE_MS)
            }
        }
    }

    private fun closeEngine() {
        try {
            engine?.close()
        } catch (_: Throwable) {
        }
        engine = null
    }

    fun close() {
        main.removeCallbacks(letGo)
        work.launch { closeEngine() }
        work.cancel()
    }
}
