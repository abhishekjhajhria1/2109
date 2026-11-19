package com.constellation.constellation

import android.Manifest
import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import com.google.android.gms.location.ActivityRecognition
import com.google.android.gms.location.SleepSegmentEvent
import com.google.android.gms.location.SleepSegmentRequest
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import org.json.JSONObject

/**
 * Sleep for a reader with no watch, sensed by the phone itself (ADR-0181,
 * plan M55).
 *
 * Google's Sleep API (Play services, Android 10 and up) tells an app, once a
 * day, when the phone thinks its owner slept - from the phone's motion and
 * light, with no stages and no watch. This file asks for those times, keeps
 * them, and hands them over as nights in the shape Health Connect's are
 * ([Rest]). **It decides nothing**: the core decides what a short night means.
 *
 * ## Only with both grants, and only kept here
 *
 * The app subscribes only while the log holds both `SignalAllowed { sleep }`
 * and `SignalAllowed { sleep_sensed }` (the core's answer, read by the app),
 * and only after Android's *Physical activity* permission, asked at the
 * reader's tap. The times are kept in `noBackupFilesDir` - never backed up,
 * never sent - for fourteen days, and are deleted the moment either grant is
 * withdrawn ([stop]).
 */
class SleepSensing(private val activity: Activity, private val channel: MethodChannel) {

    companion object {
        /** Anything unique; the framework only compares it back to us. */
        const val PERMISSION = 4815

        private const val DAYS = 14
        private const val DAY_MS = 86_400_000L

        /** The nights the phone was told, one JSON line each. */
        internal fun file(context: Context) = File(context.noBackupFilesDir, "sleep-sensed.jsonl")

        /** The same pending intent every time, so subscribing twice is one subscription. */
        internal fun pending(context: Context): PendingIntent = PendingIntent.getBroadcast(
            context,
            4816,
            Intent(context, SleepSensed::class.java),
            // Mutable, as the Sleep API requires: Play services fills in the
            // events. The intent is explicit, so nothing else can be aimed.
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE,
        )

        /** Keeps [events], dropping anything older than [DAYS]. Synchronised: two
         * deliveries never interleave a line. */
        @Synchronized
        internal fun keep(context: Context, events: List<SleepSegmentEvent>) {
            val now = System.currentTimeMillis()
            val kept = read(context).filter { it.first > now - DAYS * DAY_MS }.toMutableList()
            for (event in events) {
                if (event.status != SleepSegmentEvent.STATUS_SUCCESSFUL) continue
                val woke = event.endTimeMillis
                if (kept.none { it.first == woke }) {
                    kept.add(woke to ((event.endTimeMillis - event.startTimeMillis) / 60_000L).toInt())
                }
            }
            file(context).writeText(
                kept.sortedBy { it.first }.joinToString("") {
                    JSONObject().put("woke_ms", it.first).put("minutes", it.second).toString() + "\n"
                },
            )
        }

        private fun read(context: Context): List<Pair<Long, Int>> {
            val file = file(context)
            if (!file.exists()) return emptyList()
            return file.readLines().mapNotNull { line ->
                try {
                    val json = JSONObject(line)
                    json.getLong("woke_ms") to json.getInt("minutes")
                } catch (_: Exception) {
                    null // a torn line is skipped
                }
            }
        }
    }

    private fun granted(): Boolean =
        activity.checkSelfPermission(Manifest.permission.ACTIVITY_RECOGNITION) ==
            PackageManager.PERMISSION_GRANTED

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            // Whether Android's permission is there; the log's grant is the
            // core's to answer, not this file's.
            "granted" -> result.success(granted())

            // Asked at the reader's tap, never at launch. The answer comes
            // back through the channel as `permission`.
            "ask" -> {
                if (granted()) {
                    result.success(true)
                } else {
                    activity.requestPermissions(arrayOf(Manifest.permission.ACTIVITY_RECOGNITION), PERMISSION)
                    result.success(false)
                }
            }

            // Idempotent: the same pending intent replaces itself. Called on
            // every open while both grants stand, because a subscription does
            // not survive a restart of the phone.
            "start" -> {
                if (!granted()) {
                    result.success(false)
                    return
                }
                try {
                    ActivityRecognition.getClient(activity)
                        .requestSleepSegmentUpdates(
                            pending(activity),
                            SleepSegmentRequest(SleepSegmentRequest.SEGMENT_EVENTS_ONLY),
                        )
                        .addOnSuccessListener { result.success(true) }
                        .addOnFailureListener { result.success(false) }
                } catch (_: Throwable) {
                    // No Play services: nothing to subscribe to.
                    result.success(false)
                }
            }

            // Withdrawn: unsubscribe, and delete every night kept.
            "stop" -> {
                try {
                    ActivityRecognition.getClient(activity).removeSleepSegmentUpdates(pending(activity))
                } catch (_: Throwable) {
                }
                file(activity).delete()
                result.success(true)
            }

            "nights" -> result.success(
                read(activity).map { mapOf("woke_ms" to it.first, "minutes" to it.second) },
            )

            else -> result.notImplemented()
        }
    }

    /** The permission dialog's answer, routed from the activity. */
    fun onPermission(requestCode: Int) {
        if (requestCode != PERMISSION) return
        channel.invokeMethod("permission", granted())
    }
}

/**
 * The Sleep API's delivery (ADR-0181): the night the phone sensed, kept for
 * the app to hand the core on its next open. Runs without the app.
 */
class SleepSensed : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (!SleepSegmentEvent.hasEvents(intent)) return
        try {
            SleepSensing.keep(context, SleepSegmentEvent.extractEvents(intent))
        } catch (thrown: Throwable) {
            android.util.Log.e("11x", "a sensed night was not kept", thrown)
        }
    }
}
