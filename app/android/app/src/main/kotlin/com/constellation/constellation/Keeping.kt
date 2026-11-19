package com.constellation.constellation

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.service.quicksettings.TileService

/**
 * Keep the screen, from the top of the screen (ADR-0112).
 *
 * The sibling of [Capturing], and the opposite of it in one way: *Capture*
 * opens the app, and this must **not**, because what it keeps is the screen
 * the reader is looking at - another app's. So it opens [KeepingScreen], which
 * draws nothing and asks Android for a projection of the display.
 *
 * ## A tap starts nothing but Android's prompt
 *
 * Nothing is captured by the tap. Android asks - its own words, every time,
 * because from Android 14 a projection is single-use - and only *Start* takes
 * a frame. A tile pressed in a pocket gets as far as a dialog.
 *
 * ## Why a `PendingIntent`
 *
 * As [Capturing]: from Android 14 `startActivityAndCollapse(Intent)` throws,
 * and on Android 13 the `PendingIntent` overload does not exist.
 */
class Keeping : TileService() {

    override fun onClick() {
        super.onClick()

        // **Never from a locked phone** (plan step M04, Quick Settings
        // guidance of 16 Oct 2026): a tile is reachable over the keyguard,
        // and keeping what is on a screen is not something a stranger holding
        // the phone may start. Locked, Android asks for the unlock first and
        // runs this only after it.
        if (isLocked) {
            unlockAndRun { open() }
        } else {
            open()
        }
    }

    @SuppressLint("StartActivityAndCollapseDeprecated")
    private fun open() {
        val ask = Intent(this, KeepingScreen::class.java)
            .setFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_NO_ANIMATION)

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startActivityAndCollapse(
                    PendingIntent.getActivity(
                        this,
                        0,
                        ask,
                        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                    ),
                )
            } else {
                @Suppress("DEPRECATION")
                startActivityAndCollapse(ask)
            }
        } catch (thrown: Throwable) {
            // A tile that does nothing is far better than one that takes the
            // process down from the notification shade (ADR-0084).
            android.util.Log.e("11x", "the keep tile could not ask to keep the screen", thrown)
        }
    }
}
