package com.constellation.constellation

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.pm.PackageManager
import android.content.Intent
import android.net.Uri
import android.provider.AlarmClock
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
 * opens the map app on a name; no location is read, and Saekhi learns nothing
 * about where anyone is. A page is opened only if it is a web address: a kept
 * link is the reader's, but `intent:` and `file:` are not pages.
 *
 * ## Answers
 *
 * `true` when an app took it, `false` when none would - a phone with no
 * calendar app is real, and the Dart side says so rather than pretending.
 */
class Appointments(private val activity: Activity) {

    /** The answer waiting on the calendar permission dialog. */
    private var asking: MethodChannel.Result? = null

    /**
     * The calendar permission's answer (ADR-0146), from the activity.
     */
    fun onPermission(requestCode: Int, results: IntArray) {
        if (requestCode != CALENDAR_PERMISSION) return
        val answer = asking ?: return
        asking = null
        answer.success(results.firstOrNull() == PackageManager.PERMISSION_GRANTED)
    }

    private fun mayRead(): Boolean =
        activity.checkSelfPermission(Manifest.permission.READ_CALENDAR) ==
            PackageManager.PERMISSION_GRANTED

    /**
     * When the reader is busy from [from] to [to] (ADR-0146): **the start and
     * end of each busy event**, and its title only when [titles] is true -
     * which the Dart side passes only while the core says the reader allowed
     * meeting names as well as the calendar (ADR-0192). Without it the
     * projection names no title, so none is read into this process; it never
     * names a place, description or attendee. The title is handed to the core
     * as it is and cleaned there; nothing here keeps it.
     *
     * All-day events are left out (a birthday is not a busy hour), and so are
     * events marked free and calendars the reader hid in their calendar app.
     */
    private fun busy(from: Long, to: Long, titles: Boolean): List<Map<String, Any>> {
        if (!mayRead()) return emptyList()
        val uri = CalendarContract.Instances.CONTENT_URI.buildUpon().also {
            android.content.ContentUris.appendId(it, from)
            android.content.ContentUris.appendId(it, to)
        }.build()
        val columns = listOfNotNull(
            CalendarContract.Instances.BEGIN,
            CalendarContract.Instances.END,
            CalendarContract.Instances.ALL_DAY,
            CalendarContract.Instances.AVAILABILITY,
            if (titles) CalendarContract.Instances.TITLE else null,
        ).toTypedArray()
        val visible = "${CalendarContract.Instances.VISIBLE} = 1"
        val out = mutableListOf<Map<String, Any>>()
        try {
            activity.contentResolver.query(uri, columns, visible, null, null)?.use { c ->
                while (c.moveToNext() && out.size < 300) {
                    val begin = c.getLong(0)
                    val end = c.getLong(1)
                    val allDay = c.getInt(2) == 1
                    val free = c.getInt(3) == CalendarContract.Instances.AVAILABILITY_FREE
                    if (allDay || free || end <= begin) continue
                    val title = if (titles) c.getString(4)?.take(MOST_TITLE) else null
                    out.add(
                        if (title.isNullOrBlank()) {
                            mapOf("from_ms" to begin, "to_ms" to end)
                        } else {
                            mapOf("from_ms" to begin, "to_ms" to end, "title" to title)
                        },
                    )
                }
            }
        } catch (_: SecurityException) {
            return emptyList()
        }
        return out
    }

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            // ADR-0146: whether the phone lets the calendar be read at all.
            "mayRead" -> result.success(mayRead())

            "askRead" -> {
                if (mayRead()) {
                    result.success(true)
                    return
                }
                asking?.success(false)
                asking = result
                activity.requestPermissions(arrayOf(Manifest.permission.READ_CALENDAR), CALENDAR_PERMISSION)
            }

            "busy" -> {
                val from = call.argument<Number>("from")?.toLong() ?: 0L
                val to = call.argument<Number>("to")?.toLong() ?: 0L
                val titles = call.argument<Boolean>("titles") == true
                result.success(
                    if (to > from) busy(from, to, titles) else emptyList<Map<String, Any>>(),
                )
            }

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

