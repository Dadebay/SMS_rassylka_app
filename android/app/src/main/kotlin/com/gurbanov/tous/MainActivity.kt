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
import android.telephony.SubscriptionManager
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
                if (call.method != "sendSms") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val phone = call.argument<String>("phone") ?: ""
                val message = call.argument<String>("message") ?: ""
                val simSlot = call.argument<Int>("simSlot") ?: 0
                if (!phone.matches(Regex("^\\+[1-9][0-9]{7,14}$")) || message.isBlank()) {
                    result.error("INVALID_SMS", "Invalid phone or message", null)
                    return@setMethodCallHandler
                }
                if (checkSelfPermission(Manifest.permission.SEND_SMS) != PackageManager.PERMISSION_GRANTED) {
                    result.error("SMS_PERMISSION", "SMS permission is missing", null)
                    return@setMethodCallHandler
                }
                try {
                    val manager = smsManagerForSlot(simSlot)
                    if (manager.divideMessage(message).size != 1) {
                        result.error("MULTIPART_SMS", "Message exceeds one SMS part", null)
                        return@setMethodCallHandler
                    }
                    sendAndWait(manager, phone, message, result)
                } catch (e: Exception) {
                    result.error("SMS_ERROR", e.message ?: "Could not start SMS", null)
                }
            }
    }

    private fun smsManagerForSlot(slot: Int): SmsManager {
        val base = getSystemService(SmsManager::class.java)
        if (slot == 0) return base
        if (checkSelfPermission(Manifest.permission.READ_PHONE_STATE) != PackageManager.PERMISSION_GRANTED) {
            throw SecurityException("Phone permission is required to choose a SIM")
        }
        val subscriptions = getSystemService(SubscriptionManager::class.java)
            .activeSubscriptionInfoList ?: emptyList()
        val subscription = subscriptions.firstOrNull { it.simSlotIndex == slot - 1 }
            ?: throw IllegalStateException("Selected SIM is not available")
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            base.createForSubscriptionId(subscription.subscriptionId)
        } else {
            @Suppress("DEPRECATION")
            SmsManager.getSmsManagerForSubscriptionId(subscription.subscriptionId)
        }
    }

    private fun sendAndWait(manager: SmsManager, phone: String, message: String, result: MethodChannel.Result) {
        val requestCode = nextRequestCode.incrementAndGet()
        val action = "$packageName.SMS_SENT.$requestCode"
        val finished = AtomicBoolean(false)
        val handler = Handler(Looper.getMainLooper())
        lateinit var receiver: BroadcastReceiver
        lateinit var timeout: Runnable
        val finish: (Boolean, String) -> Unit = { success, error ->
            if (finished.compareAndSet(false, true)) {
                handler.removeCallbacks(timeout)
                try { unregisterReceiver(receiver) } catch (_: Exception) { }
                if (success) result.success("sent")
                else result.error(if (error == "Android SMS result timed out") "SMS_UNKNOWN" else "SMS_FAILED", error, null)
            }
        }
        receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                finish(resultCode == Activity.RESULT_OK, "Android SMS result: $resultCode")
            }
        }
        timeout = Runnable { finish(false, "Android SMS result timed out") }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(receiver, IntentFilter(action), Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            registerReceiver(receiver, IntentFilter(action))
        }
        val sentIntent = PendingIntent.getBroadcast(
            this,
            requestCode,
            Intent(action).setPackage(packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        handler.postDelayed(timeout, 45000)
        try {
            manager.sendTextMessage(phone, null, message, sentIntent, null)
        } catch (e: Exception) {
            finish(false, e.message ?: "Android SMS request failed")
        }
    }
}
