package com.constellation.constellation

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.service.quicksettings.TileService

/**
 * Capture, from the top of the screen (ADR-0076).
 *
 * The capture key put one door at thumb height inside the app. This is the
 * same door from outside it: Quick Settings is reachable with one swipe from
 * anywhere on the phone, including over the lock screen, which is exactly the
 * situation this product's capture story is about — a thought arriving while
 * somebody is doing something else.
 *
 * ## It opens the sheet and never the microphone
 *
 * The tile does **not** start recording. A control that opened the microphone
 * from the lock screen, with no chance to see what it was about to do, is the
 * kind of surprise this app refuses to be capable of — and a tile is exactly
 * the sort of thing that gets pressed by accident in a pocket.
 *
 * So it lands on the same three-way sheet the key opens. Same destination, same
 * mental model, nothing recorded until a second deliberate tap.
 *
 * ## Why a `PendingIntent`
 *
 * From Android 14 `startActivityAndCollapse(Intent)` throws
 * `UnsupportedOperationException` rather than doing anything — the tile has to
 * hand the system something it can launch on the app's behalf. minSdk is 33, so
 * the deprecated overload is not kept for anybody.
 */
class Capturing : TileService() {

    // Lint forbids the `Intent` overload outright, because from Android 14 it
    // throws. Below, it is only ever reached on Android 13 - where it is the
    // *only* overload, and the `PendingIntent` one lint prefers does not exist.
    override fun onClick() {
        super.onClick()

        // **Never from a locked phone** (plan step M04): the tile sits over
        // the keyguard, and it opens the reader's own things. Locked, Android
        // asks for the unlock first and runs this only after it.
        if (isLocked) {
            unlockAndRun { open() }
        } else {
            open()
        }
    }

    @SuppressLint("StartActivityAndCollapseDeprecated")
    private fun open() {
        val open = Intent(this, MainActivity::class.java)
            .setAction(MainActivity.CAPTURE)
            .setFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)

        try {
            // **Two overloads, and minSdk 33 needs both.** The `PendingIntent`
            // one arrived in Android 14 (API 34); on Android 13 it does not
            // exist, and calling it is a `NoSuchMethodError` - an `Error`, which
            // nothing catches, on the one tap this tile exists for. The
            // `Intent` one is what Android 13 has, and from 14 it throws
            // instead, so each version gets the only one it accepts.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startActivityAndCollapse(
                    PendingIntent.getActivity(
                        this,
                        0,
                        open,
                        // Immutable: nothing outside this app has any business
                        // filling in what it was going to do.
                        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                    ),
                )
            } else {
                @Suppress("DEPRECATION")
                startActivityAndCollapse(open)
            }
        } catch (thrown: Throwable) {
            // A tile the system will not let open the app is a tile that does
            // nothing, which is far better than one that takes the process down
            // from the notification shade (ADR-0084).
            android.util.Log.e("11x", "the capture tile could not open the app", thrown)
        }
    }
}
