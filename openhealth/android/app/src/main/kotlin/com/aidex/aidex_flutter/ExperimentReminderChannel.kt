package com.aidex.aidex_flutter

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.activity.ComponentActivity
import androidx.activity.result.ActivityResultLauncher
import androidx.activity.result.contract.ActivityResultContracts
import androidx.lifecycle.Lifecycle
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

private const val CHANNEL = "openglucose.reminders"
private const val ID = 64103 // Separate from the foreground service and its launch intent.
private const val EXPIRY_MS = 30 * 60 * 1000L

internal data class ExperimentReminder(val at: Long, val body: String) {
    fun canSchedule(now: Long) = at > now && at <= now + 2 * 60 * 60 * 1000L

    fun canDeliver(now: Long) = now >= at && now - at < EXPIRY_MS

    companion object {
        fun parse(arguments: Any?): ExperimentReminder? {
            val args = arguments as? Map<*, *> ?: return null
            if (args.size != 2) return null
            val at = args["at"] as? Long ?: return null
            val body = args["body"] as? String ?: return null
            if (at <= 0 || body.isBlank() || body.length > 120) return null
            return ExperimentReminder(at, body)
        }
    }
}

/** A permission response must never re-arm a reminder cancelled while the sheet was open. */
internal class ExperimentReminderChannel(
    private val activity: ComponentActivity,
    messenger: BinaryMessenger,
) {
    private val channel = MethodChannel(messenger, "com.openglucose.app/experiment_reminder")
    private var abandon: (() -> Unit)? = null

    init {
        channel.setMethodCallHandler(::handle)
    }

    fun close() {
        abandon?.invoke()
        channel.setMethodCallHandler(null)
    }

    private fun handle(call: MethodCall, reply: MethodChannel.Result) {
        if (call.method == "cancel") {
            abandon?.invoke()
            try {
                cancelReminder(activity)
                reply.success(null)
            } catch (_: RuntimeException) {
                reply.error("cancel_failed", "Could not cancel reminder.", null)
            }
            return
        }
        if (call.method != "schedule") return reply.notImplemented()
        val reminder = ExperimentReminder.parse(call.arguments)
        if (reminder == null || !reminder.canSchedule(System.currentTimeMillis()) ||
            !activity.lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED)
        ) return reply.success(false)
        abandon?.invoke()
        try {
            cancelReminder(activity)
            if (Build.VERSION.SDK_INT < 33 ||
                activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
            ) return reply.success(schedule(reminder))

            var active = true
            lateinit var launcher: ActivityResultLauncher<String>
            fun finish(granted: Boolean) {
                if (!active) return
                active = false
                abandon = null
                launcher.unregister()
                reply.success(granted && schedule(reminder))
            }
            launcher = activity.activityResultRegistry.register(
                "reminder-" + UUID.randomUUID(), ActivityResultContracts.RequestPermission(), ::finish,
            )
            abandon = { finish(false) }
            launcher.launch(Manifest.permission.POST_NOTIFICATIONS)
        } catch (_: RuntimeException) {
            abandon?.invoke() ?: reply.success(false)
        }
    }

    private fun schedule(reminder: ExperimentReminder): Boolean {
        if (!reminder.canSchedule(System.currentTimeMillis())) return false
        return try {
            val manager = activity.getSystemService(NotificationManager::class.java) ?: return false
            if (!manager.areNotificationsEnabled()) return false
            val strings = NativeStrings.inLanguage(activity, NativeStrings.preferredLanguage(activity))
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL, strings.getString(R.string.reminder_channel_name),
                    NotificationManager.IMPORTANCE_DEFAULT,
                ),
            )
            if (manager.getNotificationChannel(CHANNEL)?.importance == NotificationManager.IMPORTANCE_NONE) {
                return false
            }
            val alarms = activity.getSystemService(AlarmManager::class.java) ?: return false
            val intent = Intent(activity, ExperimentReminderReceiver::class.java)
                .putExtra("at", reminder.at).putExtra("body", reminder.body)
            val alarm = PendingIntent.getBroadcast(
                activity, ID, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_CANCEL_CURRENT,
            )
            // One inexact reminder. Doze and other power policies may delay delivery.
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, reminder.at, alarm)
            true
        } catch (_: RuntimeException) {
            false
        }
    }
}

private fun cancelReminder(context: Context) {
    val pending = PendingIntent.getBroadcast(
        context, ID, Intent(context, ExperimentReminderReceiver::class.java),
        PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
    )
    if (pending != null) {
        context.getSystemService(AlarmManager::class.java)?.cancel(pending)
        pending.cancel()
    }
    context.getSystemService(NotificationManager::class.java)?.cancel(ID)
}

/** Private explicit receiver. The alarm carries only an instant and fixed, generic copy. */
class ExperimentReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val body = intent.getStringExtra("body") ?: return
        val reminder = ExperimentReminder(intent.getLongExtra("at", 0L), body)
        val now = System.currentTimeMillis()
        if (!reminder.canDeliver(now)) return
        try {
            val manager = context.getSystemService(NotificationManager::class.java) ?: return
            if (!manager.areNotificationsEnabled()) return
            val launch = context.packageManager.getLaunchIntentForPackage(context.packageName) ?: return
            launch.addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            val tap = PendingIntent.getActivity(context, ID, launch, PendingIntent.FLAG_IMMUTABLE)
            manager.notify(
                ID,
                Notification.Builder(context, CHANNEL)
                    .setSmallIcon(R.drawable.ic_glucose_notification)
                    .setContentTitle("OpenGlucose")
                    .setContentText(body)
                    .setContentIntent(tap)
                    .setCategory(Notification.CATEGORY_REMINDER)
                    .setVisibility(Notification.VISIBILITY_PRIVATE)
                    .setShowWhen(false)
                    .setTimeoutAfter(reminder.at + EXPIRY_MS - now)
                    .setAutoCancel(true)
                    .build(),
            )
        } catch (_: SecurityException) {
            // Permission may have changed since the alarm was scheduled.
        }
    }
}
