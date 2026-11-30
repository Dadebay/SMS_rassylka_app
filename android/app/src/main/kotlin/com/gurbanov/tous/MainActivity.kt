package com.gurbanov.tous

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.net.Uri
import android.provider.Settings
import android.telephony.SmsManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger

class MainActivity : FlutterActivity() {
    private val smsChannel = "com.gurbanov.tous/sms"
    private val nextRequestCode = AtomicInteger(1000)
    private val otpRefreshChoices = setOf(5, 10, 12, 30, 60)
    private val notificationPermissionRequest = 2103

    override fun onResume() {
        super.onResume()
        SmsQueueMonitorService.appVisible = true
        getSystemService(NotificationManager::class.java).cancel(SmsQueueMonitorService.PENDING_ID)
        SmsQueueMonitorService.startIfConfigured(this)
    }

    override fun onPause() {
        SmsQueueMonitorService.appVisible = false
        super.onPause()
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == notificationPermissionRequest) SmsQueueMonitorService.startIfConfigured(this)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, smsChannel)
            .setMethodCallHandler { call, result ->
                if (call.method == "startQueueMonitor") {
                    val url = call.argument<String>("url") ?: ""
                    if (!SmsQueueMonitorService.validServer(url)) {
                        result.error("INVALID_SERVER_URL", "Invalid queue server", null)
                        return@setMethodCallHandler
                    }
                    val preferences = getSharedPreferences("atelyam_otp", Context.MODE_PRIVATE)
                    if (!preferences.edit().putString("queue_monitor_url", url).commit()) {
                        result.error("SERVER_SAVE_FAILED", "Could not save queue server", null)
                        return@setMethodCallHandler
                    }
                    if (Build.VERSION.SDK_INT >= 33 &&
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED &&
                        !preferences.getBoolean("notification_permission_requested", false)) {
                        preferences.edit().putBoolean("notification_permission_requested", true).apply()
                        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), notificationPermissionRequest)
                    }
                    result.success(SmsQueueMonitorService.startIfConfigured(this))
                    return@setMethodCallHandler
                }
                if (call.method == "queueMonitorStatus") {
                    val manager = getSystemService(NotificationManager::class.java)
                    val channelEnabled = Build.VERSION.SDK_INT < 26 ||
                        manager.getNotificationChannel(SmsQueueMonitorService.PENDING_CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE
                    result.success(mapOf(
                        "notificationsEnabled" to (manager.areNotificationsEnabled() && channelEnabled),
                        "batteryUnrestricted" to getSystemService(PowerManager::class.java).isIgnoringBatteryOptimizations(packageName),
                    ))
                    return@setMethodCallHandler
                }
                if (call.method == "openQueueNotificationSettings") {
                    val intent = if (Build.VERSION.SDK_INT >= 26) Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                        .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                    else Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                    startActivity(intent)
                    result.success(true)
                    return@setMethodCallHandler
                }
                if (call.method == "requestQueueBackgroundAccess") {
                    if (!getSystemService(PowerManager::class.java).isIgnoringBatteryOptimizations(packageName)) {
                        startActivity(Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName")))
                    }
                    result.success(true)
                    return@setMethodCallHandler
                }
                if (call.method == "deviceToken") {
                    val tokenFile = filesDir.resolve("atelyam_sms_device_token")
                    result.success(if (tokenFile.isFile) tokenFile.readText().trim() else "")
                    return@setMethodCallHandler
                }
                if (call.method == "getOtpRefreshSeconds") {
                    result.success(getSharedPreferences("atelyam_otp", Context.MODE_PRIVATE)
                        .getInt("otp_refresh_seconds", 12))
                    return@setMethodCallHandler
                }
                if (call.method == "setOtpRefreshSeconds") {
                    val seconds = call.argument<Int>("seconds")
                    if (seconds == null || seconds !in otpRefreshChoices) {
                        result.error("INVALID_REFRESH", "Unsupported OTP refresh interval", null)
                    } else if (getSharedPreferences("atelyam_otp", Context.MODE_PRIVATE)
                            .edit().putInt("otp_refresh_seconds", seconds).commit()) {
                        result.success(seconds)
                    } else {
                        result.error("REFRESH_SAVE_FAILED", "Could not save OTP refresh interval", null)
                    }
                    return@setMethodCallHandler
                }
                if (call.method == "getServerSettings") {
                    val preferences = getSharedPreferences("atelyam_otp", Context.MODE_PRIVATE)
                    result.success(mapOf(
                        "remoteUrl" to preferences.getString("remote_server_url", "http://216.250.11.255:7000"),
                        "activeUrl" to preferences.getString("active_server_url", ""),
                    ))
                    return@setMethodCallHandler
                }
                if (call.method == "setRemoteServerUrl" || call.method == "setActiveServerUrl") {
                    val url = call.argument<String>("url")
                    if (url == null || url.length > 300) {
                        result.error("INVALID_SERVER_URL", "Invalid server URL", null)
                    } else {
                        val key = if (call.method == "setRemoteServerUrl") "remote_server_url" else "active_server_url"
                        val saved = getSharedPreferences("atelyam_otp", Context.MODE_PRIVATE)
                            .edit().putString(key, url).commit()
                        if (saved) result.success(true)
                        else result.error("SERVER_SAVE_FAILED", "Could not save server URL", null)
                    }
                    return@setMethodCallHandler
                }
                if (call.method == "smsParts") {
                    val message = call.argument<String>("message") ?: ""
                    try {
                        val parts = if (message.isBlank()) 0 else getSystemService(SmsManager::class.java).divideMessage(message).size
                        result.success(parts)
                    } catch (e: Exception) {
                        result.error("SMS_PREVIEW", e.message ?: "Could not count SMS parts", null)
                    }
                    return@setMethodCallHandler
                }
                if (call.method != "sendSms") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val phone = call.argument<String>("phone") ?: ""
                val message = call.argument<String>("message") ?: ""
                val expectedParts = call.argument<Int>("expectedParts") ?: 1
                if (!phone.matches(Regex("^\\+[1-9][0-9]{7,14}$")) || message.isBlank()) {
                    result.error("INVALID_SMS", "Invalid phone or message", null)
                    return@setMethodCallHandler
                }
                if (checkSelfPermission(Manifest.permission.SEND_SMS) != PackageManager.PERMISSION_GRANTED) {
                    result.error("SMS_PERMISSION", "SMS permission is missing", null)
                    return@setMethodCallHandler
                }
                try {
                    val manager = getSystemService(SmsManager::class.java)
                    val parts = manager.divideMessage(message)
                    if (parts.size != expectedParts || parts.size !in 1..5) {
                        result.error("SMS_PARTS_CHANGED", "SMS part count changed", null)
                        return@setMethodCallHandler
                    }
                    sendAndWait(manager, phone, parts, result)
                } catch (e: Exception) {
                    result.error("SMS_ERROR", e.message ?: "Could not start SMS", null)
                }
            }
    }

    private fun sendAndWait(manager: SmsManager, phone: String, parts: ArrayList<String>, result: MethodChannel.Result) {
        val action = "$packageName.SMS_SENT.${nextRequestCode.incrementAndGet()}"
        val finished = AtomicBoolean(false)
        val remaining = AtomicInteger(parts.size)
        val failed = AtomicBoolean(false)
        val handler = Handler(Looper.getMainLooper())
        lateinit var receiver: BroadcastReceiver
        lateinit var timeout: Runnable
        val finish: (String, String) -> Unit = { code, error ->
            if (finished.compareAndSet(false, true)) {
                handler.removeCallbacks(timeout)
                try { unregisterReceiver(receiver) } catch (_: Exception) { }
                if (code == "SENT") result.success("sent")
                else result.error(code, error, null)
            }
        }
        receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                if (resultCode != Activity.RESULT_OK) failed.set(true)
                if (remaining.decrementAndGet() == 0) {
                    if (failed.get()) finish("SMS_FAILED", "At least one SMS part failed")
                    else finish("SENT", "")
                }
            }
        }
        timeout = Runnable { finish("SMS_UNKNOWN", "Android SMS result timed out") }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(receiver, IntentFilter(action), Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            registerReceiver(receiver, IntentFilter(action))
        }
        val sentIntents = ArrayList<PendingIntent>(parts.size)
        for (index in parts.indices) {
            sentIntents.add(PendingIntent.getBroadcast(
                this,
                nextRequestCode.incrementAndGet(),
                Intent(action).setPackage(packageName).putExtra("partIndex", index),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            ))
        }
        handler.postDelayed(timeout, 90000)
        try {
            if (parts.size == 1) manager.sendTextMessage(phone, null, parts[0], sentIntents[0], null)
            else manager.sendMultipartTextMessage(phone, null, parts, sentIntents, null)
        } catch (e: Exception) {
            finish("SMS_UNKNOWN", e.message ?: "Android SMS request failed")
        }
    }
}
