package com.constellation.constellation

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.provider.CalendarContract
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * A date found in a note, handed to the reader's own calendar; a place found
 * beside it, handed to their own map (ADR-0111); a kept page, handed to their
 * own browser (ADR-0115).
 *
 * The edge half, and the smallest one this app has. **It reads nothing and
 * writes nothing.** The core found the date, worded the entry and worked out
 * when it begins and ends; this fills in the calendar app's own *new event*
 * screen with that, and the reader saves it there or does not.
 *
 * ## Why no permission
 *
 * `ACTION_INSERT` on the events URI opens the calendar app's editor and needs
 * no calendar permission at all - the app that writes the event is the
 * calendar, at the reader's tap. Reading the calendar is a different power,
 * ADR-0108's `CalendarAllowed`, and nothing here asks for it. A `geo:` search
 * opens the map app on a name; no location is read, and Nogging learns nothing
 * about where anyone is. A page is opened only if it is a web address: a kept
 * link is the reader's, but `intent:` and `file:` are not pages.
 *
 * ## Answers
 *
 * `true` when an app took it, `false` when none would - a phone with no
 * calendar app is real, and the Dart side says so rather than pretending.
 */
class Appointments(private val activity: Activity) {

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "insert" -> {
                val begins = call.argument<Number>("begins")?.toLong()
                val ends = call.argument<Number>("ends")?.toLong()
                val title = call.argument<String>("title")
                if (begins == null || ends == null || title.isNullOrBlank()) {
                    result.error("bad-args", "an event needs a title, a start and an end", null)
                    return
                }
                val event = Intent(Intent.ACTION_INSERT)
                    .setData(CalendarContract.Events.CONTENT_URI)
                    .putExtra(CalendarContract.Events.TITLE, title)
                    .putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, begins)
                    .putExtra(CalendarContract.EXTRA_EVENT_END_TIME, ends)
                    .putExtra(
                        CalendarContract.EXTRA_EVENT_ALL_DAY,
                        call.argument<Boolean>("allDay") == true,
                    )
                call.argument<String>("place")?.takeIf { it.isNotBlank() }?.let {
                    event.putExtra(CalendarContract.Events.EVENT_LOCATION, it)
                }
                call.argument<String>("about")?.takeIf { it.isNotBlank() }?.let {
                    event.putExtra(CalendarContract.Events.DESCRIPTION, it)
                }
                result.success(open(event))
            }

            "map" -> {
                val place = call.argument<String>("place")
                if (place.isNullOrBlank()) {
                    result.error("bad-args", "a place needs a name", null)
                    return
                }
                result.success(open(Intent(Intent.ACTION_VIEW, Uri.parse("geo:0,0?q=${Uri.encode(place)}"))))
            }

            "page" -> {
                val address = call.argument<String>("url")
                val uri = address?.let { Uri.parse(it) }
                if (uri == null || (uri.scheme != "http" && uri.scheme != "https")) {
                    result.error("bad-args", "a page needs an http or https address", null)
                    return
                }
                result.success(
                    open(Intent(Intent.ACTION_VIEW, uri).addCategory(Intent.CATEGORY_BROWSABLE)),
                )
            }

            else -> result.notImplemented()
        }
    }

    /**
     * Started rather than resolved first: `resolveActivity` answers null on
     * Android 11 and up for an app the `<queries>` block does not name, and a
     * calendar the phone really has is worth more than that check.
     */
    private fun open(intent: Intent): Boolean = try {
        activity.startActivity(intent)
        true
    } catch (_: ActivityNotFoundException) {
        false
    }
}
