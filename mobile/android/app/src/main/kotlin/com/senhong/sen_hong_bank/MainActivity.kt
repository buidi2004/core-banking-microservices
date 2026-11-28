package com.senhong.sen_hong_bank

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.os.Build
import androidx.core.app.ActivityCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val NOTIFICATION_CHANNEL = "senhong_notifications"
        private const val METHOD_CHANNEL = "com.senhong.bank/notifications"
    }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        createNotificationChannel()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method != "showNotification") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }

                val title = call.argument<String>("title").orEmpty()
                val body = call.argument<String>("body").orEmpty()
                val payload = call.argument<String>("payload").orEmpty()
                val id = call.argument<Int>("id") ?: System.currentTimeMillis().toInt()

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU
                    && ActivityCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS)
                    != PackageManager.PERMISSION_GRANTED
                ) {
                    result.error("permission_denied", "Notification permission is not granted", null)
                    return@setMethodCallHandler
                }

                val launchIntent = Intent(this, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
                    putExtra("notification_payload", payload)
                }
                val pendingIntent = PendingIntent.getActivity(
                    this,
                    id,
                    launchIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )

                val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    android.app.Notification.Builder(this, NOTIFICATION_CHANNEL)
                } else {
                    @Suppress("DEPRECATION")
                    android.app.Notification.Builder(this)
                }
                val notification = builder
                    .setSmallIcon(R.drawable.ic_stat_senhong)
                    .setColor(Color.rgb(27, 175, 126))
                    .setContentTitle(title.ifBlank { "Sen Hồng Bank" })
                    .setContentText(body)
                    .setStyle(android.app.Notification.BigTextStyle().bigText(body))
                    .setCategory(android.app.Notification.CATEGORY_MESSAGE)
                    .setAutoCancel(true)
                    .setContentIntent(pendingIntent)
                    .build()

                val manager = getSystemService(NotificationManager::class.java)
                manager.notify(id, notification)
                result.success(true)
            }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            NOTIFICATION_CHANNEL,
            "Thông báo Sen Hồng Bank",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Biến động số dư và thông báo tài khoản"
            enableVibration(true)
            setShowBadge(true)
        }
        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }
}
