package com.aidex.aidex_flutter

import com.openglucose.wear.WearMessage
import com.openglucose.wear.WearReading
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import org.junit.Assert.*
import org.junit.Test

class WearGlucoseChannelTest {
    private val now = 1_700_000_000_000L
    private val fields = mapOf(
        "value" to "108", "unit" to "mg/dL", "trend" to "↗",
        "recordedAtMs" to now, "validUntilMs" to now + 60_000,
    )
    private val reading = requireNotNull(WearReading.fromFlutter(fields, now))

    @Test fun onlyTheFiveDisplayFieldsAreAllowed() {
        assertNotNull(WearReading.fromFlutter(fields + ("trend" to ""), now))
        for (bad in listOf(
            "device" to "extra", "value" to "1.3", "value" to "NaN",
            "value" to "-3", "value" to "0", "value" to "012", "value" to "4|1",
            "value" to "108\n", "value" to 108.0, "trend" to "unknown", "unit" to "g/L",
            "recordedAtMs" to now + 1, "recordedAtMs" to 1, "validUntilMs" to now,
            "validUntilMs" to now + 600_001,
        )) assertNull(WearReading.fromFlutter(fields + bad, now))
        for (key in fields.keys) assertNull(WearReading.fromFlutter(fields - key, now))
        assertNull(WearReading.fromFlutter(null, now))
    }

    @Test fun noNearbyWatchMakesNoRequest() = runBlocking {
        val sender = WearDelivery({ emptyList() }, { _, _, _ -> error("Unexpected request") }) { now }
        assertFalse(sender.send(reading))
    }

    @Test fun inactiveSlotOrDisconnectDuringProbeDisclosesNothing() = runBlocking {
        for (ready in listOf(false, true)) {
            var queries = 0
            var calls = 0
            val sender = WearDelivery(
                nearby = { if (++queries == 1) listOf("near") else emptyList() },
                request = { _, path, data ->
                    calls++
                    assertEquals(WearMessage.READY, path)
                    assertEquals(0, data.size)
                    ready
                },
                now = { now },
            )
            assertFalse(sender.send(reading))
            assertEquals(1, calls)
        }
    }

    @Test fun expiredWhileWaitingNeverReachesTheWatch() = runBlocking {
        var clock = now
        val sender = WearDelivery(
            nearby = { listOf("near") },
            request = { _, path, _ ->
                assertEquals(WearMessage.READY, path)
                clock = reading.validUntilMs
                true
            },
            now = { clock },
        )
        assertFalse(sender.send(reading))
    }

    @Test fun onlyReadyWatchesReceiveAValueAndClearAlwaysSupersedesIt() = runBlocking {
        val calls = mutableListOf<WearMessage>()
        val sender = WearDelivery(
            nearby = { listOf("inactive", "active") },
            request = { id, path, data ->
                if (path == WearMessage.READY) {
                    assertEquals(0, data.size)
                    id == "active"
                } else {
                    assertEquals(WearMessage.REPLACE, path)
                    val message = requireNotNull(WearMessage.decode(data, now))
                    if (message.reading != null) assertEquals("active", id)
                    calls += message
                    true
                }
            },
            now = { now },
        )
        assertTrue(sender.send(reading))
        assertNotNull(calls.single().reading)
        assertTrue(sender.send(null))
        assertEquals(3, calls.size)
        for (clear in calls.drop(1)) {
            assertNull(clear.reading)
            assertTrue(clear.sentAtMs > calls.first().sentAtMs)
        }
    }

    @Test fun missingAcknowledgementIsNotASuccess() = runBlocking {
        val sender = WearDelivery(
            nearby = { listOf("near") },
            request = { _, path, _ -> path == WearMessage.READY },
            now = { now },
        )
        assertFalse(sender.send(reading))
        assertFalse(sender.send(null))
    }

    @Test(timeout = 5_000) fun stalledWatchCannotBlockAnotherWatchOrEraseItsAcknowledgement() = runBlocking {
        val received = mutableListOf<WearMessage>()
        val timedOut = mutableListOf<String>()
        val sender = WearDelivery(
            nearby = { listOf("stalled", "responsive") },
            request = { id, path, body ->
                if (id == "stalled") {
                    try {
                        awaitCancellation()
                    } finally {
                        timedOut += path
                    }
                }
                if (path == WearMessage.REPLACE) {
                    // Both deliveries must start before their stalled sibling times out.
                    assertEquals(received.size, timedOut.size)
                    received += requireNotNull(WearMessage.decode(body, now))
                }
                true
            },
            timeoutMs = 150,
            now = { now },
        )
        assertTrue(sender.send(reading))
        assertTrue(sender.send(null))
        assertEquals(listOf(WearMessage.READY, WearMessage.REPLACE), timedOut)
        assertNotNull(received.first().reading)
        assertNull(received.last().reading)
        assertTrue(received.last().sentAtMs > received.first().sentAtMs)
    }

    @Test(timeout = 5_000) fun timeoutWithoutAnAcknowledgementFailsClosed() = runBlocking {
        val sender = WearDelivery(
            nearby = { listOf("stalled") },
            request = { _, _, _ -> awaitCancellation() },
            timeoutMs = 100,
            now = { now },
        )
        assertFalse(sender.send(reading))
    }

    @Test fun aWatchFailureDoesNotCancelAnotherDelivery() = runBlocking {
        val sender = WearDelivery(
            nearby = { listOf("failed", "responsive") },
            request = { id, _, _ ->
                if (id == "failed") error("Disconnected")
                true
            },
            now = { now },
        )
        assertTrue(sender.send(reading))
        assertTrue(sender.send(null))
    }

    @Test(timeout = 5_000) fun optOutCancelsAllPendingProbesAndClearsBothWatches() = runBlocking {
        val watches = listOf("first", "second")
        val ready = CompletableDeferred<Unit>()
        val probing = mutableSetOf<String>()
        val cleared = mutableSetOf<String>()
        val sender = WearDelivery(
            nearby = { watches },
            request = { id, path, body ->
                if (path == WearMessage.READY) {
                    probing += id
                    if (probing.size == watches.size) ready.complete(Unit)
                    try {
                        awaitCancellation()
                    } finally {
                        probing -= id
                    }
                }
                assertEquals(WearMessage.REPLACE, path)
                assertNull(requireNotNull(WearMessage.decode(body, now)).reading)
                cleared += id
                true
            },
            now = { now },
        )
        val pending = launch { sender.send(reading) }
        ready.await()
        pending.cancelAndJoin()
        assertTrue(probing.isEmpty())
        assertTrue(sender.send(null))
        assertEquals(watches.toSet(), cleared)
    }
}
