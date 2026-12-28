package com.aidex.aidex_flutter

import androidx.activity.ComponentActivity
import io.flutter.plugin.common.BinaryMessenger

/** Store and ordinary development builds have no installer or update channel. */
internal class AppUpdateChannel(
    @Suppress("UNUSED_PARAMETER") activity: ComponentActivity,
    @Suppress("UNUSED_PARAMETER") messenger: BinaryMessenger,
) {
    fun close() = Unit
}
