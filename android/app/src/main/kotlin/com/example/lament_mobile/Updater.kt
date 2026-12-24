package com.example.lament_mobile

import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.net.ConnectivityManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.InputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import kotlin.concurrent.thread

/**
 * Update dari dalam app: unduh APK rilis, cocokkan SHA-256, pasang lewat PackageInstaller bawaan Android.
 * Android sendiri menolak APK yang kunci tanda tangannya berbeda dari app yang terpasang.
 */
class Updater(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "lament/update")
    private val apk = File(activity.cacheDir, "update.apk")

    init {
        current = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "info" -> result.success(
                    mapOf(
                        "version" to activity.packageManager.getPackageInfo(activity.packageName, 0).versionName,
                        "abi" to Build.SUPPORTED_ABIS[0],
                        "allowed" to allowed(),
                        // Tanpa ketukan hanya bisa di Android 12+, dan 20 MB jangan diunduh diam-diam lewat kuota.
                        "auto" to (Build.VERSION.SDK_INT >= 31 && allowed() &&
                            !activity.getSystemService(ConnectivityManager::class.java).isActiveNetworkMetered),
                    )
                )
                "askPermission" -> {
                    if (Build.VERSION.SDK_INT >= 26) activity.startActivity(
                        Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${activity.packageName}"))
                    )
                    result.success(null)
                }
                "download" -> thread {
                    val error = try {
                        download(call.argument<String>("url")!!, call.argument<String>("sha256")!!)
                        null
                    } catch (e: Exception) {
                        apk.delete()
                        e.toString()
                    }
                    activity.runOnUiThread { if (error == null) result.success(null) else result.error("download", error, null) }
                }
                "install" -> thread {
                    val error = try {
                        install(call.argument<Boolean>("auto")!!)
                        null
                    } catch (e: Exception) {
                        e.toString()
                    }
                    activity.runOnUiThread { if (error == null) result.success(null) else result.error("install", error, null) }
                }
                "clean" -> result.success(apk.delete())
                else -> result.notImplemented()
            }
        }
    }

    private fun allowed() = Build.VERSION.SDK_INT < 26 || activity.packageManager.canRequestPackageInstalls()

    private fun download(url: String, sha256: String) {
        // Sudah terunduh sebelumnya (Android menutup app saat izin instal diberikan): tidak diunduh ulang.
        if (apk.exists() && apk.inputStream().use { hash(it) {} } == sha256) return
        val c = URL(url).openConnection() as HttpURLConnection
        c.connectTimeout = 15000
        c.readTimeout = 30000
        try {
            if (c.responseCode != 200) throw Exception("HTTP ${c.responseCode}")
            val total = c.contentLength
            var got = 0L
            var shown = -1
            val actual = apk.outputStream().use { out ->
                c.inputStream.use { input ->
                    hash(input) { chunk ->
                        out.write(chunk)
                        got += chunk.size
                        val percent = if (total > 0) (got * 100 / total).toInt() else 0
                        if (percent != shown) {
                            shown = percent
                            activity.runOnUiThread { channel.invokeMethod("progress", percent) }
                        }
                    }
                }
            }
            if (actual != sha256) throw Exception("SHA-256 tidak cocok")
        } finally {
            c.disconnect()
        }
    }

    private fun hash(input: InputStream, each: (ByteArray) -> Unit): String {
        val digest = MessageDigest.getInstance("SHA-256")
        val buffer = ByteArray(1 shl 16)
        while (true) {
            val n = input.read(buffer)
            if (n < 0) break
            digest.update(buffer, 0, n)
            each(buffer.copyOf(n))
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }

    private fun install(auto: Boolean) {
        val installer = activity.packageManager.packageInstaller
        installer.mySessions.forEach { installer.abandonSession(it.sessionId) } // sisa percobaan yang batal
        val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
        params.setAppPackageName(activity.packageName)
        // Diam-diam hanya saat app ditinggal. MIUI menolaknya ("Permission denied"), tapi menerima yang dikonfirmasi user.
        if (auto && Build.VERSION.SDK_INT >= 31) params.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
        val id = installer.createSession(params)
        installer.openSession(id).use { session ->
            session.openWrite("lament", 0, apk.length()).use { out ->
                apk.inputStream().use { it.copyTo(out) }
                session.fsync(out)
            }
            val status = Intent(activity, UpdateReceiver::class.java).putExtra("auto", auto)
            // MUTABLE: sistem mengisi hasil pemasangan ke intent ini. Tujuannya eksplisit ke receiver app sendiri.
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0)
            session.commit(PendingIntent.getBroadcast(activity, id, status, flags).intentSender)
        }
    }

    companion object {
        var current: MethodChannel? = null
    }
}

/** Hasil pemasangan dari sistem. Tidak diekspor: app lain tidak bisa menitipkan intent palsu ke sini. */
class UpdateReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        when (val status = i.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)) {
            PackageInstaller.STATUS_SUCCESS -> {}
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                @Suppress("DEPRECATION")
                val confirm = i.getParcelableExtra<Intent>(Intent.EXTRA_INTENT)
                // Dari latar dialog tidak boleh muncul tiba-tiba: tunggu user mengetuk Pasang.
                if (i.getBooleanExtra("auto", false) || confirm == null) Updater.current?.invokeMethod("needsTap", null)
                else c.startActivity(confirm.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            }
            else -> {
                val why = i.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE) ?: ""
                Log.w("LamentUpdate", "pasang gagal: $status $why")
                // Ditolak saat diam-diam atau dibatalkan user: APK tetap siap, tinggal ketuk Pasang.
                val retry = i.getBooleanExtra("auto", false) || status == PackageInstaller.STATUS_FAILURE_ABORTED
                Updater.current?.invokeMethod(if (retry) "needsTap" else "failed", why)
            }
        }
    }
}
