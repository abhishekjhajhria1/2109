package com.constellation.constellation

import android.app.Activity
import android.content.Intent
import android.media.projection.MediaProjectionConfig
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Bundle
import java.io.File

/**
 * Asks Android for one look at the screen, and hands what it saw to Nogging
 * (ADR-0112).
 *
 * **It draws nothing.** Its theme is transparent, so while it is on top the
 * screen is still the other app's - which is what the frame must show. It is
 * on top for two reasons only: an activity is what can ask for a projection,
 * and a visible activity is what Android lets open another. A service in the
 * background is refused, so [ScreenKeeper] takes the frame and this opens the
 * app with it.
 *
 * ## The prompt is Android's
 *
 * From Android 14 it is asked for the whole display, because the prompt would
 * otherwise offer a single app - and the app on screen is the one thing a
 * reader cannot pick from inside the prompt. On Android 13 the prompt is the
 * whole display already. A refusal, or back, finishes this with nothing
 * captured.
 */
class KeepingScreen : Activity() {

    companion object {
        private const val ASK = 7_112
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Recreated after the prompt answered - a rotation, a process kept -
        // the answer arrives in `onActivityResult`, and asking again would put
        // a second prompt over the first.
        if (savedInstanceState != null) return

        val projections = getSystemService(MediaProjectionManager::class.java)
        if (projections == null) {
            finish()
            return
        }
        val ask = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            projections.createScreenCaptureIntent(MediaProjectionConfig.createConfigForDefaultDisplay())
        } else {
            projections.createScreenCaptureIntent()
        }
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(ask, ASK)
        } catch (thrown: Throwable) {
            android.util.Log.e("11x", "the screen could not be asked for", thrown)
            finish()
        }
    }

    @Deprecated("The platform's own contract; this is a plain Activity, not a ComponentActivity.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != ASK) return
        if (resultCode != RESULT_OK || data == null) {
            // No, or back: nothing was captured, and nothing is said.
            finish()
            return
        }
        ScreenKeeper.done = { file -> open(file) }
        if (!ScreenKeeper.begin(this, resultCode, data)) {
            ScreenKeeper.done = null
            finish()
        }
    }

    /** Opens Nogging on the frame, as a shared screenshot opens it (ADR-0083). */
    private fun open(file: File?) {
        ScreenKeeper.done = null
        if (file != null) {
            try {
                startActivity(
                    Intent(this, MainActivity::class.java)
                        .setAction(MainActivity.KEEP_SCREEN)
                        .putExtra(MainActivity.KEPT_PATH, file.absolutePath)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
                )
            } catch (thrown: Throwable) {
                android.util.Log.e("11x", "the kept screen could not be opened", thrown)
                file.delete()
            }
        }
        finish()
    }

    override fun onDestroy() {
        // Left by home or a crash before the frame: the service still stops
        // itself, and with nobody to open the app it deletes what it took.
        if (isFinishing && ScreenKeeper.done != null) ScreenKeeper.done = null
        super.onDestroy()
    }
}
