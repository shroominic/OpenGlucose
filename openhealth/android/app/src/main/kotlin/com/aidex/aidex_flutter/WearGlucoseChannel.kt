package com.aidex.aidex_flutter

import android.content.Context
import com.google.android.gms.tasks.Task
import com.google.android.gms.wearable.CapabilityClient
import com.google.android.gms.wearable.Wearable
import com.openglucose.wear.WearMessage
import com.openglucose.wear.WearReading
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.coroutines.resume
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withTimeoutOrNull

/** Messages are transient. Never create a replicated DataItem or an offline queue. */
internal class WearGlucoseChannel(context: Context, messenger: BinaryMessenger) {
    private val app = context.applicationContext
    private val channel = MethodChannel(messenger, "openglucose/wear_glucose")
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var pending: Job? = null
    private val delivery = WearDelivery(
        nearby = {
            Wearable.getCapabilityClient(app)
                .getCapability(WearMessage.WATCH_CAPABILITY, CapabilityClient.FILTER_REACHABLE)
                .resultOrNull()?.nodes.orEmpty().filter { it.isNearby }.map { it.id }
        },
        request = { id, path, body ->
            Wearable.getMessageClient(app).sendRequest(id, path, body)
                .resultOrNull()?.singleOrNull() == 1.toByte()
        },
    )

    init {
        channel.setMethodCallHandler(::handle)
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        val reading = when (call.method) {
            "update" -> WearReading.fromFlutter(call.arguments, System.currentTimeMillis())
                ?: return result.success(false)
            "clear" -> if (call.arguments == null) null else return result.success(false)
            else -> return result.notImplemented()
        }
        pending?.cancel()
        pending = scope.launch {
            var sent = false
            try {
                sent = delivery.send(reading)
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (_: Exception) {
                // Missing Play services or failed discovery is not delivery.
            } finally {
                result.success(sent)
            }
        }
    }

    private suspend fun <T> Task<T>.resultOrNull(): T? = suspendCancellableCoroutine { next ->
        addOnCompleteListener { task ->
            if (next.isActive) next.resume(if (task.isSuccessful) task.result else null)
        }
    }

    fun close() {
        channel.setMethodCallHandler(null)
        scope.cancel()
    }
}

internal class WearDelivery(
    private val nearby: suspend () -> List<String>,
    private val request: suspend (String, String, ByteArray) -> Boolean,
    private val timeoutMs: Long = 5_000,
    private val now: () -> Long = System::currentTimeMillis,
) {
    private var lastSent = 0L

    suspend fun send(reading: WearReading?): Boolean {
        // Start every watch under the same deadline, including on opt-out. All
        // children inherit the channel's main dispatcher and cancellation.
        var accepted = false
        withTimeoutOrNull(timeoutMs) {
            for (watch in nearby()) {
                launch {
                    try {
                        if (sendTo(watch, reading)) accepted = true
                    } catch (cancelled: CancellationException) {
                        throw cancelled
                    } catch (_: Exception) {
                        // A failed watch must not cancel delivery to another.
                    }
                }
            }
        }
        // Keep acknowledgements received before another watch timed out.
        return accepted
    }

    private suspend fun sendTo(watch: String, reading: WearReading?): Boolean {
        if (reading != null) {
            // Probe with an empty body before revealing any reading. Recheck
            // reachability after waking the watch and before sending data.
            if (!request(watch, WearMessage.READY, byteArrayOf()) || watch !in nearby()) return false
        }
        currentCoroutineContext().ensureActive()
        val at = now()
        if (reading != null && !reading.isCurrent(at)) return false
        lastSent = maxOf(at, lastSent + 1)
        return request(watch, WearMessage.REPLACE, WearMessage(lastSent, reading).encode())
    }
}
