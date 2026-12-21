package com.example.lament_mobile

import android.app.Notification
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.net.wifi.WifiManager
import android.os.Build
import android.os.IBinder
import android.os.PowerManager

/**
 * Foreground service selama lagu diputar. Tanpa ini MIUI/ColorOS membekukan app begitu layar mati atau
 * app ditinggal: buffer habis, unduhan berhenti, dan timer coba-ulang di Dart ikut beku walau sinyal bagus.
 * Wake lock + WiFi lock menjaga CPU dan WiFi tetap jalan (sama seperti WAKE_MODE_NETWORK di ExoPlayer).
 */
class PlaybackService : Service() {
    private var wake: PowerManager.WakeLock? = null
    private var wifi: WifiManager.WifiLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val n = notification ?: return START_NOT_STICKY.also { stopSelf() }
        if (playing) {
            try {
                if (Build.VERSION.SDK_INT >= 29) startForeground(ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
                else startForeground(ID, n)
            } catch (_: Exception) {
                // Android 12+ menolak mulai dari latar tanpa izin sementara: lagu tetap jalan selama app terbuka.
            }
            hold()
        } else {
            release()
            if (Build.VERSION.SDK_INT >= 24) stopForeground(STOP_FOREGROUND_DETACH) else @Suppress("DEPRECATION") stopForeground(false)
        }
        return START_NOT_STICKY
    }

    private fun hold() {
        if (wake == null) {
            wake = (getSystemService(Context.POWER_SERVICE) as PowerManager)
                .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "lament:playback").apply { setReferenceCounted(false); acquire() }
        }
        if (wifi == null) {
            // Mode yang dipakai ExoPlayer (WifiLockManager); LOW_LATENCY hanya berlaku saat layar menyala.
            @Suppress("DEPRECATION")
            wifi = (applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager)
                .createWifiLock(WifiManager.WIFI_MODE_FULL_HIGH_PERF, "lament:playback").apply { setReferenceCounted(false); acquire() }
        }
    }

    private fun release() {
        wake?.takeIf { it.isHeld }?.release()
        wifi?.takeIf { it.isHeld }?.release()
        wake = null
        wifi = null
    }

    override fun onDestroy() {
        release()
        super.onDestroy()
    }

    companion object {
        const val ID = 1
        private var notification: Notification? = null
        private var playing = false

        /** Dipanggil MainActivity tiap status berubah: main = foreground + kunci, jeda = notifikasi biasa tanpa kunci. */
        fun update(c: Context, n: Notification, isPlaying: Boolean) {
            notification = n
            playing = isPlaying
            val i = Intent(c, PlaybackService::class.java)
            try {
                if (isPlaying && Build.VERSION.SDK_INT >= 26) c.startForegroundService(i) else c.startService(i)
            } catch (_: Exception) {
                // Dari latar tanpa izin sementara (Android 12+): notifikasi tetap tampil lewat MainActivity.
            }
        }

        fun stop(c: Context) {
            c.stopService(Intent(c, PlaybackService::class.java))
        }
    }
}
