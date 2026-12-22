package com.aidex.aidex_flutter

import java.io.Closeable
import java.util.concurrent.atomic.AtomicBoolean

/** The entire native response vocabulary. No tag or sensor data crosses the channel. */
internal enum class LibreNfcStatus(val wire: String) {
    GEN1("libre2Gen1"),
    UNSUPPORTED("unsupported"),
    UNAVAILABLE("unavailable"),
    DISABLED("disabled"),
    CANCELLED("cancelled"),
    TIMED_OUT("timedOut"),
    FAILED("failed"),
}

internal interface LibrePatchTag : Closeable {
    fun connect()
    fun transceive(request: ByteArray): ByteArray
}

/**
 * One manufacturer-filtered, read-only ISO 15693 model query.
 * The reviewed Libre 2 Gen1 signatures come from Libre2Gen1ReadTransaction
 * (a001c96). No activation, memory read, enrollment, pairing or retry.
 */
internal class LibreNfcProbe(private val deadline: Long, private val clock: () -> Long) {
    private val used = AtomicBoolean(false)
    @Volatile private var cancelled = false

    fun cancel() {
        cancelled = true
    }

    fun stopped(): LibreNfcStatus? = when {
        cancelled -> LibreNfcStatus.CANCELLED
        clock() >= deadline -> LibreNfcStatus.TIMED_OUT
        else -> null
    }

    fun read(tag: LibrePatchTag): LibreNfcStatus {
        if (!used.compareAndSet(false, true)) return LibreNfcStatus.FAILED
        stopped()?.let { return it }
        val status = try {
            tag.use {
                it.connect()
                stopped()?.let { reason -> return@use reason }
                val response = it.transceive(byteArrayOf(0x02, 0xa1.toByte(), 0x07))
                try {
                    identify(response)
                } finally {
                    response.fill(0)
                }
            }
        } catch (_: Exception) {
            // This includes tag loss, a partial connect and an uncertain close.
            // Never propagate an NFC exception message or its cause.
            LibreNfcStatus.FAILED
        }
        return stopped() ?: status
    }

    companion object {
        // Android supplies the ISO 15693 UID in least-significant-byte order.
        fun acceptsManufacturer(uid: ByteArray?): Boolean =
            uid != null && uid.size == 8 && uid[7] == 0xe0.toByte() && uid[6] == 0x07.toByte()

        private fun identify(response: ByteArray): LibreNfcStatus {
            if (response.size != 7 || response[0] != 0.toByte()) return LibreNfcStatus.FAILED
            val model = ((response[1].toInt() and 0xff) shl 16) or
                ((response[2].toInt() and 0xff) shl 8) or (response[3].toInt() and 0xff)
            return when (model) {
                0x9d0830, 0xc50930, 0x7f0e30 -> LibreNfcStatus.GEN1
                else -> LibreNfcStatus.UNSUPPORTED
            }
        }
    }
}
