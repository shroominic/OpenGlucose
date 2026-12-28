package com.aidex.aidex_flutter

import android.Manifest
import android.app.AlertDialog
import android.content.pm.PackageManager
import android.graphics.Color
import android.net.Uri
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.result.ActivityResultLauncher
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.Preview
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.UUID
import java.util.concurrent.Executors

/** Foreground only. A permission callback or frame from a closed attempt cannot finish a later one. */
internal class SensorQrChannel(
    private val activity: ComponentActivity,
    messenger: BinaryMessenger,
) : DefaultLifecycleObserver {
    private val channel = MethodChannel(messenger, "com.openglucose.app/sensor_qr")
    private var pending: Attempt? = null

    init {
        activity.lifecycle.addObserver(this)
        channel.setMethodCallHandler { call, reply ->
            when (call.method) {
                "isAvailable" -> reply.success(available)
                // PickVisualMedia falls back to the system document picker on API 19+.
                "canPickPhoto" -> reply.success(true)
                "cancel" -> {
                    pending?.finish()
                    reply.success(null)
                }
                "scan", "pickPhoto" -> {
                    val photo = call.method == "pickPhoto"
                    if (!photo && !available) return@setMethodCallHandler reply.error("unavailable", null, null)
                    if (pending != null || !resumed) {
                        return@setMethodCallHandler reply.error("failed", null, null)
                    }
                    // The app language can differ from the system language.
                    val text = call.arguments as? Map<*, *>
                    val attempt = Attempt(reply, text)
                    pending = attempt
                    try {
                        attempt.begin(photo)
                    } catch (_: Exception) {
                        attempt.finish(error = "failed")
                    }
                }
                else -> reply.notImplemented()
            }
        }
    }

    private val available: Boolean
        get() = activity.packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY)
    private val resumed: Boolean
        get() = activity.lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED)

    override fun onResume(owner: LifecycleOwner) {
        pending?.showWhenReady()
    }

    override fun onPause(owner: LifecycleOwner) {
        // A permission sheet can pause the activity before any camera is open.
        if (pending?.showing == true || pending?.decodingPhoto == true) pending?.finish()
    }

    override fun onStop(owner: LifecycleOwner) {
        // Opening Android's photo picker stops the host activity.
        if (pending?.awaitingPhoto != true) pending?.finish()
    }

    fun close() {
        pending?.finish()
        activity.lifecycle.removeObserver(this)
        channel.setMethodCallHandler(null)
    }

    private inner class Attempt(private val reply: MethodChannel.Result, private val text: Map<*, *>?) {
        private val main = ContextCompat.getMainExecutor(activity)
        private val worker = Executors.newSingleThreadExecutor()
        private val timeout = Handler(Looper.getMainLooper())
        private var permission: ActivityResultLauncher<String>? = null
        private var picker: ActivityResultLauncher<PickVisualMediaRequest>? = null
        private var selected: Uri? = null
        private var photoRead: CancellationSignal? = null
        val decodingPhoto: Boolean get() = photoRead != null
        val awaitingPhoto: Boolean get() = picker != null && !decodingPhoto
        private var dialog: AlertDialog? = null
        private var provider: ProcessCameraProvider? = null
        private var analysis: ImageAnalysis? = null
        private var preview: Preview? = null
        private var authorized = false
        val showing: Boolean get() = dialog != null

        fun begin(photo: Boolean) {
            timeout.postDelayed({ finish(error = "failed") }, 90_000)
            if (photo) {
                picker = activity.activityResultRegistry.register(
                    "sensor-photo-" + UUID.randomUUID(), ActivityResultContracts.PickVisualMedia(),
                ) { uri ->
                    if (pending !== this) return@register
                    if (uri == null) return@register finish()
                    selected = uri
                    showWhenReady()
                }
                picker?.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))
                return
            }
            val camera = Manifest.permission.CAMERA
            if (activity.checkSelfPermission(camera) == PackageManager.PERMISSION_GRANTED) {
                authorized = true
                showWhenReady()
                return
            }
            permission = activity.activityResultRegistry.register(
                "sensor-qr-" + UUID.randomUUID(), ActivityResultContracts.RequestPermission(),
            ) { granted ->
                if (!granted) return@register finish(error = "denied")
                authorized = true
                showWhenReady()
            }
            permission?.launch(camera)
        }

        fun showWhenReady() {
            if (pending !== this || !resumed) return
            selected?.let { uri ->
                selected = null
                val signal = CancellationSignal()
                photoRead = signal
                worker.execute {
                    val code = try {
                        SensorQrPhoto.read(activity.applicationContext, uri, signal)
                    } catch (_: Exception) {
                        null
                    } catch (_: OutOfMemoryError) {
                        null
                    }
                    main.execute {
                        if (!resumed) finish()
                        else if (code == null) finish(error = "unreadable")
                        else finish(value = code)
                    }
                }
                return
            }
            if (!authorized || showing) return
            try {
                val view = PreviewView(activity).apply {
                    implementationMode = PreviewView.ImplementationMode.COMPATIBLE
                    scaleType = PreviewView.ScaleType.FIT_CENTER
                    minimumHeight = (activity.resources.displayMetrics.heightPixels * 0.40).toInt()
                    setBackgroundColor(Color.BLACK)
                }
                dialog = AlertDialog.Builder(activity)
                    .setTitle(text?.get("title") as? String)
                    .setMessage(text?.get("hint") as? String)
                    .setView(view)
                    .setNegativeButton(text?.get("cancel") as? String ?: activity.getString(android.R.string.cancel)) { _, _ -> finish() }
                    .setOnCancelListener { finish() }
                    .create().apply {
                        window?.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        show()
                    }
                val camera = ProcessCameraProvider.getInstance(activity)
                camera.addListener({
                    if (pending !== this || !resumed) return@addListener
                    try {
                        connect(camera.get(), view)
                    } catch (_: Exception) {
                        finish(error = "unavailable")
                    }
                }, main)
            } catch (_: Exception) {
                finish(error = "failed")
            }
        }

        private fun connect(source: ProcessCameraProvider, view: PreviewView) {
            provider = source
            val selector = if (source.hasCamera(CameraSelector.DEFAULT_BACK_CAMERA)) {
                CameraSelector.DEFAULT_BACK_CAMERA
            } else {
                CameraSelector.DEFAULT_FRONT_CAMERA
            }
            val display = Preview.Builder().build()
            preview = display
            display.setSurfaceProvider(view.surfaceProvider)
            val scanner = ImageAnalysis.Builder()
                .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                .build()
            analysis = scanner
            scanner.setAnalyzer(worker) { image ->
                try {
                    val plane = image.planes.first()
                    if (plane.pixelStride != 1) return@setAnalyzer
                    val code = SensorQrDecoder.decode(plane.buffer, image.width, image.height, plane.rowStride)
                    if (code != null) main.execute { finish(value = code.takeIf { resumed }) }
                } catch (_: Exception) {
                    main.execute { finish(error = "failed") }
                } finally {
                    image.close()
                }
            }
            source.bindToLifecycle(activity, selector, display, scanner)
        }

        fun finish(value: String? = null, error: String? = null) {
            if (pending !== this) return
            pending = null
            timeout.removeCallbacksAndMessages(null)
            permission?.unregister()
            picker?.unregister()
            selected = null
            photoRead?.cancel()
            analysis?.clearAnalyzer()
            provider?.unbind(*listOfNotNull(preview, analysis).toTypedArray())
            worker.shutdown()
            dialog?.dismiss()
            if (error != null) reply.error(error, null, null) else reply.success(value)
        }
    }
}
