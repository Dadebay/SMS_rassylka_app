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
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger

/** Sends one SMS for the open app or the background service and reports "SENT" or an error code once. */
object SmsSender {
    private val nextRequestCode = AtomicInteger(1000)

    fun allowed(context: Context) =
        context.checkSelfPermission(Manifest.permission.SEND_SMS) == PackageManager.PERMISSION_GRANTED

    fun send(context: Context, phone: String, message: String, expectedParts: Int, done: (String, String) -> Unit) {
        if (!phone.matches(Regex("^\\+[1-9][0-9]{7,14}$")) || message.isBlank()) {
            done("INVALID_SMS", "Invalid phone or message")
            return
        }
        if (!allowed(context)) {
            done("SMS_PERMISSION", "SMS permission is missing")
            return
        }
        try {
            val manager = context.getSystemService(SmsManager::class.java)
            val parts = manager.divideMessage(message)
            if (parts.size != expectedParts || parts.size !in 1..5) {
                done("SMS_PARTS_CHANGED", "SMS part count changed")
                return
            }
            sendAndWait(context, manager, phone, parts, done)
        } catch (e: Exception) {
            done("SMS_ERROR", e.message ?: "Could not start SMS")
        }
    }

    private fun sendAndWait(context: Context, manager: SmsManager, phone: String, parts: ArrayList<String>, done: (String, String) -> Unit) {
        val action = "${context.packageName}.SMS_SENT.${nextRequestCode.incrementAndGet()}"
        val finished = AtomicBoolean(false)
        val remaining = AtomicInteger(parts.size)
        val failed = AtomicBoolean(false)
        val handler = Handler(Looper.getMainLooper())
        lateinit var receiver: BroadcastReceiver
        lateinit var timeout: Runnable
        val finish: (String, String) -> Unit = { code, error ->
            if (finished.compareAndSet(false, true)) {
                handler.removeCallbacks(timeout)
                try { context.unregisterReceiver(receiver) } catch (_: Exception) { }
                done(code, error)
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
            context.registerReceiver(receiver, IntentFilter(action), Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            context.registerReceiver(receiver, IntentFilter(action))
        }
        val sentIntents = ArrayList<PendingIntent>(parts.size)
        for (index in parts.indices) {
            sentIntents.add(PendingIntent.getBroadcast(
                context,
                nextRequestCode.incrementAndGet(),
                Intent(action).setPackage(context.packageName).putExtra("partIndex", index),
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
