package com.openglucose.wear

import android.app.KeyguardManager
import android.content.Context
import android.text.format.DateFormat
import androidx.wear.watchface.complications.data.ComplicationData
import androidx.wear.watchface.complications.data.ComplicationType
import androidx.wear.watchface.complications.data.LongTextComplicationData
import androidx.wear.watchface.complications.data.NoDataComplicationData
import androidx.wear.watchface.complications.data.PlainComplicationText
import androidx.wear.watchface.complications.data.ShortTextComplicationData
import androidx.wear.watchface.complications.data.TimeRange
import androidx.wear.watchface.complications.datasource.ComplicationDataSourceService
import androidx.wear.watchface.complications.datasource.ComplicationRequest
import java.time.Instant
import java.util.Date

internal val liveDisplay = WatchDisplay()

// The listener may start in a new process between activations. Remember only
// system-assigned slot numbers, never a reading, source or device identifier.
private fun Context.slots() = getSharedPreferences("complications", Context.MODE_PRIVATE)
internal fun Context.hasActiveSlots() = slots().all.isNotEmpty()
internal fun Context.isUnlocked() =
    getSystemService(KeyguardManager::class.java)?.isDeviceLocked == false

class GlucoseComplication : ComplicationDataSourceService() {
    override fun onComplicationActivated(complicationInstanceId: Int, type: ComplicationType) {
        slots().edit().putBoolean(complicationInstanceId.toString(), true).apply()
    }

    override fun onComplicationDeactivated(complicationInstanceId: Int) {
        slots().edit().remove(complicationInstanceId.toString()).apply()
        if (!hasActiveSlots()) liveDisplay.clear(System.currentTimeMillis())
    }

    override fun onComplicationRequest(
        request: ComplicationRequest,
        listener: ComplicationRequestListener,
    ) {
        val now = System.currentTimeMillis()
        if (!isUnlocked()) liveDisplay.clear(now)
        val active = slots().getBoolean(request.complicationInstanceId.toString(), false)
        val reading = if (active) liveDisplay.current(now) else null
        listener.onComplicationData(
            if (reading == null) NoDataComplicationData()
            else render(request.complicationType, reading),
        )
    }

    override fun getPreviewData(type: ComplicationType): ComplicationData? {
        val brand = text(getString(R.string.app_name))
        return when (type) {
            ComplicationType.SHORT_TEXT -> ShortTextComplicationData.Builder(text("—"), brand).build()
            ComplicationType.LONG_TEXT -> LongTextComplicationData.Builder(brand, brand).build()
            else -> null
        }
    }

    private fun render(type: ComplicationType, reading: WearReading): ComplicationData {
        // TimeRange is inclusive. A refresh, retry or old message must never renew a sample.
        val range = TimeRange.between(
            Instant.ofEpochMilli(reading.recordedAtMs),
            Instant.ofEpochMilli(reading.validUntilMs - 1),
        )
        val time = DateFormat.getTimeFormat(this).format(Date(reading.recordedAtMs))
        val short = reading.value + reading.trend
        val full = "$short ${reading.unit}"
        val brand = getString(R.string.app_name)
        val description = text("$brand, $full, $time")
        return when (type) {
            ComplicationType.SHORT_TEXT -> ShortTextComplicationData.Builder(text(short), description)
                .setTitle(text(reading.unit))
                .setValidTimeRange(range)
                .build()
            ComplicationType.LONG_TEXT -> LongTextComplicationData.Builder(text(full), description)
                .setTitle(text("$brand · $time"))
                .setValidTimeRange(range)
                .build()
            else -> NoDataComplicationData()
        }
    }

    private fun text(value: String) = PlainComplicationText.Builder(value).build()
}
