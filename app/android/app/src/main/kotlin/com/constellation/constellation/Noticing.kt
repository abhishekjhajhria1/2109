package com.constellation.constellation

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.ContentResolver
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.database.ContentObserver
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.MediaStore

/**
 * Noticing a screenshot taken anywhere on the phone (ADR-0080).
 *
 * ## What it does, and the much longer list of what it does not
 *
 * It watches `MediaStore` for a new file under `Screenshots/`, and **offers**
 * it: a notification with one action, *Keep*. That is all.
 *
 * It does not open the image. It does not read a byte of it, hash it, recognise
 * text in it, look at its size or decide whether it is worth offering. Nothing
 * is written anywhere and no op is minted. A screenshot the reader ignores
 * leaves **no trace at all** — the notification is dismissed and this process
 * has forgotten the id.
 *
 * That paragraph is the whole justification for this feature existing beside
 * rule 4 of `AGENTS.md` (*nothing is recorded without an explicit user
 * action*). The explicit action is the tap on *Keep*. **Anything added here
 * that touches the image before that tap breaks rule 4 and needs its own ADR
 * saying so out loud** — including something as innocent-looking as a preview
 * thumbnail on the notification.
 *
 * ## Why a service rather than an observer in the activity
 *
 * A `ContentObserver` registered by [MainActivity] dies when the activity does,
 * which is roughly the moment the reader leaves to take the screenshot worth
 * keeping. The feature would then work only for screenshots taken inside this
 * app, which is the case that needs no permission and almost never matters.
 *
 * ## The notice is not decoration, and it is the same argument as [Listening]
 *
 * **This is the first thing in the product that watches while not being used.**
 * A thing that watches you and does not say it is watching you is the whole of
 * what people are afraid of, so while this runs there is a standing, silent
 * notice saying so, and tapping it lands on the screen that turns it off.
 *
 * As with the recorder, the notice is **not guaranteed to be seen**: from
 * Android 13 a foreground service runs perfectly well without
 * `POST_NOTIFICATIONS` and its notice is simply not posted. [Catching] asks for
 * that permission alongside the photo library for exactly this reason, and the
 * settings row says plainly when it was refused.
 *
 * ## `specialUse`, and why it is the honest type
 *
 * Android 14 requires every foreground service to declare a type, and none of
 * the ordinary ones is true here: nothing is syncing, playing, locating or
 * recording. `specialUse` is the one that says *this does something the list
 * does not cover*, and it carries a written justification in the manifest that
 * a Play reviewer reads. That is the correct trade — a service claiming
 * `dataSync` to avoid the question would be a lie told to a reviewer.
 */
class Noticing : Service() {

    companion object {
        /** The standing notice: this app is watching. */
        private const val WATCHING = "watching-screenshots"

        /** One offer, per screenshot. */
        private const val OFFERS = "caught"

        private const val NOTICE = 4_804

        /**
         * Where offer notification ids start.
         *
         * Distinct per screenshot, so two taken quickly are two offers rather
         * than one replacing the other — a reader who shot two pages of a
         * question and was offered only the second would think the first had
         * been swallowed.
         */
        private const val FIRST_OFFER = 4_810

        /**
         * How recently a file must have appeared to be worth offering.
         *
         * `MediaStore` notifies on any change to the collection, including ones
         * this app caused nothing to happen to, and the first callback after
         * registering reports the state rather than an event. Without a window,
         * turning this on would offer whatever screenshot happened to be newest
         * — possibly from last March.
         */
        private const val FRESH_SECONDS = 60L

        fun begin(context: Context) {
            context.startForegroundService(Intent(context, Noticing::class.java))
        }

        fun end(context: Context) {
            context.stopService(Intent(context, Noticing::class.java))
        }
    }

    private var observer: ContentObserver? = null

