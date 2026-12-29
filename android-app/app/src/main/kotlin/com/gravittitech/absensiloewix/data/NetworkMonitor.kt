package com.gravittitech.absensiloewix.data

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.os.Handler
import android.os.Looper
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

class NetworkMonitor(context: Context) {
    private val cm = context.applicationContext.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
    private val mainHandler = Handler(Looper.getMainLooper())
    private var offlineDebounceRunnable: Runnable? = null
    private var dismissedForCurrentOutage = false

    private val _isConnected = MutableStateFlow(checkCurrentConnectivity())
    val isConnected: StateFlow<Boolean> = _isConnected.asStateFlow()

    private val _showOfflineMascot = MutableStateFlow(false)
    val showOfflineMascot: StateFlow<Boolean> = _showOfflineMascot.asStateFlow()

    private val callback = object : ConnectivityManager.NetworkCallback() {
        override fun onAvailable(network: Network) {
            offlineDebounceRunnable?.let { mainHandler.removeCallbacks(it) }
            offlineDebounceRunnable = null
            _isConnected.value = true
            dismissedForCurrentOutage = false
            if (_showOfflineMascot.value) _showOfflineMascot.value = false
        }

        override fun onCapabilitiesChanged(network: Network, networkCapabilities: NetworkCapabilities) {
            if (networkCapabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)) {
                offlineDebounceRunnable?.let { mainHandler.removeCallbacks(it) }
                offlineDebounceRunnable = null
                _isConnected.value = true
                dismissedForCurrentOutage = false
                if (_showOfflineMascot.value) _showOfflineMascot.value = false
            }
        }

        override fun onLost(network: Network) {
            val online = checkCurrentConnectivity()
            _isConnected.value = online
            if (!online) {
                offlineDebounceRunnable?.let { mainHandler.removeCallbacks(it) }
                val r = Runnable {
                    val stillOffline = !checkCurrentConnectivity()
                    _isConnected.value = !stillOffline
                    if (stillOffline && !dismissedForCurrentOutage) {
                        _showOfflineMascot.value = true
                    }
                }
                offlineDebounceRunnable = r
                mainHandler.postDelayed(r, 1400L)
            }
        }
    }

    init {
        try {
            val req = NetworkRequest.Builder()
                .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
                .build()
            cm.registerNetworkCallback(req, callback)
        } catch (_: Exception) {
        }
    }

    fun checkCurrentConnectivity(): Boolean {
        val active = cm.activeNetwork
        if (active != null) {
            val caps = cm.getNetworkCapabilities(active)
            if (caps != null && caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)) {
                return true
            }
        }
        return runCatching {
            cm.allNetworks.any { net ->
                cm.getNetworkCapabilities(net)?.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) == true
            }
        }.getOrDefault(false)
    }

    fun recheckConnection(): Boolean {
        val online = checkCurrentConnectivity()
        _isConnected.value = online
        if (online) {
            dismissedForCurrentOutage = false
            _showOfflineMascot.value = false
        }
        return online
    }

    fun reportUnstableConnection() {
        _showOfflineMascot.value = true
    }

    fun dismissOfflineMascot() {
        dismissedForCurrentOutage = true
        _showOfflineMascot.value = false
    }
}
