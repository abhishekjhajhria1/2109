package com.constellation.constellation

import android.app.StatusBarManager
import android.app.role.RoleManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Bundle
import android.provider.Settings
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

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
 *    asked, and the person chose us. Since ADR-0083 this is the **only** way a
 *    screenshot arrives, and [publishKeep] puts *Keep in Saekhi* in the share
 *    sheet's first row, the way a messaging app puts a chat there.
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

        /** The backup picker's answer (Settings > Your data > Restore a backup). */
        private const val CHOOSE_BACKUP = 4811
        private const val PICK_PHOTOS = 4812
        private const val LINK_FOLDER = 4813
        private const val PICK_PDF = 4814
        private const val SCAN_PAGES = 4815
        private const val PICK_TEXT = 4816

        /** The most of a shared file read as text (ADR-0146): 3 MB. */
        private const val MOST_TEXT = 3 * 1024 * 1024

        /**
         * The steps permission's answer (ADR-0141). It was 4812 until 12 Nov
         * 2026, the same as [PICK_PHOTOS]: both answers came back to
         * `onActivityResult` under one code, so picking photos also reported
         * a steps answer and the other way round.
         */
        private const val STEPS_PERMISSION = 4818

        /** The workouts permission's answer (ADR-0174). */
        private const val WORKOUTS_PERMISSION = 4817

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

        /** The Sky widget, tapped: the Atlas (ADR-0078). */
        const val MAP = "com.constellation.constellation.MAP"

        /**
         * The screen, kept from the tile (ADR-0112): [KeepingScreen] opens the
         * app on the frame [ScreenKeeper] wrote, at [KEPT_PATH], and it then
         * takes the path a shared screenshot takes (ADR-0083).
         */
        const val KEEP_SCREEN = "com.constellation.constellation.KEEP_SCREEN"
        const val KEPT_PATH = "path"

        /**
         * A long press read the screen (ADR-0114): the lines are waiting in
         * [Assist.take], in memory, never in the intent.
         */
        const val ASSIST_SCREEN = "com.constellation.constellation.ASSIST_SCREEN"

        /**
         * The one share target (ADR-0083), and the category that joins the
         * dynamic shortcut to the `<share-target>` in `res/xml/shortcuts.xml`.
         * The two strings must match character for character, or the system
         * shows the app in the list of forty and never in the first row.
         */
        const val KEEP_SHORTCUT = "keep"
        const val KEEP_CATEGORY = "com.constellation.constellation.category.KEEP"

        /**
         * The most images one share brings (ADR-0142). Each is reviewed on its
         * own, so a share of forty would be forty sheets; the rest are said
         * to be left out, never dropped silently.
         */
        const val MOST_SHARED = 10

        /**
         * The wire word for an intent: a party code opened from its link
         * (ADR-0096) - `elevenx://join/7K2M9QXD`, which is what the party
         * host's page sends a phone's camera to - or an action's word.
         */
        fun openingOf(intent: Intent?): String? {
            val data = intent?.data
            if (intent?.action == Intent.ACTION_VIEW && data?.scheme == "elevenx" && data.host == "join") {
                val code = data.lastPathSegment ?: return null
                // A code is eight characters, maybe with a dash: anything else
                // is not ours to open, whatever link it came in on.
                return if (Regex("^[0-9A-Za-z-]{8,10}$").matches(code)) "join:$code" else null
            }
            return opening(intent?.action)
        }

        /** The wire word for an action, or null when the intent was not one. */
        fun opening(action: String?): String? = when (action) {
            SAY -> "say"
            ROOM -> "room"
            WRITE -> "write"
            CAPTURE -> "capture"
            MAP -> "map"
            else -> null
        }
    }

    private var channel: MethodChannel? = null

    /** Sound into words. See [Speech]. */
    private var speech: Speech? = null

    /** The calendar channel, for the permission answer (ADR-0146). */
    private var appointments: Appointments? = null

    /** A room into words. See [Ears]. */
    private var ears: Ears? = null

    /** The phone's own small model (ADR-0180). See [Understanding]. */
    private var understanding: Understanding? = null

    /** Sleep sensed by the phone, for a reader with no watch (ADR-0181). */
    private var sleepSensing: SleepSensing? = null

    /** Messages while the reader is busy, and texts they ask for (ADR-0182). */
    private var messages: Messages? = null

    /** The phone's health store. See [Rest]. */
    private var rest: Rest? = null

    /** The clipboard, read when the app comes to the front. See [Catching]. */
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

    /** The answer owed to Dart for a backup the reader is choosing, if any. */
    private var restoring: MethodChannel.Result? = null

    /** The answer owed to Dart for photos the reader is choosing (ADR-0126). */
    private var picking: MethodChannel.Result? = null

    /** The answer owed to Dart for a folder the reader is linking (ADR-0126). */
    private var linking: MethodChannel.Result? = null

    /** The answer owed to Dart for a PDF the reader is choosing (ADR-0127). */
    private var choosingPdf: MethodChannel.Result? = null

    /** The answer waiting on the file picker for a calendar or chat file. */
    private var choosingText: MethodChannel.Result? = null

    /** A calendar file or a chat export shared in (ADR-0146). */
    private var sharedFile: Uri? = null

    /** The answer owed to Dart for a scan the reader is making (ADR-0126). */
    private var scanning: MethodChannel.Result? = null

    /** A PDF the app was opened with, if a share opened it (ADR-0127). */
    private var sharedPdf: Uri? = null

    /**
     * The images the app was opened with, if a share opened it: one, or up
     * to [MOST_SHARED] of a share of many (ADR-0142).
     */
    private var shared: Images? = null

    /** The screen's lines, if a long press opened the app (ADR-0114). */
    private var scanned: String? = null

    /**
     * The words or link the app was opened with (ADR-0102), with the subject
     * the sending app gave - a browser sends the page title there.
     */
    private var sharedText: Map<String, String>? = null

    /** What the app was opened to *do*, if a shortcut or the tile opened it. */
    private var opened: String? = null

    /** Where an opening is reported. See [Capturing] and `res/xml/shortcuts.xml`. */
    private var openings: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        shared = imagesFrom(intent)
        sharedPdf = pdfFrom(intent)
        scanned = scanFrom(intent)
        sharedFile = fileFrom(intent)
        sharedText = if (sharedFile == null) textFrom(intent) else null
        opened = openingOf(intent)
        nudgeOpened(intent)
        publishKeep()
    }

    /**
     * Keeps that the app was opened from one of Ward's nudges (ADR-0138), so
     * the core can count it. An evening one also asks Dart to open the
     * look-back, and the week's the week: what each notification promised.
     */
    private fun nudgeOpened(intent: Intent?) {
        val kind = intent?.getStringExtra(Nudges.OPENED_KIND) ?: return
        val at = intent.getLongExtra(Nudges.OPENED_AT, 0L)
        Nudges.opened(this, kind, at)
        intent.removeExtra(Nudges.OPENED_KIND)
        // The week's opens the week (ADR-0131).
        val opening = when (kind) {
            "evening" -> "look_back"
            "week" -> "week"
            else -> null
        }
        if (opening != null) {
            opened = opening
            openings?.invokeMethod("opened", opening)
        }
    }

    /**
     * Puts *Keep in Saekhi* in the share sheet's first row (ADR-0083).
     *
     * **One target, not one per path.** A capture is not filed by path — the
     * core matches it against every concept — so a target named after a path
     * would promise a routing that does not happen.
     *
     * Kept off the launcher's long-press menu with `SURFACE_LAUNCHER`: that menu
     * is the three ways to *start* a capture (ADR-0076), and a fourth item that
     * only makes sense with an image already in hand would be a door to
     * nowhere. Pushing it again on every launch is idempotent — the id is the
     * same — and is also how it survives the reader clearing app shortcuts.
     *
     * Never fatal: a launcher or OEM build that refuses dynamic shortcuts costs
     * the first-row place, and the app still appears in the share sheet's list
     * through the plain intent filter in the manifest.
     */
    private fun publishKeep() {
        try {
            val shortcuts = getSystemService(ShortcutManager::class.java) ?: return
            val keep = ShortcutInfo.Builder(this, KEEP_SHORTCUT)
                .setShortLabel(getString(R.string.share_keep_short))
                .setLongLabel(getString(R.string.share_keep_long))
                .setIcon(Icon.createWithResource(this, R.mipmap.ic_launcher))
                .setCategories(setOf(KEEP_CATEGORY))
                .setLongLived(true)
                .setExcludedFromSurfaces(ShortcutInfo.SURFACE_LAUNCHER)
                // Required, and never used for a share: a share arrives as
                // ACTION_SEND at the `<share-target>`'s class, not this intent.
                .setIntent(Intent(Intent.ACTION_VIEW, null, this, MainActivity::class.java))
                .build()
            shortcuts.pushDynamicShortcut(keep)
        } catch (refused: Throwable) {
            android.util.Log.w("11x", "the share target was not published", refused)
        }
    }

    /** A share, a shortcut or the tile, arriving while the app is already open. */
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        nudgeOpened(intent)

        // An opening carries no payload — only an intention — so it is reported
        // and not held. The app is already on screen; there is nothing to wait
        // for.
        openingOf(intent)?.let { what ->
            opened = what
            openings?.invokeMethod("opened", what)
        }

        fileFrom(intent)?.let { file ->
            sharedFile = file
            channel?.invokeMethod("sharedFile", file.toString())
            return
        }
        textFrom(intent)?.let { text ->
            sharedText = text
            channel?.invokeMethod("sharedText", text)
            return
        }
        scanFrom(intent)?.let { lines ->
            scanned = lines
            channel?.invokeMethod("sharedScan", lines)
            return
        }
        pdfFrom(intent)?.let { pdf ->
            sharedPdf = pdf
            channel?.invokeMethod("sharedPdf", pdf.toString())
            return
        }
        val images = imagesFrom(intent) ?: return
        shared = images
        channel?.invokeMethod("shared", images.wire())
    }

    /**
     * A calendar file or a chat export shared from another app (ADR-0146):
     * WhatsApp's *Export chat* sends a `.txt` or a `.zip`, a portal sends an
     * `.ics`. Nothing is opened here; it is read only when its review shows.
     */
    private fun fileFrom(intent: Intent?): Uri? {
        if (intent?.action != Intent.ACTION_SEND) return null
        val type = intent.type ?: return null
        val known = type == "text/plain" || type == "text/calendar" ||
            type == "text/x-vcalendar" || type == "application/ics" ||
            type == "application/zip" || type == "application/x-zip-compressed"
        if (!known) return null
        @Suppress("DEPRECATION")
        val uri = intent.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri ?: return null
        reportKeep(intent)
        return uri
    }

    /**
     * A chosen or shared file's words (ADR-0146), at most [MOST_TEXT]: a zip's
     * first `.txt` or `.ics` (a chat exported with media), else the file
     * itself. Read once, on the reader's tap, and not kept.
     */
    private fun readText(uri: Uri): String? = try {
        contentResolver.openInputStream(uri)?.use { raw ->
            val stream = java.io.BufferedInputStream(raw)
            stream.mark(4)
            val head = ByteArray(2)
            val got = stream.read(head)
            stream.reset()
            if (got == 2 && head[0] == 'P'.code.toByte() && head[1] == 'K'.code.toByte()) {
                java.util.zip.ZipInputStream(stream).use { zip ->
                    var entry = zip.nextEntry
                    var found: String? = null
                    while (entry != null && found == null) {
                        val name = entry.name.lowercase()
                        if (!entry.isDirectory && (name.endsWith(".txt") || name.endsWith(".ics"))) {
                            found = String(zip.readNBytes(MOST_TEXT), Charsets.UTF_8)
                        }
                        entry = zip.nextEntry
                    }
                    found
                }
            } else {
                String(stream.readNBytes(MOST_TEXT), Charsets.UTF_8)
            }
        }
    } catch (_: Exception) {
        null
    }

    /** A PDF shared from another app (ADR-0127). Opened only when reviewed. */
    private fun pdfFrom(intent: Intent?): Uri? {
        if (intent?.action != Intent.ACTION_SEND || intent.type != "application/pdf") return null
        reportKeep(intent)
        @Suppress("DEPRECATION")
        return intent.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri
    }

    /** Images from one share, and how many past [MOST_SHARED] were left out. */
    private class Images(val uris: List<Uri>, val left: Int) {
        fun wire(): Map<String, Any> =
            mapOf("uris" to uris.map(Uri::toString), "left" to left)
    }

    /**
     * One image, or the first [MOST_SHARED] of a share of many (ADR-0142).
     * Nothing is opened here: each is read only when its own review shows.
     */
    private fun imagesFrom(intent: Intent?): Images? {
        if (intent?.action == Intent.ACTION_SEND_MULTIPLE) {
            if (intent.type?.startsWith("image/") != true) return null
            @Suppress("DEPRECATION")
            val all = intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
                ?.filterNotNull()
                .orEmpty()
            if (all.isEmpty()) return null
            reportKeep(intent)
            return Images(all.take(MOST_SHARED), (all.size - MOST_SHARED).coerceAtLeast(0))
        }
        return imageFrom(intent)?.let { Images(listOf(it), 0) }
    }

    /**
     * Tells the system a share came in, which is what ranks *Keep in Saekhi*
     * in the share sheet's first row (Direct Share). Through the target says
     * so; any other share pushes the shortcut again, which also counts.
     */
    private fun reportKeep(intent: Intent) {
        try {
            if (intent.getStringExtra(Intent.EXTRA_SHORTCUT_ID) == KEEP_SHORTCUT) {
                getSystemService(ShortcutManager::class.java)?.reportShortcutUsed(KEEP_SHORTCUT)
            } else {
                publishKeep()
            }
        } catch (_: Throwable) {
            // Ranking is a courtesy; the share itself is what matters.
        }
    }

    /**
     * The screen a long press read (ADR-0114), as the lines OCR would have
     * produced. Taken from the session in this process, never from the
     * intent: another app sending this action gets nothing read.
     */
    private fun scanFrom(intent: Intent?): String? =
        if (intent?.action == ASSIST_SCREEN) Assist.take() else null

    /**
     * A link or words shared from another app (ADR-0102). The share is the
     * explicit action: the reader chose Saekhi in the system's sheet. What the
     * text *is* - a link, a video, a note - is the core's call, not this one.
     */
    private fun textFrom(intent: Intent?): Map<String, String>? {
        // The selection menu (ADR-0121): the selected words, into the same
        // review as a share. Nothing is set as a result, so the app the
        // reader was in keeps its text exactly as it was.
        if (intent?.action == Intent.ACTION_PROCESS_TEXT) {
            val selected = intent.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT)?.toString()
            if (selected.isNullOrBlank()) return null
            return mapOf("text" to selected, "subject" to "")
        }
        if (intent == null || intent.action != Intent.ACTION_SEND) return null
        if (intent.type?.startsWith("text/") != true) return null
        val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
        if (text.isNullOrBlank()) return null
        val subject = intent.getStringExtra(Intent.EXTRA_SUBJECT) ?: ""
        reportKeep(intent)
        return mapOf("text" to text, "subject" to subject)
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
    private fun offerTile(result: MethodChannel.Result, which: String?) {
        val bar = getSystemService(StatusBarManager::class.java)
        if (bar == null) {
            result.success(false)
            return
        }
        // Two tiles (ADR-0076, ADR-0112): *Capture* opens the app, *Keep the
        // screen* keeps what is behind it. Offered one at a time, each by the
        // platform's own dialog.
        val keep = which == "keep"
        bar.requestAddTileService(
            ComponentName(this, if (keep) Keeping::class.java else Capturing::class.java),
            getString(if (keep) R.string.tile_keep else R.string.tile_capture),
            Icon.createWithResource(this, if (keep) R.drawable.ic_keep else R.drawable.ic_listening),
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

    /**
     * Whether the reader made Saekhi the phone's assistant; null in a test
     * APK built without the assistant (`tools/build-apk.cjs --no-assistant`),
     * where Android's page would not list Saekhi and the row would lead
     * nowhere. Settings leaves the row out on null.
     */
    private fun assistantHeld(): Boolean? = try {
        val ours = Intent(android.service.voice.VoiceInteractionService.SERVICE_INTERFACE)
            .setPackage(packageName)
        if (packageManager.queryIntentServices(ours, 0).isEmpty()) {
            null
        } else {
            val roles = getSystemService(RoleManager::class.java)
            roles != null && roles.isRoleAvailable(RoleManager.ROLE_ASSISTANT) &&
                roles.isRoleHeld(RoleManager.ROLE_ASSISTANT)
        }
    } catch (_: Throwable) {
        false
    }

    /**
     * Android's *Digital assistant app* setting. The assistant role cannot be
     * asked for in a dialog the way a tile can, so this opens the page where
     * the reader chooses it, and the app asks [assistantHeld] when it comes
     * back to the front.
     */
    private fun chooseAssistant(): Boolean {
        for (action in listOf(Settings.ACTION_VOICE_INPUT_SETTINGS, Settings.ACTION_MANAGE_DEFAULT_APPS_SETTINGS)) {
            try {
                startActivity(Intent(action).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                return true
            } catch (_: Exception) {
                // The next door.
            }
        }
        return false
    }

    private fun imageFrom(intent: Intent?): Uri? {
        if (intent == null) return null
        // A frame from the tile. **Only one this app wrote**: the activity is
        // exported, so any app can send this action, and a path it named
        // could otherwise be any file this app can see - its own log included.
        if (intent.action == KEEP_SCREEN) {
            val path = intent.getStringExtra(KEPT_PATH) ?: return null
            val file = File(path)
            return if (ScreenKeeper.holds(this, file) && file.isFile) Uri.fromFile(file) else null
        }
        if (intent.action != Intent.ACTION_SEND) return null
        if (intent.type?.startsWith("image/") != true) return null
        // Telling the system is what moves the target up the first row.
        reportKeep(intent)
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

        channel.setMethodCallHandler(guarded("shot") { call, result ->
            when (call.method) {
                // What the app was opened with. Null is the ordinary case — the
                // app was launched from its icon.
                "pending" -> {
                    result.success(shared?.wire())
                    shared = null
                }

                // Words or a link the app was opened with, if a text share
                // opened it. Asking clears it, as `pending` does.
                "pendingText" -> {
                    result.success(sharedText)
                    sharedText = null
                }

                // The screen a long press read (ADR-0114), already lines.
                // A PDF the app was opened with (ADR-0127). Asking clears it.
                "pendingPdf" -> {
                    result.success(sharedPdf?.toString())
                    sharedPdf = null
                }

                "readPdf" -> {
                    val uri = call.arguments as? String
                    if (uri == null) {
                        result.error("no-uri", "readPdf needs a uri", null)
                    } else {
                        Files(this).read(Uri.parse(uri), result)
                    }
                }

                // **Scan a page** (ADR-0126 §7): Google's scanner, its own
                // screen and its own camera; one PDF comes back, for the PDF
                // review. Null when the reader backed out or there is no
                // scanner on this phone.
                "scan" -> {
                    scanning?.success(null)
                    scanning = result
                    val options = com.google.mlkit.vision.documentscanner.GmsDocumentScannerOptions.Builder()
                        .setGalleryImportAllowed(false)
                        .setPageLimit(Files.OCR_PAGES)
                        .setResultFormats(
                            com.google.mlkit.vision.documentscanner.GmsDocumentScannerOptions.RESULT_FORMAT_PDF,
                        )
                        .setScannerMode(
                            com.google.mlkit.vision.documentscanner.GmsDocumentScannerOptions.SCANNER_MODE_FULL,
                        )
                        .build()
                    com.google.mlkit.vision.documentscanner.GmsDocumentScanning.getClient(options)
                        .getStartScanIntent(this)
                        .addOnSuccessListener { sender ->
                            try {
                                startIntentSenderForResult(sender, SCAN_PAGES, null, 0, 0, 0)
                            } catch (_: Exception) {
                                scanning?.success(null)
                                scanning = null
                            }
                        }
                        .addOnFailureListener {
                            scanning?.error("no-scanner", "this phone has no document scanner", null)
                            scanning = null
                        }
                }

                // A PDF the reader chooses in Android's own file picker.
                "pickPdf" -> {
                    choosingPdf?.success(null)
                    choosingPdf = result
                    val pick = Intent(Intent.ACTION_OPEN_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE)
                        .setType("application/pdf")
                    try {
                        startActivityForResult(pick, PICK_PDF)
                    } catch (_: Exception) {
                        choosingPdf = null
                        result.success(null)
                    }
                }

                "pendingScan" -> {
                    result.success(scanned)
                    scanned = null
                }

                // ADR-0146: a calendar file or a chat export the app was
                // opened with. Asking clears it.
                "pendingFile" -> {
                    result.success(sharedFile?.toString())
                    sharedFile = null
                }

                // The reader picks a calendar file or a chat export in
                // Android's own picker. Only that file is handed over.
                "pickText" -> {
                    choosingText?.success(null)
                    choosingText = result
                    val pick = Intent(Intent.ACTION_OPEN_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE)
                        .setType("*/*")
                        .putExtra(
                            Intent.EXTRA_MIME_TYPES,
                            arrayOf(
                                "text/*",
                                "application/ics",
                                "application/zip",
                                "application/octet-stream",
                            ),
                        )
                    try {
                        startActivityForResult(pick, PICK_TEXT)
                    } catch (_: Exception) {
                        choosingText = null
                        result.success(null)
                    }
                }

                "readText" -> {
                    val uri = call.arguments as? String
                    result.success(uri?.let { readText(Uri.parse(it)) })
                }

                // The system photo picker (ADR-0126): no permission, the
                // reader chooses, and only what they chose is handed over -
                // the same shape as a share of many.
                "pick" -> {
                    picking?.success(null)
                    picking = result
                    val pick = Intent(android.provider.MediaStore.ACTION_PICK_IMAGES)
                        .putExtra(android.provider.MediaStore.EXTRA_PICK_IMAGES_MAX, MOST_SHARED)
                    try {
                        startActivityForResult(pick, PICK_PHOTOS)
                    } catch (_: Exception) {
                        picking = null
                        result.success(null)
                    }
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
        })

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
        ears.setMethodCallHandler(guarded("ears") { call, result -> listening.handle(call, result) })

        // The phone's own small model, which understands what Ask's rules
        // did not (ADR-0180). It writes a call; the core decides the rest.
        val understood = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/understanding",
        )
        val understanding = Understanding(this)
        this.understanding = understanding
        understood.setMethodCallHandler(
            guarded("understanding") { call, result -> understanding.handle(call, result) },
        )

        // Sleep sensed by the phone itself (ADR-0181): subscribed only with
        // both grants in the log, kept on the phone for fourteen days.
        val sensing = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/sleep",
        )
        val sleeping = SleepSensing(this, sensing)
        this.sleepSensing = sleeping
        sensing.setMethodCallHandler(guarded("sleep") { call, result -> sleeping.handle(call, result) })

        // Messages while the reader is busy, and texts they ask Saekhi to
        // send (ADR-0182): the core says when and what; this follows it.
        val messaging = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/messages",
        )
        val talking = Messages(this, messaging)
        this.messages = talking
        messaging.setMethodCallHandler(guarded("messages") { call, result -> talking.handle(call, result) })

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
        sleep.askSteps = {
            startActivityForResult(
                sleepContract.createIntent(this, setOf(Rest.READ_STEPS)),
                STEPS_PERMISSION,
            )
        }
        sleep.askWorkouts = {
            startActivityForResult(
                sleepContract.createIntent(this, setOf(Rest.READ_EXERCISE)),
                WORKOUTS_PERMISSION,
            )
        }
        this.rest = sleep
        nights.setMethodCallHandler(guarded("rest") { call, result -> sleep.handle(call, result) })

        // What the app was opened to do (ADR-0076). Separate from the shot
        // channel because a share carries a payload to be read, recognised and
        // kept, and an opening carries only an intention — different things
        // with different lifetimes that merely arrive the same way.
        val openings = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/opening",
        )
        this.openings = openings
        openings.setMethodCallHandler(guarded("opening") { call, result ->
            when (call.method) {
                // **Asking clears it.** An opening happened once, and a rebuild
                // that re-read it would reopen the recorder every time the
                // theme changed.
                "pending" -> {
                    result.success(opened)
                    opened = null
                }

                "tileOfferable" -> result.success(tileOfferable())

                // ADR-0114: whether Saekhi is the phone's assistant, and
                // Android's own setting for choosing one. The role is the
                // reader's to give; the app can only open the door.
                "assistantHeld" -> result.success(assistantHeld())

                "chooseAssistant" -> result.success(chooseAssistant())

                "offerTile" -> offerTile(result, call.arguments as? String)

                else -> result.notImplemented()
            }
        })

        val voice = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/voice",
        )
        val speech = Speech(this, voice)
        this.speech = speech
        voice.setMethodCallHandler(guarded("voice") { call, result -> speech.handle(call, result) })

        // The keyring. A third channel rather than a method on one of the
        // others, because it is a different kind of thing entirely: no
        // permission, no lifecycle, no perception - just the keystore holding
        // the one secret this app has (ADR-0070).
        val keyring = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/secrets",
        )
        val secrets = Secrets(this)
        keyring.setMethodCallHandler(guarded("secrets") { call, result -> secrets.handle(call, result) })

        // The home screen (ADR-0078). One way only: the app hands over what is
        // true and asks for a redraw. Nothing here is ever asked anything back,
        // because a widget update is not allowed to take 200 ms and replaying
        // an op log is not a thing to do on the launcher thread.
        val glance = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/glance",
        )
        val home = Glance()
        glance.setMethodCallHandler(guarded("glance") { call, result -> home.handle(this, call, result) })

        // The clipboard, read when the app comes to the front (ADR-0080). Its
        // own channel, not a method on the shot channel: that one carries an
        // image somebody chose to hand over, this one only offers.
        //
        // **Screenshots are no longer noticed here** (ADR-0083). A screenshot
        // arrives the way a message does - shared, to the shot channel above.
        val caught = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/catching",
        )
        val catching = Catching(this, caught)
        this.catching = catching
        caught.setMethodCallHandler(guarded("catching") { call, result -> catching.handle(call, result) })

        // Today's screen time, as one number (ADR-0103). Its own channel,
        // because it is its own consent: Usage access in the system's
        // settings, and `WatchingAllowed` in the log.
        val screen = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/screen",
        )
        val screenTime = ScreenTime(this)
        screen.setMethodCallHandler(guarded("screen") { call, result -> screenTime.handle(call, result) })

        // Taps made outside the app (ADR-0123): Done and Later on a
        // reminder, a tick on the widget. Read, recorded, then cleared.
        val inbox = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/inbox",
        )
        inbox.setMethodCallHandler(guarded("inbox") { call, result -> Inbox.handle(this, call, result) })

        // A backup chosen with the system's own file picker. The file is
        // read once and handed to Dart, which merges it into the log; nothing
        // else on the phone is read, and no storage permission is needed.
        val backups = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/backup",
        )
        backups.setMethodCallHandler(guarded("backup") { call, result ->
            when (call.method) {
                "choose" -> {
                    restoring?.success(null)
                    restoring = result
                    val pick = android.content.Intent(android.content.Intent.ACTION_OPEN_DOCUMENT)
                        .addCategory(android.content.Intent.CATEGORY_OPENABLE)
                        .setType("*/*")
                    try {
                        startActivityForResult(pick, CHOOSE_BACKUP)
                    } catch (_: Exception) {
                        restoring = null
                        result.success(null)
                    }
                }
                else -> result.notImplemented()
            }
        })

        // Study mode (ADR-0128): started only by the reader's tap, which is
        // the only thing that calls `start`.
        MethodChannel(engine.dartExecutor.binaryMessenger, "constellation/focus")
            .setMethodCallHandler(guarded("focus") { call, result ->
                when (call.method) {
                    "state" -> result.success(Focus.state(this))
                    "access" -> {
                        try {
                            startActivity(Focus.accessScreen())
                        } catch (_: Exception) {
                            // No such screen on this build; the row says why.
                        }
                        result.success(null)
                    }
                    "start" -> {
                        val until = (call.arguments as? Number)?.toLong() ?: 0L
                        result.success(Focus.start(this, until))
                    }
                    "end" -> {
                        Focus.end(this)
                        result.success(null)
                    }
                    "remove" -> {
                        Focus.remove(this)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            })

        // The one folder the reader linked (ADR-0126). Asked only by Dart, so
        // only while the app is open; whether to list at all is the core's.
        val folder = Folder(this)
        MethodChannel(engine.dartExecutor.binaryMessenger, "constellation/folder")
            .setMethodCallHandler(guarded("folder") { call, result ->
                when (call.method) {
                    "state" -> result.success(folder.state())
                    "link" -> {
                        linking?.success(null)
                        linking = result
                        try {
                            startActivityForResult(Folder.linking(), LINK_FOLDER)
                        } catch (_: Exception) {
                            linking = null
                            result.success(null)
                        }
                    }
                    "fresh" -> result.success(folder.fresh(System.currentTimeMillis()))
                    "seen" -> {
                        folder.seen(System.currentTimeMillis())
                        result.success(null)
                    }
                    "stop" -> {
                        folder.stop()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            })

        // The day's nudges, as alarms (ADR-0103). The core chose when; this
        // only sets them.
        val nudging = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/nudges",
        )
        val nudges = Nudges(this)
        nudges.ask = { askToNotify(this) }
        nudging.setMethodCallHandler(guarded("nudges") { call, result -> nudges.handle(call, result) })

        // The running practice clock in the shade (ADR-0159): drawn while a
        // session runs, gone when it is stopped.
        val practising = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/practice",
        )
        val timer = PracticeTimer(this)
        practising.setMethodCallHandler(guarded("practice") { call, result -> timer.handle(call, result) })

        // The two haptics Flutter has no name for (ADR-0197): Feel.kt holds
        // the call and nothing else.
        MethodChannel(engine.dartExecutor.binaryMessenger, "constellation/feel")
            .setMethodCallHandler(guarded("feel") { call, result ->
                when (call.method) {
                    "play" -> result.success(
                        Feel.play(window.decorView, call.arguments as? String ?: ""),
                    )
                    else -> result.notImplemented()
                }
            })

        // Battery saver (ADR-0162): asked, never watched. The moving light
        // holds still while it is on.
        MethodChannel(engine.dartExecutor.binaryMessenger, "constellation/power")
            .setMethodCallHandler(guarded("power") { call, result ->
                when (call.method) {
                    "saving" -> result.success(
                        getSystemService(android.os.PowerManager::class.java)?.isPowerSaveMode == true,
                    )
                    else -> result.notImplemented()
                }
            })

        // Stop the scroll (ADR-0157): the core's answer, handed over on every
        // reread, sets or clears the quarter-hour check.
        val scrolling = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/scroll",
        )
        val scrollWatch = ScrollWatch(this)
        scrolling.setMethodCallHandler(guarded("scroll") { call, result -> scrollWatch.handle(call, result) })

        // A date found in a note, handed to the reader's calendar, and its
        // place to their map (ADR-0111). No permission: the calendar app
        // writes the event, at the reader's tap, and nothing is read.
        val dates = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "constellation/calendar",
        )
        val appointments = Appointments(this)
        this.appointments = appointments
        dates.setMethodCallHandler(guarded("calendar") { call, result -> appointments.handle(call, result) })
    }

    /** The reply to the microphone dialog, which only [Speech] asks for. */
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        results: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, results)
        speech?.onPermission(requestCode, results)
        appointments?.onPermission(requestCode, results)
        // The recorder reads the grants back off the activity rather than out
        // of this array: its request carries one permission or two.
        ears?.onPermission(requestCode)
        sleepSensing?.onPermission(requestCode)
        messages?.onPermission(requestCode)
    }

    /** The health permission's answer, whatever it was. */
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: android.content.Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        messages?.onResult(requestCode, resultCode, data)
        if (requestCode == SLEEP_PERMISSION) {
            rest?.onAnswer(sleepContract.parseResult(resultCode, data))
        }
        if (requestCode == STEPS_PERMISSION) {
            rest?.onStepsAnswer(sleepContract.parseResult(resultCode, data))
        }
        if (requestCode == WORKOUTS_PERMISSION) {
            rest?.onWorkoutsAnswer(sleepContract.parseResult(resultCode, data))
        }
        if (requestCode == SCAN_PAGES) {
            val answer = scanning ?: return
            scanning = null
            val pdf = if (resultCode == RESULT_OK) {
                com.google.mlkit.vision.documentscanner.GmsDocumentScanningResult
                    .fromActivityResultIntent(data)?.pdf?.uri
            } else {
                null
            }
            answer.success(pdf?.toString())
        }
        if (requestCode == PICK_TEXT) {
            val answer = choosingText ?: return
            choosingText = null
            answer.success(if (resultCode == RESULT_OK) data?.data?.toString() else null)
        }
        if (requestCode == PICK_PDF) {
            val answer = choosingPdf ?: return
            choosingPdf = null
            answer.success(if (resultCode == RESULT_OK) data?.data?.toString() else null)
        }
        if (requestCode == LINK_FOLDER) {
            val answer = linking ?: return
            linking = null
            val tree = data?.data
            if (resultCode != RESULT_OK || tree == null || !Folder(this).linked(tree)) {
                answer.success(null)
                return
            }
            answer.success(Folder(this).state())
        }
        if (requestCode == PICK_PHOTOS) {
            val answer = picking ?: return
            picking = null
            if (resultCode != RESULT_OK || data == null) {
                answer.success(null)
                return
            }
            val clip = data.clipData
            val uris = if (clip != null) {
                (0 until clip.itemCount).mapNotNull { clip.getItemAt(it).uri }
            } else {
                listOfNotNull(data.data)
            }
            answer.success(if (uris.isEmpty()) null else Images(uris, 0).wire())
        }
        if (requestCode == CHOOSE_BACKUP) {
            val answer = restoring ?: return
            restoring = null
            val uri = data?.data
            if (resultCode != RESULT_OK || uri == null) {
                answer.success(null)
                return
            }
            val text = try {
                contentResolver.openInputStream(uri)?.use { it.readBytes().toString(Charsets.UTF_8) }
            } catch (_: Exception) {
                null
            }
            answer.success(text)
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
        understanding?.close()
        understanding = null
        rest?.close()
        rest = null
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
            forget(uri)
            result.error("unreadable", "that image could not be opened", e.message)
            return
        }
        // A frame from the tile is read once and not kept (ADR-0112): the
        // pixels are in `image` now, and only the words the reader keeps last.
        forget(uri)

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

    /** Deletes a frame the tile took, once it has been read. Anything else is left. */
    private fun forget(uri: Uri) {
        if (uri.scheme != "file") return
        val file = File(uri.path ?: return)
        if (ScreenKeeper.holds(this, file)) file.delete()
    }
}
