package com.aidex.aidex_flutter

import android.nfc.NfcAdapter
import android.nfc.Tag
import android.nfc.tech.NfcV
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import androidx.activity.ComponentActivity
import androidx.lifecycle.Lifecycle
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.asExecutor

/** No background tag intent, saved reader state, raw-data callback or NFC write path. */
internal class LibreNfcChannel(
    private val activity: ComponentActivity,
    messenger: BinaryMessenger,
) {
    private val channel = MethodChannel(messenger, "com.openglucose.app/libre_nfc")
    private val main = Handler(Looper.getMainLooper())
    private val io = Dispatchers.IO.asExecutor()
    private var pending: Attempt? = null
    private var reading = false
    private var closed = false

    init {
        channel.setMethodCallHandler(::handle)
    }

    private inner class Attempt(
        val id: Long,
        val reply: MethodChannel.Result,
        val adapter: NfcAdapter,
    ) {
        val probe = LibreNfcProbe(SystemClock.elapsedRealtime() + TIMEOUT_MS, SystemClock::elapsedRealtime)
        val timeout = Runnable { finish(this, LibreNfcStatus.TIMED_OUT) }
        var tag: NfcV? = null
    }

    private val foreground: Boolean
        get() = activity.lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED)

    private fun adapter(): NfcAdapter? = try {
        NfcAdapter.getDefaultAdapter(activity)
    } catch (_: RuntimeException) {
        null
    }

    private fun handle(call: MethodCall, reply: MethodChannel.Result) {
        if (call.method == "isAvailable") {
            return reply.success(!closed && call.arguments == null && adapter() != null)
        }
        if (call.method != "scan" && call.method != "cancel") return reply.notImplemented()
        val id = when (val arg = call.arguments) {
            is Int -> arg.toLong()
            is Long -> arg
            else -> return reply.success(LibreNfcStatus.FAILED.wire)
        }
        if (call.method == "cancel") {
            if (pending?.id == id) cancel()
            return reply.success(null)
        }
        if (closed || !foreground || pending != null || reading || id < 1) {
            return reply.success(LibreNfcStatus.UNAVAILABLE.wire)
        }
        val adapter = adapter() ?: return reply.success(LibreNfcStatus.UNAVAILABLE.wire)
        val attempt = Attempt(id, reply, adapter)
        try {
            if (!adapter.isEnabled) return reply.success(LibreNfcStatus.DISABLED.wire)
            pending = attempt
            main.postDelayed(attempt.timeout, TIMEOUT_MS)
            adapter.enableReaderMode(
                activity, { tag -> main.post { onTag(attempt, tag) } },
                NfcAdapter.FLAG_READER_NFC_V or NfcAdapter.FLAG_READER_SKIP_NDEF_CHECK,
                null,
            )
        } catch (_: RuntimeException) {
            if (pending === attempt) finish(attempt, LibreNfcStatus.FAILED)
            else reply.success(LibreNfcStatus.UNAVAILABLE.wire)
        }
    }

    private fun onTag(attempt: Attempt, tag: Tag) {
        if (pending !== attempt || reading) return
        if (!foreground) return cancel()
        attempt.probe.stopped()?.let { return finish(attempt, it) }
        if (!LibreNfcProbe.acceptsManufacturer(tag.id)) return finish(attempt, LibreNfcStatus.UNSUPPORTED)
        val radio = try {
            NfcV.get(tag)
        } catch (_: RuntimeException) {
            null
        } ?: return finish(attempt, LibreNfcStatus.FAILED)
        attempt.tag = radio
        reading = true
        io.execute {
            val status = attempt.probe.read(object : LibrePatchTag {
                override fun connect() = radio.connect()
                override fun transceive(request: ByteArray): ByteArray = radio.transceive(request)
                override fun close() = radio.close()
            })
            main.post {
                reading = false
                finish(attempt, status)
            }
        }
    }

    private fun finish(attempt: Attempt, result: LibreNfcStatus) {
        if (pending !== attempt) return
        pending = null
        main.removeCallbacks(attempt.timeout)
        var status = if (foreground) attempt.probe.stopped() ?: result else LibreNfcStatus.CANCELLED
        attempt.probe.cancel()
        attempt.tag?.let { radio ->
            attempt.tag = null
            // The worker normally closes the radio. Interrupt blocked I/O on
            // timeout or cancellation and keep new scans blocked until it exits.
            if (reading) io.execute { runCatching { radio.close() } }
            // Before leaving reader mode, ask Android to avoid redispatching
            // this same tag to another app while the phone is still touching it.
            // A tag already out of range must not prevent reader cleanup.
            try {
                attempt.adapter.ignore(radio.tag, TAG_REMOVAL_DEBOUNCE_MS, null, null)
            } catch (_: RuntimeException) {
                // Best effort. The radio or NFC service may already be gone.
            }
        }
        try {
            attempt.adapter.disableReaderMode(activity)
        } catch (_: RuntimeException) {
            closed = true
            status = LibreNfcStatus.FAILED
        }
        attempt.reply.success(status.wire)
    }

    fun cancel() {
        pending?.let { finish(it, LibreNfcStatus.CANCELLED) }
    }

    fun dispose() {
        closed = true
        cancel()
        channel.setMethodCallHandler(null)
    }

    private companion object {
        const val TIMEOUT_MS = 20_000L
        const val TAG_REMOVAL_DEBOUNCE_MS = 500
    }
}
