package com.constellation.constellation

import android.content.Context
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.ExerciseSessionRecord
import androidx.health.connect.client.records.SleepSessionRecord
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.request.AggregateRequest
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
 * feature on and never at launch. No heart rate, no writing. The reader can
 * take it back in Health Connect itself, and this answers `false` from then
 * on without being told.
 *
 * ## And steps, once the reader turns them on (ADR-0141)
 *
 * `READ_STEPS`, asked when the *Steps* switch is turned on, after the
 * `SignalAllowed` op says yes. Today's total only, aggregated by Health
 * Connect, handed to the core and dropped.
 *
 * ## And workouts (ADR-0174)
 *
 * `READ_EXERCISE`, asked when the *Workouts* switch is turned on, after the
 * `SignalAllowed` op says yes: the last eight days of exercise sessions a
 * watch or a fitness app wrote, each as its end, its length and its kind in
 * the plan's words. Whether one counts as a session is the core's answer
 * (`life::counts_for`); this file only translates Health Connect's kind.
 * Since ADR-0174 sleep, too, is read only once its own switch is on.
 */
class Rest(private val context: Context, private val channel: MethodChannel) {

    companion object {
        /** The one permission, named once. */
        val READ_SLEEP: String = HealthPermission.getReadPermission(SleepSessionRecord::class)

        /** Steps, for the *Steps* switch (ADR-0141). */
        val READ_STEPS: String = HealthPermission.getReadPermission(StepsRecord::class)

        /** Workouts, for the *Workouts* switch (ADR-0174). */
        val READ_EXERCISE: String =
            HealthPermission.getReadPermission(ExerciseSessionRecord::class)

        /** How far back workouts are read: this week, from any day of it. */
        private const val WORKOUT_DAYS = 8L

        /**
         * Health Connect's kind of exercise, in the plan's words (ADR-0174).
         * Anything not here - a dance class, a climb, a bike ride - has no
         * word, and the core counts it only toward a workout at home.
         */
        private fun kindOf(type: Int): String = when (type) {
            ExerciseSessionRecord.EXERCISE_TYPE_STRENGTH_TRAINING,
            ExerciseSessionRecord.EXERCISE_TYPE_WEIGHTLIFTING,
            ExerciseSessionRecord.EXERCISE_TYPE_CALISTHENICS,
            ExerciseSessionRecord.EXERCISE_TYPE_HIGH_INTENSITY_INTERVAL_TRAINING,
            ExerciseSessionRecord.EXERCISE_TYPE_BOOT_CAMP,
            ExerciseSessionRecord.EXERCISE_TYPE_EXERCISE_CLASS -> "gym"
            ExerciseSessionRecord.EXERCISE_TYPE_RUNNING,
            ExerciseSessionRecord.EXERCISE_TYPE_RUNNING_TREADMILL -> "run"
            ExerciseSessionRecord.EXERCISE_TYPE_WALKING,
            ExerciseSessionRecord.EXERCISE_TYPE_HIKING -> "walk"
            ExerciseSessionRecord.EXERCISE_TYPE_YOGA,
            ExerciseSessionRecord.EXERCISE_TYPE_PILATES,
            ExerciseSessionRecord.EXERCISE_TYPE_STRETCHING -> "yoga"
            ExerciseSessionRecord.EXERCISE_TYPE_BADMINTON,
            ExerciseSessionRecord.EXERCISE_TYPE_BASKETBALL,
            ExerciseSessionRecord.EXERCISE_TYPE_CRICKET,
            ExerciseSessionRecord.EXERCISE_TYPE_SOCCER,
            ExerciseSessionRecord.EXERCISE_TYPE_TENNIS,
            ExerciseSessionRecord.EXERCISE_TYPE_TABLE_TENNIS,
            ExerciseSessionRecord.EXERCISE_TYPE_VOLLEYBALL,
            ExerciseSessionRecord.EXERCISE_TYPE_SQUASH,
            ExerciseSessionRecord.EXERCISE_TYPE_BOXING,
            ExerciseSessionRecord.EXERCISE_TYPE_MARTIAL_ARTS,
            ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_POOL,
            ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_OPEN_WATER -> "sport"
            else -> ""
        }

        /** How far back to look. Enough for the core's evidence gate, and no more. */
        private const val DAYS = 60L
    }

