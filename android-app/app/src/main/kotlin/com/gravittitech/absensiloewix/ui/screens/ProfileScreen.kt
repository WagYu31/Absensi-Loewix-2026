package com.gravittitech.absensiloewix.ui.screens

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
import androidx.compose.material.icons.automirrored.rounded.Logout
import androidx.compose.material.icons.rounded.Alarm
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.DarkMode
import androidx.compose.material.icons.rounded.Error
import androidx.compose.material.icons.rounded.Face
import androidx.compose.material.icons.rounded.Fingerprint
import androidx.compose.material.icons.rounded.LightMode
import androidx.compose.material.icons.rounded.SettingsBrightness
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material.icons.rounded.WifiOff
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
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
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.gravittitech.absensiloewix.R
import com.gravittitech.absensiloewix.core.AppThemeMode
import com.gravittitech.absensiloewix.core.FormatHelper
import com.gravittitech.absensiloewix.data.AuthStore
import com.gravittitech.absensiloewix.data.NetworkMonitor
import com.gravittitech.absensiloewix.models.Employee
import com.gravittitech.absensiloewix.models.FaceVerificationInfo
import com.gravittitech.absensiloewix.models.UpdateProfilePayload
import com.gravittitech.absensiloewix.ui.components.CameraCaptureMode
import com.gravittitech.absensiloewix.ui.components.CameraSelfieOrFaceDialog
import com.gravittitech.absensiloewix.ui.components.FaceEnrollResult
import com.gravittitech.absensiloewix.ui.theme.DS
import com.gravittitech.absensiloewix.ui.theme.EmployeeAvatar
import com.gravittitech.absensiloewix.ui.theme.InlineNotice
import com.gravittitech.absensiloewix.ui.theme.LoewixCard
import com.gravittitech.absensiloewix.ui.theme.LoewixPrimaryButton
import com.gravittitech.absensiloewix.ui.theme.LoewixSectionHeader
import com.gravittitech.absensiloewix.ui.theme.LoewixWordmark
import com.gravittitech.absensiloewix.ui.theme.NoticeTone
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ProfileScreen(
    authStore: AuthStore,
    networkMonitor: NetworkMonitor,
    onPreviewSplash: () -> Unit,
    onPreviewCheckoutMascot: () -> Unit
) {
    val c = DS.colors
    val scope = rememberCoroutineScope()
    val token by authStore.token.collectAsState()
    val employee by authStore.employee.collectAsState()
    val biometricEnabled by authStore.biometricEnabled.collectAsState()
    val themeMode by authStore.themeMode.collectAsState()

    var faceStatus by remember { mutableStateOf<FaceVerificationInfo?>(null) }
    var showFaceEnroll by remember { mutableStateOf(false) }
    var isEnrollingFace by remember { mutableStateOf(false) }
    var showEditSheet by remember { mutableStateOf(false) }
    var showLogoutDialog by remember { mutableStateOf(false) }
    var noticeText by remember { mutableStateOf<String?>(null) }
    var noticeTone by remember { mutableStateOf(NoticeTone.SUCCESS) }

    suspend fun refreshFaceStatus() {
        val tok = token ?: return
        runCatching { authStore.api.fetchFaceStatus(tok) }
            .onSuccess { faceStatus = it }
    }

    LaunchedEffect(token) {
        if (token != null) refreshFaceStatus()
    }

    fun uploadFace(res: FaceEnrollResult) {
        val tok = token ?: return
        scope.launch {
            isEnrollingFace = true
            try {
                val out = authStore.api.enrollFace(tok, res.frontBytes, res.leftBytes, res.rightBytes)
                faceStatus = out.data
                noticeTone = NoticeTone.SUCCESS
                noticeText = out.message.ifEmpty { "Wajah berhasil didaftarkan! Menunggu persetujuan HR." }
            } catch (err: Throwable) {
                noticeTone = NoticeTone.ERROR
                noticeText = err.message ?: "Gagal mendaftarkan wajah."
            } finally {
                isEnrollingFace = false
            }
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(c.canvas)
            .verticalScroll(rememberScrollState())
            .statusBarsPadding()
            .padding(start = 18.dp, end = 18.dp, top = 12.dp, bottom = 124.dp),
        verticalArrangement = Arrangement.spacedBy(18.dp)
    ) {
        Text("Profil", fontSize = 28.sp, fontWeight = FontWeight.Bold, color = c.ink)

        if (noticeText != null) {
            InlineNotice(text = noticeText!!, tone = noticeTone)
        }

        employee?.let { emp ->
            AppleWalletEmployeeCard(emp = emp, isFaceApproved = faceStatus?.isApproved == true)

            // Asisten Loewix
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                LoewixSectionHeader("Asisten Presensi", dotColor = c.warning)
                LoewixCard(padding = 14.dp) {
                    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            Image(
                                painter = painterResource(R.drawable.chika_reminder),
                                contentDescription = "Asisten Loewix",
                                contentScale = ContentScale.Crop,
                                modifier = Modifier
                                    .size(48.dp)
                                    .clip(CircleShape)
                                    .background(c.warningTint)
                                    .border(1.dp, c.warning.copy(alpha = 0.35f), CircleShape)
                            )
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                Text("Asisten Loewix", fontSize = 14.5.sp, fontWeight = FontWeight.Bold, color = c.ink)
                                Text("Pengingat absen pulang otomatis & deteksi sinyal", fontSize = 12.sp, color = c.inkSecondary)
                            }
                        }
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            Surface(
                                modifier = Modifier.weight(1f).clip(RoundedCornerShape(11.dp)).clickable { networkMonitor.reportUnstableConnection() },
                                shape = RoundedCornerShape(11.dp),
                                color = c.dangerTint
                            ) {
                                Row(
                                    modifier = Modifier.padding(vertical = 10.dp),
                                    horizontalArrangement = Arrangement.Center,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Icon(Icons.Rounded.WifiOff, contentDescription = null, tint = c.danger, modifier = Modifier.size(16.dp))
                                    Spacer(Modifier.width(5.dp))
                                    Text("Preview Sinyal", fontSize = 12.5.sp, fontWeight = FontWeight.SemiBold, color = c.danger)
                                }
                            }
                            Surface(
                                modifier = Modifier.weight(1f).clip(RoundedCornerShape(11.dp)).clickable { onPreviewCheckoutMascot() },
                                shape = RoundedCornerShape(11.dp),
                                color = c.ceruleanTint
                            ) {
                                Row(
                                    modifier = Modifier.padding(vertical = 10.dp),
                                    horizontalArrangement = Arrangement.Center,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Icon(Icons.Rounded.Alarm, contentDescription = null, tint = c.cerulean, modifier = Modifier.size(16.dp))
                                    Spacer(Modifier.width(5.dp))
                                    Text("Preview Pulang", fontSize = 12.5.sp, fontWeight = FontWeight.SemiBold, color = c.cerulean)
                                }
                            }
                        }
                    }
                }
            }

            // Tampilan Aplikasi
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                LoewixSectionHeader(
                    title = "Tampilan Aplikasi",
                    dotColor = c.cerulean,
                    trailingText = "Preview Intro",
                    onTrailingClick = onPreviewSplash
                )
                LoewixCard(padding = 10.dp) {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        AppThemeMode.entries.forEach { mode ->
                            val active = themeMode == mode
                            val icon = when (mode) {
                                AppThemeMode.LIGHT -> Icons.Rounded.LightMode
                                AppThemeMode.DARK -> Icons.Rounded.DarkMode
                                AppThemeMode.SYSTEM -> Icons.Rounded.SettingsBrightness
                            }
                            Surface(
                                modifier = Modifier
                                    .weight(1f)
                                    .clip(RoundedCornerShape(11.dp))
                                    .clickable { authStore.setThemeMode(mode) },
                                shape = RoundedCornerShape(11.dp),
                                color = if (active) c.cerulean else c.surfaceMuted
                            ) {
                                Row(
                                    modifier = Modifier.padding(vertical = 10.dp),
                                    horizontalArrangement = Arrangement.Center,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Icon(icon, contentDescription = null, tint = if (active) Color.White else c.inkSecondary, modifier = Modifier.size(15.dp))
                                    Spacer(Modifier.width(5.dp))
                                    Text(mode.title, fontSize = 12.5.sp, fontWeight = FontWeight.SemiBold, color = if (active) Color.White else c.inkSecondary)
                                }
                            }
                        }
                    }
                }
            }

            // Keamanan
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                LoewixSectionHeader("Keamanan", dotColor = c.emerald)
                LoewixCard(padding = 14.dp) {
                    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            Box(
                                modifier = Modifier
                                    .size(36.dp)
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(c.emeraldTint),
                                contentAlignment = Alignment.Center
                            ) {
                                Icon(Icons.Rounded.Fingerprint, contentDescription = null, tint = c.emerald, modifier = Modifier.size(20.dp))
                            }
                            Column(modifier = Modifier.weight(1f)) {
                                Text("Kunci dengan Biometrik", fontSize = 14.5.sp, fontWeight = FontWeight.SemiBold, color = c.ink)
                                Text("Minta verifikasi saat membuka aplikasi", fontSize = 12.sp, color = c.inkSecondary)
                            }
                            Switch(
                                checked = biometricEnabled,
                                onCheckedChange = { authStore.setBiometricEnabled(it) },
                                colors = SwitchDefaults.colors(checkedThumbColor = Color.White, checkedTrackColor = c.cerulean)
                            )
                        }

                        faceStatus?.let { fv ->
                            HorizontalDivider(color = c.border)
                            val stColor = when {
                                fv.isApproved -> c.emerald
                                fv.isPending -> c.warning
                                fv.isRejected -> c.danger
                                else -> c.cerulean
                            }
                            val badgeBg = when {
                                fv.isStrict -> c.ceruleanTint
                                fv.isActive -> c.warningTint
                                else -> c.surfaceMuted
                            }
                            val badgeFg = when {
                                fv.isStrict -> c.cerulean
                                fv.isActive -> c.warning
                                else -> c.inkSecondary
                            }
                            val badgeLabel = when {
                                fv.isStrict -> "WAJIB"
                                fv.isActive -> "UJI COBA"
                                else -> "NONAKTIF"
                            }
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                                Box(
                                    modifier = Modifier
                                        .size(36.dp)
                                        .clip(RoundedCornerShape(10.dp))
                                        .background(stColor.copy(alpha = 0.14f)),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Icon(
                                        if (fv.isApproved) Icons.Rounded.VerifiedUser else Icons.Rounded.Face,
                                        contentDescription = null,
                                        tint = stColor,
                                        modifier = Modifier.size(20.dp)
                                    )
                                }
                                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                        Text("Verifikasi Wajah Absen", fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = c.ink)
                                        Surface(shape = CircleShape, color = badgeBg) {
                                            Text(
                                                text = badgeLabel,
                                                fontSize = 9.sp,
                                                fontWeight = FontWeight.ExtraBold,
                                                color = badgeFg,
                                                modifier = Modifier.padding(horizontal = 6.dp, vertical = 2.dp)
                                            )
                                        }
                                    }
                                    Text(
                                        text = when {
                                            fv.isApproved -> "Terkunci & Aktif (Reset via Admin)"
                                            fv.isPending -> "Menunggu persetujuan HR/Admin"
                                            fv.isRejected -> "Ditolak — daftar ulang"
                                            else -> "Belum mendaftarkan wajah"
                                        },
                                        fontSize = 12.sp,
                                        color = c.inkSecondary
                                    )
                                }
                                if (fv.mustEnroll || (!fv.isApproved && !fv.isPending)) {
                                    Surface(
                                        modifier = Modifier
                                            .clip(CircleShape)
                                            .clickable(enabled = !isEnrollingFace) { showFaceEnroll = true },
                                        shape = CircleShape,
                                        color = c.cerulean
                                    ) {
                                        Text(
                                            text = if (isEnrollingFace) "..." else "Daftar",
                                            fontSize = 12.sp,
                                            fontWeight = FontWeight.Bold,
                                            color = Color.White,
                                            modifier = Modifier.padding(horizontal = 12.dp, vertical = 6.dp)
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Kontak & Alamat
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                LoewixSectionHeader(
                    title = "Kontak & Alamat",
                    dotColor = c.cerulean,
                    trailingText = "Ubah",
                    onTrailingClick = { showEditSheet = true }
                )
                LoewixCard(padding = 15.dp) {
                    Column(verticalArrangement = Arrangement.spacedBy(11.dp)) {
                        InfoLine("Email", emp.email)
                        HorizontalDivider(color = c.border)
                        InfoLine("No. HP", emp.nomorHandphone)
                        HorizontalDivider(color = c.border)
                        InfoLine("Telepon", emp.nomorTelepon)
                        HorizontalDivider(color = c.border)
                        InfoLine("Alamat", emp.alamat)
                    }
                }
            }

            // Rekening Gaji
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                LoewixSectionHeader("Rekening Gaji", dotColor = c.emerald)
                LoewixCard(padding = 15.dp) {
                    Column(verticalArrangement = Arrangement.spacedBy(11.dp)) {
                        InfoLine("Bank", emp.namaBank)
                        HorizontalDivider(color = c.border)
                        InfoLine("No. Rekening", emp.nomorRekening)
                        HorizontalDivider(color = c.border)
                        InfoLine("Atas Nama", emp.namaPemilikRekening)
                        HorizontalDivider(color = c.border)
                        InfoLine("Tanggal Masuk", emp.tanggalMasuk)
                    }
                }
            }
        }

        // Logout CTA
        Surface(
            modifier = Modifier
                .fillMaxWidth()
                .height(50.dp)
                .clip(RoundedCornerShape(14.dp))
                .clickable { showLogoutDialog = true },
            shape = RoundedCornerShape(14.dp),
            color = c.dangerTint,
            border = BorderStroke(0.8.dp, c.danger.copy(alpha = 0.25f))
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.Center
            ) {
                Icon(Icons.AutoMirrored.Rounded.Logout, contentDescription = null, tint = c.danger, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(8.dp))
                Text("Keluar dari Akun", fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = c.danger)
            }
        }

        Column(
            modifier = Modifier.fillMaxWidth().padding(top = 4.dp, bottom = 20.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(5.dp)
        ) {
            LoewixWordmark(height = 18.dp)
            Text("Absensi Loewix · Gravitti Technology", fontSize = 11.5.sp, color = c.inkTertiary)
        }
    }

    if (showFaceEnroll) {
        CameraSelfieOrFaceDialog(
            mode = CameraCaptureMode.EnrollFace,
            onDismiss = { showFaceEnroll = false },
            onEnrollCaptured = { res ->
                showFaceEnroll = false
                uploadFace(res)
            }
        )
    }

    if (showLogoutDialog) {
        AlertDialog(
            onDismissRequest = { showLogoutDialog = false },
            title = { Text("Keluar dari Absensi Loewix?", fontWeight = FontWeight.Bold) },
            text = { Text("Anda perlu masuk kembali untuk mengakses data presensi dan slip gaji.") },
            confirmButton = {
                TextButton(onClick = {
                    showLogoutDialog = false
                    authStore.logout()
                }) {
                    Text("Keluar", color = c.danger, fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(onClick = { showLogoutDialog = false }) { Text("Batal") }
            }
        )
    }

    if (showEditSheet && employee != null) {
        EditContactBottomSheet(
            employee = employee!!,
            onDismiss = { showEditSheet = false },
            onSubmit = { payload ->
                val tok = token ?: return@EditContactBottomSheet "Sesi login tidak valid."
                try {
                    val res = authStore.api.updateProfile(tok, payload)
                    authStore.updateEmployee(res.data)
                    noticeTone = NoticeTone.SUCCESS
                    noticeText = res.message.ifEmpty { "Profil berhasil diperbarui." }
                    showEditSheet = false
                    null
                } catch (err: Throwable) {
                    err.message ?: "Gagal memperbarui profil."
                }
            }
        )
    }
}

@Composable
private fun AppleWalletEmployeeCard(emp: Employee, isFaceApproved: Boolean) {
    val c = DS.colors
    val clipboard = LocalClipboardManager.current
    val haptics = LocalHapticFeedback.current
    var copiedKey by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(copiedKey) {
        if (copiedKey != null) {
            delay(1400L)
            copiedKey = null
        }
    }

    val rawStatus = emp.statusKaryawan.trim()
    val displayStatus = if (rawStatus.isEmpty()) "Aktif" else rawStatus.replaceFirstChar { it.uppercase() }
    val isActiveStatus = rawStatus.isEmpty() || rawStatus.equals("aktif", ignoreCase = true)
    val joinLabel = FormatHelper.formatJoinDate(emp.tanggalMasuk)

    Surface(
        modifier = Modifier
            .fillMaxWidth()
            .shadow(
                elevation = if (c.isDark) 0.dp else 12.dp,
                shape = RoundedCornerShape(22.dp),
                ambientColor = Color(0xFF0B1B33),
                spotColor = Color(0xFF0B1B33)
            ),
        shape = RoundedCornerShape(22.dp),
        color = c.surface,
        border = BorderStroke(0.8.dp, c.border)
    ) {
        Column(modifier = Modifier.fillMaxWidth()) {
            Column(
                modifier = Modifier.padding(horizontal = 18.dp, vertical = 16.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    LoewixWordmark(height = 17.dp)
                    Spacer(Modifier.weight(1f))
                    Surface(
                        shape = CircleShape,
                        color = if (isActiveStatus) c.emeraldTint else c.surfaceMuted
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.5.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(5.dp)
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(6.dp)
                                    .clip(CircleShape)
                                    .background(if (isActiveStatus) c.emerald else c.inkTertiary)
                            )
                            Text(
                                text = displayStatus,
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = if (isActiveStatus) c.emerald else c.inkSecondary
                            )
                        }
                    }
                }

                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    Box {
                        EmployeeAvatar(
                            photoUrl = emp.photoUrl,
                            initials = emp.initials,
                            size = 64.dp,
                            ringColor = c.border
                        )
                        if (isFaceApproved) {
                            Box(
                                modifier = Modifier
                                    .size(20.dp)
                                    .align(Alignment.BottomEnd)
                                    .clip(CircleShape)
                                    .background(c.emerald)
                                    .border(2.dp, c.surface, CircleShape),
                                contentAlignment = Alignment.Center
                            ) {
                                Icon(Icons.Rounded.Check, contentDescription = null, tint = Color.White, modifier = Modifier.size(11.dp))
                            }
                        }
                    }

                    Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                        Text(emp.nama, fontSize = 19.5.sp, fontWeight = FontWeight.Bold, color = c.ink, maxLines = 2)
                        Text(emp.jabatan.ifEmpty { "Karyawan" }, fontSize = 13.5.sp, fontWeight = FontWeight.Medium, color = c.inkSecondary, maxLines = 1)
                        if (joinLabel.isNotEmpty()) {
                            Text("Bergabung $joinLabel", fontSize = 12.sp, color = c.inkTertiary)
                        }
                    }
                }
            }

            HorizontalDivider(color = c.border.copy(alpha = 0.85f))

            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(c.surfaceMuted.copy(alpha = if (c.isDark) 0.35f else 0.55f))
                    .padding(vertical = 13.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                MetricCol(
                    label = if (copiedKey == "NIK") "TERSALIN" else "NIK",
                    value = emp.nik.ifEmpty { "-" },
                    labelColor = if (copiedKey == "NIK") c.emerald else c.inkTertiary,
                    modifier = Modifier.weight(1f),
                    onClick = {
                        if (emp.nik.isNotEmpty()) {
                            clipboard.setText(AnnotatedString(emp.nik))
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            copiedKey = "NIK"
                        }
                    }
                )
                Box(Modifier.width(0.8.dp).height(26.dp).background(c.border))
                MetricCol(
                    label = if (copiedKey == "NIP") "TERSALIN" else "NIP",
                    value = emp.nip.ifEmpty { "-" },
                    labelColor = if (copiedKey == "NIP") c.emerald else c.inkTertiary,
                    modifier = Modifier.weight(1f),
                    onClick = {
                        if (emp.nip.isNotEmpty()) {
                            clipboard.setText(AnnotatedString(emp.nip))
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            copiedKey = "NIP"
                        }
                    }
                )
                Box(Modifier.width(0.8.dp).height(26.dp).background(c.border))
                MetricCol(
                    label = "SHIFT",
                    value = FormatHelper.shiftDisplayName(emp.shifting),
                    labelColor = c.inkTertiary,
                    modifier = Modifier.weight(1f),
                    onClick = null
                )
            }
        }
    }
}

