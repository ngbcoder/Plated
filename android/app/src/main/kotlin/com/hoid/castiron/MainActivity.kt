package com.hoid.castiron

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

private const val TIMER_CHANNEL = "castiron_cook_timers"
private const val ONGOING_NOTIFICATION_ID = 9471
private const val NOTIFICATION_PERMISSION_REQUEST = 4213

class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "castiron/timers",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "schedule" -> {
                    val id = call.argument<String>("id")
                    val label = call.argument<String>("label") ?: "Cook timer"
                    val triggerAtMs =
                        (call.argument<Any>("triggerAtMs") as? Number)?.toLong() ?: 0L
                    if (id != null) {
                        TimerScheduler.schedule(this, id, label, triggerAtMs)
                    }
                    result.success(null)
                }
                "cancel" -> {
                    val id = call.argument<String>("id")
                    if (id != null) TimerScheduler.cancel(this, id)
                    result.success(null)
                }
                "requestNotificationPermission" -> {
                    requestNotificationPermission(result)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(true)
            return
        }
        if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            result.success(true)
            return
        }
        permissionResult = result
        requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            NOTIFICATION_PERMISSION_REQUEST,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == NOTIFICATION_PERMISSION_REQUEST) {
            val granted =
                grantResults.isNotEmpty() &&
                    grantResults[0] == PackageManager.PERMISSION_GRANTED
            permissionResult?.success(granted)
            permissionResult = null
        }
    }
}

private object TimerNotifier {
    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager =
                context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (manager.getNotificationChannel(TIMER_CHANNEL) == null) {
                val channel =
                    NotificationChannel(
                        TIMER_CHANNEL,
                        "Cook timers",
                        NotificationManager.IMPORTANCE_HIGH,
                    )
                channel.description = "Cooking timers set in Castiron Cook Mode"
                channel.enableVibration(true)
                manager.createNotificationChannel(channel)
            }
        }
    }

    private fun builder(context: Context): Notification.Builder =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, TIMER_CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

    fun ongoingNotification(context: Context, label: String): Notification {
        ensureChannel(context)
        return builder(context)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(label)
            .setContentText("Timer running")
            .setOngoing(true)
            .build()
    }

    fun postDue(context: Context, id: String, label: String) {
        ensureChannel(context)
        val notification =
            builder(context)
                .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
                .setContentTitle("Timer done")
                .setContentText(label)
                .setStyle(Notification.BigTextStyle().bigText(label))
                .setAutoCancel(true)
                .setSound(Settings.System.DEFAULT_NOTIFICATION_URI)
                .setVibrate(longArrayOf(0, 250, 150, 250))
                .setPriority(Notification.PRIORITY_HIGH)
                .build()
        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify(id.hashCode(), notification)
    }
}

private object TimerScheduler {
    fun schedule(context: Context, id: String, label: String, triggerAtMs: Long) {
        // Foreground service guarantees delivery while the alarm is pending.
        val serviceIntent =
            Intent(context, TimerForegroundService::class.java).apply {
                putExtra("id", id)
                putExtra("label", label)
                putExtra("triggerAtMs", triggerAtMs)
            }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            context.startForegroundService(serviceIntent)
        } else {
            context.startService(serviceIntent)
        }

        val pendingIntent = pendingIntent(context, id, label)
        val alarmManager =
            context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val canExact =
            Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
                alarmManager.canScheduleExactAlarms()
        if (canExact) {
            alarmManager.setExactAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                triggerAtMs,
                pendingIntent,
            )
        } else {
            // Exact alarms not granted (Settings > Alarms & reminders):
            // fall back to an inexact alarm rather than failing outright.
            alarmManager.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                triggerAtMs,
                pendingIntent,
            )
        }
    }

    fun cancel(context: Context, id: String) {
        val alarmManager =
            context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarmManager.cancel(pendingIntent(context, id, ""))
        context.stopService(Intent(context, TimerForegroundService::class.java))
    }

    private fun pendingIntent(
        context: Context,
        id: String,
        label: String,
    ): PendingIntent {
        val intent =
            Intent(context, TimerAlarmReceiver::class.java).apply {
                putExtra("id", id)
                putExtra("label", label)
            }
        return PendingIntent.getBroadcast(
            context,
            id.hashCode(),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}

/** Keeps the process alive while a timer is pending; stopped by the
 *  alarm receiver (or an explicit cancel) once the timer fires. */
class TimerForegroundService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val label = intent?.getStringExtra("label") ?: "Cook timer"
        val notification = TimerNotifier.ongoingNotification(this, label)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                ONGOING_NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(ONGOING_NOTIFICATION_ID, notification)
        }
        return START_STICKY
    }
}

class TimerAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getStringExtra("id") ?: "timer"
        val label = intent.getStringExtra("label") ?: "Cook timer"
        TimerNotifier.postDue(context, id, label)
        context.stopService(Intent(context, TimerForegroundService::class.java))
    }
}
