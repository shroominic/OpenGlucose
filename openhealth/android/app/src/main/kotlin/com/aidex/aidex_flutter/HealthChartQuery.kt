package com.aidex.aidex_flutter

import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.aggregate.AggregateMetric
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.*
import androidx.health.connect.client.records.Record
import androidx.health.connect.client.request.AggregateGroupByDurationRequest
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import androidx.health.connect.client.units.Energy
import androidx.health.connect.client.units.Length
import java.time.Duration
import java.time.Instant
import java.time.ZoneId
import java.time.temporal.ChronoUnit
import kotlin.reflect.KClass
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive

/** This is the complete read allowlist. No medical records or route permissions. */
internal enum class ChartKind(
    val wire: String,
    val record: KClass<out Record>,
    val metric: AggregateMetric<*>? = null,
) {
    SLEEP("sleep", SleepSessionRecord::class),
    WORKOUT("workout", ExerciseSessionRecord::class),
    MINDFUL("mindful", MindfulnessSessionRecord::class),
    FOOD("nutrition", NutritionRecord::class),
    WATER("water", HydrationRecord::class),
    CAFFEINE("caffeine", NutritionRecord::class),
    ACTIVE("activeEnergy", ActiveCaloriesBurnedRecord::class, ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL),
    BASAL("basalEnergy", BasalMetabolicRateRecord::class, BasalMetabolicRateRecord.BASAL_CALORIES_TOTAL),
    STEPS("steps", StepsRecord::class, StepsRecord.COUNT_TOTAL),
    DISTANCE("distance", DistanceRecord::class, DistanceRecord.DISTANCE_TOTAL),
    EXERCISE("exerciseTime", ExerciseSessionRecord::class, ExerciseSessionRecord.EXERCISE_DURATION_TOTAL),
    FLIGHTS("flights", FloorsClimbedRecord::class, FloorsClimbedRecord.FLOORS_CLIMBED_TOTAL),
    PULSE("heartRate", HeartRateRecord::class, HeartRateRecord.BPM_AVG),
    RESTING_PULSE("restingHeartRate", RestingHeartRateRecord::class),
    HRV("heartRateVariability", HeartRateVariabilityRmssdRecord::class),
    BREATHS("respiratoryRate", RespiratoryRateRecord::class),
    OXYGEN("oxygenSaturation", OxygenSaturationRecord::class),
    WEIGHT("weight", WeightRecord::class),
    BODY_FAT("bodyFat", BodyFatRecord::class);

    val permission: String get() = HealthPermission.getReadPermission(record)
}

internal typealias ChartRow = Map<String, Any>

