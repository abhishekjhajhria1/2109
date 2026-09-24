package com.constellation.constellation

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.IBinder

/**
 * The reason a lecture survives the screen turning off (ADR-0074).
 *
 * ## What was wrong without it
 *
 * [Ears] opens an `AudioRecord` on a thread inside the activity. That works
 * perfectly for as long as somebody is looking at the sheet — and from Android
 * 9 the microphone goes **silent** the moment an app without a foreground
 * service stops being the thing on screen. Not an error, not a stop: silence,
 * written to a WAV that is exactly as long as it should be. From Android 14 the
 * platform stops the access outright.
 *
 * So the single most likely use of this feature — put the phone down, let it
 * run through a lecture — produced forty minutes of nothing, and the reader
 * would have found out at the end.
 *
 * ## Why a service that records nothing
 *
 * It does not own the microphone; [Ears] still does. What it owns is the
 * *claim*: a foreground service of type `microphone` is how a process keeps
 * access when it is no longer in front of anybody. Recording stays where it
 * was, which is also why this change could not break the working case.
 *
 * It stays up through transcription too, saying so in words — that is minutes
 * of CPU on a file that no longer exists anywhere else, and a process killed
 * half way through loses the take with nothing to show for having asked for the
 * room's attention.
 *
 * ## The notice is not decoration
 *
 * A recording nobody can see is the thing app stores remove apps for, and
 * rightly. The notice names what is being done and opens the screen doing it.
 *
 * **It is not guaranteed to be seen, and that was worth finding out.** From
 * Android 13 a foreground service runs perfectly well without
 * `POST_NOTIFICATIONS` — its notice is simply not posted. So [Ears] asks for
 * that permission alongside the microphone at the first recording, and where it
 * is refused the sheet says plainly that no notice will appear and names the
 * platform's own microphone indicator instead (ADR-0075).
 */
class Listening : Service() {

    companion object {
        /** The channel, named for what it is rather than for the app. */
        private const val CHANNEL = "recording"

        /** Any stable id; only this service uses it. */
        private const val NOTICE = 4_802

        private const val DOING = "doing"

        /** Recording. */
        const val ROOM = "room"

        /** Reading the recording back. */
        const val READING = "reading"

        /**
         * Starts, or moves an already-running one to [doing].
         *
         * Called only from a tap, which is what makes it legal: a foreground
         * service may be started while the app is in front of somebody, and
         * every path here begins with a finger on *Start recording*.
         */
        fun begin(context: Context, doing: String) {
            // `startForegroundService`, not `startService`: this is often called
            // with the screen about to go off, and the plain one is refused for
            // an app the system has already begun to consider backgrounded.
            context.startForegroundService(
                Intent(context, Listening::class.java).putExtra(DOING, doing),
            )
        }

        /** Stops it. Safe when nothing is running. */
        fun end(context: Context) {
            context.stopService(Intent(context, Listening::class.java))
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val doing = intent?.getStringExtra(DOING) ?: ROOM
        channel()

        // **The type is the whole point.** Without it this is an ordinary
        // foreground service and the microphone still goes quiet in the
        // background; from Android 14 an untyped service that touches the
        // microphone is stopped by the platform. minSdk is 33, so there is no
        // older path to keep (ADR-0075).
        //
        // **And it can be refused.** From Android 12 a foreground service
        // started at the wrong moment throws, and from 14 one claiming the
        // microphone without the grant throws too. Either way the answer is
        // the same: no claim, no notice, stop - never a crash from inside
        // `onStartCommand`, which is exactly where the 21 Sep brick died
        // (ADR-0084). The recorder then gets the silence it would have got
        // without a service, and says so.
        try {
            startForeground(NOTICE, build(doing), ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE)
        } catch (refused: Throwable) {
            android.util.Log.e("11x", "the microphone claim was refused", refused)
            stopSelf()
        }

        // Not sticky: if the system kills this, the take is gone with the
        // process and restarting the service would put a notice on screen for a
        // recording that no longer exists.
        return START_NOT_STICKY
    }

    private fun channel() {
        val notifications = getSystemService(NotificationManager::class.java) ?: return
        if (notifications.getNotificationChannel(CHANNEL) != null) return
        notifications.createNotificationChannel(
            NotificationChannel(
                CHANNEL,
                "Recording a room",
                // Low: it must be visible, and it must never make a sound in a
                // lecture theatre.
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Shown while this app is recording or reading back a recording."
                setShowBadge(false)
            },
        )
    }

    private fun build(doing: String): Notification {
        val open = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java)
                .setFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE,
        )

        return Notification.Builder(this, CHANNEL)
            .setContentTitle(
                if (doing == READING) "Reading the recording" else "Recording the room",
            )
            .setContentText(
                if (doing == READING) {
                    "On this phone. The audio is deleted once the words exist."
                } else {
                    "Tap to stop. Nothing leaves this phone."
                },
            )
            .setSmallIcon(R.drawable.ic_listening)
            .setContentIntent(open)
            .setOngoing(true)
            .setShowWhen(true)
            .setUsesChronometer(doing != READING)
            .build()
    }
}
