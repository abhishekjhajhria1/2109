package com.constellation.constellation

import android.content.Context
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.SleepSessionRecord
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.time.Duration
import java.time.Instant
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * What the phone's health store knows about this reader's nights (ADR-0073).
 *
 * The edge half again: it reads sleep sessions and hands over instants and
 * minutes. **It decides nothing.** Whether those nights meant anything is
 * `brain_rested` in the Rust core, which compares them against the reader's own
 * reviews and answers `null` far more often than not.
 *
 * ## Nothing read here is stored
 *
 * Not by this file, and not by the core. Nights are a parameter, like the
 * clock: they are read, used to answer one question, and dropped. Health
 * Connect keeps the history and will answer again tomorrow, which is exactly
 * why the op log — permanent, exported, synced — must never hold a copy.
 *
 * ## Read, and only sleep
 *
 * One permission, `READ_SLEEP`, asked for at the moment a reader turns the
 * feature on and never at launch. No steps, no heart rate, no writing. The
 * reader can take it back in Health Connect itself, and this answers `false`
 * from then on without being told.
 */
class Rest(private val context: Context, private val channel: MethodChannel) {

    companion object {
        /** The one permission, named once. */
        val READ_SLEEP: String = HealthPermission.getReadPermission(SleepSessionRecord::class)

        /** How far back to look. Enough for the core's evidence gate, and no more. */
        private const val DAYS = 60L
    }

    private val work = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    /** Set by the activity, because only an activity can ask for a permission. */
    var ask: (() -> Unit)? = null

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            // Three answers, not two: a phone without Health Connect is a real
            // state, and so is one where it needs updating. A screen that drew
            // "not allowed" for a missing app would send somebody to a settings
            // page that does not exist.
            "available" -> result.success(
                when (HealthConnectClient.getSdkStatus(context)) {
                    HealthConnectClient.SDK_AVAILABLE -> "available"
                    HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED -> "needs-update"
                    else -> "absent"
                },
            )

            "granted" -> work.launch {
                result.success(runCatching { granted() }.getOrDefault(false))
            }

            "ask" -> {
                val asking = ask
                if (asking == null) {
                    result.error("no-activity", "there is no screen to ask from", null)
                } else {
                    asking()
                    result.success(null)
                }
            }

            "nights" -> work.launch { nights(result) }

            else -> result.notImplemented()
        }
    }

    /** The answer to the permission dialog, whatever it was. */
    fun onAnswer(granted: Set<String>) {
        channel.invokeMethod("granted", granted.contains(READ_SLEEP))
    }

    fun close() {
        work.cancel()
    }

    private suspend fun granted(): Boolean {
        if (HealthConnectClient.getSdkStatus(context) != HealthConnectClient.SDK_AVAILABLE) {
            return false
        }
        val client = HealthConnectClient.getOrCreate(context)
        return client.permissionController.getGrantedPermissions().contains(READ_SLEEP)
    }

    /**
     * Every night in the window, as `{woke_ms, minutes}`.
     *
     * A session is measured end to end rather than by its stages: the stages
     * are optional, most phones do not record them, and the core's question is
     * only how long somebody was asleep.
     */
    private suspend fun nights(result: MethodChannel.Result) {
        try {
            if (!granted()) {
                result.success(emptyList<Map<String, Any>>())
                return
            }

            val client = HealthConnectClient.getOrCreate(context)
            val now = Instant.now()
            val sessions = withContext(Dispatchers.IO) {
                client.readRecords(
                    ReadRecordsRequest(
                        recordType = SleepSessionRecord::class,
                        timeRangeFilter = TimeRangeFilter.between(
                            now.minus(Duration.ofDays(DAYS)),
                            now,
                        ),
                    ),
                ).records
            }

            result.success(
                sessions.map { session ->
                    mapOf(
                        "woke_ms" to session.endTime.toEpochMilli(),
                        "minutes" to Duration.between(session.startTime, session.endTime)
                            .toMinutes()
                            .toInt(),
                    )
                },
            )
        } catch (e: Exception) {
            // A reader who revoked the permission mid-session, or a provider
            // that went away. Neither is worth an error on a screen: there are
            // simply no nights.
            result.success(emptyList<Map<String, Any>>())
        }
    }
}

/** The contract an activity registers to ask for [Rest.READ_SLEEP]. */
fun sleepPermissionContract() = PermissionController.createRequestPermissionResultContract()