    /**
     * The newest id seen, so one `MediaStore` change does not produce several
     * offers for the same file.
     *
     * **In memory only.** Persisting it would mean keeping a record of
     * screenshots the reader never accepted, which is the one thing this
     * feature promises does not happen.
     */
    private var lastSeen: Long = 0

    private var nextOffer = FIRST_OFFER

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (observer != null) return START_NOT_STICKY

        channels()
        startForeground(
            NOTICE,
            standing(),
            ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
        )

        // The newest id *now*, so the first callback — which arrives for the
        // state rather than for an event — has nothing new to report.
        lastSeen = newestId() ?: 0

        val watcher = object : ContentObserver(Handler(Looper.getMainLooper())) {
            override fun onChange(selfChange: Boolean, uri: Uri?) {
                super.onChange(selfChange, uri)
                look()
            }
        }
        contentResolver.registerContentObserver(
            MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
            // Descendants too: the notification carries the row's own uri, not
            // the collection's, on most versions.
            true,
            watcher,
        )
        observer = watcher

        // Not sticky. If the system kills this, the reader's grant is still in
        // the log and the watcher starts again the next time they open the app
        // — restarting it from here would put a notice on screen for a process
        // that has no idea whether it is still wanted.
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        observer?.let(contentResolver::unregisterContentObserver)
        observer = null
        super.onDestroy()
    }

    // ---- noticing ----

    /** The newest image, if it is a screenshot and it is new since last look. */
    private fun look() {
        val row = newest() ?: return
        if (row.id <= lastSeen) return
        lastSeen = row.id

        // A screenshot, by where the phone put it. Manufacturers disagree about
        // the folder's name — `Pictures/Screenshots`, `DCIM/Screenshots` — and
        // agree about the word, so the word is what is matched.
        if (!row.path.contains("screenshot", ignoreCase = true)) return

        val age = System.currentTimeMillis() / 1000 - row.addedSeconds
        if (age > FRESH_SECONDS) return

        offer(row.id)
    }

    private data class Shot(val id: Long, val path: String, val addedSeconds: Long)

    private fun newestId(): Long? = newest()?.id

    /**
     * The newest image row, or null.
     *
     * **`LIMIT` goes in the query arguments, never in the sort order.** From
     * Android 11 `MediaProvider` parses the `sortOrder` string and rejects any
     * SQL token in it, so the older `"$_ID DESC LIMIT 1"` spelling throws
     * `IllegalArgumentException: Invalid token LIMIT` on **every** device this
     * app supports — `minSdk` is 33. It threw here, on the main thread, inside
     * `onStartCommand`, and the `catch` below only named `SecurityException`,
     * so it killed the process a second after launch every time the reader had
     * allowed screenshot catching. The emulator never saw it: the watcher only
     * starts when the log says it may.
     *
     * The bundle overload is the supported spelling and needs no version check
     * at this `minSdk`.
     */
    private fun newest(): Shot? {
        val columns = arrayOf(
            MediaStore.Images.Media._ID,
            MediaStore.Images.Media.RELATIVE_PATH,
            MediaStore.Images.Media.DATE_ADDED,
        )
        val newestFirst = Bundle().apply {
            putStringArray(
                ContentResolver.QUERY_ARG_SORT_COLUMNS,
                arrayOf(MediaStore.Images.Media._ID),
            )
            putInt(
                ContentResolver.QUERY_ARG_SORT_DIRECTION,
                ContentResolver.QUERY_SORT_DIRECTION_DESCENDING,
            )
            putInt(ContentResolver.QUERY_ARG_LIMIT, 1)
        }
        return try {
            contentResolver.query(
                MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                columns,
                newestFirst,
                null,
            )?.use { rows ->
                if (!rows.moveToFirst()) return null
                Shot(
                    id = rows.getLong(0),
                    path = rows.getString(1) ?: "",
                    addedSeconds = rows.getLong(2),
                )
            }
        } catch (denied: SecurityException) {
            // The permission was revoked in settings while this was running.
            // Nothing to report and nothing to fix from here: the next `look`
            // in the app re-reads it and the row says the phone is refusing.
            null
        } catch (rejected: IllegalArgumentException) {
            // A provider that will not answer this query is a feature that does
            // not work, and **never** a reason to take the app down with it.
            // This watcher runs beside the reader rather than for them: it has
            // no screen to fail on and nothing it reports is worth a crash.
            null
        }
    }

    // ---- offering ----

    /**
     * One notification, one action, and **the action is an ordinary share**.
     *
     * *Keep* launches [MainActivity] with `ACTION_SEND` and the image's uri —
     * byte for byte the intent the system's own share sheet sends. So a caught
     * screenshot rejoins the path every shared one has always taken, through
     * `constellation/shot` and the review sheet the reader already knows. There
     * is no second pipeline for a screenshot to become a capture, and nothing
     * in `shot.dart` had to learn this feature exists (ADR-0080 section 5).
     */
    private fun offer(id: Long) {
        val image = ContentUris.withAppendedId(
            MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
            id,
        )

        val keep = Intent(this, MainActivity::class.java)
            .setAction(Intent.ACTION_SEND)
            .setType("image/*")
            .putExtra(Intent.EXTRA_STREAM, image)
            .setFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)

        val notice = Notification.Builder(this, OFFERS)
            .setContentTitle("Keep this screenshot?")
            // Says where it stops, because the thing people fear about an app
            // that notices screenshots is the half it does not do.
            .setContentText("Nothing is read or kept unless you say so.")
            .setSmallIcon(R.drawable.ic_write)
            .setContentIntent(
                PendingIntent.getActivity(
                    this,
                    id.toInt(),
                    keep,
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                ),
            )
            // **Cancelled on tap, and swipeable otherwise.** Ignoring an offer
            // has to be as cheap as accepting it, or this becomes a thing to
            // dismiss forty times a day.
            .setAutoCancel(true)
            .setShowWhen(true)
            .build()

        getSystemService(NotificationManager::class.java)?.notify(nextOffer++, notice)
    }

    // ---- the notices themselves ----

    private fun standing(): Notification {
        val open = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java)
                .setFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE,
        )

        return Notification.Builder(this, WATCHING)
            .setContentTitle("Watching for screenshots")
            .setContentText("Tap to stop. Nothing is read until you keep it.")
            .setSmallIcon(R.drawable.ic_write)
            .setContentIntent(open)
            .setOngoing(true)
            // No chronometer and no clock. How long this has been watching is
            // not a number anybody needs and it reads like a session timer.
            .setShowWhen(false)
            .build()
    }

    private fun channels() {
        val notifications = getSystemService(NotificationManager::class.java) ?: return

        if (notifications.getNotificationChannel(WATCHING) == null) {
            notifications.createNotificationChannel(
                NotificationChannel(
                    WATCHING,
                    "Watching for screenshots",
                    // Low: it must be visible and it must never make a sound.
                    NotificationManager.IMPORTANCE_LOW,
                ).apply {
                    description = "Shown the whole time this app is watching for screenshots."
                    setShowBadge(false)
                },
            )
        }

        if (notifications.getNotificationChannel(OFFERS) == null) {
            notifications.createNotificationChannel(
                NotificationChannel(
                    OFFERS,
                    "Offers to keep a screenshot",
                    // Default rather than low: this one is the feature, it is
                    // answered within seconds or not at all, and a silent offer
                    // in a drawer nobody opens is a feature that does nothing.
                    NotificationManager.IMPORTANCE_DEFAULT,
                ).apply {
                    description = "One offer per screenshot, gone when you swipe it away."
                    setShowBadge(false)
                    // **Separate from the standing notice on purpose.** A
                    // reader who finds the offers too frequent can silence the
                    // offers in Android's own settings without silencing the
                    // notice that says this app is watching at all.
                    enableVibration(false)
                },
            )
        }
    }
}
