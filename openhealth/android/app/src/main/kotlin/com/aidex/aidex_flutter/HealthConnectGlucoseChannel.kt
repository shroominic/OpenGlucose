package com.aidex.aidex_flutter

import androidx.activity.ComponentActivity
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.records.BloodGlucoseRecord
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.UUID
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Write-only bridge. Only "authorize" may open a permission sheet. */
internal class HealthConnectGlucoseChannel(
    private val activity: ComponentActivity,
    messenger: BinaryMessenger,
) : DefaultLifecycleObserver {
    private val channel = MethodChannel(messenger, "openglucose/health_connect_glucose")
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val client by lazy { HealthConnectClient.getOrCreate(activity.applicationContext) }
    private val requests = GlucoseRequests(
        scope = scope,
        foreground = { activity.lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED) },
        checkPermission = {
            if (HealthConnectClient.getSdkStatus(activity) != HealthConnectClient.SDK_AVAILABLE) {
                null
            } else {
                GlucoseBatch.permission in client.permissionController.getGrantedPermissions()
            }
        },
        askPermission = ::askPermission,
        insert = { records ->
            withContext(Dispatchers.IO) { client.insertRecords(records).recordIdsList }
        },
    )

    init {
        activity.lifecycle.addObserver(this)
        channel.setMethodCallHandler { call, reply ->
            requests.handle(call.method, call.arguments, reply)
        }
    }

    private suspend fun askPermission(): Boolean {
        val decision = CompletableDeferred<Boolean>()
        val launcher = activity.activityResultRegistry.register(
            "glucose-export-${UUID.randomUUID()}",
            PermissionController.createRequestPermissionResultContract(),
        ) { granted -> decision.complete(GlucoseBatch.permission in granted) }
        return try {
            launcher.launch(setOf(GlucoseBatch.permission))
            decision.await()
        } finally {
            launcher.unregister()
        }
    }

    override fun onPause(owner: LifecycleOwner) = requests.pause()

    override fun onDestroy(owner: LifecycleOwner) = close()

    fun close() {
        if (requests.closed) return
        activity.lifecycle.removeObserver(this)
        channel.setMethodCallHandler(null)
        requests.close()
        scope.cancel()
    }
}

/** Main thread only. A delayed provider reply must never settle a later sync. */
internal class GlucoseRequests(
    private val scope: CoroutineScope,
    private val foreground: () -> Boolean,
    private val checkPermission: suspend () -> Boolean?,
    private val askPermission: suspend () -> Boolean,
    private val insert: suspend (List<BloodGlucoseRecord>) -> List<String>,
    private val waitForDeadline: suspend (Long) -> Unit = { delay(it) },
) {
    private var pending: Attempt? = null
    var closed = false
        private set

    fun handle(method: String, args: Any?, reply: MethodChannel.Result) {
        if (method != "authorize" && method != "hasAuthorization" && method != "write") {
            return reply.notImplemented()
        }
        if (closed || !foreground()) return reply.failure("inactive")
        if (pending != null) return reply.failure("busy")
        if (method != "write" && args != null) return reply.failure("invalid_request")
        val records = if (method == "write") {
            GlucoseBatch.parse(args) ?: return reply.failure("invalid_request")
        } else null

        val request = Attempt(reply)
        pending = request
        // Settle Flutter even if a provider call does not cooperate with cancellation.
        request.deadline = scope.launch {
            waitForDeadline(if (method == "authorize") 90_000 else 20_000)
            request.fail(if (method == "authorize") "authorization_timeout" else "write_failed")
        }
        request.worker = scope.launch {
            try {
                val granted = checkPermission() ?: return@launch request.fail("unavailable")
                if (pending !== request || !foreground()) return@launch request.fail("inactive")
                if (records == null) {
                    if (method == "authorize" && !granted) {
                        request.waitingForSheet = true
                        request.succeed(askPermission())
                    } else {
                        request.succeed(granted)
                    }
                    return@launch
                }
                if (!granted) return@launch request.fail("denied")
                val ids = insert(records)
                if (!foreground()) return@launch request.fail("inactive")
                // One atomic transaction. Never advance a cursor past an incomplete reply.
                if (ids.size != records.size || ids.any { it.isBlank() } || ids.toSet().size != ids.size) {
                    return@launch request.fail("write_failed")
                }
                request.succeed(records.size)
            } catch (_: CancellationException) {
                request.fail("inactive")
            } catch (_: SecurityException) {
                request.fail("denied")
            } catch (_: UnsupportedOperationException) {
                request.fail("unavailable")
            } catch (_: Exception) {
                // Platform messages may contain health data or provider identifiers.
                request.fail("write_failed")
            }
        }
    }

    fun pause() {
        // Launching the system permission activity also pauses the app.
        pending?.takeUnless { it.waitingForSheet }?.fail("inactive")
    }

    fun close() {
        closed = true
        pending?.fail("inactive")
    }

    private fun MethodChannel.Result.failure(code: String) =
        error(code, "Health Connect export failed.", null)

    private inner class Attempt(private val reply: MethodChannel.Result) {
        var deadline: Job? = null
        var worker: Job? = null
        var waitingForSheet = false

        fun fail(code: String) = finish { reply.failure(code) }
        fun succeed(value: Any) = finish { reply.success(value) }

        private fun finish(send: () -> Unit) {
            if (pending !== this) return
            pending = null
            deadline?.cancel()
            worker?.cancel()
            send()
        }
    }
}
