package com.constellation.constellation

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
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
        private const val STORE = "constellation.glance"

        private const val HEADLINE = "headline"
        private const val DUE = "due"
        private const val MINUTES = "minutes"
        private const val WAITING = "waiting"
        private const val AT = "at"

        /**
         * How old a copy may be before the widget stops repeating it.
         *
         * A day. Reviews come due overnight and captures are triaged in the
         * morning, so yesterday's numbers are not merely stale, they are
         * **wrong** — and nobody re-checks a widget. Past this the widget shows
         * its name and nothing else, which is honest and takes no space.
         */
        private const val STALE_MS = 24L * 60 * 60 * 1000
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
                )
                result.success(true)
            }

            else -> result.notImplemented()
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
    ) {
        context.getSharedPreferences(STORE, Context.MODE_PRIVATE).edit()
            .putString(HEADLINE, headline)
            .putInt(DUE, due)
            .putInt(MINUTES, minutes)
            .putInt(WAITING, waiting)
            .putLong(AT, at)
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
            for (id in ids) draw(context, manager, id)
        }
    }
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

    views.setOnClickPendingIntent(R.id.glance_body, opening(context, null, 0))
    views.setOnClickPendingIntent(R.id.glance_say, opening(context, "SAY", 1))
    views.setOnClickPendingIntent(R.id.glance_room, opening(context, "ROOM", 2))
    views.setOnClickPendingIntent(R.id.glance_write, opening(context, "WRITE", 3))

    manager.updateAppWidget(id, views)
}
