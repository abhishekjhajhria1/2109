package com.constellation.constellation

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.drawable.Icon
import android.view.View
import android.widget.RemoteViews
import java.io.File
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * The home screen (`constellation/glance`).
 *
 * The smallest surface this product has, and the only one a person sees
 * **without deciding to**. That is what makes it the strictest: a home screen
 * is looked at forty times a day, and anything on it that grows, counts down
 * or can be fallen behind on is forty chances a day to feel bad about
 * something. What may appear here is settled in `glance.dart` and the table
 * there is the specification.
 *
 * ## Two halves, and they never run at the same time
 *
 * 1. **[write]** — the app, while it is open, hands over what is true and asks
 *    for a redraw.
 * 2. **[Widget.onUpdate]** — the launcher, at its own pace and long after the
 *    app has died, draws whatever was last handed over.
 *
 * There is no third half. This class never asks the core anything, because a
 * widget update is not allowed to take 200 ms and replaying an op log is not
 * something to do on the launcher's thread. What it draws is a copy, and the
 * copy says when it was made.
 *
 * ## Why it does not use the app's own typeface
 *
 * `RemoteViews` can only name a font that exists as an Android font resource,
 * and this app's faces are Flutter assets — variable TTFs, several megabytes,
 * shipped once. Copying static instances of them into `res/font/` to style a
 * widget would ship the same outlines twice for four lines of text.
 *
 * So the widget uses the system's own face and carries the design in the two
 * things it can: the graphite ground and the one temperature accent. A widget
 * that looks like the operating system it sits on is also simply correct.
 */
class Glance {

    companion object {
        internal const val STORE = "constellation.glance"

        private const val HEADLINE = "headline"
        private const val DUE = "due"
        private const val MINUTES = "minutes"
        private const val WAITING = "waiting"
        private const val AT = "at"

        /** The next thing to press (M21): its title, when, and a task's id. */
        internal const val NEXT_TITLE = "next_title"
        internal const val NEXT_AT = "next_at"
        internal const val NEXT_TASK = "next_task"

        /** The task ticked from the widget, until the app hands a new copy. */
        internal const val TICKED = "ticked"

        /**
         * How old a copy may be before the widget stops repeating it.
         *
         * A day. Reviews come due overnight and captures are triaged in the
         * morning, so yesterday's numbers are not merely stale, they are
         * **wrong** — and nobody re-checks a widget. Past this the widget shows
         * its name and nothing else, which is honest and takes no space.
         */
        private const val STALE_MS = 24L * 60 * 60 * 1000

        /** When the Sky widget's pictures were painted. */
        internal const val SKY_AT = "sky.at"

        /**
         * How old a sky may be before the widget stops showing it.
         *
         * A week, not a day: a sky carries no number to be wrong, and stars
         * cool over days rather than overnight. But a reader who has not opened
         * the app for a week has stars that have faded since, and a picture
         * still showing them lit would be describing somebody who is not there.
         */
        internal const val SKY_STALE_MS = 7L * 24 * 60 * 60 * 1000

        /** The two pictures, one per theme, in the app's private files. */
        internal fun skyFile(context: Context, night: Boolean): File =
            File(context.filesDir, if (night) "glance/sky-dark.png" else "glance/sky-light.png")
    }

