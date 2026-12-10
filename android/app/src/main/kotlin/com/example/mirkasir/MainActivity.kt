package com.example.mirkasir

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import java.io.File
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Saluran kecil "mir/app" (tanpa paket tambahan):
 * - info: versi aplikasi terpasang (versionName + versionCode), untuk cek pembaruan;
 * - openUrl: buka link https di browser (cadangan unduh APK);
 * - updateDir / isArm64: folder unduhan pembaruan dan jenis HP (pilih APK arm64 atau HP lama);
 * - canInstall / openInstallSettings / installApk: pasang APK versi baru dari dalam aplikasi.
 *   Android tetap menampilkan layar "Pasang" dan menolak APK yang tanda tangannya beda.
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mir/app").setMethodCallHandler { call, result ->
            when (call.method) {
                "info" -> {
                    val p = packageManager.getPackageInfo(packageName, 0)
                    val code = if (Build.VERSION.SDK_INT >= 28) p.longVersionCode else @Suppress("DEPRECATION") p.versionCode.toLong()
                    result.success(mapOf("version" to (p.versionName ?: ""), "build" to code))
                }
                "openUrl" -> {
                    val url = call.argument<String>("url") ?: ""
                    if (!url.startsWith("https://")) {
                        result.success(false)
                    } else {
                        try {
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                            result.success(true)
                        } catch (e: ActivityNotFoundException) {
                            result.success(false)
                        }
                    }
                }
                "updateDir" -> {
                    val dir = File(cacheDir, "updates").apply { mkdirs() }
                    result.success(dir.absolutePath)
                }
                "isArm64" -> result.success(Build.SUPPORTED_ABIS.contains("arm64-v8a"))
                "canInstall" -> result.success(
                    Build.VERSION.SDK_INT < 26 || packageManager.canRequestPackageInstalls(),
                )
                "openInstallSettings" -> {
                    try {
                        if (Build.VERSION.SDK_INT >= 26) {
                            startActivity(
                                Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName"))
                                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                            )
                        }
                        result.success(true)
                    } catch (e: ActivityNotFoundException) {
                        result.success(false)
                    }
                }
                "installApk" -> {
                    val path = call.argument<String>("path") ?: ""
                    val file = File(path)
                    val dir = File(cacheDir, "updates")
                    // Hanya file di folder unduhan pembaruan milik aplikasi ini.
                    if (!file.exists() || file.parentFile?.canonicalPath != dir.canonicalPath) {
                        result.success(false)
                    } else {
                        try {
                            val uri = FileProvider.getUriForFile(this, "$packageName.updates", file)
                            startActivity(
                                Intent(Intent.ACTION_VIEW)
                                    .setDataAndType(uri, "application/vnd.android.package-archive")
                                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK),
                            )
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
