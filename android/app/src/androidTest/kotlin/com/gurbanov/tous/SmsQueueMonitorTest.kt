package com.gurbanov.tous

import android.app.Notification
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.*
import org.junit.Test
import java.net.ServerSocket
import java.util.concurrent.atomic.AtomicInteger

/** Exercises real Android notifications with an isolated, read-only HTTP fixture. Never sends SMS. */
class SmsQueueMonitorTest {
    @Test fun queueNotificationsAndNetworkIsolation() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val context = instrumentation.targetContext
        val preferences = context.getSharedPreferences("atelyam_otp", Context.MODE_PRIVATE)
        val oldUrl = preferences.getString("queue_monitor_url", null)
        val oldRefresh = preferences.getInt("otp_refresh_seconds", 12)
        val manager = context.getSystemService(NotificationManager::class.java)
        val service = Intent(context, SmsQueueMonitorService::class.java)
        val server = ServerSocket(0, 5, java.net.InetAddress.getByName("127.0.0.1"))
        val requests = AtomicInteger()
        val writes = AtomicInteger()
        val otp = AtomicInteger(2)
        val campaign = AtomicInteger(3)
        val responseCode = AtomicInteger(200)
        var authorized = false
        val serving = Thread {
            while (!server.isClosed) {
                try {
                    server.accept().use { socket ->
                        socket.soTimeout = 3000
                        val reader = socket.getInputStream().bufferedReader()
                        val firstLine = reader.readLine() ?: ""
                        if (!firstLine.startsWith("GET /api/admin/sms/dashboard ")) writes.incrementAndGet()
                        while (true) {
                            val line = reader.readLine() ?: break
                            if (line.isEmpty()) break
                            if (line.startsWith("Authorization: Bearer ", true)) authorized = line.substringAfter("Bearer ").length == 43
                        }
                        requests.incrementAndGet()
                        val body = """{"pendingOtp":${otp.get()},"campaign":{"id":"fixture","state":"active","pending":${campaign.get()}}}"""
                        val code = responseCode.get()
                        // A redirect to this same fixture would loop if credentials were forwarded.
                        val location = if (code == 302) "Location: http://127.0.0.1:${server.localPort}/redirect\r\n" else ""
                        socket.getOutputStream().write(("HTTP/1.1 $code Test\r\n${location}Content-Type: application/json\r\nContent-Length: ${body.toByteArray().size}\r\nConnection: close\r\n\r\n$body").toByteArray())
                    }
                } catch (_: Exception) { }
            }
        }.apply { isDaemon = true; start() }
        try {
            assertTrue("Notifications must be permitted on the test phone", manager.areNotificationsEnabled())
            context.stopService(service)
            await { manager.activeNotifications.none { it.id == SmsQueueMonitorService.MONITOR_ID } }
            SmsQueueMonitorService.appVisible = false
            preferences.edit().putString("queue_monitor_url", "http://127.0.0.1:${server.localPort}")
                .putInt("otp_refresh_seconds", 5).commit()
            if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(service) else context.startService(service)
            await { pending(manager) != null }
            val first = pending(manager)!!
            val text = first.notification.extras.getCharSequence(Notification.EXTRA_TEXT).toString()
            assertTrue(text.contains("2 OTP"))
            assertTrue(text.contains("3 kampanya"))
            assertTrue(first.notification.contentIntent.isActivity)
            assertEquals(context.packageName, first.notification.contentIntent.creatorPackage)
            assertTrue(authorized)
            val requestCount = requests.get()
            await { requests.get() > requestCount }
            assertEquals("Identical queue must not repost/beep", first.postTime, pending(manager)!!.postTime)

            // Updated counts replace the existing notification quietly.
            otp.set(1)
            await { pending(manager)?.notification?.extras?.getCharSequence(Notification.EXTRA_TEXT)?.contains("1 OTP") == true }
            assertTrue(pending(manager)!!.notification.flags and Notification.FLAG_ONLY_ALERT_ONCE != 0)

            // Opening the app suppresses queue alerts and duplicate network polling.
            SmsQueueMonitorService.appVisible = true
            await { pending(manager) == null }
            val foregroundRequests = requests.get()
            Thread.sleep(5500)
            assertEquals(foregroundRequests, requests.get())

            SmsQueueMonitorService.appVisible = false
            otp.set(0)
            campaign.set(0)
            await { requests.get() > foregroundRequests }
            Thread.sleep(200)
            assertNull(pending(manager))
            otp.set(1)
            await { pending(manager) != null }

            responseCode.set(302)
            val beforeRedirect = requests.get()
            await { requests.get() > beforeRedirect }
            Thread.sleep(200)
            assertEquals("No redirects, claims or writes are allowed", 0, writes.get())

            responseCode.set(401)
            await { manager.activeNotifications.none { it.id == SmsQueueMonitorService.MONITOR_ID } }
            assertNull(pending(manager))
            assertEquals(0, writes.get())
        } finally {
            context.stopService(service)
            preferences.edit().putString("queue_monitor_url", oldUrl).putInt("otp_refresh_seconds", oldRefresh).commit()
            server.close()
            serving.join(1000)
        }
    }

    @Test fun rejectsUnapprovedHttpDestinations() {
        assertTrue(SmsQueueMonitorService.validServer("http://216.250.11.255:7000"))
        assertTrue(SmsQueueMonitorService.validServer("https://example.com"))
        for (url in listOf("http://example.com", "http://216.250.11.255:8080",
            "http://216.250.11.255:7000/other", "http://216.250.11.255:7000@evil.example",
            "http://216.250.11.255:7000?redirect=evil", "http://216.250.11.255.example.com:7000")) {
            assertFalse(url, SmsQueueMonitorService.validServer(url))
        }
    }

    private fun pending(manager: NotificationManager) =
        manager.activeNotifications.firstOrNull { it.id == SmsQueueMonitorService.PENDING_ID }

    private fun await(condition: () -> Boolean) {
        val deadline = System.currentTimeMillis() + 15_000
        while (!condition()) {
            if (System.currentTimeMillis() > deadline) fail("Timed out waiting for Android queue monitor")
            Thread.sleep(100)
        }
    }
}