    fun handle(context: Context, call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "show" -> {
                write(
                    context,
                    headline = call.argument<String>(HEADLINE) ?: "",
                    due = call.argument<Int>(DUE) ?: 0,
                    minutes = call.argument<Int>(MINUTES) ?: 0,
                    waiting = call.argument<Int>(WAITING) ?: 0,
                    at = (call.argument<Number>(AT) ?: 0L).toLong(),
                    nextTitle = call.argument<String>(NEXT_TITLE) ?: "",
                    nextAt = (call.argument<Number>(NEXT_AT) ?: 0L).toLong(),
                    nextTask = call.argument<String>(NEXT_TASK) ?: "",
                )
                result.success(true)
            }

            // The calendar widget's copy (ADR-0146): the core's answer,
            // whole, kept and drawn.
            "calendar" -> {
                CalendarGlance.write(
                    context,
                    call.argument<String>("json") ?: "",
                    (call.argument<Number>(AT) ?: 0L).toLong(),
                )
                result.success(true)
            }

            // Put the Today widget on the home screen from Settings (M21):
            // the launcher's own dialog asks, and places it on a yes. False
            // where the launcher cannot be asked, and the row says so.
            "pin" -> {
                val manager = AppWidgetManager.getInstance(context)
                val can = manager.isRequestPinAppWidgetSupported
                if (can) manager.requestPinAppWidget(ComponentName(context, Widget::class.java), null, null)
                result.success(can)
            }

            // Whether a Today widget is on the home screen already.
            "placed" -> result.success(
                AppWidgetManager.getInstance(context)
                    .getAppWidgetIds(ComponentName(context, Widget::class.java))
                    .isNotEmpty(),
            )

            // Whether anybody has placed a Sky widget. Asked before the app
            // paints two pictures, so a reader who never placed one never pays
            // for them.
            "wantsSky" -> result.success(
                AppWidgetManager.getInstance(context)
                    .getAppWidgetIds(ComponentName(context, Sky::class.java))
                    .isNotEmpty(),
            )

            "sky" -> {
                val light = call.argument<ByteArray>("light")
                val dark = call.argument<ByteArray>("dark")
                if (light == null || dark == null) {
                    result.error("no-sky", "both pictures are needed", null)
                    return
                }
                writeSky(context, light, dark, (call.argument<Number>(AT) ?: 0L).toLong())
                result.success(true)
            }

            else -> result.notImplemented()
        }
    }

    /** Keeps the two pictures, then redraws every placed Sky widget. */
    private fun writeSky(context: Context, light: ByteArray, dark: ByteArray, at: Long) {
        skyFile(context, night = false).apply { parentFile?.mkdirs() }.writeBytes(light)
        skyFile(context, night = true).writeBytes(dark)
        context.getSharedPreferences(STORE, Context.MODE_PRIVATE).edit()
            .putLong(SKY_AT, at)
            .apply()

        val manager = AppWidgetManager.getInstance(context)
        for (id in manager.getAppWidgetIds(ComponentName(context, Sky::class.java))) {
            drawSky(context, manager, id)
        }
    }

    /** Keeps the copy, then asks every placed widget to redraw itself. */
    private fun write(
        context: Context,
        headline: String,
        due: Int,
        minutes: Int,
        waiting: Int,
        at: Long,
        nextTitle: String,
        nextAt: Long,
        nextTask: String,
    ) {
        context.getSharedPreferences(STORE, Context.MODE_PRIVATE).edit()
            .putString(HEADLINE, headline)
            .putInt(DUE, due)
            .putInt(MINUTES, minutes)
            .putInt(WAITING, waiting)
            .putLong(AT, at)
            .putString(NEXT_TITLE, nextTitle)
            .putLong(NEXT_AT, nextAt)
            .putString(NEXT_TASK, nextTask)
            // A new copy from the app knows whether the tick reached the
            // core; the widget's own mark is no longer needed.
            .remove(TICKED)
            .apply()

        val manager = AppWidgetManager.getInstance(context)
        val placed = manager.getAppWidgetIds(ComponentName(context, Widget::class.java))
        // Nobody has placed one. Nothing to do, and not an error: most readers
        // never will.
        if (placed.isEmpty()) return
        for (id in placed) draw(context, manager, id)
    }

    /**
     * The launcher's own redraw, and the app's, are the same three paragraphs.
     */
    class Widget : AppWidgetProvider() {
        override fun onUpdate(
            context: Context,
            manager: AppWidgetManager,
            ids: IntArray,
        ) {
            // The launcher calls this in the app's process. A widget that
            // cannot draw keeps its last picture; a throw here would take the
            // whole app down from somebody's home screen (ADR-0084).
            for (id in ids) {
                try {
                    draw(context, manager, id)
                } catch (thrown: Throwable) {
                    android.util.Log.e("11x", "widget $id was not redrawn", thrown)
                }
            }
        }
    }

    /** The Sky widget: the reader's own sky, drawn from the pictures the app left. */
    class Sky : AppWidgetProvider() {
        override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
            for (id in ids) {
                try {
                    drawSky(context, manager, id)
                } catch (thrown: Throwable) {
                    android.util.Log.e("11x", "sky widget $id was not redrawn", thrown)
                }
            }
        }
    }

    /**
     * *Done* on the widget's next task (M21): kept in the [Inbox] for the
     * core to record with the tap's own time on the next open (ADR-0123), and
     * the widget redrawn at once to say so. Nothing else is done here - the
     * core writes every op (rule 3).
     */
    class Tick : android.content.BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            val task = intent.getStringExtra(NEXT_TASK) ?: return
            val held = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
            // A tap on a copy that has since moved on ticks nothing.
            if (held.getString(NEXT_TASK, "") != task || held.getString(TICKED, "") == task) return
            Inbox.add(
                context,
                org.json.JSONObject()
                    .put("kind", "task_done")
                    .put("task", task)
                    .put("at_ms", System.currentTimeMillis())
                    .put("later_ms", 0L)
                    .toString(),
            )
            held.edit().putString(TICKED, task).apply()
            val manager = AppWidgetManager.getInstance(context)
            for (id in manager.getAppWidgetIds(ComponentName(context, Widget::class.java))) {
                draw(context, manager, id)
            }
        }
    }

    /** The Say widget: one key, opening the app straight into speaking. */
    class Say : AppWidgetProvider() {
        override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
            for (id in ids) {
                try {
                    val views = RemoteViews(context.packageName, R.layout.glance_say)
                    views.setOnClickPendingIntent(android.R.id.background, opening(context, "SAY", 5))
                    manager.updateAppWidget(id, views)
                } catch (thrown: Throwable) {
                    android.util.Log.e("11x", "say widget $id was not drawn", thrown)
                }
            }
        }
    }
}

