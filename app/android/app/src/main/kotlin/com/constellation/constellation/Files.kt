package com.constellation.constellation

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.plugin.common.MethodChannel

/**
 * A PDF the reader handed over, as words (ADR-0127).
 *
 * Perception only (ADR-0027): this takes the words out and hands them to the
 * core, which makes paragraphs of them, cuts them at its limit and says so.
 * Nothing is written here and nothing is kept: the file is opened, read and
 * closed, and only what the reader keeps reaches the log.
 *
 * **Two ways to read a page, no new library.** Android 15 gives a PDF's own
 * text ([PdfRenderer.Page.getTextContents]); before 15, and for a scanned
 * PDF with no text in it, each page is drawn and read by the same on-phone
 * recogniser a screenshot uses - slower, so at most [OCR_PAGES] pages.
 */
class Files(private val context: Context) {

    companion object {
        /** Pages read from their pictures, at most. */
        const val OCR_PAGES = 20

        /** Characters taken before stopping: past the core's own limit. */
        private const val ENOUGH = 70_000

        /** The widest a page is drawn for reading. */
        private const val WIDEST = 2_000
    }

    private val main = Handler(Looper.getMainLooper())

    /**
     * `{name, pages, text, pictures, read}`: its file name, how many pages it
     * has, its words (pages split by a form feed), whether they were read from
     * the pages' pictures, and how many pages were read. Off the main thread.
     */
    fun read(uri: Uri, result: MethodChannel.Result) {
        Thread {
            val answer = try {
                readNow(uri)
            } catch (e: Exception) {
                null
            }
            main.post {
                if (answer == null) {
                    result.error("unreadable", "that PDF could not be opened", null)
                } else {
                    result.success(answer)
                }
            }
        }.start()
    }

    private fun readNow(uri: Uri): Map<String, Any> {
        val name = nameOf(uri)
        context.contentResolver.openFileDescriptor(uri, "r").use { fd ->
            requireNotNull(fd)
            PdfRenderer(fd).use { pdf ->
                val pages = pdf.pageCount
                var read = 0
                val text = StringBuilder()
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM) {
                    for (i in 0 until pages) {
                        pdf.openPage(i).use { page ->
                            page.textContents.forEach { text.append(it.text).append('\n') }
                        }
                        text.append('\u000c')
                        read = i + 1
                        if (text.length > ENOUGH) break
                    }
                }
                if (text.isNotBlank() && text.any { it.isLetterOrDigit() }) {
                    return answer(name, pages, text.toString(), false, read)
                }
                // No text layer, or a phone before 15: the pictures.
                text.clear()
                read = 0
                val recogniser = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
                try {
                    for (i in 0 until minOf(pages, OCR_PAGES)) {
                        pdf.openPage(i).use { page ->
                            val scale = minOf(2f, WIDEST.toFloat() / page.width.coerceAtLeast(1))
                            val bitmap = Bitmap.createBitmap(
                                (page.width * scale).toInt().coerceAtLeast(1),
                                (page.height * scale).toInt().coerceAtLeast(1),
                                Bitmap.Config.ARGB_8888,
                            )
                            bitmap.eraseColor(Color.WHITE)
                            page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                            val found = Tasks.await(
                                recogniser.process(InputImage.fromBitmap(bitmap, 0)),
                            )
                            bitmap.recycle()
                            for (block in found.textBlocks) {
                                text.append(block.text).append("\n\n")
                            }
                        }
                        text.append('\u000c')
                        read = i + 1
                        if (text.length > ENOUGH) break
                    }
                } finally {
                    recogniser.close()
                }
                return answer(name, pages, text.toString(), true, read)
            }
        }
    }

    private fun answer(name: String, pages: Int, text: String, pictures: Boolean, read: Int) =
        mapOf("name" to name, "pages" to pages, "text" to text, "pictures" to pictures, "read" to read)

    private fun nameOf(uri: Uri): String = try {
        context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { if (it.moveToFirst()) it.getString(0) else null }
    } catch (_: Exception) {
        null
    } ?: (uri.lastPathSegment ?: "A PDF")
}
