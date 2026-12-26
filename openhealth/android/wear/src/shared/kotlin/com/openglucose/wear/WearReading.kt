package com.openglucose.wear

/** The only fields allowed to cross the watch boundary. No identity or history. */
internal class WearReading private constructor(
    val value: String,
    val unit: String,
    val trend: String,
    val recordedAtMs: Long,
    val validUntilMs: Long,
) {
    fun isCurrent(now: Long): Boolean = now >= recordedAtMs && now < validUntilMs

    companion object {
        private const val MAX_AGE_MS = 10 * 60 * 1000L
        private val mgdl = Regex("[1-9][0-9]{0,3}")
        private val mmol = Regex("(0|[1-9][0-9]{0,2})\\.[0-9]")
        private val trends = setOf("", "↓↓", "↓", "↘", "→", "↗", "↑", "↑↑")

        fun fromFlutter(input: Any?, now: Long): WearReading? {
            val map = input as? Map<*, *> ?: return null
            if (map.size != 5) return null
            return validated(
                map["value"] as? String ?: return null,
                map["unit"] as? String ?: return null,
                map["trend"] as? String ?: return null,
                map["recordedAtMs"] as? Long ?: return null,
                map["validUntilMs"] as? Long ?: return null,
                now,
            )
        }

        fun validated(
            value: String, unit: String, trend: String,
            recordedAtMs: Long, validUntilMs: Long, now: Long,
        ): WearReading? {
            if (trend !in trends || recordedAtMs <= 0 || validUntilMs <= recordedAtMs ||
                validUntilMs - recordedAtMs > MAX_AGE_MS
            ) return null
            val validValue = when (unit) {
                "mg/dL" -> mgdl.matches(value)
                "mmol/L" -> mmol.matches(value) && value != "0.0"
                else -> false
            }
            if (!validValue) return null
            return WearReading(value, unit, trend, recordedAtMs, validUntilMs)
                .takeIf { it.isCurrent(now) }
        }
    }
}

/** One ordered display replacement. A clear contains just the order timestamp. */
internal class WearMessage(val sentAtMs: Long, val reading: WearReading?) {
    fun encode(): ByteArray {
        val body = reading?.run {
            "$sentAtMs|$recordedAtMs|$validUntilMs|$unit|$value|$trend"
        } ?: sentAtMs.toString()
        return body.encodeToByteArray()
    }

    companion object {
        const val WATCH_CAPABILITY = "openglucose_watch_v1"
        const val PHONE_CAPABILITY = "openglucose_phone_v1"
        const val READY = "/openglucose/v1/ready"
        const val REPLACE = "/openglucose/v1/replace"

        fun decode(bytes: ByteArray, now: Long): WearMessage? {
            if (bytes.size !in 1..96) return null
            val fields = bytes.decodeToString().split('|')
            val sent = fields[0].toLongOrNull() ?: return null
            // Never replay a queued request after an extended disconnect.
            if (sent !in (now - 30_000L)..(now + 30_000L)) return null
            if (fields.size == 1) return WearMessage(sent, null)
            if (fields.size != 6) return null
            val reading = WearReading.validated(
                fields[4], fields[3], fields[5],
                fields[1].toLongOrNull() ?: return null,
                fields[2].toLongOrNull() ?: return null,
                now,
            ) ?: return null
            if (!reading.isCurrent(sent)) return null
            return WearMessage(sent, reading)
        }
    }
}
