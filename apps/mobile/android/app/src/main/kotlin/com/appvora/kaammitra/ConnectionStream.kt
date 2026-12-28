package com.appvora.kaammitra

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

/**
 * Tells the app at once when the internet is lost or back. Android itself
 * checks whether a network really reaches the internet, so Wi-Fi without
 * internet and used up mobile data count as offline.
 */
class ConnectionStream(context: Context) : EventChannel.StreamHandler {
    private val manager = context.getSystemService(ConnectivityManager::class.java)
    private val mainThread = Handler(Looper.getMainLooper())
    private var callback: ConnectivityManager.NetworkCallback? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        stop()
        // Without any network, Android does not call back at the start.
        events.success(reachesInternet(manager.getNetworkCapabilities(manager.activeNetwork)))
        val listener = object : ConnectivityManager.NetworkCallback() {
            override fun onCapabilitiesChanged(
                network: Network,
                networkCapabilities: NetworkCapabilities,
            ) = send(reachesInternet(networkCapabilities))

            override fun onLost(network: Network) = send(false)

            private fun send(isOnline: Boolean) {
                // Flutter accepts messages only on the main thread.
                mainThread.post { if (callback === this) events.success(isOnline) }
            }
        }
        callback = listener
        manager.registerDefaultNetworkCallback(listener)
    }

    override fun onCancel(arguments: Any?) = stop()

    private fun stop() {
        callback?.let(manager::unregisterNetworkCallback)
        callback = null
    }

    private fun reachesInternet(capabilities: NetworkCapabilities?): Boolean =
        capabilities != null &&
            capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) &&
            capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
}
