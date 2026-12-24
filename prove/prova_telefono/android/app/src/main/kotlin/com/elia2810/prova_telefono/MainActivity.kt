package com.elia2810.prova_telefono

import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val permission = "android.permission.ACCESS_LOCAL_NETWORK"
    private var pending: MethodChannel.Result? = null

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "prova/rete").setMethodCallHandler { call, result ->
            when {
                call.method == "sdk" -> result.success(android.os.Build.VERSION.SDK_INT)
                android.os.Build.VERSION.SDK_INT < 37 -> result.success(true)
                call.method == "has" -> result.success(checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED)
                call.method == "ask" -> {
                    pending = result
                    requestPermissions(arrayOf(permission), 1)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(code: Int, names: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, names, results)
        pending?.success(results.firstOrNull() == PackageManager.PERMISSION_GRANTED)
        pending = null
    }
}