            "dial" -> {
                // Only digits and a leading plus reach the dialler (ADR-0151):
                // the core made the number, and nothing else rides in a tel:.
                val number = call.argument<String>("number")
                if (number.isNullOrBlank() || !Regex("^\\+?[0-9]{6,15}$").matches(number)) {
                    result.error("bad-args", "a number to dial is digits", null)
                    return
                }
                result.success(open(Intent(Intent.ACTION_DIAL, Uri.parse("tel:$number"))))
            }

            // The phone's own clock (ADR-0186). The clock app sets it; Saekhi
            // keeps nothing. SKIP_UI is a request: a clock may still show its
            // screen, and that is fine - the reader sees what was set.
            "alarm" -> {
                val hour = call.argument<Int>("hour")
                val minute = call.argument<Int>("minute")
                if (hour == null || minute == null || hour !in 0..23 || minute !in 0..59) {
                    result.error("bad-args", "an alarm needs an hour and a minute", null)
                    return
                }
                val alarm = Intent(AlarmClock.ACTION_SET_ALARM)
                    .putExtra(AlarmClock.EXTRA_HOUR, hour)
                    .putExtra(AlarmClock.EXTRA_MINUTES, minute)
                    .putExtra(AlarmClock.EXTRA_SKIP_UI, true)
                call.argument<String>("label")?.takeIf { it.isNotBlank() }?.let {
                    alarm.putExtra(AlarmClock.EXTRA_MESSAGE, it)
                }
                result.success(open(alarm))
            }

            "timer" -> {
                val seconds = call.argument<Int>("seconds")
                if (seconds == null || seconds !in 1..86_400) {
                    result.error("bad-args", "a timer needs its length in seconds", null)
                    return
                }
                val timer = Intent(AlarmClock.ACTION_SET_TIMER)
                    .putExtra(AlarmClock.EXTRA_LENGTH, seconds)
                    .putExtra(AlarmClock.EXTRA_SKIP_UI, true)
                call.argument<String>("label")?.takeIf { it.isNotBlank() }?.let {
                    timer.putExtra(AlarmClock.EXTRA_MESSAGE, it)
                }
                result.success(open(timer))
            }

            "write" -> {
                val address = call.argument<String>("address")
                if (address.isNullOrBlank() || address.contains('?') || !address.contains('@')) {
                    result.error("bad-args", "an email address is needed", null)
                    return
                }
                result.success(
                    open(Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:${Uri.encode(address, "@.+-_")}"))),
                )
            }

            // ADR-0157: a job's draft, handed to the reader's email app
            // with its subject and words; nothing is sent until they press
            // send there. The address is set only when the core had one.
            "draft" -> {
                val subject = call.argument<String>("subject").orEmpty()
                val body = call.argument<String>("body").orEmpty()
                if (body.isBlank()) {
                    result.error("bad-args", "a draft needs words", null)
                    return
                }
                val address = call.argument<String>("address")
                    ?.takeIf { it.contains('@') && !it.contains('?') }
                val to = address?.let { Uri.encode(it, "@.+-_") }.orEmpty()
                val mail = Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:$to"))
                    .putExtra(Intent.EXTRA_SUBJECT, subject)
                    .putExtra(Intent.EXTRA_TEXT, body)
                result.success(open(mail))
            }

            // ADR-0157: words handed to the share sheet - a message's draft,
            // a reply to something shared in. The reader picks where it goes
            // and sends it there; Saekhi sends nothing itself.
            "send" -> {
                val text = call.argument<String>("text")
                if (text.isNullOrBlank()) {
                    result.error("bad-args", "nothing to send", null)
                    return
                }
                val send = Intent(Intent.ACTION_SEND)
                    .setType("text/plain")
                    .putExtra(Intent.EXTRA_TEXT, text)
                result.success(open(Intent.createChooser(send, null)))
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

/** The request code the calendar permission is asked with (ADR-0146). */
const val CALENDAR_PERMISSION = 4809

/**
 * The most of a title carried to the core: generous, so the core's own cut
 * (80 characters, after dropping what hides in text) decides what is shown,
 * and bounded, so a title of a megabyte never crosses the channel.
 */
private const val MOST_TITLE = 320