    private val work = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    /** Set by the activity, because only an activity can ask for a permission. */
    var ask: (() -> Unit)? = null

    /** Likewise, for steps. */
    var askSteps: (() -> Unit)? = null

    /** Likewise, for workouts. */
    var askWorkouts: (() -> Unit)? = null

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

            "stepsGranted" -> work.launch {
                result.success(runCatching { has(READ_STEPS) }.getOrDefault(false))
            }

            "askSteps" -> {
                val asking = askSteps
                if (asking == null) {
                    result.error("no-activity", "there is no screen to ask from", null)
                } else {
                    asking()
                    result.success(null)
                }
            }

            "steps" -> work.launch { result.success(runCatching { stepsToday() }.getOrNull()) }

            "workoutsGranted" -> work.launch {
                result.success(runCatching { has(READ_EXERCISE) }.getOrDefault(false))
            }

            "askWorkouts" -> {
                val asking = askWorkouts
                if (asking == null) {
                    result.error("no-activity", "there is no screen to ask from", null)
                } else {
                    asking()
                    result.success(null)
                }
            }

            "workouts" -> work.launch {
                result.success(runCatching { workouts() }.getOrDefault(emptyList()))
            }

            else -> result.notImplemented()
        }
    }

    /** The answer to the permission dialog, whatever it was. */
    fun onAnswer(granted: Set<String>) {
        channel.invokeMethod("granted", granted.contains(READ_SLEEP))
    }

    /** The answer to the steps dialog. */
    fun onStepsAnswer(granted: Set<String>) {
        channel.invokeMethod("stepsGranted", granted.contains(READ_STEPS))
    }

    /** The answer to the workouts dialog. */
    fun onWorkoutsAnswer(granted: Set<String>) {
        channel.invokeMethod("workoutsGranted", granted.contains(READ_EXERCISE))
    }

    fun close() {
        work.cancel()
    }

    private suspend fun has(permission: String): Boolean {
        if (HealthConnectClient.getSdkStatus(context) != HealthConnectClient.SDK_AVAILABLE) {
            return false
        }
        val client = HealthConnectClient.getOrCreate(context)
        return client.permissionController.getGrantedPermissions().contains(permission)
    }

    /** Today's steps since local midnight, or null without the grant. */
    private suspend fun stepsToday(): Int? {
        if (!has(READ_STEPS)) return null
        val client = HealthConnectClient.getOrCreate(context)
        val start = java.time.LocalDate.now().atStartOfDay(java.time.ZoneId.systemDefault()).toInstant()
        val total = withContext(Dispatchers.IO) {
            client.aggregate(
                AggregateRequest(
                    metrics = setOf(StepsRecord.COUNT_TOTAL),
                    timeRangeFilter = TimeRangeFilter.between(start, Instant.now()),
                ),
            )[StepsRecord.COUNT_TOTAL]
        }
        return total?.toInt() ?: 0
    }

    /**
     * This week's workouts, as `{ended_ms, minutes, kind}`, or none without
     * the grant. Read, handed to the core and dropped (ADR-0073, ADR-0174).
     */
    private suspend fun workouts(): List<Map<String, Any>> {
        if (!has(READ_EXERCISE)) return emptyList()
        val client = HealthConnectClient.getOrCreate(context)
        val now = Instant.now()
        val sessions = withContext(Dispatchers.IO) {
            client.readRecords(
                ReadRecordsRequest(
                    recordType = ExerciseSessionRecord::class,
                    timeRangeFilter = TimeRangeFilter.between(
                        now.minus(Duration.ofDays(WORKOUT_DAYS)),
                        now,
                    ),
                ),
            ).records
        }
        return sessions.map { session ->
            mapOf(
                "ended_ms" to session.endTime.toEpochMilli(),
                "minutes" to Duration.between(session.startTime, session.endTime)
                    .toMinutes()
                    .toInt(),
                "kind" to kindOf(session.exerciseType),
            )
        }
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
