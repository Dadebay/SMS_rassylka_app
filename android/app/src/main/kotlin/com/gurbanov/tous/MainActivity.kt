package com.gurbanov.tous

import android.app.PendingIntent
import android.content.Intent
import android.telephony.SmsManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val SMS_CHANNEL = "com.gurbanov.tous/sms"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SMS_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "sendSms" -> {
                        val phone = call.argument<String>("phone") ?: ""
                        val message = call.argument<String>("message") ?: ""
                        val simSlot = call.argument<Int>("simSlot") ?: 0

                        try {
                            val smsManager: SmsManager = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                                val subscriptionId = getSubscriptionId(simSlot)
                                if (subscriptionId != -1) {
                                    context.getSystemService(SmsManager::class.java)
                                        .createForSubscriptionId(subscriptionId)
                                } else {
                                    SmsManager.getDefault()
                                }
                            } else {
                                @Suppress("DEPRECATION")
                                SmsManager.getDefault()
                            }

                            val parts = smsManager.divideMessage(message)

                            if (parts.size == 1) {
                                val sentIntent = PendingIntent.getBroadcast(
                                    context, 0,
                                    Intent("SMS_SENT"),
                                    PendingIntent.FLAG_IMMUTABLE
                                )
                                smsManager.sendTextMessage(phone, null, message, sentIntent, null)
                            } else {
                                val sentIntents = ArrayList<PendingIntent>()
                                for (i in parts.indices) {
                                    sentIntents.add(
                                        PendingIntent.getBroadcast(
                                            context, i,
                                            Intent("SMS_SENT"),
                                            PendingIntent.FLAG_IMMUTABLE
                                        )
                                    )
                                }
                                smsManager.sendMultipartTextMessage(phone, null, parts, sentIntents, null)
                            }

                            result.success("sent")
                        } catch (e: Exception) {
                            result.error("SMS_ERROR", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun getSubscriptionId(simSlot: Int): Int {
        return try {
            val subscriptionManager = context.getSystemService(android.telephony.SubscriptionManager::class.java)
            val activeSubscriptions = subscriptionManager?.activeSubscriptionInfoList
            if (!activeSubscriptions.isNullOrEmpty() && simSlot <= activeSubscriptions.size) {
                activeSubscriptions[simSlot - 1].subscriptionId
            } else {
                -1
            }
        } catch (e: Exception) {
            -1
        }
    }
}
