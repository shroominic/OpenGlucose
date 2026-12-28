package com.aidex.aidex_flutter

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageInstaller
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.activity.ComponentActivity
import androidx.activity.result.contract.ActivityResultContracts
import androidx.lifecycle.Lifecycle
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout

/** Only the direct APK registers this channel. Dart never supplies a URL, file or Intent. */
internal class AppUpdateChannel(
    private val activity: ComponentActivity,
    messenger: BinaryMessenger,
) {
    private val channel = MethodChannel(messenger, "openglucose/github_updates")
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val pm = activity.packageManager
    private var offer: GitHubRelease? = null
    private var task: Job? = null

    init {
        channel.setMethodCallHandler { call, result ->
            when {
                call.method == "available" -> result.success(true)
                call.method == "cancel" -> {
                    task?.cancel()
                    result.success(null)
                }
                task?.isActive == true -> result.error("busy", null, null)
                else -> task = scope.launch {
                    try {
                        when (call.method) {
                            "check" -> {
                                offer = null
                                offer = withContext(Dispatchers.IO) {
                                    val info = installed()
                                    GitHubRelease.latest(
                                        requireNotNull(info.versionName).removeSuffix("-debug"), info.code(),
                                    )
                                }
                                result.success(offer?.let {
                                    mapOf("version" to it.version, "size" to it.size,
                                        "permission" to !pm.canRequestPackageInstalls())
                                })
                            }
                            "install" -> {
                                val update = checkNotNull(offer)
                                check(call.arguments == update.version && foreground())
                                result.success(install(update))
                            }
                            else -> result.notImplemented()
                        }
                    } catch (_: CancellationException) {
                        result.success("cancelled")
                    } catch (_: Exception) {
                        result.error("unavailable", null, null)
                    }
                }
            }
        }
    }

    fun close() {
        channel.setMethodCallHandler(null)
        scope.cancel()
    }

    private fun foreground() = activity.lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED)

    private suspend fun allowInstall(): Boolean {
        if (pm.canRequestPackageInstalls()) return true
        val returned = CompletableDeferred<Unit>()
        val launcher = activity.activityResultRegistry.register(
            "allow-openglucose-update", ActivityResultContracts.StartActivityForResult(),
        ) { returned.complete(Unit) }
        try {
            launcher.launch(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.fromParts("package", activity.packageName, null)))
            returned.await()
        } finally {
            launcher.unregister()
        }
        return pm.canRequestPackageInstalls()
    }

    @Suppress("DEPRECATION")
    private fun installed() = pm.getPackageInfo(activity.packageName, signatureFlags())

    private suspend fun install(update: GitHubRelease): String {
        if (!allowInstall()) return "denied"
        val installer = pm.packageInstaller
        val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
        params.setAppPackageName(activity.packageName)
        params.setSize(update.size)
        if (Build.VERSION.SDK_INT >= 31) {
            params.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_REQUIRED)
        }
        var sessionId = -1
        try {
            withContext(Dispatchers.IO) {
                val job = currentCoroutineContext()
                val dir = File(activity.cacheDir, "apk-update").apply { mkdirs() }
                // Remove any partial file left by process death.
                dir.listFiles()?.forEach { it.delete() }
                val apk = File.createTempFile("update-", ".apk", dir)
                try {
                    var last = -1
                    update.download(apk) { percent ->
                        job.ensureActive()
                        if (percent != last) {
                            last = percent
                            scope.launch {
                                if (job[Job]?.isActive == true) channel.invokeMethod("progress", percent)
                            }
                        }
                    }
                    @Suppress("DEPRECATION")
                    val archive = checkNotNull(pm.getPackageArchiveInfo(apk.path, signatureFlags()))
                    check(installed().identity().accepts(archive.identity(), update))
                    job.ensureActive()
                    sessionId = installer.createSession(params)
                    installer.openSession(sessionId).use { session ->
                        session.openWrite("base.apk", 0, update.size).use { output ->
                            apk.inputStream().use { it.copyTo(output) }
                            session.fsync(output)
                        }
                    }
                } finally {
                    apk.delete()
                }
            }
            check(foreground() && pm.canRequestPackageInstalls())
            val status = CompletableDeferred<Int>()
            val id = sessionId
            val callback = Intent(activity, UpdateResultReceiver::class.java)
            // Android adds the install result. Only this private receiver can handle it.
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0)
            val sender = PendingIntent.getBroadcast(activity, id, callback, flags)
            UpdateResultReceiver.listeners[id] = { intent ->
                val code = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)
                if (code == PackageInstaller.STATUS_PENDING_USER_ACTION) {
                    try {
                        check(foreground())
                        @Suppress("DEPRECATION")
                        val confirm = checkNotNull(intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT))
                        activity.startActivity(confirm)
                    } catch (_: Exception) {
                        status.complete(PackageInstaller.STATUS_FAILURE)
                    }
                } else {
                    status.complete(code)
                }
            }
            try {
                installer.openSession(id).use { it.commit(sender.intentSender) }
                return when (withTimeout(300_000) { status.await() }) {
                    PackageInstaller.STATUS_SUCCESS -> {
                        sessionId = -1
                        "installed"
                    }
                    PackageInstaller.STATUS_FAILURE_ABORTED -> "cancelled"
                    else -> error("Install failed")
                }
            } finally {
                UpdateResultReceiver.listeners.remove(id)
                sender.cancel()
            }
        } finally {
            if (sessionId >= 0) runCatching { installer.abandonSession(sessionId) }
        }
    }
}

class UpdateResultReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        listeners[intent.getIntExtra(PackageInstaller.EXTRA_SESSION_ID, -1)]?.invoke(intent)
    }

    companion object {
        // Both creation and delivery run on the main thread. Never launch an installer
        // after process death or if the requesting activity is gone.
        internal val listeners = mutableMapOf<Int, (Intent) -> Unit>()
    }
}

@Suppress("DEPRECATION")
private fun signatureFlags() = if (Build.VERSION.SDK_INT >= 28) {
    PackageManager.GET_SIGNING_CERTIFICATES
} else PackageManager.GET_SIGNATURES

@Suppress("DEPRECATION")
private fun PackageInfo.code() = if (Build.VERSION.SDK_INT >= 28) longVersionCode else versionCode.toLong()

@Suppress("DEPRECATION")
private fun PackageInfo.identity(): ApkIdentity {
    val current = if (Build.VERSION.SDK_INT >= 28) signingInfo?.apkContentsSigners else signatures
    return ApkIdentity(packageName, versionName, code(), current?.map { it.toCharsString() }.orEmpty())
}

internal class ApkIdentity(
    private val name: String,
    private val version: String?,
    private val code: Long,
    private val signers: List<String>,
) {
    fun accepts(apk: ApkIdentity, release: GitHubRelease) =
        name == "com.openglucose.app" && name == apk.name &&
            apk.version == release.version && apk.code == release.code && apk.code > code &&
            signers.size == 1 && signers.first().isNotBlank() && signers == apk.signers
}
