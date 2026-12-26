package com.aidex.aidex_flutter

import androidx.health.connect.client.records.BloodGlucoseRecord
import io.flutter.plugin.common.MethodChannel
import kotlin.coroutines.Continuation
import kotlin.coroutines.resume
import kotlin.coroutines.suspendCoroutine
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.yield
import org.junit.Assert.*
import org.junit.Test

class GlucoseRequestsTest {
    private val batch = mapOf(
        "samples" to listOf(
            mapOf("timeMs" to 1L, "mgdl" to 108.0),
            mapOf("timeMs" to 2L, "mgdl" to 110.0),
        ),
    )
    private var active = true
    private var granted: Boolean? = false
    private var prompts = 0
    private var writes = 0
    private var deadline = CompletableDeferred<Unit>()

    private fun CoroutineScope.requests(
        check: suspend () -> Boolean? = { granted },
        ask: suspend () -> Boolean = { true },
        save: suspend (List<BloodGlucoseRecord>) -> List<String> = { listOf("a", "b") },
    ) = GlucoseRequests(
        scope = this,
        foreground = { active },
        checkPermission = check,
        askPermission = { prompts++; ask() },
        insert = { records -> writes++; save(records) },
        waitForDeadline = { deadline.await() },
    )

    private class Response : MethodChannel.Result {
        val replies = mutableListOf<Any?>()
        override fun success(result: Any?) { replies.add(result) }
        override fun notImplemented() { replies.add("unknown") }
        override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
            assertEquals("Health Connect export failed.", errorMessage)
            assertNull(errorDetails)
            replies.add(errorCode)
        }
    }

    private suspend fun GlucoseRequests.call(method: String, args: Any? = null): List<Any?> {
        val response = Response()
        handle(method, args, response)
        yield()
        return response.replies
    }

    @Test fun promptsOnlyForExplicitAuthorizationAndRechecksEveryWrite() = runBlocking {
        val writer = requests()
        assertEquals(false, writer.call("hasAuthorization").single())
        assertEquals("denied", writer.call("write", batch).single())
        assertEquals(0, prompts)
        assertEquals(true, writer.call("authorize").single())
        granted = true
        assertEquals(true, writer.call("authorize").single())
        assertEquals(2, writer.call("write", batch).single())
        granted = false
        assertEquals("denied", writer.call("write", batch).single())
        assertEquals(1, prompts)
        assertEquals(1, writes)
    }

    @Test fun unsupportedInactiveOrMalformedRequestsCannotPromptOrWrite() = runBlocking {
        val writer = requests()
        granted = null
        assertEquals("unavailable", writer.call("authorize").single())
        assertEquals("unavailable", writer.call("write", batch).single())
        granted = true
        assertEquals("invalid_request", writer.call("authorize", batch).single())
        assertEquals("invalid_request", writer.call("write").single())
        assertEquals("unknown", writer.call("read").single())
        active = false
        assertEquals("inactive", writer.call("authorize").single())
        assertEquals("inactive", writer.call("write", batch).single())
        assertEquals(0, prompts)
        assertEquals(0, writes)
    }

    @Test fun permissionSheetSurvivesPauseButCannotOverlapOrOutliveChannel() = runBlocking {
        var decision = CompletableDeferred<Boolean>()
        val writer = requests(ask = { decision.await() })
        val first = writer.call("authorize")
        writer.pause()
        assertTrue(first.isEmpty())
        assertEquals("busy", writer.call("authorize").single())
        assertEquals("busy", writer.call("write", batch).single())
        decision.complete(false)
        yield()
        assertEquals(false, first.single())
        assertEquals(1, prompts)
        decision = CompletableDeferred()
        val retry = writer.call("authorize")
        writer.close()
        writer.close()
        decision.complete(true)
        yield()
        assertEquals("inactive", retry.single())
        assertEquals("inactive", writer.call("authorize").single())
        assertEquals(2, prompts)
        assertEquals(0, writes)
    }

    @Test fun timedOutPreflightCannotOpenASheetOnLateCompletion() = runBlocking {
        lateinit var late: Continuation<Boolean?>
        val writer = requests(check = { suspendCoroutine { late = it } })
        val result = writer.call("authorize")
        deadline.complete(Unit)
        yield()
        late.resume(false)
        yield()
        assertEquals("authorization_timeout", result.single())
        assertEquals(0, prompts)
    }

    @Test fun backgroundAndTimeoutPreventLateAcknowledgmentsFromSettlingRetries() = runBlocking {
        granted = true
        val continuations = mutableListOf<Continuation<List<String>>>()
        val writer = requests(save = { suspendCoroutine { continuations.add(it) } })
        val first = writer.call("write", batch)
        writer.pause()
        assertEquals("inactive", first.single())
        val second = writer.call("write", batch)
        deadline.complete(Unit)
        yield()
        assertEquals("write_failed", second.single())
        deadline = CompletableDeferred()
        val retry = writer.call("write", batch)
        for (index in 0..1) continuations[index].resume(listOf("a", "b"))
        yield()
        assertTrue(retry.isEmpty())
        continuations.last().resume(listOf("a", "b"))
        yield()
        assertEquals(2, retry.single())
        assertEquals("inactive", first.single())
        assertEquals("write_failed", second.single())
    }

    @Test fun incompleteProviderRepliesAndErrorsFailWithoutReturningSensitiveDetails() = runBlocking {
        granted = true
        for (bad in listOf(emptyList(), listOf("a"), listOf("a", ""), listOf("a", "a"))) {
            assertEquals("write_failed", requests(save = { bad }).call("write", batch).single())
        }
        val writer = requests(save = { error("private provider error") })
        assertEquals("write_failed", writer.call("write", batch).single())
        val denied = requests(save = { throw SecurityException("private permission detail") })
        assertEquals("denied", denied.call("write", batch).single())
    }
}
