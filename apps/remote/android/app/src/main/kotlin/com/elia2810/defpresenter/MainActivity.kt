package com.elia2810.defpresenter

import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.WindowManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/** Le poche cose che servono da Android e che non hanno già un pacchetto. */
class MainActivity : FlutterActivity() {
    private var asking: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "defpresenter/android").setMethodCallHandler { call, result ->
            when (call.method) {
                "deviceName" -> result.success(deviceName())
                "keepScreenOn" -> {
                    keepScreenOn(call.arguments as Boolean)
                    result.success(null)
                }
                "hasLocalNetwork" -> result.success(hasLocalNetwork())
                "askLocalNetwork" -> askLocalNetwork(result)
                "openAppSettings" -> {
                    openAppSettings()
                    result.success(null)
                }
                "mediaFolder" -> result.success(File(cacheDir, "sfondi").path)
                "updateFolder" -> result.success(File(cacheDir, "aggiornamenti").path)
                "installUpdate" -> {
                    installUpdate(File(call.arguments as String))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Il nome scelto dall'utente per il telefono, altrimenti il modello. */
    private fun deviceName(): String =
        Settings.Global.getString(contentResolver, Settings.Global.DEVICE_NAME)
            ?.takeIf { it.isNotBlank() }
            ?: Build.MODEL

    private fun keepScreenOn(on: Boolean) {
        val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
        if (on) window.addFlags(flag) else window.clearFlags(flag)
    }

    /** Prima di Android 17 la rete locale non aveva bisogno di permessi. */
    private fun hasLocalNetwork(): Boolean =
        Build.VERSION.SDK_INT < LOCAL_NETWORK_SDK ||
            checkSelfPermission(LOCAL_NETWORK) == PackageManager.PERMISSION_GRANTED

    private fun askLocalNetwork(result: MethodChannel.Result) {
        if (hasLocalNetwork()) return result.success(true)
        // Una domanda alla volta: quella di prima vale come un no.
        asking?.success(false)
        asking = result
        requestPermissions(arrayOf(LOCAL_NETWORK), LOCAL_NETWORK_REQUEST)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != LOCAL_NETWORK_REQUEST) return
        asking?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
        asking = null
    }

    private fun openAppSettings() {
        val page = Uri.fromParts("package", packageName, null)
        startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, page))
    }

    /**
     * Android mostra la sua conferma, installa e propone di riaprire l'app. Accetta
     * solo un APK firmato con la stessa chiave di questo.
     */
    private fun installUpdate(apk: File) {
        val uri = FileProvider.getUriForFile(this, "$packageName.aggiornamenti", apk)
        startActivity(
            Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK),
        )
    }

    private companion object {
        const val LOCAL_NETWORK = "android.permission.ACCESS_LOCAL_NETWORK"
        const val LOCAL_NETWORK_SDK = 37
        const val LOCAL_NETWORK_REQUEST = 1717
    }
}
