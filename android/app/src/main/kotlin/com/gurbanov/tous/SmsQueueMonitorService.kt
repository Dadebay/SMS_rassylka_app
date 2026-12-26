package com.gurbanov.tous

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URI
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/** Sends waiting OTP codes while the app is not on screen. Campaigns remain with the foreground runner. */
class SmsQueueMonitorService : Service() {
    companion object {
        const val MONITOR_ID = 2101
        const val PENDING_ID = 2102
        private const val MONITOR_CHANNEL = "sms_queue_monitor"
        const val PENDING_CHANNEL = "sms_queue_pending"
        @Volatile var appVisible = false

        fun validServer(input: String): Boolean = try {
            val uri = URI(input)
            input.length <= 300 && !uri.host.isNullOrEmpty() && uri.rawUserInfo == null &&
                uri.rawQuery == null && uri.rawFragment == null &&
                (uri.scheme == "https" || (uri.scheme == "http" &&
                    (uri.host in setOf("127.0.0.1", "localhost", "10.0.2.2") ||
                        (uri.host == "216.250.11.255" && uri.port == 7000 && uri.path.isEmpty()))))
        } catch (_: Exception) { false }

        fun startIfConfigured(context: Context): Boolean {
            val preferences = context.getSharedPreferences("atelyam_otp", MODE_PRIVATE)
            val url = preferences.getString("queue_monitor_url", "") ?: ""
            if (!validServer(url) || !context.filesDir.resolve("atelyam_sms_device_token").isFile ||
                !context.getSystemService(NotificationManager::class.java).areNotificationsEnabled()) return false
            return try {
                val intent = Intent(context, SmsQueueMonitorService::class.java)
                if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(intent)
                else context.startService(intent)
                true
            } catch (_: IllegalStateException) { false }
              catch (_: SecurityException) { false }
        }
    }

    private val worker = Executors.newSingleThreadScheduledExecutor()
    private val preferences by lazy { getSharedPreferences("atelyam_otp", MODE_PRIVATE) }
    private val notifications by lazy { getSystemService(NotificationManager::class.java) }
    private var wakeLock: PowerManager.WakeLock? = null
    @Volatile private var destroyed = false
    private var scheduled = false
    private var lastSuccess = 0L
    private var lastStatus = ""
    private var lastServer = ""
    private var lastPendingKey = ""

