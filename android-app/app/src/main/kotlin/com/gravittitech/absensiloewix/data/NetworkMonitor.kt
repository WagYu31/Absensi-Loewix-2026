package com.gravittitech.absensiloewix.data

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

class NetworkMonitor(context: Context) {
    private val cm = context.applicationContext.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager

    private val _isConnected = MutableStateFlow(checkCurrentConnectivity())
    val isConnected: StateFlow<Boolean> = _isConnected.asStateFlow()

    private val _showOfflineMascot = MutableStateFlow(false)
    val showOfflineMascot: StateFlow<Boolean> = _showOfflineMascot.asStateFlow()

    private val callback = object : ConnectivityManager.NetworkCallback() {
        override fun onAvailable(network: Network) {
            _isConnected.value = true
        }

        override fun onLost(network: Network) {
            val online = checkCurrentConnectivity()
            _isConnected.value = online
            if (!online) _showOfflineMascot.value = true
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
        val network = cm.activeNetwork ?: return false
        val caps = cm.getNetworkCapabilities(network) ?: return false
        return caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
    }

    fun recheckConnection(): Boolean {
        val online = checkCurrentConnectivity()
        _isConnected.value = online
        if (online) _showOfflineMascot.value = false
        return online
    }

    fun reportUnstableConnection() {
        _showOfflineMascot.value = true
    }

    fun dismissOfflineMascot() {
        _showOfflineMascot.value = false
    }
}