/**
 * One Sky widget, from the two pictures the app left.
 *
 * **Both themes travel in one set of views** (`setIcon` with a day and a night
 * icon, Android 12 and up), so when the phone switches to dark at sunset the
 * launcher swaps the picture itself - the app is usually not running to repaint
 * it, and a light sky on a dark home screen is a lamp left on.
 *
 * **Sampled down and stored as RGB_565 before it crosses to the launcher.**
 * A widget's views travel in a binder transaction, and binder refuses anything
 * over about a megabyte: two full-size ARGB pictures are well past it, and the
 * failure is a widget that silently never updates. The picture has no
 * transparency - the app paints its own ground - so 565 loses nothing a phone
 * screen shows at this size.
 */
private fun drawSky(context: Context, manager: AppWidgetManager, id: Int) {
    val views = RemoteViews(context.packageName, R.layout.glance_sky)
    val held = context.getSharedPreferences(Glance.STORE, Context.MODE_PRIVATE)
    val at = held.getLong(Glance.SKY_AT, 0L)
    val fresh = at > 0 && System.currentTimeMillis() - at < Glance.SKY_STALE_MS

    val light = if (fresh) sampled(Glance.skyFile(context, night = false)) else null
    val dark = if (fresh) sampled(Glance.skyFile(context, night = true)) else null

    if (light != null && dark != null) {
        views.setIcon(
            R.id.glance_sky_image,
            "setImageIcon",
            Icon.createWithBitmap(light),
            Icon.createWithBitmap(dark),
        )
        views.setViewVisibility(R.id.glance_sky_image, View.VISIBLE)
        views.setViewVisibility(R.id.glance_sky_empty, View.GONE)
    } else {
        views.setViewVisibility(R.id.glance_sky_image, View.GONE)
        views.setViewVisibility(R.id.glance_sky_empty, View.VISIBLE)
    }

    // A picture of the map, tapped, lands on the map (the `map` opening).
    views.setOnClickPendingIntent(android.R.id.background, opening(context, "MAP", 4))
    manager.updateAppWidget(id, views)
}

/** A picture at most 540 pixels wide, in RGB_565, or null if there is none. */
private fun sampled(file: File): Bitmap? {
    if (!file.exists()) return null
    val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
    BitmapFactory.decodeFile(file.path, bounds)
    if (bounds.outWidth <= 0) return null
    var sample = 1
    while (bounds.outWidth / (sample * 2) >= 540) sample *= 2
    return BitmapFactory.decodeFile(
        file.path,
        BitmapFactory.Options().apply {
            inSampleSize = sample
            inPreferredConfig = Bitmap.Config.RGB_565
        },
    )
}