    override fun onCreate() {
        super.onCreate()
        if (Build.VERSION.SDK_INT >= 26) {
            notifications.createNotificationChannel(NotificationChannel(
                MONITOR_CHANNEL, "Arka plan kuyruk kontrolü", NotificationManager.IMPORTANCE_LOW,
            ).apply { setShowBadge(false) })
            notifications.createNotificationChannel(NotificationChannel(
                PENDING_CHANNEL, "Gönderilmeyi bekleyen SMS", NotificationManager.IMPORTANCE_HIGH,
            ).apply { description = "Uygulama kapalıyken bekleyen OTP ve aktif kampanya mesajları" })
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val notification = statusNotification("Kuyruk izleniyor")
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(MONITOR_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_REMOTE_MESSAGING)
        } else startForeground(MONITOR_ID, notification)
        if (!scheduled) {
            scheduled = true
            // This dedicated SMS bridge must keep its polling thread alive with the screen off.
            // Released in onDestroy; Doze network access still needs the user's battery exemption.
            wakeLock = getSystemService(PowerManager::class.java)
                .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "Atelyam:SmsQueueMonitor")
                .apply { setReferenceCounted(false); acquire() }
            worker.execute { pollAndSchedule() }
        }
        return START_STICKY
    }

    private fun openApp(): PendingIntent = PendingIntent.getActivity(this, 2100,
        Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    @Suppress("DEPRECATION")
    private fun notification(channel: String): Notification.Builder =
        (if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, channel) else Notification.Builder(this))
            .setSmallIcon(R.drawable.ic_sms_notification)
            .setColor(0xFF205A3D.toInt())
            .setContentIntent(openApp())
            .setVisibility(Notification.VISIBILITY_PUBLIC)

    private fun statusNotification(text: String): Notification = notification(MONITOR_CHANNEL)
        .setContentTitle("ATELYAM OTP")
        .setContentText(text)
        .setOngoing(true).setOnlyAlertOnce(true)
        .setCategory(Notification.CATEGORY_SERVICE).build()

    private fun status(text: String) {
        if (!destroyed && text != lastStatus) {
            notifications.notify(MONITOR_ID, statusNotification(text))
            lastStatus = text
        }
    }

    private fun clearPending() {
        notifications.cancel(PENDING_ID)
        lastPendingKey = ""
    }

    private fun pollAndSchedule() {
        if (destroyed) return
        try {
            if (!notifications.areNotificationsEnabled()) {
                stopSelf()
                return
            }
            val server = preferences.getString("queue_monitor_url", "") ?: ""
            if (!validServer(server)) {
                stopSelf()
                return
            }
            if (server != lastServer) {
                clearPending()
                lastServer = server
            }
            if (appVisible) {
                clearPending()
                status("Kuyruk izleniyor · uygulama açık")
            } else {
                checkQueue(server)
            }
        } catch (_: Exception) {
            // Never include server response bodies, device credentials or phone numbers in logs.
            if (!destroyed) {
                status("Bağlantı bekleniyor · yeniden denenecek")
                if (System.currentTimeMillis() - lastSuccess > 120_000) clearPending()
            }
        } finally {
            if (!destroyed && !worker.isShutdown) {
                val seconds = preferences.getInt("otp_refresh_seconds", 12).coerceIn(5, 60)
                worker.schedule({ pollAndSchedule() }, seconds.toLong(), TimeUnit.SECONDS)
            }
        }
    }

    private fun checkQueue(server: String) {
        val token = filesDir.resolve("atelyam_sms_device_token").readText().trim()
        if (token.length != 43) { stopSelf(); return }
        val data = request(server, token, "GET", "dashboard") ?: return
        var otp = data.getInt("pendingOtp").coerceAtLeast(0)
        val campaign = data.optJSONObject("campaign")
        val sms = if (campaign?.optString("state") == "active")
            campaign.optInt("pending", 0).coerceAtLeast(0) else 0
        // Discard responses from the old server or while the app is reopening.
        if (destroyed || preferences.getString("queue_monitor_url", "") != server) return
        lastSuccess = System.currentTimeMillis()
        status("Kuyruk izleniyor")
        if (otp > 0 && !appVisible && SmsSender.allowed(this) && sendOtps(server, token)) otp = 0
        if (appVisible || otp + sms == 0) { clearPending(); return }
        val key = "$otp:$sms:${if (sms > 0) campaign?.optString("id") else ""}"
        if (key == lastPendingKey) return
        val details = buildList {
            if (otp > 0) add("$otp OTP")
            if (sms > 0) add("$sms kampanya mesajı")
        }.joinToString(" · ")
        val alreadyVisible = notifications.activeNotifications.any { it.id == PENDING_ID }
        notifications.notify(PENDING_ID, notification(PENDING_CHANNEL)
            .setContentTitle("Gönderilmeyi bekleyen SMS var")
            .setContentText("$details. Göndermek için uygulamayı açın.")
            .setStyle(Notification.BigTextStyle().bigText("$details. Göndermek için uygulamayı açın."))
            .setNumber(otp + sms).setAutoCancel(true).setOnlyAlertOnce(alreadyVisible)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setPriority(Notification.PRIORITY_HIGH).build())
        lastPendingKey = key
    }

    /** Returns true when no code is left, false when the rest must wait. */
    private fun sendOtps(server: String, token: String): Boolean {
        while (!destroyed && !appVisible && preferences.getString("queue_monitor_url", "") == server) {
            val claim = request(server, token, "POST", "claim?kind=otp", JSONObject()) ?: return false
            val job = claim.optJSONObject("job") ?: return claim.isNull("nextAvailableAt")
            var code = "SMS_UNKNOWN"
            val finished = CountDownLatch(1)
            SmsSender.send(this, job.getString("phone"), job.getString("message"), job.getInt("partCount")) { result, _ ->
                code = result
                finished.countDown()
            }
            finished.await()
            // As in the app, an uncertain send is left for the server to resolve when the lease ends.
            if (code == "SMS_UNKNOWN") continue
            val result = JSONObject().put("leaseToken", job.getString("leaseToken"))
                .put("sent", code == "SENT").put("errorCode", if (code == "SENT") "" else code)
            report(server, token, job.getLong("id"), result)
        }
        return false
    }

    /** A lost result would make the server send the same code again, so try a few times. */
    private fun report(server: String, token: String, id: Long, result: JSONObject) {
        for (attempt in 1..3) {
            try {
                request(server, token, "POST", "jobs/$id/result", result)
                return
            } catch (e: Exception) {
                if (attempt == 3 || destroyed) throw e
                Thread.sleep(2_000)
            }
        }
    }

    /** Returns null after stopping the service when the device is no longer authorized. */
    private fun request(server: String, token: String, method: String, path: String, payload: JSONObject? = null): JSONObject? {
        val connection = URI("$server/api/admin/sms/$path").toURL().openConnection() as HttpURLConnection
        try {
            connection.requestMethod = method
            connection.instanceFollowRedirects = false
            connection.connectTimeout = 10_000
            connection.readTimeout = 20_000
            connection.setRequestProperty("Authorization", "Bearer $token")
            connection.setRequestProperty("Accept", "application/json")
            if (payload != null) {
                connection.doOutput = true
                connection.setRequestProperty("Content-Type", "application/json")
                connection.outputStream.use { it.write(payload.toString().toByteArray()) }
            }
            if (connection.responseCode == 401 || connection.responseCode == 403) {
                clearPending()
                stopSelf()
                return null
            }
            check(connection.responseCode == 200)
            val body = connection.inputStream.bufferedReader().use { reader ->
                val result = StringBuilder()
                val buffer = CharArray(4096)
                while (true) {
                    val count = reader.read(buffer)
                    if (count < 0) break
                    result.append(buffer, 0, count)
                    check(result.length <= 65_536)
                }
                result.toString()
            }
            return JSONObject(body)
        } finally {
            connection.disconnect()
        }
    }

    override fun onDestroy() {
        destroyed = true
        worker.shutdownNow()
        clearPending()
        wakeLock?.let { if (it.isHeld) it.release() }
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}

class SmsQueueBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED || intent.action == Intent.ACTION_MY_PACKAGE_REPLACED) {
            SmsQueueMonitorService.startIfConfigured(context)
        }
    }
}