@Composable
private fun MetricCol(
    label: String,
    value: String,
    labelColor: Color,
    modifier: Modifier,
    onClick: (() -> Unit)?
) {
    val c = DS.colors
    Column(
        modifier = modifier.let { if (onClick != null) it.clickable { onClick() } else it },
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(3.dp)
    ) {
        Text(label, fontSize = 10.sp, fontWeight = FontWeight.SemiBold, letterSpacing = 0.8.sp, color = labelColor)
        Text(value, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = c.ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

@Composable
private fun InfoLine(label: String, value: String) {
    val c = DS.colors
    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.Top) {
        Text(label, fontSize = 13.sp, color = c.inkSecondary, modifier = Modifier.width(102.dp))
        Text(
            text = value.ifEmpty { "-" },
            fontSize = 13.5.sp,
            fontWeight = FontWeight.SemiBold,
            color = c.ink,
            textAlign = TextAlign.End,
            modifier = Modifier.weight(1f)
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun EditContactBottomSheet(
    employee: Employee,
    onDismiss: () -> Unit,
    onSubmit: suspend (UpdateProfilePayload) -> String?
) {
    val c = DS.colors
    val scope = rememberCoroutineScope()
    var email by remember { mutableStateOf(employee.email) }
    var hp by remember { mutableStateOf(employee.nomorHandphone) }
    var telp by remember { mutableStateOf(employee.nomorTelepon) }
    var alamat by remember { mutableStateOf(employee.alamat) }
    var isSaving by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }

    ModalBottomSheet(onDismissRequest = { if (!isSaving) onDismiss() }, containerColor = c.surface) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 20.dp)
                .padding(bottom = 28.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
                Text("Ubah Kontak & Alamat", fontSize = 18.sp, fontWeight = FontWeight.Bold, color = c.ink)
                if (isSaving) {
                    CircularProgressIndicator(strokeWidth = 2.dp, modifier = Modifier.size(18.dp), color = c.cerulean)
                }
            }
            if (errorMessage != null) {
                InlineNotice(text = errorMessage!!, tone = NoticeTone.ERROR)
            }
            OutlinedTextField(value = email, onValueChange = { email = it }, label = { Text("Email") }, singleLine = true, enabled = !isSaving, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(value = hp, onValueChange = { hp = it }, label = { Text("Nomor Handphone") }, singleLine = true, enabled = !isSaving, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(value = telp, onValueChange = { telp = it }, label = { Text("Nomor Telepon") }, singleLine = true, enabled = !isSaving, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(value = alamat, onValueChange = { alamat = it }, label = { Text("Alamat Lengkap") }, minLines = 2, enabled = !isSaving, modifier = Modifier.fillMaxWidth())
            Spacer(Modifier.height(4.dp))
            LoewixPrimaryButton(
                text = if (isSaving) "Menyimpan..." else "Simpan Perubahan",
                enabled = !isSaving,
                onClick = {
                    scope.launch {
                        isSaving = true
                        errorMessage = null
                        val err = onSubmit(
                            UpdateProfilePayload(
                                email = email.trim(),
                                nomorHandphone = hp.trim(),
                                nomorTelepon = telp.trim(),
                                alamat = alamat.trim()
                            )
                        )
                        isSaving = false
                        if (err != null) errorMessage = err
                    }
                }
            )
        }
    }
}