/** A tap that opens the app, doing [what] — or nothing in particular. */
private fun opening(context: Context, what: String?, request: Int): PendingIntent {
    val intent = Intent(context, MainActivity::class.java).apply {
        if (what != null) action = "com.constellation.constellation.$what"
        // The same flags a launcher icon uses, so a tap lands on the app that
        // is already running rather than on a second copy of it.
        flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
    }
    return PendingIntent.getActivity(
        context,
        request,
        intent,
        // IMMUTABLE is required from Android 12 and is what we want anyway:
        // nothing outside this app may rewrite where one of these goes.
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
}

/**
 * One widget, drawn from the last copy the app left.
 *
 * A free function because both halves call it and neither owns it: the app
 * holds a `Glance`, the launcher constructs a `Glance.Widget`, and they are
 * never alive at the same time.
 */
private fun draw(context: Context, manager: AppWidgetManager, id: Int) {
    val held = context.getSharedPreferences("constellation.glance", Context.MODE_PRIVATE)
    val at = held.getLong("at", 0L)
    val fresh = at > 0 && System.currentTimeMillis() - at < 24L * 60 * 60 * 1000

    val views = RemoteViews(context.packageName, R.layout.glance)

    if (fresh) {
        val due = held.getInt("due", 0)
        val minutes = held.getInt("minutes", 0)
        val waiting = held.getInt("waiting", 0)

        views.setTextViewText(R.id.glance_headline, held.getString("headline", "") ?: "")
        views.setViewVisibility(R.id.glance_headline, android.view.View.VISIBLE)

        // Two facts at most, joined by a middle dot. Both are sizes of work,
        // and neither is a score: "12 cards" is what there is to do, and the
        // number goes *down* as it is done.
        val parts = buildList {
            if (due > 0) add(if (due == 1) "1 card" else "$due cards")
            if (minutes > 0) add("$minutes min")
            if (due == 0 && waiting > 0) {
                add(if (waiting == 1) "1 waiting" else "$waiting waiting")
            }
        }
        views.setTextViewText(R.id.glance_detail, parts.joinToString("  ·  "))
        views.setViewVisibility(
            R.id.glance_detail,
            if (parts.isEmpty()) android.view.View.GONE else android.view.View.VISIBLE,
        )
    } else {
        // Stale, or never filled. The name and the three ways in, which are
        // all true regardless of when the app last ran.
        views.setTextViewText(R.id.glance_headline, context.getString(R.string.app_name))
        views.setViewVisibility(R.id.glance_detail, android.view.View.GONE)
    }

    // **What to press next** (M21), by the title Today's Next card shows: a
    // task can be ticked from here; a topic or a practice opens the app.
    // Not drawn from a stale copy, and not once its time has passed and gone.
    val nextTitle = held.getString(Glance.NEXT_TITLE, "") ?: ""
    val nextAt = held.getLong(Glance.NEXT_AT, 0L)
    val nextTask = held.getString(Glance.NEXT_TASK, "") ?: ""
    val ticked = nextTask.isNotEmpty() && held.getString(Glance.TICKED, "") == nextTask
    if (fresh && nextTitle.isNotEmpty()) {
        val clock = if (nextAt > System.currentTimeMillis()) {
            android.text.format.DateFormat.getTimeFormat(context).format(java.util.Date(nextAt))
        } else {
            context.getString(R.string.glance_now)
        }
        views.setTextViewText(
            R.id.glance_next_text,
            if (ticked) context.getString(R.string.glance_ticked, nextTitle)
            else context.getString(R.string.glance_next, clock, nextTitle),
        )
        views.setViewVisibility(R.id.glance_next, android.view.View.VISIBLE)
        // Two cells tall holds the sentence, the next thing and the three
        // keys only if the sentence gives up its third line.
        views.setInt(R.id.glance_headline, "setMaxLines", 2)
        if (nextTask.isNotEmpty() && !ticked) {
            val tick = Intent(context, Glance.Tick::class.java).putExtra(Glance.NEXT_TASK, nextTask)
            views.setOnClickPendingIntent(
                R.id.glance_tick,
                PendingIntent.getBroadcast(
                    context,
                    6,
                    tick,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )
            views.setViewVisibility(R.id.glance_tick, android.view.View.VISIBLE)
        } else {
            views.setViewVisibility(R.id.glance_tick, android.view.View.GONE)
        }
        views.setOnClickPendingIntent(R.id.glance_next_text, opening(context, null, 7))
    } else {
        views.setViewVisibility(R.id.glance_next, android.view.View.GONE)
        views.setInt(R.id.glance_headline, "setMaxLines", 3)
    }

    views.setOnClickPendingIntent(R.id.glance_body, opening(context, null, 0))
    views.setOnClickPendingIntent(R.id.glance_say, opening(context, "SAY", 1))
    views.setOnClickPendingIntent(R.id.glance_room, opening(context, "ROOM", 2))
    views.setOnClickPendingIntent(R.id.glance_write, opening(context, "WRITE", 3))

    manager.updateAppWidget(id, views)
}
