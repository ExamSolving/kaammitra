package com.appvora.kaammitra

import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val notifications by lazy { Notifications(applicationContext) }
    private var app: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        notifications.createChannels()
    }

    /** A tap on a message while the app is running. */
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        notifications.takeTap(intent)?.let { app?.invokeMethod("openNotification", it) }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "kaammitra/connection")
            .setStreamHandler(ConnectionStream(applicationContext))
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kaammitra/app")
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "version" ->
                    result.success(packageManager.getPackageInfo(packageName, 0).versionName)
                "hasMapsKey" -> {
                    val info = packageManager.getApplicationInfo(packageName, PackageManager.GET_META_DATA)
                    result.success(!info.metaData?.getString("com.google.android.geo.API_KEY").isNullOrBlank())
                }
                "showNotification" ->
                    result.success(notifications.show(call.arguments<Map<String, String>>().orEmpty()))
                // The message that started the app, if there was one.
                "firstNotification" -> result.success(notifications.takeTap(intent))
                "playSound" -> {
                    notifications.playSound()
                    result.success(null)
                }
                "clearNotifications" -> {
                    notifications.clear(call.arguments<List<String>>().orEmpty())
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        app = channel
    }
}
