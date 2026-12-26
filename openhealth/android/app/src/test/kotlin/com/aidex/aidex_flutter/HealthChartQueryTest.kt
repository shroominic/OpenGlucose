package com.aidex.aidex_flutter

import androidx.health.connect.client.records.*
import androidx.health.connect.client.records.metadata.Metadata
import androidx.health.connect.client.units.Energy
import androidx.health.connect.client.units.Length
import androidx.health.connect.client.units.Mass
import androidx.health.connect.client.units.Percentage
import androidx.health.connect.client.units.Volume
import java.io.File
import java.time.Duration
import java.time.Instant
import java.time.ZoneOffset
import kotlinx.coroutines.Job
import org.junit.Assert.*
import org.junit.Test

class HealthChartQueryTest {
    private val end = Instant.parse("2026-11-01T12:30:00Z")
    private val start = end.minus(Duration.ofHours(24))
    private val metadata = Metadata.manualEntry()
    private val args = mapOf(
        "kind" to "sleep",
        "startMs" to start.toEpochMilli(),
        "endMs" to end.toEpochMilli(),
    )

    private fun query(kind: String): HealthChartQuery =
        requireNotNull(HealthChartQuery.parse(args + ("kind" to kind), end.toEpochMilli()))

    @Test fun permissionsExactlyCoverChartReadsAndSeparateGlucoseWrite() {
        val xml = File("src/main/AndroidManifest.xml").readText()
        val declared = Regex("""android\.permission\.health\.[A-Z_]+""").findAll(xml)
            .map { it.value }.toSet()
        val reads = ChartKind.entries.map { it.permission }.toSet()
        assertEquals(17, reads.size)
        assertTrue(reads.all { it.startsWith("android.permission.health.READ_") })
        assertEquals("android.permission.health.WRITE_BLOOD_GLUCOSE", GlucoseBatch.permission)
        assertEquals(reads + GlucoseBatch.permission, declared)
        assertFalse(xml.contains("android.permission.health.READ_BLOOD_GLUCOSE"))
        assertEquals(ChartKind.FOOD.permission, ChartKind.CAFFEINE.permission)
        assertEquals(ChartKind.WORKOUT.permission, ChartKind.EXERCISE.permission)
        assertEquals(19, ChartKind.entries.map { it.wire }.toSet().size)
        assertFalse(xml.contains("READ_HEALTH_DATA_IN_BACKGROUND"))
        assertFalse(xml.contains("READ_HEALTH_DATA_HISTORY"))
        assertFalse(xml.contains("READ_EXERCISE_ROUTE"))
        assertTrue(xml.contains("android.intent.category.HEALTH_PERMISSIONS"))
        assertTrue(xml.contains("androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE"))
    }

    @Test fun acceptsOnlyBoundedIntegerQueriesWithoutExtraFields() {
        val now = end.toEpochMilli()
        assertNotNull(HealthChartQuery.parse(args, now))
        for (bad in listOf(
            "startMs" to start.toEpochMilli() - 1, "startMs" to -1,
            "startMs" to start.toEpochMilli().toDouble(), "startMs" to true,
            "endMs" to now + 1, "endMs" to start.toEpochMilli(),
            "kind" to "glucose", "kind" to "unknown", "device" to "unwanted",
        )) {
            assertNull(HealthChartQuery.parse(args + bad, now))
        }
    }

    @Test fun sleepShowsOnlyAsleepStagesAndPreservesUnstagedSessions() {
        fun session(stages: List<SleepSessionRecord.Stage>) = SleepSessionRecord(
            start.minusSeconds(30), null, start.plusSeconds(240), null,
            metadata, title = "omit", notes = "omit", stages = stages,
        )
        val sleep = query("sleep")
        val unstaged = sleep.project(listOf(session(emptyList()))).single()
        assertEquals(start.minusSeconds(30).toEpochMilli(), unstaged["startMs"])
        assertEquals(setOf("kind", "startMs", "endMs"), unstaged.keys)
        val stages = listOf(
            SleepSessionRecord.STAGE_TYPE_SLEEPING, SleepSessionRecord.STAGE_TYPE_AWAKE,
            SleepSessionRecord.STAGE_TYPE_DEEP, SleepSessionRecord.STAGE_TYPE_OUT_OF_BED,
            SleepSessionRecord.STAGE_TYPE_LIGHT, SleepSessionRecord.STAGE_TYPE_AWAKE_IN_BED,
            SleepSessionRecord.STAGE_TYPE_REM, SleepSessionRecord.STAGE_TYPE_UNKNOWN,
        ).mapIndexed { i, kind ->
            val a = start.plusSeconds(i * 30L)
            SleepSessionRecord.Stage(a, a.plusSeconds(30), kind)
        }
        val result = sleep.project(listOf(session(stages)))
        assertEquals(listOf(0L, 60L, 120L, 180L).map { start.plusSeconds(it).toEpochMilli() },
            result.map { it["startMs"] })
        assertTrue(sleep.project(listOf(session(listOf(stages[1])))).isEmpty())
    }