/** Query instants are absolute. The local clock only anchors the hourly buckets. */
internal class HealthChartQuery private constructor(
    val kind: ChartKind,
    private val start: Instant,
    private val end: Instant,
) {
    companion object {
        const val LIMIT = 4096
        private val unsafeText = Regex("[\\p{Cc}\\p{Cf}\\p{Zl}\\p{Zp}]+")

        fun parse(args: Map<*, *>, nowMs: Long = System.currentTimeMillis()): HealthChartQuery? {
            val kind = ChartKind.entries.firstOrNull { it.wire == args["kind"] } ?: return null
            fun millis(raw: Any?): Long? = when (raw) {
                is Long -> raw
                is Int -> raw.toLong()
                else -> null
            }
            val start = millis(args["startMs"]) ?: return null
            val end = millis(args["endMs"]) ?: return null
            if (args.size != 3 || start < 0 || end <= start || end > nowMs ||
                end - start > Duration.ofHours(24).toMillis()
            ) return null
            return HealthChartQuery(kind, Instant.ofEpochMilli(start), Instant.ofEpochMilli(end))
        }

        internal fun foodLabel(name: String?): String? {
            val clean = name?.replace(unsafeText, " ")?.trim()?.take(80) ?: return null
            val bounded = if (clean.lastOrNull()?.isHighSurrogate() == true) clean.dropLast(1) else clean
            return bounded.trimEnd().ifEmpty { null }
        }

        internal fun aggregateAmount(value: Any): Double = when (value) {
            is Energy -> value.inKilocalories
            is Length -> value.inKilometers
            is Duration -> value.toMillis() / 60000.0
            is Number -> value.toDouble()
            else -> error("Unexpected aggregate type")
        }
    }

    suspend fun read(client: HealthConnectClient): List<ChartRow> {
        val metric = kind.metric
        if (metric == null) return project(records(client))
        // Health Connect can synthesize resting calories without any basal
        // measurement. Never request a period preceding a supplied measurement.
        val from = if (kind == ChartKind.BASAL) {
            records(client).filterIsInstance<BasalMetabolicRateRecord>()
                .map { it.time }.filter { it >= start && it < end }.minOrNull() ?: return emptyList()
        } else start
        val result = mutableListOf<ChartRow>()
        val next = hourStart(from).plusSeconds(3600)
        // Grouping starts at the requested instant. Split off the partial
        // first hour so refreshing the chart does not move every bucket.
        val ranges = if (hourStart(from) == from || next >= end) listOf(from to end)
            else listOf(from to next, next to end)
        for ((a, b) in ranges) {
            currentCoroutineContext().ensureActive()
            val buckets = client.aggregateGroupByDuration(
                AggregateGroupByDurationRequest(
                    metrics = setOf(metric),
                    timeRangeFilter = TimeRangeFilter.between(a, b),
                    timeRangeSlicer = minOf(Duration.ofHours(1), Duration.between(a, b)),
                ),
            )
            for (bucket in buckets) {
                val value = bucket.result[metric] ?: continue
                val first = maxOf(a, bucket.startTime)
                val last = minOf(b, bucket.endTime)
                if (last > first) result.addRow(first, last, aggregateAmount(value))
            }
        }
        return result
    }

    private suspend fun records(client: HealthConnectClient): List<Record> {
        val result = mutableListOf<Record>()
        // Health Connect uses [start, end). Shift point queries by 1 ms for
        // the chart's (start, end] boundary without widening its 24-hour window.
        val offset = when (kind) {
            ChartKind.RESTING_PULSE, ChartKind.HRV, ChartKind.BREATHS,
            ChartKind.OXYGEN, ChartKind.WEIGHT, ChartKind.BODY_FAT -> 1L
            else -> 0L
        }
        val filter = TimeRangeFilter.between(start.plusMillis(offset), end.plusMillis(offset))
        var token: String? = null
        var pages = 0
        do {
            currentCoroutineContext().ensureActive()
            val page = client.readRecords(
                ReadRecordsRequest(
                    recordType = kind.record,
                    timeRangeFilter = filter,
                    pageSize = 1000,
                    pageToken = token,
                ),
            )
            currentCoroutineContext().ensureActive()
            require(++pages <= 32 && result.size + page.records.size <= LIMIT)
            result.addAll(page.records)
            token = page.pageToken
        } while (!token.isNullOrEmpty())
        return result
    }

    private fun hourStart(time: Instant) = time.atZone(ZoneId.systemDefault())
        .truncatedTo(ChronoUnit.HOURS).toInstant()

    internal fun project(records: List<Record>): List<ChartRow> {
        require(records.size <= LIMIT)
        val rows = mutableListOf<ChartRow>()
        val breaths = mutableMapOf<Instant, MutableList<Double>>()
        for (record in records) {
            require(kind.record.isInstance(record))
            when (record) {
                is SleepSessionRecord -> {
                    if (record.stages.isEmpty()) rows.addRow(record.startTime, record.endTime)
                    for (stage in record.stages) {
                        when (stage.stage) {
                            SleepSessionRecord.STAGE_TYPE_SLEEPING,
                            SleepSessionRecord.STAGE_TYPE_LIGHT,
                            SleepSessionRecord.STAGE_TYPE_DEEP,
                            SleepSessionRecord.STAGE_TYPE_REM -> rows.addRow(stage.startTime, stage.endTime)
                        }
                    }
                }
                is ExerciseSessionRecord -> rows.addRow(record.startTime, record.endTime)
                is MindfulnessSessionRecord -> rows.addRow(record.startTime, record.endTime)
                is NutritionRecord -> {
                    if (kind == ChartKind.CAFFEINE) {
                        record.caffeine?.let { rows.addRow(record.startTime, record.endTime, it.inMilligrams) }
                        continue
                    }
                    val food = foodLabel(record.name)
                    fun nutrient(metric: String, value: Double?) {
                        if (value != null) rows.addRow(record.startTime, record.endTime, value, metric, food)
                    }
                    nutrient("calories", record.energy?.inKilocalories)
                    nutrient("carbs", record.totalCarbohydrate?.inGrams)
                    nutrient("protein", record.protein?.inGrams)
                    nutrient("fat", record.totalFat?.inGrams)
                    nutrient("sugar", record.sugar?.inGrams)
                    nutrient("fiber", record.dietaryFiber?.inGrams)
                }
                is HydrationRecord -> rows.addRow(record.startTime, record.endTime, record.volume.inMilliliters)
                is RestingHeartRateRecord -> rows.addRow(record.time, record.time, record.beatsPerMinute.toDouble())
                is HeartRateVariabilityRmssdRecord -> rows.addRow(record.time, record.time, record.heartRateVariabilityMillis)
                is RespiratoryRateRecord -> {
                    if (record.time > start && record.time <= end) {
                        // No respiratory-rate aggregate is defined in Health Connect.
                        val hour = hourStart(record.time.minusNanos(1))
                        breaths.getOrPut(hour) { mutableListOf() }.add(record.rate)
                    }
                }
                is OxygenSaturationRecord -> rows.addRow(record.time, record.time, record.percentage.value)
                is WeightRecord -> rows.addRow(record.time, record.time, record.weight.inKilograms)
                is BodyFatRecord -> rows.addRow(record.time, record.time, record.percentage.value)
                else -> error("Unexpected record type")
            }
        }
        for ((hour, rates) in breaths) {
            rows.addRow(maxOf(start, hour), minOf(end, hour.plusSeconds(3600)), rates.average())
        }
        return rows
    }

    private fun MutableList<ChartRow>.addRow(
        from: Instant,
        until: Instant,
        amount: Double? = null,
        metric: String = kind.wire,
        food: String? = null,
    ) {
        val a = from.toEpochMilli()
        val b = until.toEpochMilli()
        if (a < 0 || b < a || b <= start.toEpochMilli() || until > end || (amount == null && a == b)) return
        require(size < LIMIT)
        add(buildMap {
            put("kind", kind.wire)
            put("startMs", a)
            put("endMs", b)
            if (amount != null) {
                require(amount.isFinite() && amount >= 0)
                if (kind == ChartKind.OXYGEN || kind == ChartKind.BODY_FAT) require(amount <= 100)
                put("metric", metric)
                put("value", amount)
                if (food != null) put("food", food)
            }
        })
    }
}
