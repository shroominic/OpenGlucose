package com.openglucose.wear

import java.io.File
import org.junit.Assert.*
import org.junit.Test

class WatchDisplayTest {
    private val now = 1_700_000_000_000L
    private val reading = requireNotNull(
        WearReading.validated("6.0", "mmol/L", "↑", now, now + 600_000, now),
    )

    @Test fun exactUnitAndTrendSurviveTheBoundedWireFormat() {
        for ((unit, value) in listOf("mg/dL" to "108", "mmol/L" to "6.0")) {
            for (trend in listOf("", "↓↓", "↓", "↘", "→", "↗", "↑", "↑↑")) {
                val original = requireNotNull(WearReading.validated(value, unit, trend, now, now + 100, now))
                val bytes = WearMessage(now, original).encode()
                val decoded = requireNotNull(WearMessage.decode(bytes, now + 1)?.reading)
                assertEquals(value, decoded.value)
                assertEquals(unit, decoded.unit)
                assertEquals(trend, decoded.trend)
                assertEquals(now, decoded.recordedAtMs)
                assertEquals(now + 100, decoded.validUntilMs)
            }
        }
    }

    @Test fun incomingMessagesRejectExtraFieldsBadUnitsAndStaleOrFutureSamples() {
        val good = WearMessage(now, reading).encode().decodeToString()
        for (bad in listOf(
            "", "x".repeat(100), "$good|other", good.replace("6.0", "0.0"),
            good.replace("mmol/L", "mg/dL"), good.replace("↑", "→\n"),
            good.replace((now + 600_000).toString(), (now + 600_001).toString()),
        )) assertNull(WearMessage.decode(bad.encodeToByteArray(), now))
        assertNull(WearMessage.decode(good.encodeToByteArray(), now - 1))
        assertNull(WearMessage.decode(good.encodeToByteArray(), now + 30_001))
        assertNull(WearMessage.decode(WearMessage(now - 1, reading).encode(), now))
    }

    @Test fun aRetryDoesNotRenewTheReadingAndAnEarlierSensorEndWins() {
        for (duration in listOf(90_000L, 600_000L)) {
            val end = now + duration
            val value = requireNotNull(WearReading.validated("108", "mg/dL", "", now, end, now))
            val retry = WearMessage(end - 1, value).encode()
            val display = WatchDisplay()
            val decoded = requireNotNull(WearMessage.decode(retry, end - 1))
            assertTrue(display.apply(decoded, active = true))
            assertNotNull(display.current(end - 1))
            assertNull(display.current(end))
            assertNull(display.current(now))
            assertNull(WearMessage.decode(retry, end))
        }
    }

    @Test fun inactiveOrClearedSlotsAndOutOfOrderDeliveryStayBlank() {
        val display = WatchDisplay()
        val update = WearMessage(now, reading)
        assertFalse(display.apply(update, active = false))
        assertNull(display.current(now))
        assertTrue(display.apply(WearMessage(now + 1, reading), active = true))
        assertNotNull(display.current(now + 1))
        val clear = requireNotNull(WearMessage.decode(WearMessage(now + 2, null).encode(), now + 2))
        assertTrue(display.apply(clear, active = true))
        assertFalse(display.apply(update, active = true))
        assertNull(display.current(now + 3))
        assertTrue(display.apply(WearMessage(now + 4, reading), active = true))
        display.clear(now + 10)
        assertFalse(display.apply(WearMessage(now + 6, reading), active = true))
        assertNull(display.current(now + 4))
        assertNull(WatchDisplay().current(now + 4))
    }

    @Test fun manifestOnlyExposesTheProtectedProviderAndNarrowDataLayerFilters() {
        val manifest = File("src/main/AndroidManifest.xml").readText()
        assertTrue(manifest.contains("com.google.android.wearable.permission.BIND_COMPLICATION_PROVIDER"))
        assertTrue(manifest.contains("android.hardware.type.watch"))
        assertTrue(manifest.contains("android:allowBackup=\"false\""))
        assertTrue(manifest.contains("SHORT_TEXT,LONG_TEXT"))
        assertFalse(manifest.contains("uses-permission"))
        assertTrue(manifest.contains("com.google.android.gms.wearable.REQUEST_RECEIVED"))
        assertTrue(manifest.contains("/" + WearMessage.PHONE_CAPABILITY))
        for (path in listOf(WearMessage.READY, WearMessage.REPLACE)) {
            assertTrue(manifest.contains(path.substringBeforeLast('/') + "/"))
        }
        val capabilities = "/src/main/res/values/wear_capabilities.xml"
        assertTrue(File(".$capabilities").readText().contains(WearMessage.WATCH_CAPABILITY))
        assertTrue(File("../app$capabilities").readText().contains(WearMessage.PHONE_CAPABILITY))
    }
}
