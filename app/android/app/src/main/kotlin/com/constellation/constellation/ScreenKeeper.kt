package com.constellation.constellation

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.Image
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.view.WindowManager
import java.io.File
import java.nio.ByteBuffer

/**
 * One frame of the screen, and then nothing (ADR-0112).
 *
 * Android lets an app project the display only from a foreground service of
 * type `mediaProjection`, started after the reader said *Start* in Android's
 * own prompt. This is that service, and it does the least it can: one frame,
 * written to the app's own cache, then the projection stopped, the notice
 * gone and the service with it. Half a second, if the phone is quick.
 *
 * ## What it keeps: nothing
 *
 * The frame is a file in `cache/kept/`, handed to the app through
 * [KeepingScreen] and read there the way a shared screenshot is read
 * (ADR-0083). `MainActivity` deletes it the moment it has been read, and any
 * left by a process that died is deleted here before the next one is written.
 * Nothing is written to the log until the reader taps *Keep*.
 */
class ScreenKeeper : Service() {

    companion object {
        /** The channel, named for what it is. */
        private const val CHANNEL = "keeping"

        /** Any stable id; only this service uses it. */
        private const val NOTICE = 4_812

        private const val CODE = "code"
        private const val DATA = "data"

        /**
         * How long Android's prompt takes to leave the screen. A frame taken
         * sooner can catch it fading, and the reader asked for what was behind
         * it.
         */
        private const val SETTLE_MS = 450L

        /** How many more times to look for a frame, a tenth of a second apart. */
        private const val TRIES = 10

        /**
         * What to do with the saved frame, or with null when there is none.
         * Set by [KeepingScreen] while it is on screen, which is what lets it
         * open the app; called on the main thread. With nobody to hand it to,
         * the frame is deleted.
         */
        @Volatile
        var done: ((File?) -> Unit)? = null

        /** Where frames are written, and the only place one is read from. */
        fun folder(context: Context): File = File(context.cacheDir, "kept")

        /**
         * Whether [file] is one this service wrote - so an intent naming a
         * path cannot make the app read anything else it can see.
         */
        fun holds(context: Context, file: File): Boolean = try {
            file.canonicalFile.parentFile == folder(context).canonicalFile
        } catch (_: Exception) {
            false
        }

        /**
         * Writes [frame] as a PNG in [folder], deleting any frame left by a
         * process that died between writing one and reading it. Shared with
         * [Assist], whose screenshot takes the same path when a screen gives
         * no text (ADR-0114).
         */
        fun write(context: Context, frame: Bitmap): File {
            val folder = folder(context)
            folder.mkdirs()
            folder.listFiles()?.forEach { it.delete() }
            val file = File(folder, "screen-${System.currentTimeMillis()}.png")
            file.outputStream().use { frame.compress(Bitmap.CompressFormat.PNG, 100, it) }
            return file
        }

        /** Starts it with Android's answer. False when Android refused. */
        fun begin(context: Context, resultCode: Int, data: Intent): Boolean = try {
            context.startForegroundService(
                Intent(context, ScreenKeeper::class.java)
                    .putExtra(CODE, resultCode)
                    .putExtra(DATA, data),
            )
            true
        } catch (refused: Throwable) {
            android.util.Log.e("11x", "the screen could not be kept", refused)
            false
        }
    }

    private val main = Handler(Looper.getMainLooper())
    private var projection: MediaProjection? = null
    private var display: VirtualDisplay? = null
    private var reader: ImageReader? = null
    private var finished = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        channel()

        // **Foreground before the projection**, or Android refuses it: from
        // Android 14 `getMediaProjection` throws for an app with no running
        // service of this type. And a refused claim is a stop, never a crash
        // from inside `onStartCommand` (ADR-0084).
        try {
            startForeground(NOTICE, notice(), ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)
        } catch (refused: Throwable) {
            android.util.Log.e("11x", "the projection claim was refused", refused)
            finish(null)
            return START_NOT_STICKY
        }

