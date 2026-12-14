package com.gravittitech.absensiloewix.ui.screens

import android.Manifest
import android.content.pm.PackageManager
import android.graphics.BitmapFactory
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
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
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Schedule
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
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
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.sin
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

    var clockText by remember { mutableStateOf(FormatHelper.nowClockWib()) }
    var dateText by remember { mutableStateOf(FormatHelper.nowDateLabelWib()) }

    var pendingPunchType by remember { mutableStateOf<String?>(null) }
    var captureMode by remember { mutableStateOf<CameraCaptureMode?>(null) }
    var capturedBytes by remember { mutableStateOf<ByteArray?>(null) }
    var capturedLivenessPassed by remember { mutableStateOf(false) }
    var noticeText by remember { mutableStateOf<String?>(null) }
    var noticeTone by remember { mutableStateOf(NoticeTone.INFO) }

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
        while (true) {
            clockText = FormatHelper.nowClockWib()
            dateText = FormatHelper.nowDateLabelWib()
            delay(1000L)
        }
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
                .padding(horizontal = 18.dp, vertical = 12.dp),
            verticalArrangement = Arrangement.spacedBy(15.dp)
        ) {
            Text("Presensi", fontSize = 28.sp, fontWeight = FontWeight.Bold, color = c.ink)

            GeofenceRadarHeroCard(
                locState = locState,
                officeLat = officeLat,
                officeLon = officeLon,
                radiusMeters = radiusMeters,
                onRefreshGps = { locationTracker.refreshOnce() }
            )

            // Compact WIB Digital Clock + Shift Bar
            LoewixCard(padding = 16.dp) {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                                Box(Modifier.size(6.dp).clip(CircleShape).background(c.emerald))
                                Text("WAKTU SERVER WIB", fontSize = 10.sp, fontWeight = FontWeight.Bold, letterSpacing = 1.1.sp, color = c.inkSecondary)
                            }
                            Text(clockText, fontSize = 31.sp, fontWeight = FontWeight.Bold, color = c.ink)
                        }
                        Column(horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(5.dp)) {
                            Surface(shape = CircleShape, color = c.ceruleanTint) {
                                Text(
                                    text = statusData?.shift?.name ?: "Memuat",
                                    fontSize = 11.5.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = c.cerulean,
                                    modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp)
                                )
                            }
                            Text(dateText, fontSize = 11.5.sp, color = c.inkSecondary)
                        }
                    }

                    ShiftTimelineBar(
                        schedule = statusData?.shift?.schedule ?: "09.00 - 18.00",
                        masukJam = statusData?.today?.masuk?.jam,
                        pulangJam = statusData?.today?.pulang?.jam
                    )
                }
            }

            if (noticeText != null) {
                InlineNotice(text = noticeText!!, tone = noticeTone)
            }

            statusData?.faceVerification?.takeIf { it.isActive }?.let { fv ->
                FaceVerificationBannerCard(
                    info = fv,
                    isBusy = isEnrollingFace,
                    onEnrollClick = { captureMode = CameraCaptureMode.EnrollFace }
                )
            }

            // Primary Punch CTA
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                val lockCheckIn = !hasMasuk && statusData?.shift?.isPastCheckInLock == true
                val lockCheckOut = hasMasuk && !hasPulang && statusData?.shift?.isBeforeCheckOut == true

                when {
                    !hasMasuk -> {
                        if (lockCheckIn) {
                            Surface(shape = RoundedCornerShape(14.dp), color = c.dangerTint, border = BorderStroke(0.8.dp, c.danger.copy(alpha = 0.25f))) {
                                Row(
                                    modifier = Modifier.fillMaxWidth().padding(14.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                                ) {
                                    Icon(Icons.Rounded.Lock, contentDescription = null, tint = c.danger)
                                    Column {
                                        Text("Presensi Masuk Terkunci", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = c.danger)
                                        Text(
                                            "Batas absen masuk (${statusData?.shift?.checkInLimit ?: "10:00"} WIB) telah lewat.",
                                            fontSize = 12.sp,
                                            color = c.inkSecondary
                                        )
                                    }
                                }
                            }
                        } else {
                            LoewixPrimaryButton(
                                text = "Absen Masuk (Check-In)",
                                onClick = { startPunch("masuk") },
                                icon = Icons.Rounded.CameraAlt
                            )
                        }
                    }
                    !hasPulang -> {
                        if (lockCheckOut) {
                            InlineNotice(
                                text = "Absen pulang dibuka mulai pukul ${statusData?.shift?.minCheckOutTime ?: "12:00"} WIB.",
                                tone = NoticeTone.INFO
                            )
                        } else {
                            LoewixPrimaryButton(
                                text = "Absen Pulang (Check-Out)",
                                onClick = { startPunch("pulang") },
                                isEmerald = true,
                                icon = Icons.Rounded.CameraAlt
                            )
                        }
                    }
                    else -> {
                        InlineNotice(text = "Presensi Masuk dan Pulang hari ini sudah lengkap.", tone = NoticeTone.SUCCESS)
                    }
                }
            }

            // Today Timeline Log Card
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                LoewixSectionHeader(title = "Catatan Hari Ini", dotColor = c.cerulean)
                LoewixCard(padding = 16.dp) {
                    Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
                        TodayPunchRow("Absen Masuk", statusData?.today?.masuk, activeColor = c.cerulean)
                        HorizontalDivider(color = c.border)
                        TodayPunchRow("Absen Pulang", statusData?.today?.pulang, activeColor = c.emerald)
                    }
                }
            }

            Spacer(Modifier.height(14.dp))
        }
    }

    captureMode?.let { mode ->
        CameraSelfieOrFaceDialog(
            mode = mode,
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
        ModalBottomSheet(
            onDismissRequest = { if (!isSubmitting) capturedBytes = null },
            containerColor = c.surface
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp)
                    .padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                Text(
                    text = if (pendingPunchType == "pulang") "Konfirmasi Absen Pulang" else "Konfirmasi Absen Masuk",
                    fontSize = 18.sp,
                    fontWeight = FontWeight.Bold,
                    color = c.ink
                )

                if (bmp != null) {
                    Image(
                        bitmap = bmp.asImageBitmap(),
                        contentDescription = "Preview Foto",
                        contentScale = ContentScale.Crop,
                        modifier = Modifier
                            .size(164.dp)
                            .clip(RoundedCornerShape(22.dp))
                            .border(2.dp, c.cerulean.copy(alpha = 0.4f), RoundedCornerShape(22.dp))
                    )
                }

                if (capturedLivenessPassed) {
                    StatusPill("Liveness Wajah Lolos", c.emerald, c.emeraldTint)
                }

                LoewixCard(padding = 14.dp, backgroundColor = c.surfaceMuted) {
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text(locState.addressText, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = c.ink)
                        val distLabel = FormatHelper.formatDistance(locState.distanceToOfficeMeters)
                        val inRadius = (locState.distanceToOfficeMeters ?: 9999.0) <= radiusMeters
                        Text(
                            text = if (distLabel != null) {
                                "${if (inRadius) "Di dalam" else "Di luar"} radius kantor · $distLabel"
                            } else "Mengukur jarak ke kantor...",
                            fontSize = 12.sp,
                            color = if (inRadius) c.emerald else c.warning
                        )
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
private fun GeofenceRadarHeroCard(
    locState: LocationUiState,
    officeLat: Double,
    officeLon: Double,
    radiusMeters: Double,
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

    val pulseTransition = rememberInfiniteTransition(label = "gpsPulse")
    val pulseScale by pulseTransition.animateFloat(
        initialValue = 0.7f,
        targetValue = 1.65f,
        animationSpec = infiniteRepeatable(tween(1500), RepeatMode.Restart),
        label = "pulse"
    )

    Surface(
        modifier = Modifier
            .fillMaxWidth()
            .height(225.dp),
        shape = RoundedCornerShape(22.dp),
        color = if (c.isDark) Color(0xFF101929) else Color(0xFFEBF3FC),
        border = BorderStroke(0.9.dp, c.border)
    ) {
        Box(modifier = Modifier.fillMaxSize()) {
            // Architectural Radar Map Canvas
            Canvas(modifier = Modifier.fillMaxSize()) {
                val center = Offset(size.width * 0.5f, size.height * 0.52f)
                val gridColor = (if (c.isDark) Color.White else Color(0xFF1882F5)).copy(alpha = 0.08f)
                val step = 28.dp.toPx()
                var x = step
                while (x < size.width) {
                    drawLine(gridColor, Offset(x, 0f), Offset(x, size.height), 1f)
                    x += step
                }
                var y = step
                while (y < size.height) {
                    drawLine(gridColor, Offset(0f, y), Offset(size.width, y), 1f)
                    y += step
                }

                // 150m Geofence Zone Circle
                val ringRadius = 64.dp.toPx()
                drawCircle(
                    color = (if (isInRadius) c.emerald else c.cerulean).copy(alpha = 0.14f),
                    radius = ringRadius,
                    center = center
                )
                drawCircle(
                    color = (if (isInRadius) c.emerald else c.cerulean).copy(alpha = 0.72f),
                    radius = ringRadius,
                    center = center,
                    style = Stroke(width = 2.dp.toPx(), pathEffect = PathEffect.dashPathEffect(floatArrayOf(12f, 8f)))
                )

                // User live pin relative to office
                val uLat = locState.latitude
                val uLon = locState.longitude
                if (uLat != null && uLon != null && dist != null) {
                    val dLat = uLat - officeLat
                    val dLon = uLon - officeLon
                    val angle = atan2(-dLat, dLon).toFloat()
                    val normDist = (dist / radiusMeters).toFloat().coerceIn(0f, 1.45f)
                    val pxOffset = normDist * ringRadius
                    val userPt = Offset(center.x + cos(angle) * pxOffset, center.y + sin(angle) * pxOffset)

                    drawCircle(color = statusColor.copy(alpha = 0.22f), radius = 14.dp.toPx() * pulseScale, center = userPt)
                    drawCircle(color = Color.White, radius = 9.dp.toPx(), center = userPt)
                    drawCircle(color = statusColor, radius = 6.5.dp.toPx(), center = userPt)
                }
            }

            // Center Office Pin Badge
            Box(
                modifier = Modifier
                    .align(Alignment.Center)
                    .size(34.dp)
                    .clip(CircleShape)
                    .background(Color.White)
                    .border(2.dp, c.cerulean, CircleShape),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Rounded.Apartment, contentDescription = "Kantor", tint = c.cerulean, modifier = Modifier.size(18.dp))
            }

            // Floating HUD Overlay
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
                    Surface(shape = CircleShape, color = c.surface.copy(alpha = 0.94f), border = BorderStroke(0.8.dp, c.border)) {
                        Row(
                            modifier = Modifier.padding(horizontal = 11.dp, vertical = 6.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            Box(Modifier.size(8.dp).clip(CircleShape).background(statusColor))
                            Text(statusLabel, fontSize = 12.sp, fontWeight = FontWeight.Bold, color = c.ink)
                            FormatHelper.formatDistance(dist)?.let { dStr ->
                                Text("· $dStr", fontSize = 11.5.sp, fontWeight = FontWeight.Bold, color = statusColor)
                            }
                        }
                    }

                    Surface(shape = CircleShape, color = c.surface.copy(alpha = 0.94f), border = BorderStroke(0.8.dp, c.border)) {
                        Text(
                            text = "Radius ${radiusMeters.toInt()} m",
                            fontSize = 11.5.sp,
                            fontWeight = FontWeight.Bold,
                            color = c.cerulean,
                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp)
                        )
                    }
                }

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Surface(
                        modifier = Modifier.weight(1f),
                        shape = RoundedCornerShape(13.dp),
                        color = c.surface.copy(alpha = 0.94f),
                        border = BorderStroke(0.8.dp, c.border)
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 8.dp),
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

                    Surface(
                        modifier = Modifier
                            .size(36.dp)
                            .clip(CircleShape)
                            .clickable { onRefreshGps() },
                        shape = CircleShape,
                        color = c.surface.copy(alpha = 0.94f),
                        border = BorderStroke(0.8.dp, c.border)
                    ) {
                        Box(contentAlignment = Alignment.Center) {
                            if (locState.isLocating) {
                                CircularProgressIndicator(strokeWidth = 2.dp, modifier = Modifier.size(16.dp))
                            } else {
                                Icon(Icons.Rounded.MyLocation, contentDescription = "Refresh GPS", tint = c.cerulean, modifier = Modifier.size(18.dp))
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun FaceVerificationBannerCard(
    info: FaceVerificationInfo,
    isBusy: Boolean,
    onEnrollClick: () -> Unit
) {
    val c = DS.colors
    val statusColor = when {
        info.isApproved -> c.emerald
        info.isPending -> c.warning
        info.isRejected -> c.danger
        else -> c.cerulean
    }
    LoewixCard(padding = 14.dp) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp)
        ) {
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
                    Text("Verifikasi Wajah", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = c.ink)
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
                        info.isApproved -> "Wajah terkunci & aktif."
                        info.isPending -> "Menunggu persetujuan HR/Admin."
                        info.isRejected -> "Ditolak — daftar ulang wajah."
                        else -> "Daftarkan wajah untuk verifikasi presensi."
                    },
                    fontSize = 12.sp,
                    color = c.inkSecondary
                )
            }
            if (info.mustEnroll) {
                Surface(
                    modifier = Modifier
                        .clip(CircleShape)
                        .clickable(enabled = !isBusy) { onEnrollClick() },
                    shape = CircleShape,
                    color = c.cerulean
                ) {
                    Text(
                        text = if (isBusy) "..." else "Daftar",
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Bold,
                        color = Color.White,
                        modifier = Modifier.padding(horizontal = 12.dp, vertical = 7.dp)
                    )
                }
            }
        }
    }
}

@Composable
private fun TodayPunchRow(title: String, punch: AttendancePunch?, activeColor: Color) {
    val c = DS.colors
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        if (punch != null) {
            FaceThumbnail(urlString = punch.photoUrl, size = 48.dp, cornerRadius = 12.dp)
        } else {
            Box(
                modifier = Modifier
                    .size(48.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(c.surfaceMuted),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Rounded.Schedule, contentDescription = null, tint = c.inkTertiary)
            }
        }
        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(title, fontSize = 14.5.sp, fontWeight = FontWeight.Bold, color = c.ink)
                Spacer(Modifier.weight(1f))
                if (punch != null) VerificationBadge(punch.verif)
            }
            if (punch != null) {
                Text("${FormatHelper.shortTime(punch.jam)} WIB", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = activeColor)
                Text(punch.lokasiAbsen, fontSize = 12.sp, color = c.inkSecondary, maxLines = 2, overflow = TextOverflow.Ellipsis)
            } else {
                Text("Belum melakukan presensi", fontSize = 12.5.sp, color = c.inkTertiary)
            }
        }
    }
}
