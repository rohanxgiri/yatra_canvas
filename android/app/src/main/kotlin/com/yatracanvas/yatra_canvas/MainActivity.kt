package com.yatracanvas.yatra_canvas

import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val manager = getSystemService(ConnectivityManager::class.java)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "yatracanvas/connectivity")
            .setStreamHandler(object : EventChannel.StreamHandler {
                private var callback: ConnectivityManager.NetworkCallback? = null
                private var sink: EventChannel.EventSink? = null

                private fun publish() = runOnUiThread {
                    val capabilities = manager.getNetworkCapabilities(manager.activeNetwork)
                    sink?.success(capabilities?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) == true)
                }

                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    sink = events
                    callback = object : ConnectivityManager.NetworkCallback() {
                        override fun onAvailable(network: Network) = publish()
                        override fun onLost(network: Network) = publish()
                        override fun onCapabilitiesChanged(network: Network, capabilities: NetworkCapabilities) = publish()
                    }.also(manager::registerDefaultNetworkCallback)
                    publish()
                }

                override fun onCancel(arguments: Any?) {
                    sink = null
                    callback?.let(manager::unregisterNetworkCallback)
                    callback = null
                }
            })
    }
}
