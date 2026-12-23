package com.aidex.aidex_flutter

import java.io.IOException
import org.junit.Assert.*
import org.junit.Test

class LibreNfcProbeTest {
    private var now = 0L
    private val probe = LibreNfcProbe(20_000) { now }

    private class Tag(
        val response: ByteArray = byteArrayOf(0, 0x9d.toByte(), 8, 0x30, 0, 0, 0),
        val onConnect: () -> Unit = {},
        val onRead: () -> Unit = {},
        val onClose: () -> Unit = {},
    ) : LibrePatchTag {
        val calls = mutableListOf<String>()

        override fun connect() {
            calls.add("connect")
            onConnect()
        }

        override fun transceive(request: ByteArray): ByteArray {
            calls.add("read")
            assertArrayEquals(byteArrayOf(0x02, 0xa1.toByte(), 0x07), request)
            onRead()
            return response
        }

        override fun close() {
            calls.add("close")
            onClose()
        }
    }

    @Test fun rejectsOtherManufacturersAndWrongByteOrdersBeforeOpeningRadio() {
        val id = ByteArray(8).apply { this[6] = 7; this[7] = 0xe0.toByte() }
        assertTrue(LibreNfcProbe.acceptsManufacturer(id))
        assertFalse(LibreNfcProbe.acceptsManufacturer(null))
        assertFalse(LibreNfcProbe.acceptsManufacturer(id.reversedArray()))
        assertFalse(LibreNfcProbe.acceptsManufacturer(id.copyOf(7)))
        assertFalse(LibreNfcProbe.acceptsManufacturer(id.copyOf(9)))
        assertFalse(LibreNfcProbe.acceptsManufacturer(id.clone().apply { this[6] = 0 }))
        assertFalse(LibreNfcProbe.acceptsManufacturer(id.clone().apply { this[7] = 0 }))
    }

    @Test fun admitsOnlyReviewedGen1SignaturesAndClearsTheResponse() {
        for (model in listOf(0x9d0830, 0xc50930, 0x7f0e30, 0x9d0831, 0x000000)) {
            val packet = byteArrayOf(
                0, (model shr 16).toByte(), (model shr 8).toByte(), model.toByte(), 1, 2, 3,
            )
            val tag = Tag(packet)
            val check = LibreNfcProbe(20_000) { now }
            val expected = if (model == 0x9d0831 || model == 0) LibreNfcStatus.UNSUPPORTED
                else LibreNfcStatus.GEN1
            assertEquals(expected, check.read(tag))
            assertArrayEquals(ByteArray(7), packet)
            assertEquals(LibreNfcStatus.FAILED, check.read(tag))
            assertEquals(listOf("connect", "read", "close"), tag.calls)
        }
    }

    @Test fun malformedAndErrorResponsesNeverBecomeRecognition() {
        for (data in listOf(
            byteArrayOf(), Tag().response.copyOf(6), Tag().response.copyOf(8),
            Tag().response.apply { this[0] = 1 }, Tag().response.apply { this[0] = 2 },
        )) {
            val tag = Tag(data)
            assertEquals(LibreNfcStatus.FAILED, LibreNfcProbe(20_000) { now }.read(tag))
            assertArrayEquals(ByteArray(data.size), data)
            assertEquals("close", tag.calls.last())
        }
    }

    @Test fun exceptionsAtEveryBoundaryAreClosedAndDoNotAllowRetry() {
        val failIo = { throw IOException("private") }
        for (tag in listOf(Tag(onConnect = failIo), Tag(onRead = failIo), Tag(onClose = failIo))) {
            val check = LibreNfcProbe(20_000) { now }
            assertEquals(LibreNfcStatus.FAILED, check.read(tag))
            assertEquals(LibreNfcStatus.FAILED, check.read(tag))
            assertEquals(1, tag.calls.count { it == "connect" })
            assertEquals(1, tag.calls.count { it == "close" })
        }
    }

    @Test fun cancellationPreventsAReadAndRejectsALateSuccess() {
        probe.cancel()
        val ignored = Tag()
        assertEquals(LibreNfcStatus.CANCELLED, probe.read(ignored))
        assertTrue(ignored.calls.isEmpty())
        val cancelled = LibreNfcProbe(20_000) { now }
        val beforeRead = Tag(onConnect = cancelled::cancel)
        assertEquals(LibreNfcStatus.CANCELLED, cancelled.read(beforeRead))
        assertEquals(listOf("connect", "close"), beforeRead.calls)
        val late = LibreNfcProbe(20_000) { now }
        val afterRead = Tag(onRead = late::cancel)
        assertEquals(LibreNfcStatus.CANCELLED, late.read(afterRead))
        assertArrayEquals(ByteArray(7), afterRead.response)
    }

    @Test fun timeoutCoversWaitingForTagConnectAndClose() {
        now = 20_000
        val ignored = Tag()
        assertEquals(LibreNfcStatus.TIMED_OUT, probe.read(ignored))
        assertTrue(ignored.calls.isEmpty())
        now = 0
        val slowConnect = Tag(onConnect = { now = 20_000 })
        assertEquals(LibreNfcStatus.TIMED_OUT, LibreNfcProbe(20_000) { now }.read(slowConnect))
        assertEquals(listOf("connect", "close"), slowConnect.calls)
        now = 0
        val slowClose = Tag(onClose = { now = 20_001 })
        assertEquals(LibreNfcStatus.TIMED_OUT, LibreNfcProbe(20_000) { now }.read(slowClose))
        assertArrayEquals(ByteArray(7), slowClose.response)
    }
}
