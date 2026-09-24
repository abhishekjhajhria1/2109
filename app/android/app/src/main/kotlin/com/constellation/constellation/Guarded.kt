package com.constellation.constellation

import android.util.Log
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * A channel handler that nothing can escape from (ADR-0084).
 *
 * Flutter's Android embedding catches a `RuntimeException` thrown by a method
 * call handler and replies with an error. It does **not** catch an `Error`:
 * `UnsatisfiedLinkError` (a native library that is not there),
 * `OutOfMemoryError`, `ExceptionInInitializerError`. Those reach the looper and
 * the process dies. ADR-0075 met one already - a 32-bit phone reaching for
 * Whisper, where "the handler beside it did not catch it" because it caught
 * `Exception`.
 *
 * So every channel in [MainActivity] is registered through this. Whatever the
 * handler throws becomes an error reply the Dart side already knows how to
 * draw, and a line in Logcat that says which channel and which method.
 *
 * **It covers the synchronous part of a call.** A handler that replies later,
 * from a listener, runs that listener outside this frame; those replies guard
 * themselves where they are written.
 */
fun guarded(
    channel: String,
    handler: (MethodCall, MethodChannel.Result) -> Unit,
): MethodChannel.MethodCallHandler = MethodChannel.MethodCallHandler { call, result ->
    try {
        handler(call, result)
    } catch (thrown: Throwable) {
        Log.e("11x", "$channel.${call.method} threw", thrown)
        try {
            result.error("threw", "${thrown.javaClass.simpleName}: ${thrown.message}", null)
        } catch (_: Throwable) {
            // The handler had already replied before it threw. Answering twice
            // is itself an exception, and there is nobody left to tell.
        }
    }
}