    @Test fun nutritionAndCaffeineNeverReturnEachOthersFields() {
        val record = NutritionRecord(
            startTime = end.minusSeconds(60), startZoneOffset = null,
            endTime = end, endZoneOffset = null,
            metadata = metadata, name = "  Oats\u202e\nTest   ",
            energy = Energy.kilocalories(150.0), totalCarbohydrate = Mass.grams(20.0),
            protein = Mass.grams(6.0), totalFat = Mass.grams(5.0),
            sugar = Mass.grams(1.0), dietaryFiber = Mass.grams(2.0),
            caffeine = Mass.grams(0.04),
        )
        val result = query("nutrition").project(listOf(record))
        assertEquals(mapOf("calories" to 150.0, "carbs" to 20.0, "protein" to 6.0,
            "fat" to 5.0, "sugar" to 1.0, "fiber" to 2.0),
            result.associate { it["metric"] to it["value"] })
        assertTrue(result.all { it["food"] == "Oats Test" })
        val caffeine = query("caffeine").project(listOf(record)).single()
        assertEquals("caffeine", caffeine["metric"])
        assertEquals(40.0, caffeine["value"])
        assertEquals(setOf("kind", "startMs", "endMs", "metric", "value"), caffeine.keys)
        assertNull(HealthChartQuery.foodLabel("\u0000 \u2029"))
        val prefix = "x".repeat(79)
        assertEquals(prefix, HealthChartQuery.foodLabel(prefix + "🥣"))
        assertThrows(IllegalArgumentException::class.java) {
            query("nutrition").project(List(700) { record })
        }
    }

    @Test fun pointsUseCanonicalUnitsWithOpenStartAndClosedEnd() {
        val times = listOf(start, end, end.plusMillis(1))
        val bodies = times.map { BodyFatRecord(it, ZoneOffset.UTC, Percentage(18.5), metadata) }
        val point = query("bodyFat").project(bodies).single()
        assertEquals(18.5, point["value"])
        assertEquals(end.toEpochMilli(), point["startMs"])
        assertEquals(end.toEpochMilli(), point["endMs"])
        val water = HydrationRecord(end.minusSeconds(30), null, end, null, Volume.liters(0.25), metadata)
        assertEquals(250.0, query("water").project(listOf(water)).single()["value"])
        val weight = WeightRecord(end, null, Mass.grams(68000.0), metadata)
        assertEquals(68.0, query("weight").project(listOf(weight)).single()["value"])
        val hrv = HeartRateVariabilityRmssdRecord(end, null, 43.5, metadata)
        assertEquals(43.5, query("heartRateVariability").project(listOf(hrv)).single()["value"])
        assertThrows(IllegalArgumentException::class.java) { query("water").project(bodies) }
        assertThrows(IllegalArgumentException::class.java) {
            query("bodyFat").project(List(4097) { bodies[1] })
        }
    }

    @Test fun respiratoryReadingsAreAveragedOnlyWithinTheirHour() {
        fun rate(seconds: Long, value: Double) =
            RespiratoryRateRecord(end.minusSeconds(seconds), null, value, metadata)
        val rows = query("respiratoryRate").project(listOf(rate(3660, 19.0), rate(1, 16.0), rate(2, 14.0)))
        assertEquals(listOf(19.0, 15.0), rows.map { it["value"] })
        assertEquals(end.toEpochMilli(), rows.last()["endMs"])
    }

    @Test fun activityAggregatesKeepTheSharedUnitsAndUseTheCorrectMetrics() {
        assertEquals(1.25, HealthChartQuery.aggregateAmount(Length.meters(1250.0)), 1e-9)
        assertEquals(2.5, HealthChartQuery.aggregateAmount(Energy.calories(2500.0)), 1e-9)
        assertEquals(1.5, HealthChartQuery.aggregateAmount(Duration.ofSeconds(90)), 1e-9)
        assertEquals(550.0, HealthChartQuery.aggregateAmount(550L), 1e-9)
        assertEquals(HeartRateRecord.BPM_AVG, ChartKind.PULSE.metric)
        assertEquals(ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL, ChartKind.ACTIVE.metric)
        assertEquals(BasalMetabolicRateRecord.BASAL_CALORIES_TOTAL, ChartKind.BASAL.metric)
        assertEquals(ExerciseSessionRecord.EXERCISE_DURATION_TOTAL, ChartKind.EXERCISE.metric)
        assertNull(ChartKind.WORKOUT.metric)
    }

    @Test fun cancellationIsScopedAndOldCompletionCannotRemoveANewRead() {
        val reads = ChartReads()
        val sleep = Job()
        val first = Job()
        val replacement = Job()
        reads.track(ChartKind.SLEEP, sleep)
        reads.track(ChartKind.FOOD, first)
        reads.track(ChartKind.FOOD, replacement)
        assertTrue(first.isCancelled)
        assertTrue(replacement.isActive)
        assertTrue(sleep.isActive)
        reads.cancel(ChartKind.FOOD)
        reads.cancel(ChartKind.FOOD)
        assertTrue(replacement.isCancelled)
        assertTrue(sleep.isActive)
        reads.cancelAll()
        assertTrue(sleep.isCancelled)
    }
}
