package com.aidex.aidex_flutter

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Job
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.yield
import org.junit.Assert.*
import org.junit.Test

class ChartAuthorizationTest {
    @Test fun stalledSheetTimesOutAndItsLateResultCannotCompleteARetry() = runBlocking {
        var deadline = CompletableDeferred<Unit>()
        val gate = ChartAuthorization(this) { deadline.await() }
        val replies = mutableListOf<String?>()
        var unregisterCount = 0
        val first = checkNotNull(gate.begin(ChartKind.FOOD) { replies.add(it) })
        assertTrue(first.attach { unregisterCount++ })
        assertNull(gate.begin(ChartKind.SLEEP) { fail("Overlapping request") })
        deadline.complete(Unit)
        yield()
        assertEquals(listOf("authorization_timeout"), replies)
        assertEquals(1, unregisterCount)
        deadline = CompletableDeferred()
        val retry = checkNotNull(gate.begin(ChartKind.FOOD) { replies.add(it) })
        assertNotEquals(first.key, retry.key)
        assertTrue(retry.attach { unregisterCount++ })
        first.finish(null)
        first.finish("denied")
        assertTrue(retry.active)
        assertEquals(1, replies.size)
        retry.finish(null)
        retry.finish("denied")
        deadline.complete(Unit)
        yield()
        assertEquals(listOf("authorization_timeout", null), replies)
        assertEquals(2, unregisterCount)
    }

    @Test fun deadlineIncludesPreflightAndDoesNotLaunchAfterExpiry() = runBlocking {
        val deadline = CompletableDeferred<Unit>()
        val gate = ChartAuthorization(this) { deadline.await() }
        val replies = mutableListOf<String?>()
        val attempt = checkNotNull(gate.begin(ChartKind.FOOD) { replies.add(it) })
        val preflight = Job()
        attempt.preflight = preflight
        preflight.invokeOnCompletion { attempt.finish("inactive") }
        deadline.complete(Unit)
        yield()
        assertTrue(preflight.isCancelled)
        assertFalse(attempt.active)
        var cleaned = false
        assertFalse(attempt.attach { cleaned = true })
        assertTrue(cleaned)
        assertEquals(listOf("authorization_timeout"), replies)
    }

    @Test fun sampleEntryAbandonsOnlyTheRequestedCategoryDuringPreflight() = runBlocking {
        val gate = ChartAuthorization(this)
        val replies = mutableListOf<String?>()
        val first = checkNotNull(gate.begin(ChartKind.FOOD) { replies.add(it) })
        val preflight = Job()
        first.preflight = preflight
        // Both categories use the Nutrition permission.
        gate.abandon(ChartKind.CAFFEINE)
        assertTrue(first.active)
        gate.abandon(ChartKind.FOOD)
        assertTrue(preflight.isCancelled)
        assertFalse(first.attach { })
        val retry = checkNotNull(gate.begin(ChartKind.FOOD) { replies.add(it) })
        first.finish(null)
        assertTrue(retry.active)
        retry.finish(null)
        assertEquals(listOf("inactive", null), replies)
    }

    @Test fun denialAndCloseCancelWatchdogsAndSettleOnce() = runBlocking {
        val deadline = CompletableDeferred<Unit>()
        val gate = ChartAuthorization(this) { deadline.await() }
        val replies = mutableListOf<String?>()
        val denied = checkNotNull(gate.begin(ChartKind.SLEEP) { replies.add(it) })
        denied.finish("denied")
        assertTrue(denied.watchdog!!.isCancelled)
        val second = checkNotNull(gate.begin(ChartKind.SLEEP) { replies.add(it) })
        var cleanups = 0
        assertTrue(second.attach { cleanups++ })
        gate.close()
        gate.close()
        second.finish(null)
        deadline.complete(Unit)
        yield()
        assertEquals(listOf("denied", "inactive"), replies)
        assertTrue(second.watchdog!!.isCancelled)
        assertEquals(1, cleanups)
    }
}