        val code = intent?.getIntExtra(CODE, 0) ?: 0
        val data = intent?.getParcelableExtra(DATA, Intent::class.java)
        if (data == null) {
            finish(null)
            return START_NOT_STICKY
        }
        try {
            project(code, data)
        } catch (thrown: Throwable) {
            android.util.Log.e("11x", "the screen could not be projected", thrown)
            finish(null)
        }

        // Not sticky: a restart would project nothing - Android's answer is
        // single-use - and would put a notice up for a frame that is not coming.
        return START_NOT_STICKY
    }

    private fun project(code: Int, data: Intent) {
        val projections = getSystemService(MediaProjectionManager::class.java)
        val projection = projections?.getMediaProjection(code, data)
        if (projection == null) {
            finish(null)
            return
        }
        this.projection = projection
        // From Android 14 a projection with no callback refuses to make a
        // display. Stopped from outside - the status bar's chip, the lock key -
        // is the end, with whatever was taken.
        projection.registerCallback(
            object : MediaProjection.Callback() {
                override fun onStop() {
                    main.post { finish(null) }
                }
            },
            main,
        )

        val bounds = getSystemService(WindowManager::class.java).maximumWindowMetrics.bounds
        val width = bounds.width()
        val height = bounds.height()
        val reader = ImageReader.newInstance(width, height, PixelFormat.RGBA_8888, 2)
        this.reader = reader
        display = projection.createVirtualDisplay(
            "keep",
            width,
            height,
            resources.displayMetrics.densityDpi,
            DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
            reader.surface,
            null,
            main,
        )
        main.postDelayed({ take(TRIES) }, SETTLE_MS)
    }

    /** The latest frame, once there is one. */
    private fun take(tries: Int) {
        if (finished) return
        val image = try {
            reader?.acquireLatestImage()
        } catch (_: Throwable) {
            null
        }
        if (image == null) {
            if (tries > 0) main.postDelayed({ take(tries - 1) }, 100) else finish(null)
            return
        }
        val file = try {
            save(image)
        } catch (thrown: Throwable) {
            android.util.Log.e("11x", "the frame could not be written", thrown)
            null
        } finally {
            image.close()
        }
        finish(file)
    }

    /**
     * The frame as a PNG in [folder], row by row: a phone may pad each row of
     * the buffer, and the last row is not always padded, so copying the buffer
     * whole into a bitmap throws on exactly the phones that pad.
     */
    private fun save(image: Image): File {
        val plane = image.planes[0]
        val width = image.width
        val height = image.height
        val stride = plane.rowStride
        val pixel = plane.pixelStride
        val source = plane.buffer
        val packed = ByteBuffer.allocate(width * height * 4)
        val row = ByteArray(width * pixel)
        for (y in 0 until height) {
            source.position(y * stride)
            source.get(row, 0, minOf(row.size, source.remaining()))
            packed.put(row, 0, width * 4)
        }
        packed.rewind()
        val frame = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        frame.copyPixelsFromBuffer(packed)
        val file = write(this, frame)
        frame.recycle()
        return file
    }

    /** Everything stopped and let go, and the frame handed on - once. */
    private fun finish(file: File?) {
        if (finished) return
        finished = true
        main.removeCallbacksAndMessages(null)
        try {
            display?.release()
        } catch (_: Throwable) {
        }
        try {
            reader?.close()
        } catch (_: Throwable) {
        }
        try {
            projection?.stop()
        } catch (_: Throwable) {
        }
        display = null
        reader = null
        projection = null
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()

        val then = done
        if (then != null) then(file) else file?.delete()
    }

    private fun channel() {
        val notifications = getSystemService(NotificationManager::class.java) ?: return
        if (notifications.getNotificationChannel(CHANNEL) != null) return
        notifications.createNotificationChannel(
            NotificationChannel(
                CHANNEL,
                "Keeping the screen",
                // Low: it must be visible and must never make a sound.
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Shown for the moment this app takes the one picture you asked for."
                setShowBadge(false)
            },
        )
    }

    private fun notice(): Notification = Notification.Builder(this, CHANNEL)
        .setContentTitle("Keeping what is on screen")
        .setContentText("One picture, read on this phone. Nothing is kept until you say so.")
        .setSmallIcon(R.drawable.ic_keep)
        .setOngoing(true)
        .build()
}
