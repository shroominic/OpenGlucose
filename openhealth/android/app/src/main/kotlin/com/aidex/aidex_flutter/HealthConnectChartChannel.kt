package com.aidex.aidex_flutter

import android.content.Intent
import android.health.connect.HealthConnectManager
import android.net.Uri
import android.os.Build
import androidx.activity.ComponentActivity
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.HealthConnectFeatures
import androidx.health.connect.client.PermissionController
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull

/** One permission per explicit request. A refresh never opens a permission sheet. */
internal class HealthConnectChartChannel(
    private val activity: ComponentActivity,
    messenger: BinaryMessenger,
) : DefaultLifecycleObserver {
    private val channel = MethodChannel(messenger, "openglucose/health_chart")
    private val reads = ChartReads()
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var pending: Pair<String, MethodChannel.Result>? = null
    private val launcher = activity.registerForActivityResult(
        PermissionController.createRequestPermissionResultContract(),
    ) { granted ->
        val (permission, reply) = pending ?: return@registerForActivityResult
        pending = null
        if (permission in granted) reply.success(true) else reply.failure("denied")
    }

    init {
        activity.lifecycle.addObserver(this)
        channel.setMethodCallHandler(::handle)
    }

    private fun handle(call: MethodCall, reply: MethodChannel.Result) {
        if (call.method == "openSettings") {
            reply.success(call.arguments == null && openSettings())
            return
        }
        if (call.method != "read" && call.method != "authorize" && call.method != "cancel") {
            reply.notImplemented()
            return
        }
        val args = call.arguments as? Map<*, *> ?: return reply.failure("invalid_request")
        val kind = ChartKind.entries.firstOrNull { it.wire == args["kind"] }
            ?: return reply.failure("invalid_request")
        if (call.method == "cancel") {
            if (args.size != 1) return reply.failure("invalid_request")
            reads.cancel(kind)
            return reply.success(true)
        }
        val query = if (call.method == "read") {
            HealthChartQuery.parse(args) ?: return reply.failure("invalid_request")
        } else {
            if (args.size != 1) return reply.failure("invalid_request")
            null
        }
        if (!inForeground) return reply.failure("inactive")
        val job = scope.launch(start = CoroutineStart.LAZY) {
            try {
                if (HealthConnectClient.getSdkStatus(activity) != HealthConnectClient.SDK_AVAILABLE) {
                    return@launch reply.failure("unavailable")
                }
                val client = HealthConnectClient.getOrCreate(activity.applicationContext)
                if (kind == ChartKind.MINDFUL &&
                    client.features.getFeatureStatus(HealthConnectFeatures.FEATURE_MINDFULNESS_SESSION) !=
                    HealthConnectFeatures.FEATURE_STATUS_AVAILABLE
                ) return@launch reply.failure("unavailable")
                val permission = kind.permission
                val granted = withTimeoutOrNull(10_000) {
                    client.permissionController.getGrantedPermissions()
                } ?: return@launch reply.failure("read_failed")
                if (!inForeground) return@launch reply.failure("inactive")
                if (query == null) {
                    if (permission in granted) return@launch reply.success(true)
                    if (pending != null) return@launch reply.failure("busy")
                    pending = permission to reply
                    try {
                        launcher.launch(setOf(permission))
                    } catch (error: Exception) {
                        pending = null
                        throw error
                    }
                    return@launch
                }
                if (permission !in granted) return@launch reply.failure("denied")
                val rows = withTimeoutOrNull(18_000) {
                    withContext(Dispatchers.IO) { query.read(client) }
                } ?: return@launch reply.failure("read_failed")
                if (inForeground) reply.success(rows) else reply.failure("inactive")
            } catch (_: CancellationException) {
                reply.failure("inactive")
            } catch (_: SecurityException) {
                reply.failure("denied")
            } catch (_: UnsupportedOperationException) {
                reply.failure("unavailable")
            } catch (_: Exception) {
                // Provider messages may contain identifiers or health records.
                reply.failure("read_failed")
            }
        }
        if (query != null) reads.track(kind, job)
        job.start()
    }

    private val inForeground: Boolean
        get() = activity.lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED)

    private fun MethodChannel.Result.failure(code: String) =
        error(code, "Health Connect request failed.", null)

    private fun openSettings(): Boolean {
        if (!inForeground) return false
        fun launch(intent: Intent) = try {
            activity.startActivity(intent)
            true
        } catch (_: RuntimeException) {
            false
        }
        return try {
            when (HealthConnectClient.getSdkStatus(activity)) {
                HealthConnectClient.SDK_AVAILABLE -> {
                    val opened = Build.VERSION.SDK_INT >= 34 && launch(
                        Intent(HealthConnectManager.ACTION_MANAGE_HEALTH_PERMISSIONS)
                            .putExtra(Intent.EXTRA_PACKAGE_NAME, activity.packageName),
                    )
                    opened || launch(Intent(HealthConnectClient.ACTION_HEALTH_CONNECT_SETTINGS))
                }
                HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED -> {
                    val provider = "com.google.android.apps.healthdata"
                    launch(Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=$provider"))
                        .setPackage("com.android.vending")) ||
                        launch(Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/store/apps/details?id=$provider")))
                }
                else -> false
            }
        } catch (_: RuntimeException) {
            false
        }
    }

    override fun onPause(owner: LifecycleOwner) {
        // An already-launched system permission sheet can temporarily pause us.
        // Keep its callback, but stop ongoing queries until the next foreground read.
        reads.cancelAll()
    }

    fun close() {
        activity.lifecycle.removeObserver(this)
        channel.setMethodCallHandler(null)
        scope.cancel()
        launcher.unregister()
        pending?.second?.failure("inactive")
        pending = null
    }
}

/** Main-thread only. Completion of an old read must never untrack its replacement. */
internal class ChartReads {
    private val jobs = mutableMapOf<ChartKind, Job>()

    fun track(kind: ChartKind, job: Job) {
        jobs.put(kind, job)?.cancel()
        job.invokeOnCompletion { jobs.remove(kind, job) }
    }

    fun cancel(kind: ChartKind) {
        jobs.remove(kind)?.cancel()
    }

    fun cancelAll() {
        jobs.values.toList().forEach { it.cancel() }
        jobs.clear()
    }
}
