package com.gravittitech.absensiloewix.ui.screens

import android.Manifest
import android.annotation.SuppressLint
import android.content.pm.PackageManager
import android.graphics.BitmapFactory
import android.os.Build
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Apartment
import androidx.compose.material.icons.rounded.CameraAlt
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Face
import androidx.compose.material.icons.rounded.LocationOn
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.MyLocation
import androidx.compose.material.icons.rounded.Radar
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Schedule
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.content.ContextCompat
import com.gravittitech.absensiloewix.core.FormatHelper
import com.gravittitech.absensiloewix.data.APIException
import com.gravittitech.absensiloewix.data.AuthStore
import com.gravittitech.absensiloewix.data.LocationTracker
import com.gravittitech.absensiloewix.data.LocationUiState
import com.gravittitech.absensiloewix.data.NetworkMonitor
import com.gravittitech.absensiloewix.models.AttendancePunch
import com.gravittitech.absensiloewix.models.FaceVerificationInfo
import com.gravittitech.absensiloewix.models.TodayStatusData
import com.gravittitech.absensiloewix.ui.components.CameraCaptureMode
import com.gravittitech.absensiloewix.ui.components.CameraSelfieOrFaceDialog
import com.gravittitech.absensiloewix.ui.components.FaceEnrollResult
import com.gravittitech.absensiloewix.ui.theme.DS
import com.gravittitech.absensiloewix.ui.theme.FaceThumbnail
import com.gravittitech.absensiloewix.ui.theme.InlineNotice
import com.gravittitech.absensiloewix.ui.theme.LoewixCard
import com.gravittitech.absensiloewix.ui.theme.LoewixPrimaryButton
import com.gravittitech.absensiloewix.ui.theme.LoewixSectionHeader
import com.gravittitech.absensiloewix.ui.theme.NoticeTone
import com.gravittitech.absensiloewix.ui.theme.ShiftTimelineBar
import com.gravittitech.absensiloewix.ui.theme.StatusPill
import com.gravittitech.absensiloewix.ui.theme.VerificationBadge
import java.util.Locale
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AttendanceScreen(
    authStore: AuthStore,
    networkMonitor: NetworkMonitor
) {
    val c = DS.colors
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val token by authStore.token.collectAsState()

    val locationTracker = remember { LocationTracker(context) }
    val locState by locationTracker.state.collectAsState()

    var statusData by remember { mutableStateOf<TodayStatusData?>(null) }
    var isLoading by remember { mutableStateOf(false) }
    var isSubmitting by remember { mutableStateOf(false) }
    var isEnrollingFace by remember { mutableStateOf(false) }

    var dateText by remember { mutableStateOf(FormatHelper.nowDateLabelWib()) }

    var pendingPunchType by remember { mutableStateOf<String?>(null) }
    var captureMode by remember { mutableStateOf<CameraCaptureMode?>(null) }
    var capturedBytes by remember { mutableStateOf<ByteArray?>(null) }
    var capturedLivenessPassed by remember { mutableStateOf(false) }
    var noticeText by remember { mutableStateOf<String?>(null) }
    var noticeTone by remember { mutableStateOf(NoticeTone.INFO) }

    var isFollowingUser by remember { mutableStateOf(true) }
    var focusMode by remember { mutableStateOf("user") }
    var focusTrigger by remember { mutableIntStateOf(0) }

    val locPermLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestMultiplePermissions()
    ) { perms ->
        val granted = perms[Manifest.permission.ACCESS_FINE_LOCATION] == true ||
            perms[Manifest.permission.ACCESS_COARSE_LOCATION] == true
        if (granted) locationTracker.start() else locationTracker.setPermissionDenied()
    }

    LaunchedEffect(Unit) {
        val fineGranted = ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
        val coarseGranted = ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED
        if (fineGranted || coarseGranted) {
            locationTracker.start()
        } else {
            locPermLauncher.launch(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION))
        }
        dateText = FormatHelper.nowDateLabelWib()
    }

    DisposableEffect(Unit) {
        onDispose { locationTracker.stop() }
    }

    suspend fun loadStatus() {
        val tok = token ?: return
        isLoading = true
        try {
            val res = authStore.api.fetchTodayAttendance(tok)
            statusData = res
            locationTracker.updateOffice(res.geofence.officeLat, res.geofence.officeLon)
        } catch (err: Throwable) {
            authStore.handleUnauthorizedIfNeeded(err)
            if (err is APIException.Network) networkMonitor.reportUnstableConnection()
            noticeTone = NoticeTone.ERROR
            noticeText = err.message ?: "Gagal memuat status presensi."
        } finally {
            isLoading = false
        }
    }

    LaunchedEffect(token) {
        if (token != null) loadStatus()
    }

    fun startPunch(type: String) {
        pendingPunchType = type
        locationTracker.refreshOnce()
        val fv = statusData?.faceVerification
        if (fv != null && fv.isActive) {
            if (fv.isStrict && !fv.isApproved) {
                noticeTone = NoticeTone.WARNING
                noticeText = fv.notice ?: "Daftarkan wajah terlebih dahulu sebelum melakukan presensi."
                if (fv.mustEnroll) captureMode = CameraCaptureMode.EnrollFace
                return
            }
            if (fv.isApproved) {
                val label = if (type == "pulang") "Absen Pulang" else "Absen Masuk"
                captureMode = CameraCaptureMode.VerifyFace(label)
                return
            }
        }
        captureMode = CameraCaptureMode.SelfieOnly
    }

    fun uploadEnrollment(result: FaceEnrollResult) {
        val tok = token ?: return
        scope.launch {
            isEnrollingFace = true
            try {
                val res = authStore.api.enrollFace(tok, result.frontBytes, result.leftBytes, result.rightBytes)
                noticeTone = NoticeTone.SUCCESS
                noticeText = res.message.ifEmpty { "Wajah berhasil didaftarkan! Menunggu persetujuan HR/Admin." }
                loadStatus()
            } catch (err: Throwable) {
                authStore.handleUnauthorizedIfNeeded(err)
                noticeTone = NoticeTone.ERROR
                noticeText = err.message ?: "Gagal mengirim pendaftaran wajah."
            } finally {
                isEnrollingFace = false
            }
        }
    }

    fun submitAttendance() {
        val tok = token ?: return
        val bytes = capturedBytes ?: return
        val type = pendingPunchType ?: return
        scope.launch {
            isSubmitting = true
            try {
                val deviceLabel = "${Build.MANUFACTURER} ${Build.MODEL}".trim()
                val res = authStore.api.submitAttendance(
                    token = tok,
                    type = type,
                    imageBytes = bytes,
                    latitude = locState.latitude,
                    longitude = locState.longitude,
                    locationAddress = locState.addressText,
                    deviceName = deviceLabel,
                    livenessPassed = if (capturedLivenessPassed) true else null
                )
                capturedBytes = null
                capturedLivenessPassed = false
                noticeTone = if (res.data.verif == "Yes") NoticeTone.SUCCESS else NoticeTone.WARNING
                noticeText = res.message.ifEmpty { "Presensi berhasil dicatat." }
                loadStatus()
            } catch (err: Throwable) {
                authStore.handleUnauthorizedIfNeeded(err)
                if (err is APIException.Network) networkMonitor.reportUnstableConnection()
                noticeTone = NoticeTone.ERROR
                noticeText = err.message ?: "Gagal mengirim presensi."
            } finally {
                isSubmitting = false
            }
        }
    }

    val radiusMeters = statusData?.geofence?.radiusMeters ?: 150.0
    val officeLat = statusData?.geofence?.officeLat ?: -6.130189784035325
    val officeLon = statusData?.geofence?.officeLon ?: 106.75142085117402
    val hasMasuk = statusData?.today?.masuk != null
    val hasPulang = statusData?.today?.pulang != null
    val bothDone = hasMasuk && hasPulang

    PullToRefreshBox(
        isRefreshing = isLoading,
        onRefresh = {
            locationTracker.refreshOnce()
            scope.launch { loadStatus() }
        },
        modifier = Modifier
            .fillMaxSize()
            .background(c.canvas)
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .statusBarsPadding()
                .padding(horizontal = 18.dp)
                .padding(top = 8.dp, bottom = 124.dp),
            verticalArrangement = Arrangement.spacedBy(15.dp)
        ) {
            Text("Presensi", fontSize = 28.sp, fontWeight = FontWeight.Bold, color = c.ink)

            // Real Interactive Street Map (Leaflet + Voyager street tiles) matching iOS Apple Maps HUD
            GeofenceStreetMapHeroCard(
                locState = locState,
                officeLat = officeLat,
                officeLon = officeLon,
                radiusMeters = radiusMeters,
                isPaused = captureMode != null,
                isFollowingUser = isFollowingUser,
                focusMode = focusMode,
                focusTrigger = focusTrigger,
                onFocusOffice = {
                    isFollowingUser = false
                    focusMode = "office"
                    focusTrigger++
                },
                onFocusUser = {
                    isFollowingUser = true
                    focusMode = "user"
                    focusTrigger++
                    if (locState.latitude == null) locationTracker.refreshOnce()
                },
                onRefreshGps = { locationTracker.refreshOnce() }
            )

            // Compact Precision Clock & Shift Progress Card with Top 3.5dp Blue/Emerald Accent Strip
            Surface(
                modifier = Modifier
                    .fillMaxWidth()
                    .shadow(if (c.isDark) 0.dp else 8.dp, RoundedCornerShape(20.dp), ambientColor = c.cerulean, spotColor = c.cerulean),
                shape = RoundedCornerShape(20.dp),
                color = c.surface,
                border = BorderStroke(0.8.dp, c.border)
            ) {
                Column {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(3.5.dp)
                            .background(
                                Brush.horizontalGradient(
                                    if (bothDone) listOf(Color(0xFF16D296), Color(0xFF08B281))
                                    else listOf(Color(0xFF35A7FF), Color(0xFF1882F5))
                                )
                            )
                    )
                    Column(
                        modifier = Modifier.padding(horizontal = 16.dp, vertical = 14.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                    Box(Modifier.size(6.5.dp).clip(CircleShape).background(c.emerald))
                                    Text("WAKTU SERVER WIB", fontSize = 10.sp, fontWeight = FontWeight.ExtraBold, letterSpacing = 0.9.sp, color = c.inkSecondary)
                                }
                                LiveWibClockText(color = c.ink)
                            }
                            Column(horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(5.dp)) {
                                if (statusData != null) {
                                    Surface(shape = CircleShape, color = c.ceruleanTint) {
                                        Text(
                                            text = statusData?.shift?.name ?: "",
                                            fontSize = 11.5.sp,
                                            fontWeight = FontWeight.Bold,
                                            color = c.cerulean,
                                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp)
                                        )
                                    }
                                }
                                Text(dateText, fontSize = 11.5.sp, fontWeight = FontWeight.Medium, color = c.inkSecondary)
                            }
                        }

                        ShiftTimelineBar(
                            schedule = statusData?.shift?.schedule ?: "09.00 - 18.00",
                            masukJam = statusData?.today?.masuk?.jam,
                            pulangJam = statusData?.today?.pulang?.jam
                        )
                    }
                }
            }

            if (noticeText != null) {
                InlineNotice(text = noticeText!!, tone = noticeTone)
            }

            statusData?.faceVerification?.takeIf { it.isActive }?.let { fv ->
                FaceVerificationBannerCard(
                    info = fv,
                    isBusy = isEnrollingFace,
                    onEnrollClick = { captureMode = CameraCaptureMode.EnrollFace },
                    onRefreshClick = { scope.launch { loadStatus() } }
                )
            }

            // Primary Action Block
            val inRadius = locState.distanceToOfficeMeters?.let { it <= radiusMeters }
            val faceReady = statusData?.faceVerification?.isApproved == true
            Column(verticalArrangement = Arrangement.spacedBy(7.dp)) {
                val pastCheckInLock = statusData?.shift?.isPastCheckInLock == true
                val beforeCheckOut = statusData?.shift?.isBeforeCheckOut == true

                when {
                    hasMasuk && hasPulang -> {
                        Surface(
                            modifier = Modifier.fillMaxWidth(),
                            shape = RoundedCornerShape(16.dp),
                            color = c.emeraldTint,
                            border = BorderStroke(0.9.dp, c.emerald.copy(alpha = 0.30f))
                        ) {
                            Row(
                                modifier = Modifier.padding(14.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(12.dp)
                            ) {
                                Box(
                                    modifier = Modifier.size(36.dp).clip(CircleShape).background(c.emerald),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Icon(Icons.Rounded.CheckCircle, contentDescription = null, tint = Color.White, modifier = Modifier.size(20.dp))
                                }
                                Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                    Text("Absensi Hari Ini Lengkap", fontSize = 14.5.sp, fontWeight = FontWeight.Bold, color = c.ink)
                                    Text("Presensi Masuk dan Pulang sudah tercatat dengan baik.", fontSize = 12.sp, color = c.inkSecondary)
                                }
                            }
                        }
                    }
                    hasPulang -> {
                        Surface(
                            modifier = Modifier.fillMaxWidth(),
                            shape = RoundedCornerShape(16.dp),
                            color = c.emeraldTint,
                            border = BorderStroke(0.9.dp, c.emerald.copy(alpha = 0.30f))
                        ) {
                            Row(
                                modifier = Modifier.padding(14.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(12.dp)
                            ) {
                                Box(
                                    modifier = Modifier.size(36.dp).clip(CircleShape).background(c.emerald),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Icon(Icons.Rounded.CheckCircle, contentDescription = null, tint = Color.White, modifier = Modifier.size(20.dp))
                                }
                                Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                    Text("Absen Pulang Tercatat", fontSize = 14.5.sp, fontWeight = FontWeight.Bold, color = c.ink)
                                    Text("Presensi pulang hari ini sudah tersimpan (tanpa catatan absen masuk).", fontSize = 12.sp, color = c.inkSecondary)
                                }
                            }
                        }
                    }
                    !hasMasuk && !pastCheckInLock -> {
                        LoewixPrimaryButton(
                            text = if (faceReady) "Scan Wajah & Absen Masuk" else "Absen Masuk (Check-In)",
                            onClick = { startPunch("masuk") },
                            icon = if (faceReady) Icons.Rounded.Face else Icons.Rounded.CameraAlt
                        )
                        if (inRadius == false) {
                            Text(
                                text = "Di luar radius ${radiusMeters.toInt()} m — presensi tetap bisa dikirim dan akan diverifikasi HR.",
                                fontSize = 11.5.sp,
                                color = c.inkSecondary,
                                textAlign = TextAlign.Center,
                                modifier = Modifier.fillMaxWidth()
                            )
                        }
                    }
                    else -> {
                        if (!hasMasuk && pastCheckInLock) {
                            val checkInLim = statusData?.shift?.checkInLimit ?: "10:00"
                            val minOutLim = statusData?.shift?.minCheckOutTime ?: "15:00"
                            InlineNotice(
                                text = if (beforeCheckOut) {
                                    "Batas absen masuk ($checkInLim WIB) telah terlewat. Anda tetap dapat melakukan Absen Pulang mulai pukul $minOutLim WIB."
                                } else {
                                    "Absen masuk pagi ($checkInLim WIB) terlewat — silakan tetap lakukan Absen Pulang agar kehadiran hari ini tercatat."
                                },
                                tone = NoticeTone.WARNING
                            )
                        }
                        if (beforeCheckOut) {
                            if (hasMasuk) {
                                InlineNotice(
                                    text = "Absen pulang dibuka mulai pukul ${statusData?.shift?.minCheckOutTime ?: "15:00"} WIB.",
                                    tone = NoticeTone.INFO
                                )
                            }
                        } else {
                            LoewixPrimaryButton(
                                text = if (faceReady) "Scan Wajah & Absen Pulang" else "Absen Pulang (Check-Out)",
                                onClick = { startPunch("pulang") },
                                isEmerald = true,
                                icon = if (faceReady) Icons.Rounded.Face else Icons.Rounded.CameraAlt
                            )
                            if (inRadius == false) {
                                Text(
                                    text = "Di luar radius ${radiusMeters.toInt()} m — presensi tetap bisa dikirim dan akan diverifikasi HR.",
                                    fontSize = 11.5.sp,
                                    color = c.inkSecondary,
                                    textAlign = TextAlign.Center,
                                    modifier = Modifier.fillMaxWidth()
                                )
                            }
                        }
                    }
                }
            }

            // Vertical Connected Timeline Log matching iOS Catatan Hari Ini
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                LoewixSectionHeader(title = "Catatan Hari Ini", dotColor = c.cerulean)
                LoewixCard(padding = 16.dp) {
                    Column(verticalArrangement = Arrangement.spacedBy(0.dp)) {
                        ConnectedTimelineRow(
                            title = "Absen Masuk",
                            punch = statusData?.today?.masuk,
                            accent = c.cerulean,
                            showBottomLine = true
                        )
                        ConnectedTimelineRow(
                            title = "Absen Pulang",
                            punch = statusData?.today?.pulang,
                            accent = c.emerald,
                            showBottomLine = false
                        )
                    }
                }
            }
        }
    }

    captureMode?.let { mode ->
        CameraSelfieOrFaceDialog(
            mode = mode,
            apiClient = authStore.api,
            authToken = token,
            onDismiss = { captureMode = null },
            onSelfieCaptured = { bytes, livenessOk ->
                captureMode = null
                capturedLivenessPassed = livenessOk
                capturedBytes = bytes
            },
            onEnrollCaptured = { res ->
                captureMode = null
                uploadEnrollment(res)
            }
        )
    }

    if (capturedBytes != null) {
        val bytes = capturedBytes!!
        val bmp = remember(bytes) { BitmapFactory.decodeByteArray(bytes, 0, bytes.size) }
        val inRadius = (locState.distanceToOfficeMeters ?: 9999.0) <= radiusMeters
        ModalBottomSheet(
            onDismissRequest = { if (!isSubmitting) capturedBytes = null },
            containerColor = c.surface
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 20.dp)
                    .padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
                    Text(
                        text = if (pendingPunchType == "pulang") "Konfirmasi Absen Pulang" else "Konfirmasi Absen Masuk",
                        fontSize = 18.sp,
                        fontWeight = FontWeight.Bold,
                        color = c.ink
                    )
                    TextButton(enabled = !isSubmitting, onClick = {
                        capturedBytes = null
                        startPunch(pendingPunchType ?: "masuk")
                    }) {
                        Text("Ulang", fontWeight = FontWeight.Bold, color = c.cerulean)
                    }
                }

                if (bmp != null) {
                    Box(
                        modifier = Modifier.padding(top = 4.dp, bottom = if (capturedLivenessPassed) 10.dp else 2.dp),
                        contentAlignment = Alignment.BottomCenter
                    ) {
                        Image(
                            bitmap = bmp.asImageBitmap(),
                            contentDescription = "Preview Foto",
                            contentScale = ContentScale.Crop,
                            modifier = Modifier
                                .size(width = 204.dp, height = 264.dp)
                                .clip(RoundedCornerShape(24.dp))
                                .border(
                                    width = if (capturedLivenessPassed) 2.dp else 1.2.dp,
                                    color = if (capturedLivenessPassed) c.emerald.copy(alpha = 0.7f) else c.border,
                                    shape = RoundedCornerShape(24.dp)
                                )
                        )
                        if (capturedLivenessPassed) {
                            Surface(
                                modifier = Modifier.padding(bottom = 8.dp),
                                shape = CircleShape,
                                color = c.emerald
                            ) {
                                Row(
                                    modifier = Modifier.padding(horizontal = 12.dp, vertical = 5.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(5.dp)
                                ) {
                                    Icon(Icons.Rounded.VerifiedUser, null, tint = Color.White, modifier = Modifier.size(13.dp))
                                    Text("Liveness Terverifikasi", color = Color.White, fontSize = 11.5.sp, fontWeight = FontWeight.Bold)
                                }
                            }
                        }
                    }
                }

                LoewixCard(padding = 14.dp, backgroundColor = c.surfaceMuted) {
                    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        ConfirmRow("Jenis Presensi", if (pendingPunchType == "pulang") "Absen Pulang" else "Absen Masuk", c.ink)
                        HorizontalDivider(color = c.border)
                        ConfirmRow("Lokasi", locState.addressText, c.ink)
                        HorizontalDivider(color = c.border)
                        val distLabel = FormatHelper.formatDistance(locState.distanceToOfficeMeters)
                        ConfirmRow(
                            "Status Radius",
                            if (inRadius) "Otomatis Terverifikasi (${distLabel ?: "-"})" else "Perlu Verifikasi Admin (${distLabel ?: "-"})",
                            if (inRadius) c.emerald else c.warning
                        )
                        if (capturedLivenessPassed || statusData?.faceVerification?.isApproved == true) {
                            HorizontalDivider(color = c.border)
                            ConfirmRow(
                                "Verifikasi Wajah",
                                if (capturedLivenessPassed) "Liveness Wajah Lolos" else "Terdaftar",
                                c.emerald
                            )
                        }
                    }
                }

                LoewixPrimaryButton(
                    text = if (isSubmitting) "Mengirim Presensi..." else "Kirim Presensi Sekarang",
                    onClick = { submitAttendance() },
                    enabled = !isSubmitting,
                    isEmerald = pendingPunchType == "pulang",
                    icon = Icons.Rounded.CheckCircle
                )
            }
        }
    }
}

