package com.aidex.aidex_flutter

import androidx.health.connect.client.records.BloodGlucoseRecord
import androidx.health.connect.client.records.metadata.Device
import androidx.health.connect.client.records.metadata.Metadata
import java.time.Instant
import java.time.ZoneId
import java.time.ZoneOffset
import org.junit.Assert.*
import org.junit.Test

class GlucoseBatchTest {
    private val first = Instant.parse("2026-11-01T05:30:00Z").toEpochMilli()
    private val second = first + 3_600_000L
    private fun sample(ms: Long = first, value: Double = 106.25) =
        mapOf("timeMs" to ms, "mgdl" to value)
    private fun batch(vararg rows: Any?) = mapOf("samples" to rows.toList())

    @Test fun convertsOriginalValuesAndUsesTheOffsetAtEachInstantAcrossDst() {
        val rows = checkNotNull(
            GlucoseBatch.parse(
                batch(sample(), sample(second, 900.0)), second, ZoneId.of("America/New_York"),
            ),
        )
        assertEquals(listOf(first, second), rows.map { it.time.toEpochMilli() })
        assertEquals(listOf(-4, -5).map { ZoneOffset.ofHours(it) }, rows.map { it.zoneOffset })
        assertEquals(106.25, rows.first().level.inMilligramsPerDeciliter, 0.0)
        assertEquals(50.0, rows.last().level.inMillimolesPerLiter, 0.0)
        for (row in rows) {
            assertEquals(BloodGlucoseRecord.SPECIMEN_SOURCE_INTERSTITIAL_FLUID, row.specimenSource)
            assertEquals(BloodGlucoseRecord.RELATION_TO_MEAL_UNKNOWN, row.relationToMeal)
            assertEquals(Metadata.RECORDING_METHOD_AUTOMATICALLY_RECORDED, row.metadata.recordingMethod)
            assertEquals(Device.TYPE_UNKNOWN, row.metadata.device?.type)
            assertNull(row.metadata.device?.manufacturer)
            assertNull(row.metadata.device?.model)
        }
    }

    @Test fun idIsStableAcrossRetriesChangesOfZoneAndBatchBoundaries() {
        val initial = GlucoseBatch.parse(
            batch(sample(), sample(second)), second, ZoneOffset.UTC,
        )!!
        val retry = GlucoseBatch.parse(
            batch(sample(second, 107.0)), second, ZoneOffset.ofHours(7),
        )!!.single()
        val id = checkNotNull(initial.last().metadata.clientRecordId)
        assertFalse(id.contains(second.toString()))
        assertNotEquals(initial.first().metadata.clientRecordId, id)
        assertEquals(id, retry.metadata.clientRecordId)
        assertEquals(initial.last().metadata.clientRecordVersion, retry.metadata.clientRecordVersion)
    }

    @Test fun rejectsWholeBatchIfAnyRowIsInvalidOrContainsExtraFields() {
        for (bad in listOf(
            null, "row", mapOf("timeMs" to first), sample() + ("extra" to true),
            sample() + ("timeMs" to 100.0), sample() + ("mgdl" to "106.25"),
            sample(0), sample(-1), sample(second + 1),
            sample(value = 0.0), sample(value = -1.0), sample(value = 900.01),
            sample(value = Double.NaN), sample(value = Double.POSITIVE_INFINITY),
            sample(value = Double.NEGATIVE_INFINITY),
        )) {
            assertNull(GlucoseBatch.parse(batch(sample(1), bad), second))
        }
        assertNull(GlucoseBatch.parse(batch(sample(), sample()), second))
        assertNull(GlucoseBatch.parse(batch(sample(second), sample()), second))
        assertNull(GlucoseBatch.parse(batch(sample()) + ("extra" to true), second))
        assertNull(GlucoseBatch.parse(batch(), second))
        assertNull(GlucoseBatch.parse(null, second))
    }

    @Test fun acceptsOnlyOneToFiveHundredRows() {
        fun sized(size: Int) = mapOf("samples" to List(size) { sample(first + it) })
        assertEquals(1, GlucoseBatch.parse(sized(1), second)?.size)
        assertEquals(500, GlucoseBatch.parse(sized(500), second)?.size)
        assertNull(GlucoseBatch.parse(sized(501), second))
    }
}
