package com.constellation.constellation

import android.content.Context
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Taps made outside the app, kept until the app is next opened (ADR-0123).
 *
 * *Done* or *Later* on a reminder, and a tick on the widget, happen while the
 * Flutter engine - and so the core - may not be running. They are written here
 * as one JSON line each, holding only what the reader tapped and when; the
 * Dart side reads them on the next open, turns each into the op it is
 * (`TaskDone`, a `TaskSet` for *Later*) through the core, and only then clears
 * them. The core still decides and writes every op (rule 3), and the log stays
 * append-only (rule 1).
 *
 * **In `noBackupFilesDir`**, which Android never backs up: a tap belongs to
 * this phone until it reaches the log, and the log is what travels (ADR-0113).
 */
object Inbox {
    private fun file(context: Context) = File(context.noBackupFilesDir, "inbox.jsonl")

    /** Adds one tap. Synchronized, and one write per line, so two taps in the
     * same moment are two whole lines. */
    @Synchronized
    fun add(context: Context, line: String) {
        file(context).appendText(line.replace('\n', ' ') + "\n")
    }

    /** Every whole line waiting, oldest first. A torn last line is skipped. */
    @Synchronized
    fun read(context: Context): List<String> {
        val f = file(context)
        if (!f.exists()) return emptyList()
        val text = f.readText()
        val whole = if (text.endsWith("\n")) text else text.substringBeforeLast('\n', "")
        return whole.split('\n').filter { it.isNotBlank() }
    }

    /** Drops the first [count] lines, once the app has recorded them. */
    @Synchronized
    fun clear(context: Context, count: Int) {
        val f = file(context)
        if (!f.exists()) return
        val lines = f.readText().split('\n').filter { it.isNotBlank() }
        val left = lines.drop(count)
        if (left.isEmpty()) f.delete() else f.writeText(left.joinToString("\n") + "\n")
    }

    fun handle(context: Context, call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "read" -> result.success(read(context))
            "clear" -> {
                clear(context, (call.arguments as? Number)?.toInt() ?: 0)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }
}
