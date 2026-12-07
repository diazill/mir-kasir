package com.example.mirkasir

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Saluran kecil "mir/app" (tanpa paket tambahan):
 * - info: versi aplikasi terpasang (versionName + versionCode), untuk cek pembaruan;
 * - openUrl: buka link https di browser (unduh APK versi baru).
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
                else -> result.notImplemented()
            }
        }
    }
}
