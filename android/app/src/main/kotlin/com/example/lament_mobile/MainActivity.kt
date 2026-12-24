package com.example.lament_mobile

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.drawable.Icon
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.net.ConnectivityManager
import android.net.Network
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private lateinit var media: MethodChannel
    private var session: MediaSession? = null
    private var artPath: String? = null
    private var art: Bitmap? = null

    // Tombol di notifikasi (Android 12 ke bawah) dikirim sebagai broadcast ke app ini saja.
    private val buttons = object : BroadcastReceiver() {
        override fun onReceive(c: Context, i: Intent) {
            media.invokeMethod(i.action!!.removePrefix("lament."), null)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // "Bagikan": share sheet bawaan Android untuk teks (tanpa package tambahan).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lament/share").setMethodCallHandler { call, result ->
            if (call.method != "text") return@setMethodCallHandler result.notImplemented()
            val send = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, call.arguments as String)
            startActivity(Intent.createChooser(send, null))
            result.success(null)
        }
        Updater(this, flutterEngine.dartExecutor.binaryMessenger)
        // Kontrol musik di notifikasi, layar kunci, dan panel kontrol: MediaSession + MediaStyle bawaan Android.
        media = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lament/media")
        media.setMethodCallHandler { call, result ->
            if (call.method != "update") return@setMethodCallHandler result.notImplemented()
            @Suppress("UNCHECKED_CAST")
            update(call.arguments as Map<String, Any?>)
            result.success(null)
        }
        // Jaringan tersambung lagi: kabari player supaya lagu yang putus langsung dicoba, tanpa menunggu jadwal.
        getSystemService(ConnectivityManager::class.java).registerDefaultNetworkCallback(online)
    }

    private val online = object : ConnectivityManager.NetworkCallback() {
        override fun onAvailable(network: Network) {
            runOnUiThread { media.invokeMethod("online", null) }
        }
    }

    private val notifications get() = getSystemService(NotificationManager::class.java)

    private fun session(): MediaSession = session ?: MediaSession(this, "Lament").also { s ->
        s.setCallback(object : MediaSession.Callback() {
            override fun onPlay() = media.invokeMethod("play", null)
            override fun onPause() = media.invokeMethod("pause", null)
            override fun onStop() = media.invokeMethod("pause", null)
            override fun onSkipToNext() = media.invokeMethod("next", null)
            override fun onSkipToPrevious() = media.invokeMethod("prev", null)
            override fun onSeekTo(pos: Long) = media.invokeMethod("seek", pos)
        })
        s.isActive = true
        session = s
        val filter = IntentFilter().apply { listOf("play", "pause", "next", "prev").forEach { addAction("lament.$it") } }
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(buttons, filter, Context.RECEIVER_NOT_EXPORTED)
        else registerReceiver(buttons, filter)
        notifications.createNotificationChannel(
            NotificationChannel(CHANNEL, "Sedang diputar", NotificationManager.IMPORTANCE_LOW).apply { setShowBadge(false) }
        )
    }

    private fun update(a: Map<String, Any?>) {
        val s = session()
        val title = a["title"] as String
        val artist = a["artist"] as String
        val playing = a["playing"] as Boolean
        val path = a["art"] as String?
        if (path != artPath) {
            artPath = path
            art = path?.let { BitmapFactory.decodeFile(it) }
        }
        s.setMetadata(
            MediaMetadata.Builder()
                .putString(MediaMetadata.METADATA_KEY_TITLE, title)
                .putString(MediaMetadata.METADATA_KEY_ARTIST, artist)
                .putString(MediaMetadata.METADATA_KEY_ALBUM, a["album"] as String)
                .putLong(MediaMetadata.METADATA_KEY_DURATION, (a["duration"] as Number).toLong())
                .apply { art?.let { putBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART, it) } }
                .build()
        )
        s.setPlaybackState(
            PlaybackState.Builder()
                .setActions(
                    PlaybackState.ACTION_PLAY or PlaybackState.ACTION_PAUSE or PlaybackState.ACTION_PLAY_PAUSE or
                        PlaybackState.ACTION_SKIP_TO_NEXT or PlaybackState.ACTION_SKIP_TO_PREVIOUS or PlaybackState.ACTION_SEEK_TO
                )
                .setState(
                    if (playing) PlaybackState.STATE_PLAYING else PlaybackState.STATE_PAUSED,
                    (a["position"] as Number).toLong(),
                    if (playing) 1f else 0f
                )
                .build()
        )

        fun button(icon: Int, label: String, cmd: String) = Notification.Action.Builder(
            Icon.createWithResource(this, icon), label,
            PendingIntent.getBroadcast(this, cmd.hashCode(), Intent("lament.$cmd").setPackage(packageName), PendingIntent.FLAG_IMMUTABLE)
        ).build()

        val open = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP), PendingIntent.FLAG_IMMUTABLE
        )
        val n = Notification.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_lament)
            .setContentTitle(title)
            .setContentText(artist)
            .setLargeIcon(art)
            .setContentIntent(open)
            .setOngoing(playing)
            .setShowWhen(false)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .addAction(button(android.R.drawable.ic_media_previous, "Sebelumnya", "prev"))
            .addAction(
                if (playing) button(android.R.drawable.ic_media_pause, "Jeda", "pause")
                else button(android.R.drawable.ic_media_play, "Putar", "play")
            )
            .addAction(button(android.R.drawable.ic_media_next, "Berikutnya", "next"))
            .setStyle(Notification.MediaStyle().setMediaSession(s.sessionToken).setShowActionsInCompactView(0, 1, 2))
            .build()
        notifications.notify(NOTIFICATION, n)
        // Selama main: foreground service + kunci CPU/WiFi, supaya tidak dibekukan saat layar mati.
        PlaybackService.update(this, n, playing)
        if (playing && Build.VERSION.SDK_INT >= 33 && !askedNotif &&
            checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED
        ) {
            askedNotif = true // sekali per buka app: kontrol musik di notifikasi butuh izin ini
            requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 0)
        }
    }

    private var askedNotif = false

    override fun onDestroy() {
        PlaybackService.stop(this)
        getSystemService(ConnectivityManager::class.java).unregisterNetworkCallback(online)
        session?.let {
            notifications.cancel(NOTIFICATION)
            unregisterReceiver(buttons)
            it.release()
            session = null
        }
        super.onDestroy()
    }

    private companion object {
        const val CHANNEL = "playback"
        const val NOTIFICATION = PlaybackService.ID
    }
}