@Composable
private fun LiveWibClockText(color: Color) {
    var clockText by remember { mutableStateOf(FormatHelper.nowClockWib()) }
    LaunchedEffect(Unit) {
        while (true) {
            clockText = FormatHelper.nowClockWib()
            delay(1000L)
        }
    }
    Text(clockText, fontSize = 38.sp, fontWeight = FontWeight.Bold, letterSpacing = (-1).sp, color = color)
}

@SuppressLint("SetJavaScriptEnabled")
@Composable
private fun GeofenceStreetMapHeroCard(
    locState: LocationUiState,
    officeLat: Double,
    officeLon: Double,
    radiusMeters: Double,
    isPaused: Boolean,
    isFollowingUser: Boolean,
    focusMode: String,
    focusTrigger: Int,
    onFocusOffice: () -> Unit,
    onFocusUser: () -> Unit,
    onRefreshGps: () -> Unit
) {
    val c = DS.colors
    val dist = locState.distanceToOfficeMeters
    val isInRadius = dist != null && dist <= radiusMeters
    val statusColor = when {
        locState.errorMessage != null -> c.danger
        dist == null -> c.cerulean
        isInRadius -> c.emerald
        else -> c.warning
    }
    val statusLabel = when {
        locState.errorMessage != null -> "GPS Nonaktif"
        dist == null -> "Mencari GPS..."
        isInRadius -> "Dalam Radius"
        else -> "Di Luar Radius"
    }

    var webViewRef by remember { mutableStateOf<WebView?>(null) }
    var mapReady by remember { mutableStateOf(false) }

    LaunchedEffect(webViewRef, isPaused) {
        val wv = webViewRef ?: return@LaunchedEffect
        if (isPaused) wv.onPause() else wv.onResume()
    }

    LaunchedEffect(mapReady, locState.latitude, locState.longitude, officeLat, officeLon, radiusMeters, isInRadius, isFollowingUser, focusMode, focusTrigger) {
        val wv = webViewRef ?: return@LaunchedEffect
        if (!mapReady) return@LaunchedEffect
        val uLat = locState.latitude?.let { String.format(Locale.US, "%.7f", it) } ?: "null"
        val uLon = locState.longitude?.let { String.format(Locale.US, "%.7f", it) } ?: "null"
        val oLat = String.format(Locale.US, "%.7f", officeLat)
        val oLon = String.format(Locale.US, "%.7f", officeLon)
        val js = "if (window.updateMapState) window.updateMapState($oLat, $oLon, ${radiusMeters.toInt()}, $uLat, $uLon, $isInRadius, '$focusMode', $focusTrigger);"
        wv.evaluateJavascript(js, null)
    }

    Surface(
        modifier = Modifier
            .fillMaxWidth()
            .height(258.dp)
            .shadow(if (c.isDark) 0.dp else 10.dp, RoundedCornerShape(24.dp), ambientColor = Color(0xFF0B2B5C), spotColor = Color(0xFF0B2B5C)),
        shape = RoundedCornerShape(24.dp),
        color = if (c.isDark) Color(0xFF101929) else Color(0xFFEAF2FA),
        border = BorderStroke(0.9.dp, c.border)
    ) {
        Box(modifier = Modifier.fillMaxSize()) {
            val leafletHtml = remember(c.isDark) { buildLeafletMapHtml(c.isDark) }
            AndroidView(
                factory = { ctx ->
                    WebView(ctx).apply {
                        isFocusable = false
                        isFocusableInTouchMode = false
                        layoutParams = android.view.ViewGroup.LayoutParams(
                            android.view.ViewGroup.LayoutParams.MATCH_PARENT,
                            android.view.ViewGroup.LayoutParams.MATCH_PARENT
                        )
                        settings.javaScriptEnabled = true
                        settings.domStorageEnabled = true
                        settings.cacheMode = WebSettings.LOAD_DEFAULT
                        settings.mixedContentMode = WebSettings.MIXED_CONTENT_ALWAYS_ALLOW
                        settings.userAgentString = "Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Mobile Safari/537.36 AbsensiLoewix/1.0"
                        setBackgroundColor(if (c.isDark) 0xFF101929.toInt() else 0xFFEAF2FA.toInt())
                        webChromeClient = object : android.webkit.WebChromeClient() {
                            override fun onConsoleMessage(cm: android.webkit.ConsoleMessage): Boolean {
                                android.util.Log.d("GeofenceMapWV", "${cm.message()} (line ${cm.lineNumber()})")
                                return true
                            }
                        }
                        webViewClient = object : WebViewClient() {
                            override fun onPageFinished(view: WebView?, url: String?) {
                                mapReady = true
                            }
                        }
                        loadDataWithBaseURL("https://localhost/", leafletHtml, "text/html", "UTF-8", null)
                        webViewRef = this
                    }
                },
                modifier = Modifier.fillMaxSize()
            )

            // Top & bottom subtle gradient scrims matching iOS MKMapView overlay
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(64.dp)
                    .align(Alignment.TopCenter)
                    .background(Brush.verticalGradient(listOf(Color.Black.copy(alpha = 0.14f), Color.Transparent)))
            )
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(68.dp)
                    .align(Alignment.BottomCenter)
                    .background(Brush.verticalGradient(listOf(Color.Transparent, Color.Black.copy(alpha = 0.18f))))
            )

            // Floating HUD Overlay (matching iOS Apple Maps HUD)
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(12.dp),
                verticalArrangement = Arrangement.SpaceBetween
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Surface(shape = CircleShape, color = c.surface.copy(alpha = 0.94f), border = BorderStroke(0.8.dp, Color.White.copy(alpha = 0.7f)), shadowElevation = 4.dp) {
                        Row(
                            modifier = Modifier.padding(horizontal = 11.dp, vertical = 6.5.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(9.dp)
                                    .clip(CircleShape)
                                    .background(statusColor)
                                    .border(2.dp, statusColor.copy(alpha = 0.30f), CircleShape)
                            )
                            Text(statusLabel, fontSize = 12.sp, fontWeight = FontWeight.Bold, color = c.ink)
                            FormatHelper.formatDistance(dist)?.let { dStr ->
                                Text("· $dStr", fontSize = 11.5.sp, fontWeight = FontWeight.Bold, color = statusColor)
                            }
                        }
                    }

                    Surface(shape = CircleShape, color = c.surface.copy(alpha = 0.94f), border = BorderStroke(0.8.dp, Color.White.copy(alpha = 0.7f)), shadowElevation = 4.dp) {
                        Row(
                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.5.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(4.dp)
                        ) {
                            Icon(Icons.Rounded.Radar, contentDescription = null, tint = c.cerulean, modifier = Modifier.size(13.dp))
                            Text("${radiusMeters.toInt()} m", fontSize = 11.5.sp, fontWeight = FontWeight.Bold, color = c.ink)
                        }
                    }
                }

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.Bottom,
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Surface(
                        modifier = Modifier.weight(1f),
                        shape = RoundedCornerShape(13.dp),
                        color = c.surface.copy(alpha = 0.94f),
                        border = BorderStroke(0.8.dp, Color.White.copy(alpha = 0.7f)),
                        shadowElevation = 4.dp
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 11.dp, vertical = 8.5.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            Icon(Icons.Rounded.LocationOn, contentDescription = null, tint = statusColor, modifier = Modifier.size(16.dp))
                            Text(
                                text = locState.errorMessage ?: locState.addressText,
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = c.ink,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                        }
                    }

                    // 3 Floating Map Focus Controls matching iOS [Building | User | Refresh]
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        MapHudButton(
                            icon = Icons.Rounded.Apartment,
                            isActive = !isFollowingUser && focusMode == "office",
                            activeColor = c.cerulean,
                            tint = if (!isFollowingUser && focusMode == "office") Color.White else c.cerulean,
                            contentDesc = "Fokus Kantor",
                            onClick = onFocusOffice
                        )
                        MapHudButton(
                            icon = Icons.Rounded.MyLocation,
                            isActive = isFollowingUser,
                            activeColor = c.emerald,
                            tint = if (isFollowingUser) Color.White else c.emerald,
                            contentDesc = "Posisi Saya",
                            onClick = onFocusUser
                        )
                        Surface(
                            modifier = Modifier
                                .size(34.dp)
                                .clip(CircleShape)
                                .clickable { onRefreshGps() },
                            shape = CircleShape,
                            color = c.surface.copy(alpha = 0.94f),
                            border = BorderStroke(0.8.dp, Color.White.copy(alpha = 0.7f)),
                            shadowElevation = 4.dp
                        ) {
                            Box(contentAlignment = Alignment.Center) {
                                if (locState.isLocating) {
                                    CircularProgressIndicator(strokeWidth = 2.dp, modifier = Modifier.size(15.dp))
                                } else {
                                    Icon(Icons.Rounded.Refresh, contentDescription = "Perbarui GPS", tint = c.ink, modifier = Modifier.size(16.dp))
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun MapHudButton(
    icon: ImageVector,
    isActive: Boolean,
    activeColor: Color,
    tint: Color,
    contentDesc: String,
    onClick: () -> Unit
) {
    val c = DS.colors
    Surface(
        modifier = Modifier
            .size(34.dp)
            .clip(CircleShape)
            .clickable { onClick() },
        shape = CircleShape,
        color = if (isActive) activeColor else c.surface.copy(alpha = 0.94f),
        border = BorderStroke(0.8.dp, Color.White.copy(alpha = 0.75f)),
        shadowElevation = 4.dp
    ) {
        Box(contentAlignment = Alignment.Center) {
            Icon(icon, contentDescription = contentDesc, tint = tint, modifier = Modifier.size(16.dp))
        }
    }
}

private fun buildLeafletMapHtml(isDark: Boolean): String {
    val bgHex = if (isDark) "#101929" else "#EAF2FA"
    val primaryTmpl = "https://tile.openstreetmap.org/{z}/{x}/{y}.png"
    val fallbackTmpl = "https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}"
    return """
<!DOCTYPE html>
<html>
<head>
<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
<style>
  html, body { margin: 0; padding: 0; width: 100%; height: 100%; min-height: 258px; overflow: hidden; background: $bgHex; touch-action: none; user-select: none; }
  #viewport { position: relative; width: 100%; height: 100%; min-height: 258px; overflow: hidden; }
  #world { position: absolute; left: 0; top: 0; width: 100%; height: 100%; }
  .tile { position: absolute; width: 256px; height: 256px; pointer-events: none; transition: opacity .18s ease-out; ${if (isDark) "filter: invert(92%) hue-rotate(180deg) brightness(94%) contrast(94%);" else "filter: saturate(0.88) brightness(1.02);"} }
  .grid-fallback { position: absolute; inset: 0; background-image: linear-gradient(to right, rgba(24,130,245,0.06) 1px, transparent 1px), linear-gradient(to bottom, rgba(24,130,245,0.06) 1px, transparent 1px); background-size: 40px 40px; }
  .ring { position: absolute; border-radius: 50%; border: 2px dashed #1882F5; background: rgba(24,130,245,0.13); pointer-events: none; transform: translate(-50%, -50%); box-sizing: border-box; transition: border-color .2s, background-color .2s; }
  .ring.in { border-color: #0FB87E; background: rgba(15,184,126,0.14); }
  .office-pin { position: absolute; width: 32px; height: 32px; border-radius: 50%; background: #1882F5; border: 3px solid #fff; box-shadow: 0 3px 10px rgba(24,130,245,0.45); display: flex; align-items: center; justify-content: center; color: #fff; font-family: system-ui, sans-serif; font-weight: 800; font-size: 13px; transform: translate(-50%, -50%); pointer-events: none; z-index: 5; }
  .user-wrap { position: absolute; width: 32px; height: 32px; transform: translate(-50%, -50%); pointer-events: none; z-index: 6; }
  .user-tag { position: absolute; left: 50%; top: -18px; transform: translateX(-50%); background: rgba(15,23,42,0.82); color: #fff; font-family: system-ui, sans-serif; font-size: 9px; font-weight: 700; padding: 1.5px 5px; border-radius: 6px; white-space: nowrap; }
  .user-pulse { position: absolute; inset: -6px; border-radius: 50%; background: rgba(24,130,245,0.28); animation: pulse 1.6s infinite; }
  .user-pulse.in { background: rgba(15,184,126,0.34); }
  .user-pulse.out { background: rgba(245,158,11,0.34); }
  .user-dot { position: absolute; inset: 3px; border-radius: 50%; background: #1882F5; border: 2.5px solid #fff; box-shadow: 0 2px 6px rgba(0,0,0,0.35); display: flex; align-items: center; justify-content: center; }
  .user-dot.in { background: #0FB87E; }
  .user-dot.out { background: #F59E0B; }
  #guideSvg { position: absolute; inset: 0; width: 100%; height: 100%; pointer-events: none; z-index: 4; }
  @keyframes pulse { 0% { transform: scale(0.75); opacity: 0.9; } 100% { transform: scale(1.75); opacity: 0; } }
</style>
</head>
<body>
<div id="viewport">
  <div class="grid-fallback"></div>
  <div id="tiles"></div>
  <svg id="guideSvg"><line id="guideLine" x1="0" y1="0" x2="0" y2="0" stroke="#1882F5" stroke-width="2.2" stroke-dasharray="5,5" style="display:none"/></svg>
  <div id="ring" class="ring"></div>
  <div id="office" class="office-pin">L</div>
  <div id="user" class="user-wrap" style="display:none"><div class="user-tag">Anda</div><div id="userPulse" class="user-pulse"></div><div id="userDot" class="user-dot"><svg width="13" height="13" viewBox="0 0 24 24" fill="#fff"><circle cx="12" cy="5" r="2.2"/><path d="M13.5 8.5h-3L8 13l1.8 1 1.4-2.3V21h2v-5h1.6v5h2V11.2L15.2 14l1.8-1z"/></svg></div></div>
</div>
<script>
  const Z = 16;
  const subs = ['a', 'b', 'c', 'd'];
  let state = { oLat: -6.1301898, oLon: 106.7514209, radiusM: 150, uLat: null, uLon: null, inRadius: false, focusMode: 'user', trigger: -1 };
  let centerLat = state.oLat, centerLon = state.oLon;
  let lastTrigger = -1, initialized = false;
  let tileCache = new Map();

  function lon2px(lon, z) { return (lon + 180) / 360 * Math.pow(2, z) * 256; }
  function lat2px(lat, z) {
    const r = lat * Math.PI / 180;
    return (1 - Math.log(Math.tan(r) + 1 / Math.cos(r)) / Math.PI) / 2 * Math.pow(2, z) * 256;
  }
  function tileUrl(x, y, z, useFallback) {
    const n = Math.pow(2, z);
    const tx = ((x % n) + n) % n;
    if (useFallback) return '$fallbackTmpl'.replace('{z}', z).replace('{x}', tx).replace('{y}', y);
    const s = subs[Math.abs(x + y) % subs.length];
    return '$primaryTmpl'.replace('{s}', s).replace('{z}', z).replace('{x}', tx).replace('{y}', y);
  }

  function render() {
    const vp = document.getElementById('viewport');
    const w = vp.clientWidth || 360, h = vp.clientHeight || 258;
    const cx = lon2px(centerLon, Z), cy = lat2px(centerLat, Z);
    const leftPx = cx - w / 2, topPx = cy - h / 2;

    const minTx = Math.floor(leftPx / 256), maxTx = Math.floor((leftPx + w) / 256);
    const minTy = Math.floor(topPx / 256), maxTy = Math.floor((topPx + h) / 256);
    const tilesEl = document.getElementById('tiles');
    const needed = new Set();

    for (let tx = minTx; tx <= maxTx; tx++) {
      for (let ty = minTy; ty <= maxTy; ty++) {
        const key = Z + '/' + tx + '/' + ty;
        needed.add(key);
        let img = tileCache.get(key);
        if (!img) {
          img = document.createElement('img');
          img.className = 'tile';
          img.style.opacity = '0';
          img.dataset.fallback = '0';
          img.onload = () => { img.style.opacity = '1'; };
          img.onerror = () => {
            if (img.dataset.fallback === '0') {
              img.dataset.fallback = '1';
              img.src = tileUrl(tx, ty, Z, true);
            }
          };
          img.src = tileUrl(tx, ty, Z, false);
          tileCache.set(key, img);
          tilesEl.appendChild(img);
        }
        img.style.left = Math.round(tx * 256 - leftPx) + 'px';
        img.style.top = Math.round(ty * 256 - topPx) + 'px';
      }
    }
    for (const [k, el] of tileCache.entries()) {
      if (!needed.has(k)) { el.remove(); tileCache.delete(k); }
    }

    const ox = lon2px(state.oLon, Z) - leftPx, oy = lat2px(state.oLat, Z) - topPx;
    const officeEl = document.getElementById('office');
    officeEl.style.left = ox + 'px'; officeEl.style.top = oy + 'px';

    const mpp = 156543.03392 * Math.cos(state.oLat * Math.PI / 180) / Math.pow(2, Z);
    const rPx = Math.max(18, state.radiusM / mpp);
    const ringEl = document.getElementById('ring');
    ringEl.style.left = ox + 'px'; ringEl.style.top = oy + 'px';
    ringEl.style.width = (rPx * 2) + 'px'; ringEl.style.height = (rPx * 2) + 'px';
    ringEl.className = state.inRadius ? 'ring in' : 'ring';

    const userEl = document.getElementById('user');
    const guideEl = document.getElementById('guideLine');
    if (state.uLat !== null && state.uLon !== null) {
      const ux = lon2px(state.uLon, Z) - leftPx, uy = lat2px(state.uLat, Z) - topPx;
      userEl.style.display = 'block';
      userEl.style.left = ux + 'px';
      userEl.style.top = uy + 'px';
      const cls = state.inRadius ? 'in' : 'out';
      document.getElementById('userPulse').className = 'user-pulse ' + cls;
      document.getElementById('userDot').className = 'user-dot ' + cls;
      if (!state.inRadius) {
        guideEl.style.display = 'block';
        guideEl.setAttribute('x1', ux); guideEl.setAttribute('y1', uy);
        guideEl.setAttribute('x2', ox); guideEl.setAttribute('y2', oy);
      } else {
        guideEl.style.display = 'none';
      }
    } else {
      userEl.style.display = 'none';
      guideEl.style.display = 'none';
    }
  }

  // Smooth touch drag panning
  let dragStart = null;
  document.getElementById('viewport').addEventListener('pointerdown', (e) => {
    dragStart = { x: e.clientX, y: e.clientY, cLat: centerLat, cLon: centerLon };
  });
  window.addEventListener('pointermove', (e) => {
    if (!dragStart) return;
    const dx = e.clientX - dragStart.x, dy = e.clientY - dragStart.y;
    const baseX = lon2px(dragStart.cLon, Z) - dx;
    const baseY = lat2px(dragStart.cLat, Z) - dy;
    centerLon = baseX / (Math.pow(2, Z) * 256) * 360 - 180;
    const n = Math.PI - 2 * Math.PI * baseY / (Math.pow(2, Z) * 256);
    centerLat = 180 / Math.PI * Math.atan(0.5 * (Math.exp(n) - Math.exp(-n)));
    render();
  });
  window.addEventListener('pointerup', () => { dragStart = null; });

  window.updateMapState = function(oLat, oLon, radiusM, uLat, uLon, inRadius, focusMode, trigger) {
    state = { oLat, oLon, radiusM, uLat, uLon, inRadius, focusMode, trigger };
    if (!initialized || trigger !== lastTrigger || focusMode === 'user') {
      lastTrigger = trigger;
      initialized = true;
      if (focusMode === 'user' && uLat !== null && uLon !== null) {
        centerLat = uLat; centerLon = uLon;
      } else {
        centerLat = oLat; centerLon = oLon;
      }
    }
    render();
  };
  window.addEventListener('resize', render);
  render();
</script>
</body>
</html>
""".trimIndent()
}

@Composable
private fun ConfirmRow(label: String, value: String, valueColor: Color) {
    val c = DS.colors
    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.Top) {
        Text(label, fontSize = 12.sp, color = c.inkSecondary, modifier = Modifier.width(100.dp))
        Text(value, fontSize = 12.5.sp, fontWeight = FontWeight.SemiBold, color = valueColor, textAlign = TextAlign.End, modifier = Modifier.weight(1f))
    }
}

@Composable
private fun FaceVerificationBannerCard(
    info: FaceVerificationInfo,
    isBusy: Boolean,
    onEnrollClick: () -> Unit,
    onRefreshClick: () -> Unit
) {
    val c = DS.colors
    val statusColor = when {
        info.isApproved -> c.emerald
        info.isPending -> c.warning
        info.isRejected -> c.danger
        else -> c.cerulean
    }
    val cardTitle = when {
        info.isApproved -> "Wajah Terverifikasi"
        info.isPending -> "Menunggu Persetujuan HR"
        info.isRejected -> "Verifikasi Wajah Ditolak"
        else -> "Daftarkan Wajah"
    }
    LoewixCard(padding = 14.dp) {
        Column(verticalArrangement = Arrangement.spacedBy(11.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Box(
                    modifier = Modifier
                        .size(40.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(statusColor.copy(alpha = 0.14f)),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(
                        imageVector = if (info.isApproved) Icons.Rounded.VerifiedUser else Icons.Rounded.Face,
                        contentDescription = null,
                        tint = statusColor,
                        modifier = Modifier.size(21.dp)
                    )
                }
                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text(cardTitle, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = c.ink)
                        Surface(shape = CircleShape, color = if (info.isStrict) c.ceruleanTint else c.warningTint) {
                            Text(
                                text = if (info.isStrict) "WAJIB" else "UJI COBA",
                                fontSize = 9.sp,
                                fontWeight = FontWeight.ExtraBold,
                                color = if (info.isStrict) c.cerulean else c.warning,
                                modifier = Modifier.padding(horizontal = 6.dp, vertical = 2.dp)
                            )
                        }
                    }
                    Text(
                        text = info.notice ?: when {
                            info.isApproved -> "Wajah terkunci & aktif untuk presensi."
                            info.isPending -> "Pendaftaran wajah sedang ditinjau oleh HR/Admin."
                            info.isRejected -> info.rejectReason?.takeIf { it.isNotBlank() } ?: "Ditolak — silakan daftar ulang wajah."
                            else -> "Daftarkan wajah untuk verifikasi presensi."
                        },
                        fontSize = 12.sp,
                        color = c.inkSecondary
                    )
                }
            }

            if (info.isPending) {
                Surface(shape = RoundedCornerShape(12.dp), color = c.warningTint.copy(alpha = 0.55f)) {
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(10.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        FaceThumbnail(urlString = info.photoFront, size = 44.dp, cornerRadius = 10.dp)
                        Column(modifier = Modifier.weight(1f)) {
                            Text("Foto Wajah Terkirim", fontSize = 12.5.sp, fontWeight = FontWeight.Bold, color = c.ink)
                            Text("Ketuk muat ulang untuk cek status", fontSize = 11.sp, color = c.inkSecondary)
                        }
                        IconButton(onClick = onRefreshClick, modifier = Modifier.size(34.dp)) {
                            Icon(Icons.Rounded.Refresh, contentDescription = "Muat ulang", tint = c.warning, modifier = Modifier.size(18.dp))
                        }
                    }
                }
            }

            if (info.mustEnroll) {
                Surface(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(42.dp)
                        .clip(CircleShape)
                        .clickable(enabled = !isBusy) { onEnrollClick() },
                    shape = CircleShape,
                    color = Color.Transparent
                ) {
                    Box(
                        modifier = Modifier
                            .fillMaxSize()
                            .background(Brush.horizontalGradient(listOf(Color(0xFF35A7FF), Color(0xFF1882F5)))),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(
                            text = if (isBusy) "Mengunggah Wajah..." else "Daftarkan Wajah Sekarang",
                            fontSize = 13.5.sp,
                            fontWeight = FontWeight.Bold,
                            color = Color.White
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun ConnectedTimelineRow(
    title: String,
    punch: AttendancePunch?,
    accent: Color,
    showBottomLine: Boolean
) {
    val c = DS.colors
    Row(verticalAlignment = Alignment.Top, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        // Vertical timeline dot + rail matching iOS AttendanceView
        Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.width(18.dp)) {
            Spacer(Modifier.height(16.dp))
            Box(
                modifier = Modifier
                    .size(11.dp)
                    .clip(CircleShape)
                    .background(if (punch != null) accent else c.surfaceMuted)
                    .border(2.5.dp, if (punch != null) accent.copy(alpha = 0.28f) else c.border, CircleShape)
            )
            if (showBottomLine) {
                Spacer(Modifier.height(5.dp))
                Box(
                    modifier = Modifier
                        .width(1.5.dp)
                        .height(48.dp)
                        .background(c.border)
                )
            }
        }

        if (punch != null) {
            FaceThumbnail(urlString = punch.photoUrl, size = 50.dp, cornerRadius = 12.dp)
        } else {
            Box(
                modifier = Modifier
                    .size(50.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(c.surfaceMuted),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Rounded.Schedule, contentDescription = null, tint = c.inkTertiary)
            }
        }

        Column(
            modifier = Modifier
                .weight(1f)
                .padding(bottom = if (showBottomLine) 16.dp else 2.dp),
            verticalArrangement = Arrangement.spacedBy(3.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(title, fontSize = 14.5.sp, fontWeight = FontWeight.Bold, color = c.ink)
                Spacer(Modifier.weight(1f))
                if (punch != null) VerificationBadge(punch.verif)
            }
            if (punch != null) {
                Text("${punch.jam} WIB", fontSize = 15.sp, fontWeight = FontWeight.Bold, color = accent)
                Text(punch.lokasiAbsen, fontSize = 12.sp, color = c.inkSecondary, maxLines = 2, overflow = TextOverflow.Ellipsis)
            } else {
                Text("Belum melakukan presensi", fontSize = 13.sp, color = c.inkTertiary)
            }
        }
    }
}
