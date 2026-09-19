package com.constellation.constellation

import android.app.PendingIntent
import android.content.Intent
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

    override fun onClick() {
        super.onClick()

        val open = Intent(this, MainActivity::class.java)
            .setAction(MainActivity.CAPTURE)
            .setFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)

        startActivityAndCollapse(
            PendingIntent.getActivity(
                this,
                0,
                open,
                // Immutable: nothing outside this app has any business filling
                // in what it was going to do.
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            ),
        )
    }
}
