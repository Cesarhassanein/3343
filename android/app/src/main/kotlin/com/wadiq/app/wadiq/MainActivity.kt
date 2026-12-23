package com.wadiq.app.wadiq

import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.hardware.display.DisplayManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.view.Display
import android.view.WindowManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val INSTALLER_CHANNEL = "com.wadiq.app/installer"
    private val SECURITY_CHANNEL = "com.wadiq.app/security"
    private val NOTIF_CHANNEL = "com.wadiq.app/notifications"
    private var securityMethodChannel: MethodChannel? = null
    private var secureEnabled: Boolean = false
    private var screenCaptureCallback: Any? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        applySecureFlag(false)
    }

    override fun onResume() {
        super.onResume()
        applySecureFlag(secureEnabled)
        notifyRecordingState()
    }

    override fun onStart() {
        super.onStart()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val cb = Activity.ScreenCaptureCallback {
                runOnUiThread {
                    securityMethodChannel?.invokeMethod("onScreenshotDetected", null)
                }
            }
            screenCaptureCallback = cb
            try {
                registerScreenCaptureCallback(mainExecutor, cb)
            } catch (_: Exception) {}
        }
    }

    override fun onStop() {
        super.onStop()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val cb = screenCaptureCallback as? Activity.ScreenCaptureCallback
            if (cb != null) {
                try {
                    unregisterScreenCaptureCallback(cb)
                } catch (_: Exception) {}
            }
            screenCaptureCallback = null
        }
    }

    private fun applySecureFlag(enable: Boolean) {
        secureEnabled = enable
        if (enable) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    private fun isExternalOrVirtualDisplayActive(): Boolean {
        return try {
            val dm = getSystemService(Context.DISPLAY_SERVICE) as? DisplayManager ?: return false
            dm.displays.any { d ->
                d.displayId != Display.DEFAULT_DISPLAY &&
                    (d.flags and Display.FLAG_PRIVATE) == 0
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun notifyRecordingState() {
        val captured = isExternalOrVirtualDisplayActive()
        securityMethodChannel?.invokeMethod("onScreenRecordingChanged", captured)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        securityMethodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SECURITY_CHANNEL).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "enableSecureScreen" -> {
                        applySecureFlag(true)
                        result.success(true)
                    }
                    "disableSecureScreen" -> {
                        applySecureFlag(false)
                        result.success(true)
                    }
                    "isScreenCaptured" -> {
                        result.success(isExternalOrVirtualDisplayActive())
                    }
                    else -> result.notImplemented()
                }
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NOTIF_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "showNotification") {
                val title = call.argument<String>("title") ?: "ودق"
                val body = call.argument<String>("body") ?: ""
                showNativeNotification(title, body)
                result.success(true)
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, INSTALLER_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "installApk") {
                val filePath = call.argument<String>("filePath")
                if (filePath != null) {
                    val file = File(filePath)
                    if (file.exists()) {
                        try {
                            val uri: Uri = FileProvider.getUriForFile(
                                context,
                                "${context.packageName}.fileprovider",
                                file
                            )
                            val intent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(uri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            context.startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("INSTALL_ERROR", e.message, null)
                        }
                    } else {
                        result.error("FILE_NOT_FOUND", "File does not exist: $filePath", null)
                    }
                } else {
                    result.error("INVALID_ARGUMENT", "File path is null", null)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    private fun showNativeNotification(title: String, body: String) {
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
            val channelId = "wadiq_messages_channel"
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val ch = NotificationChannel(channelId, "رسائل وإشعارات ودق", NotificationManager.IMPORTANCE_HIGH)
                nm.createNotificationChannel(ch)
            }
            val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
            val pi = if (launchIntent != null) {
                PendingIntent.getActivity(this, 0, launchIntent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            } else null
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(this, channelId)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(this)
            }
            builder.setContentTitle(title)
                .setContentText(body)
                .setSmallIcon(applicationInfo.icon)
                .setAutoCancel(true)
            if (pi != null) builder.setContentIntent(pi)
            nm.notify((System.currentTimeMillis() % 100000).toInt(), builder.build())
        } catch (_: Exception) {}
    }
}
