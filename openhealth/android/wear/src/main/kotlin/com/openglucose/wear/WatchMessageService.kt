package com.openglucose.wear

import android.content.ComponentName
import android.os.Handler
import android.os.Looper
import androidx.wear.watchface.complications.datasource.ComplicationDataSourceUpdateRequester
import com.google.android.gms.tasks.Task
import com.google.android.gms.tasks.Tasks
import com.google.android.gms.wearable.CapabilityInfo
import com.google.android.gms.wearable.Wearable
import com.google.android.gms.wearable.WearableListenerService

/** The Data Layer authenticates the application package and signing key on each end. */
class WatchMessageService : WearableListenerService() {
    override fun onRequest(nodeId: String, path: String, request: ByteArray): Task<ByteArray> {
        if (path != WearMessage.READY && path != WearMessage.REPLACE) {
            return Tasks.forResult(byteArrayOf(0))
        }
        return Wearable.getNodeClient(this).connectedNodes.continueWith { task ->
            val nearby = task.isSuccessful && task.result.any { it.isNearby && it.id == nodeId }
            val accepted = when {
                !nearby || !isUnlocked() -> {
                    clear()
                    false
                }
                path == WearMessage.READY -> request.isEmpty() && hasActiveSlots()
                else -> receive(request)
            }
            byteArrayOf(if (accepted) 1 else 0)
        }
    }

    private fun receive(request: ByteArray): Boolean {
        val message = WearMessage.decode(request, System.currentTimeMillis()) ?: return false
        val accepted = liveDisplay.apply(message, hasActiveSlots())
        refresh()
        return accepted
    }

    override fun onCapabilityChanged(info: CapabilityInfo) {
        if (info.name == WearMessage.PHONE_CAPABILITY && info.nodes.none { it.isNearby }) {
            Handler(Looper.getMainLooper()).post { clear() }
        }
    }

    private fun clear() {
        liveDisplay.clear(System.currentTimeMillis())
        refresh()
    }

    private fun refresh() {
        ComplicationDataSourceUpdateRequester.create(
            this, ComponentName(this, GlucoseComplication::class.java),
        ).requestUpdateAll()
    }
}
