package com.gurbanov.tous

import android.Manifest
import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.telephony.SmsManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger

class MainActivity : FlutterActivity() {
    private val smsChannel = "com.gurbanov.tous/sms"
    private val nextRequestCode = AtomicInteger(1000)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, smsChannel)
            .setMethodCallHandler { call, result ->
                if (call.method == "deviceToken") {
                    val tokenFile = filesDir.resolve("atelyam_sms_device_token")
                    result.success(if (tokenFile.isFile) tokenFile.readText().trim() else "")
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
