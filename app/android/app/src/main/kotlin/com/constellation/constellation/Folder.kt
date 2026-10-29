package com.constellation.constellation

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract

/**
 * The one folder the reader linked - their Screenshots folder (ADR-0126).
 *
 * **Android's own folder picker is the asking.** The reader opens it from
 * Settings, chooses a folder, and taps Android's *Allow*; this keeps that
 * grant ([Context.getContentResolver]'s persisted permission) and nothing
 * else. No media permission is declared, and nothing here runs in the
 * background: there is no service, no WorkManager job and no observer. The
 * folder is listed only when Dart asks, which is only while the app is open
 * and in front.
 *
 * **Listing is not reading.** [fresh] returns names and dates the system
 * already shows in its own file picker - which pictures are new - and the
 * pictures themselves are opened only when the reader reviews one, on the
 * path a shared image takes. The original is never moved or deleted.
 *
 * Perception only, as every class here: whether to list at all is the core's
 * `may_catch(Catch::Folder)`, asked on the Dart side before [fresh].
 */
class Folder(private val context: Context) {

    companion object {
        private const val PREFS = "folder"
        private const val TREE = "tree"

        /** Newer than this is not looked for: an old picture is not news. */
        private const val DAYS = 14L

        /** The most new pictures offered at once. */
        const val MOST = 30

        /** Where the picker opens: the Pictures folder, Screenshots under it. */
        private val PICTURES: Uri = Uri.parse(
            "content://com.android.externalstorage.documents/document/primary%3APictures%2FScreenshots",
        )

        /** The picker's intent. Read only; the folder is never written. */
        fun linking(): Intent =
            Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
                .putExtra(DocumentsContract.EXTRA_INITIAL_URI, PICTURES)
                .addFlags(
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                        Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
                )
    }

    private val prefs get() = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** The linked tree, if the reader linked one and Android still honours it. */
    private fun tree(): Uri? {
        val saved = prefs.getString(TREE, null) ?: return null
        val uri = Uri.parse(saved)
        val held = context.contentResolver.persistedUriPermissions.any {
            it.uri == uri && it.isReadPermission
        }
        return if (held) uri else null
    }

    /** Keeps the grant the picker gave. False when Android gave none. */
    fun linked(uri: Uri): Boolean = try {
        context.contentResolver.takePersistableUriPermission(
            uri,
            Intent.FLAG_GRANT_READ_URI_PERMISSION,
        )
        // A folder linked again starts afresh, as a switch turned back on does.
        prefs.edit().putString(TREE, uri.toString()).remove("seen").apply()
        true
    } catch (_: SecurityException) {
        false
    }

    /**
     * `{linked, name, gone}`: whether a folder is linked, what it is called,
     * and whether one was linked and Android has since taken the grant back -
     * so a screen can say *can't see the folder* rather than nothing.
     */
    fun state(): Map<String, Any?> {
        val saved = prefs.getString(TREE, null)
        val tree = tree()
        return mapOf(
            "linked" to (tree != null),
            "name" to tree?.let(::nameOf),
            "gone" to (saved != null && tree == null),
        )
    }

    private fun nameOf(tree: Uri): String? = try {
        val doc = DocumentsContract.buildDocumentUriUsingTree(
            tree,
            DocumentsContract.getTreeDocumentId(tree),
        )
        context.contentResolver.query(
            doc,
            arrayOf(DocumentsContract.Document.COLUMN_DISPLAY_NAME),
            null,
            null,
            null,
        )?.use { if (it.moveToFirst()) it.getString(0) else null }
    } catch (_: Exception) {
        null
    }

    /**
     * Pictures added since the reader last looked, newest first: at most
     * [MOST], none older than [DAYS] days. Uris only - nothing is opened.
     */
    fun fresh(nowMs: Long): List<String> {
        val tree = tree() ?: return emptyList()
        val since = maxOf(prefs.getLong("seen", 0L), nowMs - DAYS * 86_400_000L)
        val children = DocumentsContract.buildChildDocumentsUriUsingTree(
            tree,
            DocumentsContract.getTreeDocumentId(tree),
        )
        val found = mutableListOf<Pair<Long, String>>()
        try {
            context.contentResolver.query(
                children,
                arrayOf(
                    DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                    DocumentsContract.Document.COLUMN_MIME_TYPE,
                    DocumentsContract.Document.COLUMN_LAST_MODIFIED,
                ),
                null,
                null,
                null,
            )?.use { rows ->
                while (rows.moveToNext()) {
                    val mime = rows.getString(1) ?: continue
                    if (!mime.startsWith("image/")) continue
                    val modified = rows.getLong(2)
                    if (modified <= since) continue
                    val doc = DocumentsContract.buildDocumentUriUsingTree(tree, rows.getString(0))
                    found.add(modified to doc.toString())
                }
            }
        } catch (_: Exception) {
            return emptyList()
        }
        return found.sortedByDescending { it.first }.take(MOST).map { it.second }
    }

    /** The reader looked, or said not now: only what comes after is new. */
    fun seen(nowMs: Long) {
        prefs.edit().putLong("seen", nowMs).apply()
    }

    /** Stops: the grant handed back to Android, and nothing kept about it. */
    fun stop() {
        val saved = prefs.getString(TREE, null)
        if (saved != null) {
            try {
                context.contentResolver.releasePersistableUriPermission(
                    Uri.parse(saved),
                    Intent.FLAG_GRANT_READ_URI_PERMISSION,
                )
            } catch (_: SecurityException) {
                // Already gone; nothing to hand back.
            }
        }
        prefs.edit().clear().apply()
    }
}
