package com.gravittitech.absensiloewix.data

import android.annotation.SuppressLint
import android.content.Context
import android.location.Address
import android.location.Geocoder
import android.location.Location
import android.os.Build
import android.os.Looper
import com.google.android.gms.location.LocationCallback
import com.google.android.gms.location.LocationRequest
import com.google.android.gms.location.LocationResult
import com.google.android.gms.location.LocationServices
import com.google.android.gms.location.Priority
import com.gravittitech.absensiloewix.core.FormatHelper
import java.util.Locale
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

data class LocationUiState(
    val latitude: Double? = null,
    val longitude: Double? = null,
    val accuracyMeters: Float? = null,
    val distanceToOfficeMeters: Double? = null,
    val addressText: String = "Mencari lokasi GPS...",
    val isLocating: Boolean = false,
    val errorMessage: String? = null
)

class LocationTracker(context: Context) {
    private val appContext = context.applicationContext
    private val fusedClient = LocationServices.getFusedLocationProviderClient(appContext)
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    private var officeLat = -6.130189784035325
    private var officeLon = 106.75142085117402
    private var lastGeocodedLat: Double? = null
    private var lastGeocodedLon: Double? = null

    private val _state = MutableStateFlow(LocationUiState())
    val state: StateFlow<LocationUiState> = _state.asStateFlow()

    private val callback = object : LocationCallback() {
        override fun onLocationResult(result: LocationResult) {
            val loc = result.lastLocation ?: return
            handleLocation(loc)
        }
    }

    fun updateOffice(lat: Double, lon: Double) {
        officeLat = lat
        officeLon = lon
        val cur = _state.value
        if (cur.latitude != null && cur.longitude != null) {
            val dist = FormatHelper.distanceMeters(cur.latitude, cur.longitude, officeLat, officeLon)
            _state.value = cur.copy(distanceToOfficeMeters = dist)
        }
    }

    @SuppressLint("MissingPermission")
    fun start() {
        _state.value = _state.value.copy(isLocating = true, errorMessage = null)
        try {
            fusedClient.lastLocation.addOnSuccessListener { loc ->
                if (loc != null) handleLocation(loc)
            }
            val req = LocationRequest.Builder(Priority.PRIORITY_HIGH_ACCURACY, 3000L)
                .setMinUpdateDistanceMeters(1f)
                .build()
            fusedClient.requestLocationUpdates(req, callback, Looper.getMainLooper())
        } catch (se: SecurityException) {
            _state.value = _state.value.copy(
                isLocating = false,
                errorMessage = "Izin lokasi belum diaktifkan. Aktifkan di Pengaturan."
            )
        }
    }

    @SuppressLint("MissingPermission")
    fun refreshOnce() {
        _state.value = _state.value.copy(isLocating = true, errorMessage = null)
        try {
            fusedClient.getCurrentLocation(Priority.PRIORITY_HIGH_ACCURACY, null)
                .addOnSuccessListener { loc ->
                    if (loc != null) {
                        handleLocation(loc)
                    } else {
                        _state.value = _state.value.copy(isLocating = false)
                    }
                }
                .addOnFailureListener {
                    _state.value = _state.value.copy(
                        isLocating = false,
                        errorMessage = "Gagal mengambil sinyal GPS."
                    )
                }
        } catch (_: SecurityException) {
            _state.value = _state.value.copy(
                isLocating = false,
                errorMessage = "Izin lokasi belum aktif."
            )
        }
    }

    fun stop() {
        fusedClient.removeLocationUpdates(callback)
        _state.value = _state.value.copy(isLocating = false)
    }

    fun setPermissionDenied() {
        _state.value = _state.value.copy(
            isLocating = false,
            errorMessage = "Izin lokasi ditolak. Aktifkan izin Lokasi untuk Absensi Loewix."
        )
    }

    private fun handleLocation(loc: Location) {
        val dist = FormatHelper.distanceMeters(loc.latitude, loc.longitude, officeLat, officeLon)
        _state.value = _state.value.copy(
            latitude = loc.latitude,
            longitude = loc.longitude,
            accuracyMeters = loc.accuracy,
            distanceToOfficeMeters = dist,
            isLocating = false,
            errorMessage = null
        )
        reverseGeocodeIfNeeded(loc.latitude, loc.longitude)
    }

    private fun reverseGeocodeIfNeeded(lat: Double, lon: Double) {
        val prevLat = lastGeocodedLat
        val prevLon = lastGeocodedLon
        if (prevLat != null && prevLon != null && FormatHelper.distanceMeters(lat, lon, prevLat, prevLon) < 25.0) {
            return
        }
        lastGeocodedLat = lat
        lastGeocodedLon = lon

        val fallback = String.format(Locale.US, "%.5f, %.5f", lat, lon)
        if (!Geocoder.isPresent()) {
            _state.value = _state.value.copy(addressText = fallback)
            return
        }

        val geocoder = Geocoder(appContext, Locale("id", "ID"))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            geocoder.getFromLocation(lat, lon, 1) { list ->
                val text = list.firstOrNull()?.let { formatAddress(it) } ?: fallback
                _state.value = _state.value.copy(addressText = text)
            }
        } else {
            scope.launch {
                val text = try {
                    @Suppress("DEPRECATION")
                    geocoder.getFromLocation(lat, lon, 1)?.firstOrNull()?.let { formatAddress(it) } ?: fallback
                } catch (_: Exception) {
                    fallback
                }
                _state.value = _state.value.copy(addressText = text)
            }
        }
    }

    private fun formatAddress(addr: Address): String {
        val parts = listOfNotNull(
            addr.thoroughfare,
            addr.subThoroughfare,
            addr.subLocality,
            addr.locality,
            addr.adminArea
        ).map { it.trim() }.filter { it.isNotEmpty() }.distinct()
        return if (parts.isNotEmpty()) parts.joinToString(", ") else (addr.getAddressLine(0) ?: "")
    }
}
