package com.constellation.constellation

import android.os.Build
import android.view.HapticFeedbackConstants
import android.view.View

/**
 * The two haptics Flutter has no name for (ADR-0197): a switch, and a step
 * in a drag or a picker. The other four of the app's six go through
 * Flutter's own `HapticFeedback`.
 *
 * Only the Android call lives here. Which moment buzzes, and whether the
 * reader allowed it at all, is decided in `design/feel.dart`.
 * `View.performHapticFeedback` obeys the phone's own touch-feedback setting,
 * so a phone with it off stays silent.
 */
object Feel {
    /** Plays [kind] on [view]; false for a kind this does not know. */
    fun play(view: View, kind: String): Boolean {
        // TOGGLE_ON, TOGGLE_OFF and SEGMENT_TICK arrived in Android 14
        // (API 34); on Android 13 the nearest is the clock tick. The check is
        // written out in each branch so lint can see it.
        val constant = when (kind) {
            "toggle_on" ->
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                    HapticFeedbackConstants.TOGGLE_ON
                } else {
                    HapticFeedbackConstants.CLOCK_TICK
                }
            "toggle_off" ->
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                    HapticFeedbackConstants.TOGGLE_OFF
                } else {
                    HapticFeedbackConstants.CLOCK_TICK
                }
            "step" ->
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                    HapticFeedbackConstants.SEGMENT_TICK
                } else {
                    HapticFeedbackConstants.CLOCK_TICK
                }
            else -> return false
        }
        view.performHapticFeedback(constant)
        return true
    }
}
