package com.appvora.kaammitra

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createUpdatesChannel()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "kaammitra/connection")
            .setStreamHandler(ConnectionStream(applicationContext))
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kaammitra/app")
            .setMethodCallHandler { call, result ->
                if (call.method == "version") {
                    result.success(packageManager.getPackageInfo(packageName, 0).versionName)
                } else {
                    result.notImplemented()
                }
            }
    }

    /** People can change the sound of this channel in the phone's settings. */
    private fun createUpdatesChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            getString(R.string.updates_channel_id),
            getString(R.string.updates_channel_name),
            NotificationManager.IMPORTANCE_HIGH,
        )
        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }
}
