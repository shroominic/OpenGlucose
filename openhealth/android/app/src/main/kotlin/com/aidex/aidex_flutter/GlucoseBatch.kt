package com.aidex.aidex_flutter

import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.BloodGlucoseRecord
import androidx.health.connect.client.records.metadata.Device
import androidx.health.connect.client.records.metadata.Metadata
import androidx.health.connect.client.units.BloodGlucose
import java.security.MessageDigest
import java.time.Instant
import java.time.ZoneId
import java.util.Base64

/** One confirmed CGM measurement per millisecond, in strictly increasing order. */
internal object GlucoseBatch {
    val permission = HealthPermission.getWritePermission(BloodGlucoseRecord::class)

    fun parse(
        args: Any?,
        nowMs: Long = System.currentTimeMillis(),
        zone: ZoneId = ZoneId.systemDefault(),
    ): List<BloodGlucoseRecord>? {
        if (args !is Map<*, *> || args.size != 1) return null
        val samples = args["samples"] as? List<*> ?: return null
        if (samples.size !in 1..500) return null
        val digest = MessageDigest.getInstance("SHA-256")
        val encoder = Base64.getUrlEncoder().withoutPadding()
        val device = Device(type = Device.TYPE_UNKNOWN)
        var previous = 0L
        return samples.map { sample ->
            if (sample !is Map<*, *> || sample.size != 2) return null
            val ms = when (val value = sample["timeMs"]) {
                is Long -> value
                is Int -> value.toLong()
                else -> return null
            }
            if (ms <= previous || ms > nowMs) return null
            previous = ms
            val mgdl = sample["mgdl"] as? Double ?: return null
            // Health Connect accepts at most 50 mmol/L. Never clamp a measurement.
            if (!mgdl.isFinite() || mgdl <= 0.0 || mgdl > 900.0) return null
            val time = Instant.ofEpochMilli(ms)
            // A retry after an interrupted insert must reuse the same opaque ID.
            // Neither the glucose value nor a sensor identifier is part of it.
            val id = encoder.encodeToString(digest.digest("openglucose:cgm:v1:$ms".toByteArray()))
            BloodGlucoseRecord(
                time = time,
                zoneOffset = zone.rules.getOffset(time),
                level = BloodGlucose.milligramsPerDeciliter(mgdl),
                specimenSource = BloodGlucoseRecord.SPECIMEN_SOURCE_INTERSTITIAL_FLUID,
                metadata = Metadata.autoRecorded(device, clientRecordId = id, clientRecordVersion = 1L),
            )
        }
    }
}
