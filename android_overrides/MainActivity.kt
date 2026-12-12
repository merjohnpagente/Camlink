package com.camlink.camlink

import android.os.StatFs
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "camlink/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "storage" -> {
                        try {
                            val stat = StatFs(filesDir.absolutePath)
                            result.success(
                                mapOf(
                                    "free" to stat.availableBytes,
                                    "total" to stat.totalBytes
                                )
                            )
                        } catch (e: Exception) {
                            result.error("storage_error", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
