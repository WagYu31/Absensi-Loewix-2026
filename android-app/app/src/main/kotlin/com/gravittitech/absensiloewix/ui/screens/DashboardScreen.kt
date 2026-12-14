package com.gravittitech.absensiloewix.ui.screens

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.foundation.BorderStroke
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
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.AccountBalanceWallet
import androidx.compose.material.icons.rounded.BarChart
import androidx.compose.material.icons.rounded.Campaign
import androidx.compose.material.icons.rounded.DarkMode
import androidx.compose.material.icons.rounded.DateRange
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.KeyboardArrowUp
import androidx.compose.material.icons.rounded.LightMode
import androidx.compose.material.icons.rounded.Notifications
import androidx.compose.material.icons.rounded.Schedule
import androidx.compose.material.icons.rounded.Visibility
import androidx.compose.material.icons.rounded.VisibilityOff
import androidx.compose.material.icons.rounded.WifiOff
import androidx.compose.material.icons.rounded.WifiTethering
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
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
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.gravittitech.absensiloewix.core.AppThemeMode
import com.gravittitech.absensiloewix.core.FormatHelper
import com.gravittitech.absensiloewix.data.APIException
import com.gravittitech.absensiloewix.data.AuthStore
import com.gravittitech.absensiloewix.data.NetworkMonitor
import com.gravittitech.absensiloewix.models.AnnouncementItem
import com.gravittitech.absensiloewix.models.AttendanceSummary
import com.gravittitech.absensiloewix.models.DashboardData
import com.gravittitech.absensiloewix.models.PayrollEstimate
import com.gravittitech.absensiloewix.ui.theme.DS
import com.gravittitech.absensiloewix.ui.theme.EMVSmartChip
import com.gravittitech.absensiloewix.ui.theme.EmployeeAvatar
import com.gravittitech.absensiloewix.ui.theme.EmptyStateView
import com.gravittitech.absensiloewix.ui.theme.FintechBrandGlyph
import com.gravittitech.absensiloewix.ui.theme.InlineNotice
import com.gravittitech.absensiloewix.ui.theme.LoewixCard
import com.gravittitech.absensiloewix.ui.theme.LoewixPrimaryButton
import com.gravittitech.absensiloewix.ui.theme.LoewixProgressRing
import com.gravittitech.absensiloewix.ui.theme.LoewixSectionHeader
import com.gravittitech.absensiloewix.ui.theme.LoewixWordmark
import com.gravittitech.absensiloewix.ui.theme.NoticeTone
import com.gravittitech.absensiloewix.ui.theme.ShiftTimelineBar
import com.gravittitech.absensiloewix.ui.theme.VerificationBadge
import kotlinx.coroutines.launch

enum class ServiceRoute {
    PAYSLIP,
    LEAVE,
    CASHBON,
    CALENDAR,
    PERFORMANCE,
    ANNOUNCEMENTS
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun DashboardScreen(
    authStore: AuthStore,
    networkMonitor: NetworkMonitor,
    onOpenAttendance: () -> Unit,
    onNavigateService: (ServiceRoute) -> Unit
) {
    val c = DS.colors
    val scope = rememberCoroutineScope()
    val token by authStore.token.collectAsState()
    val storedEmployee by authStore.employee.collectAsState()

    var dashboard by remember { mutableStateOf<DashboardData?>(null) }
    var isLoading by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    var showSalary by remember { mutableStateOf(false) }
    var showSalaryDetails by remember { mutableStateOf(false) }

    suspend fun loadDashboard() {
        val tok = token ?: return
        if (isLoading) return
        isLoading = true
        errorMessage = null
        try {
            val res = authStore.api.fetchDashboard(tok)
            dashboard = res
            authStore.updateEmployee(res.employee)
        } catch (err: Throwable) {
            authStore.handleUnauthorizedIfNeeded(err)
            if (err is APIException.Network) {
                networkMonitor.reportUnstableConnection()
            }
            errorMessage = err.message ?: "Gagal memuat data beranda."
        } finally {
            isLoading = false
        }
    }

    LaunchedEffect(token) {
        if (dashboard == null && token != null) {
            loadDashboard()
        }
    }

    val employee = dashboard?.employee ?: storedEmployee

    PullToRefreshBox(
        isRefreshing = isLoading,
        onRefresh = { scope.launch { loadDashboard() } },
        modifier = Modifier
            .fillMaxSize()
            .background(c.canvas)
    ) {
        Box(modifier = Modifier.fillMaxSize()) {
            // Soft sky-wash top atmosphere tying Beranda cleanly to Login
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(270.dp)
                    .background(
                        Brush.verticalGradient(
                            if (c.isDark) listOf(Color(0xFF111E36), Color(0xFF0E1626), c.canvas)
                            else listOf(Color(0xFFE3F1FF), Color(0xFFF3F8FF), c.canvas)
                        )
                    )
            )

            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .verticalScroll(rememberScrollState())
                    .statusBarsPadding()
                    .padding(horizontal = 18.dp, vertical = 10.dp),
                verticalArrangement = Arrangement.spacedBy(20.dp)
            ) {
                // Brand Top Bar + Greeting Row
                Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(7.dp)
                        ) {
                            LoewixWordmark(height = 22.dp)
                            Surface(
                                shape = CircleShape,
                                color = if (c.isDark) c.ceruleanTint else Color.White.copy(alpha = 0.88f),
                                border = BorderStroke(0.75.dp, c.cerulean.copy(alpha = 0.22f))
                            ) {
                                Text(
                                    text = "HR",
                                    fontSize = 9.5.sp,
                                    fontWeight = FontWeight.ExtraBold,
                                    letterSpacing = 1.sp,
                                    color = c.cerulean,
                                    modifier = Modifier.padding(horizontal = 7.dp, vertical = 2.5.dp)
                                )
                            }
                        }

                        Spacer(Modifier.weight(1f))

                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            Surface(
                                modifier = Modifier
                                    .size(36.dp)
                                    .clip(CircleShape)
                                    .clickable {
                                        authStore.setThemeMode(if (c.isDark) AppThemeMode.LIGHT else AppThemeMode.DARK)
                                    },
                                shape = CircleShape,
                                color = c.surface,
                                border = BorderStroke(0.8.dp, c.border)
                            ) {
                                Box(contentAlignment = Alignment.Center) {
                                    Icon(
                                        imageVector = if (c.isDark) Icons.Rounded.LightMode else Icons.Rounded.DarkMode,
                                        contentDescription = "Ganti Tema",
                                        tint = c.cerulean,
                                        modifier = Modifier.size(18.dp)
                                    )
                                }
                            }

                            Box {
                                Surface(
                                    modifier = Modifier
                                        .size(36.dp)
                                        .clip(CircleShape)
                                        .clickable { onNavigateService(ServiceRoute.ANNOUNCEMENTS) },
                                    shape = CircleShape,
                                    color = c.surface,
                                    border = BorderStroke(0.8.dp, c.border)
                                ) {
                                    Box(contentAlignment = Alignment.Center) {
                                        Icon(
                                            imageVector = Icons.Rounded.Notifications,
                                            contentDescription = "Pengumuman",
                                            tint = c.cerulean,
                                            modifier = Modifier.size(18.dp)
                                        )
                                    }
                                }
                                if (dashboard?.latestAnnouncement != null) {
                                    Box(
                                        modifier = Modifier
                                            .size(9.dp)
                                            .align(Alignment.TopEnd)
                                            .clip(CircleShape)
                                            .background(c.danger)
                                            .border(1.5.dp, c.surface, CircleShape)
                                    )
                                }
                            }
                        }
                    }

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(13.dp)
                    ) {
                        EmployeeAvatar(
                            photoUrl = employee?.photoUrl,
                            initials = employee?.initials ?: "LW",
                            size = 50.dp,
                            ringColor = if (dashboard?.today?.masuk != null) c.emerald else c.cerulean
                        )
                        Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                            Text(
                                text = "${FormatHelper.greetingNow()}, ${employee?.firstName ?: "Karyawan"}",
                                fontSize = 20.sp,
                                fontWeight = FontWeight.Bold,
                                color = c.ink,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(6.dp)
                            ) {
                                Text(
                                    text = dashboard?.serverDateLabel ?: "Memuat jadwal...",
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.Medium,
                                    color = c.inkSecondary,
                                    maxLines = 1
                                )
                                val role = employee?.jabatan.orEmpty()
                                if (role.isNotEmpty()) {
                                    Text("·", color = c.inkTertiary)
                                    Text(
                                        text = role,
                                        fontSize = 12.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = c.cerulean,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                }
                            }
                        }
                    }
                }

                if (errorMessage != null) {
                    InlineNotice(text = errorMessage!!, tone = NoticeTone.ERROR)
                }

                val data = dashboard
                if (data != null) {
                    BrightPayrollCard(
                        payroll = data.payrollEstimate,
                        holderName = (employee?.nama ?: "Karyawan").uppercase(),
                        showSalary = showSalary,
                        showDetails = showSalaryDetails,
                        onToggleSalary = {
                            showSalary = !showSalary
                            if (!showSalary) showSalaryDetails = false
                        },
                        onToggleDetails = { showSalaryDetails = !showSalaryDetails },
                        onOpenSlip = { onNavigateService(ServiceRoute.PAYSLIP) }
                    )

                    // 4 Quick Shortcuts
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        ShortcutTile(
                            title = "Slip Gaji",
                            icon = Icons.Rounded.Description,
                            tint = c.emerald,
                            bgTint = c.emeraldTint,
                            modifier = Modifier.weight(1f),
                            onClick = { onNavigateService(ServiceRoute.PAYSLIP) }
                        )
                        ShortcutTile(
                            title = "Cuti",
                            icon = Icons.Rounded.DateRange,
                            tint = c.warning,
                            bgTint = c.warningTint,
                            modifier = Modifier.weight(1f),
                            onClick = { onNavigateService(ServiceRoute.LEAVE) }
                        )
                        ShortcutTile(
                            title = "Cashbon",
                            icon = Icons.Rounded.AccountBalanceWallet,
                            tint = c.cerulean,
                            bgTint = c.ceruleanTint,
                            modifier = Modifier.weight(1f),
                            onClick = { onNavigateService(ServiceRoute.CASHBON) }
                        )
                        ShortcutTile(
                            title = "Kinerja",
                            icon = Icons.Rounded.BarChart,
                            tint = c.indigo,
                            bgTint = c.indigoTint,
                            modifier = Modifier.weight(1f),
                            onClick = { onNavigateService(ServiceRoute.PERFORMANCE) }
                        )
                    }

                    // Today Presence Section
                    TodayPresenceSection(data = data, onOpenAttendance = onOpenAttendance)

                    // Monthly Attendance Summary Ring
                    AttendanceSummarySection(data.attendanceSummary)

                    // Latest Announcement
                    data.latestAnnouncement?.let { latest ->
                        LatestAnnouncementSection(latest) {
                            onNavigateService(ServiceRoute.ANNOUNCEMENTS)
                        }
                    }
                } else if (!isLoading) {
                    EmptyStateView(
                        icon = Icons.Rounded.WifiOff,
                        title = "Belum Ada Data",
                        message = "Tarik ke bawah untuk memuat ringkasan beranda terbaru."
                    )
                }

                Spacer(Modifier.height(14.dp))
            }
        }
    }
}

@Composable
private fun BrightPayrollCard(
    payroll: PayrollEstimate,
    holderName: String,
    showSalary: Boolean,
    showDetails: Boolean,
    onToggleSalary: () -> Unit,
    onToggleDetails: () -> Unit,
    onOpenSlip: () -> Unit
) {
    val c = DS.colors
    Surface(
        modifier = Modifier.fillMaxWidth(),
        shape = RoundedCornerShape(24.dp),
        color = Color.Transparent,
        border = BorderStroke(0.9.dp, Color.White.copy(alpha = 0.28f)),
        shadowElevation = 10.dp
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .background(
                    Brush.linearGradient(
                        listOf(Color(0xFF08B281), Color(0xFF16D296), Color(0xFF2CE6AE))
                    )
                )
                .padding(18.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                FintechBrandGlyph()
                Spacer(Modifier.width(8.dp))
                Text(
                    text = "ESTIMASI GAJI",
                    fontSize = 10.5.sp,
                    fontWeight = FontWeight.ExtraBold,
                    letterSpacing = 1.2.sp,
                    color = Color.White.copy(alpha = 0.94f),
                    modifier = Modifier.weight(1f)
                )
                Text(
                    text = payroll.periode,
                    fontSize = 12.sp,
                    fontWeight = FontWeight.SemiBold,
                    color = Color.White.copy(alpha = 0.92f)
                )
                Spacer(Modifier.width(8.dp))
                Box(
                    modifier = Modifier
                        .size(30.dp)
                        .clip(CircleShape)
                        .background(Color.White.copy(alpha = 0.22f))
                        .border(0.75.dp, Color.White.copy(alpha = 0.34f), CircleShape)
                        .clickable { onToggleSalary() },
                    contentAlignment = Alignment.Center
                ) {
                    Icon(
                        imageVector = if (showSalary) Icons.Rounded.Visibility else Icons.Rounded.VisibilityOff,
                        contentDescription = "Tampilkan nominal",
                        tint = Color.White,
                        modifier = Modifier.size(16.dp)
                    )
                }
            }

            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                EMVSmartChip()
                Icon(
                    imageVector = Icons.Rounded.WifiTethering,
                    contentDescription = null,
                    tint = Color.White.copy(alpha = 0.88f),
                    modifier = Modifier.size(18.dp)
                )
                Spacer(Modifier.weight(1f))

                Surface(
                    modifier = Modifier
                        .clip(CircleShape)
                        .clickable { onToggleDetails() },
                    shape = CircleShape,
                    color = Color.White.copy(alpha = 0.20f),
                    border = BorderStroke(0.75.dp, Color.White.copy(alpha = 0.30f))
                ) {
                    Row(
                        modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(4.dp)
                    ) {
                        Text(if (showDetails) "Tutup" else "Rincian", fontSize = 11.5.sp, fontWeight = FontWeight.Bold, color = Color.White)
                        Icon(
                            imageVector = if (showDetails) Icons.Rounded.KeyboardArrowUp else Icons.Rounded.KeyboardArrowDown,
                            contentDescription = null,
                            tint = Color.White,
                            modifier = Modifier.size(14.dp)
                        )
                    }
                }

                Surface(
                    modifier = Modifier
                        .clip(CircleShape)
                        .clickable { onOpenSlip() },
                    shape = CircleShape,
                    color = Color.White
                ) {
                    Row(
                        modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(4.dp)
                    ) {
                        Text("Slip", fontSize = 11.5.sp, fontWeight = FontWeight.Bold, color = Color(0xFF047857))
                        Icon(Icons.AutoMirrored.Rounded.ArrowForward, contentDescription = null, tint = Color(0xFF047857), modifier = Modifier.size(12.dp))
                    }
                }
            }

            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(
                    text = if (showSalary) payroll.gajiBersihFormatted else "Rp ••••••••",
                    fontSize = 30.sp,
                    fontWeight = FontWeight.Bold,
                    color = Color.White,
                    maxLines = 1
                )
                Text(
                    text = "Gaji pokok ${if (showSalary) payroll.gajiPokokFormatted else "••••••••"}",
                    fontSize = 11.5.sp,
                    fontWeight = FontWeight.Medium,
                    color = Color.White.copy(alpha = 0.88f)
                )
            }

            AnimatedVisibility(visible = showDetails) {
                Surface(
                    shape = RoundedCornerShape(14.dp),
                    color = Color.Black.copy(alpha = 0.14f)
                ) {
                    Column(
                        modifier = Modifier.padding(12.dp),
                        verticalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        PayrollRow("Gaji Pokok", if (showSalary) FormatHelper.rupiah(payroll.gajiPokok) else "Rp ••••••••")
                        if (payroll.tunjanganJabatan > 0) {
                            PayrollRow("Tunjangan Jabatan", if (showSalary) "+${FormatHelper.rupiah(payroll.tunjanganJabatan)}" else "••••••••", c.champagne)
                        }
                        if (payroll.tunjanganMasaKerja > 0) {
                            PayrollRow("Tunjangan Masa Kerja", if (showSalary) "+${FormatHelper.rupiah(payroll.tunjanganMasaKerja)}" else "••••••••", c.champagne)
                        }
                        if (payroll.tunjanganLainnya > 0) {
                            PayrollRow("Tunjangan Lainnya", if (showSalary) "+${FormatHelper.rupiah(payroll.tunjanganLainnya)}" else "••••••••", c.champagne)
                        }
                        if (payroll.totalDenda > 0) {
                            PayrollRow("Denda Kehadiran", if (showSalary) "-${FormatHelper.rupiah(payroll.totalDenda)}" else "••••••••", Color(0xFFFFD6DF))
                        }
                        if (payroll.dendaCuti > 0) {
                            PayrollRow("Potongan Cuti", if (showSalary) "-${FormatHelper.rupiah(payroll.dendaCuti)}" else "••••••••", Color(0xFFFFD6DF))
                        }
                        if (payroll.totalCashbon > 0) {
                            PayrollRow("Potongan Cashbon", if (showSalary) "-${FormatHelper.rupiah(payroll.totalCashbon)}" else "••••••••", Color(0xFFFFD6DF))
                        }
                    }
                }
            }

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = holderName,
                    fontSize = 11.sp,
                    fontWeight = FontWeight.Bold,
                    letterSpacing = 1.sp,
                    color = Color.White.copy(alpha = 0.90f),
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f)
                )
                if (payroll.tanggalBayar.isNotEmpty()) {
                    Text(
                        text = "Bayar ${payroll.tanggalBayar}",
                        fontSize = 11.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = Color.White.copy(alpha = 0.85f)
                    )
                }
            }
        }
    }
}

@Composable
private fun PayrollRow(label: String, value: String, valueColor: Color = Color.White) {
    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
        Text(label, fontSize = 12.sp, color = Color.White.copy(alpha = 0.88f))
        Text(value, fontSize = 12.sp, fontWeight = FontWeight.Bold, color = valueColor)
    }
}

@Composable
private fun ShortcutTile(
    title: String,
    icon: ImageVector,
    tint: Color,
    bgTint: Color,
    modifier: Modifier = Modifier,
    onClick: () -> Unit
) {
    val c = DS.colors
    Surface(
        modifier = modifier
            .clip(RoundedCornerShape(16.dp))
            .clickable { onClick() },
        shape = RoundedCornerShape(16.dp),
        color = c.surface,
        border = BorderStroke(0.8.dp, c.border)
    ) {
        Column(
            modifier = Modifier.padding(vertical = 12.dp, horizontal = 6.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(7.dp)
        ) {
            Box(
                modifier = Modifier
                    .size(40.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(bgTint),
                contentAlignment = Alignment.Center
            ) {
                Icon(icon, contentDescription = null, tint = tint, modifier = Modifier.size(20.dp))
            }
            Text(title, fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, color = c.ink, maxLines = 1)
        }
    }
}

@Composable
private fun TodayPresenceSection(data: DashboardData, onOpenAttendance: () -> Unit) {
    val c = DS.colors
    val masuk = data.today.masuk
    val pulang = data.today.pulang

    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        LoewixSectionHeader(
            title = "Presensi Hari Ini",
            dotColor = c.cerulean,
            trailingText = "Buka Presensi",
            onTrailingClick = onOpenAttendance
        )

        LoewixCard(padding = 16.dp) {
            Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Surface(shape = CircleShape, color = c.ceruleanTint) {
                        Row(
                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(5.dp)
                        ) {
                            Icon(Icons.Rounded.Schedule, contentDescription = null, tint = c.cerulean, modifier = Modifier.size(13.dp))
                            Text(data.shift.name, fontSize = 12.sp, fontWeight = FontWeight.Bold, color = c.cerulean)
                        }
                    }
                    Text(data.shift.schedule, fontSize = 13.sp, fontWeight = FontWeight.Medium, color = c.inkSecondary)
                }

                ShiftTimelineBar(
                    schedule = data.shift.schedule,
                    masukJam = masuk?.jam,
                    pulangJam = pulang?.jam
                )

                HorizontalDivider(color = c.border)

                Row(modifier = Modifier.fillMaxWidth()) {
                    Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                        Text("Masuk", fontSize = 12.sp, color = c.inkSecondary)
                        Text(
                            text = if (masuk != null) "${FormatHelper.shortTime(masuk.jam)} WIB" else "--:--",
                            fontSize = 17.sp,
                            fontWeight = FontWeight.Bold,
                            color = c.ink
                        )
                        if (masuk != null) VerificationBadge(masuk.verif)
                    }
                    Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                        Text("Pulang", fontSize = 12.sp, color = c.inkSecondary)
                        Text(
                            text = if (pulang != null) "${FormatHelper.shortTime(pulang.jam)} WIB" else "--:--",
                            fontSize = 17.sp,
                            fontWeight = FontWeight.Bold,
                            color = c.ink
                        )
                        if (pulang != null) {
                            VerificationBadge(pulang.verif)
                        } else {
                            Text("Belum absen", fontSize = 11.5.sp, color = c.inkTertiary)
                        }
                    }
                }

                if (masuk == null || pulang == null) {
                    LoewixPrimaryButton(
                        text = if (masuk == null) "Absen Masuk Sekarang" else "Absen Pulang Sekarang",
                        onClick = onOpenAttendance,
                        isEmerald = masuk != null,
                        icon = Icons.AutoMirrored.Rounded.ArrowForward
                    )
                }
            }
        }
    }
}

@Composable
private fun AttendanceSummarySection(summary: AttendanceSummary) {
    val c = DS.colors
    val ratio = if (summary.totalHariKerja > 0) {
        (summary.jumlahHadir.toDouble() / summary.totalHariKerja.toDouble()).coerceIn(0.0, 1.0)
    } else 0.0
    val pct = (ratio * 100).toInt()

    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        LoewixSectionHeader(
            title = "Ringkasan Kehadiran",
            dotColor = c.emerald,
            trailingText = summary.periode
        )

        LoewixCard(padding = 16.dp) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(18.dp)) {
                Box(contentAlignment = Alignment.Center) {
                    LoewixProgressRing(progress = ratio, color = c.cerulean, size = 86.dp, strokeWidth = 9.dp)
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        Text("$pct%", fontSize = 19.sp, fontWeight = FontWeight.Bold, color = c.ink)
                        Text("Hadir", fontSize = 10.5.sp, color = c.inkTertiary)
                    }
                }

                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(9.dp)) {
                    SummaryStatRow(c.cerulean, "Hari Hadir", "${summary.jumlahHadir} / ${summary.totalHariKerja} hari", c.ink)
                    SummaryStatRow(c.emerald, "Cuti / Izin", "${summary.jumlahIzinSakit} hari", c.ink)
                    SummaryStatRow(
                        c.warning,
                        "Terlambat",
                        "${summary.totalMenitTerlambat} menit",
                        if (summary.totalMenitTerlambat > 0) c.warning else c.ink
                    )
                }
            }
        }
    }
}

@Composable
private fun SummaryStatRow(dot: Color, label: String, value: String, valueColor: Color) {
    val c = DS.colors
    Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Box(Modifier.size(7.dp).clip(CircleShape).background(dot))
        Spacer(Modifier.width(8.dp))
        Text(label, fontSize = 13.sp, color = c.inkSecondary, modifier = Modifier.weight(1f))
        Text(value, fontSize = 13.5.sp, fontWeight = FontWeight.Bold, color = valueColor)
    }
}

@Composable
private fun LatestAnnouncementSection(item: AnnouncementItem, onClick: () -> Unit) {
    val c = DS.colors
    val isUrgent = item.jenis.lowercase() == "urgent"
    val accent = if (isUrgent) c.danger else c.cerulean

    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        LoewixSectionHeader(
            title = "Pengumuman Terbaru",
            dotColor = accent,
            trailingText = "Semua",
            onTrailingClick = onClick
        )

        LoewixCard(
            modifier = Modifier.clickable { onClick() },
            padding = 14.dp
        ) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Box(
                    modifier = Modifier
                        .size(42.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(if (isUrgent) c.dangerTint else c.ceruleanTint),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.Campaign, contentDescription = null, tint = accent, modifier = Modifier.size(22.dp))
                }
                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(item.jenisLabel, fontSize = 10.5.sp, fontWeight = FontWeight.ExtraBold, color = accent)
                    Text(item.judul, fontSize = 14.5.sp, fontWeight = FontWeight.Bold, color = c.ink, maxLines = 2, overflow = TextOverflow.Ellipsis)
                    Text(item.snippet, fontSize = 12.5.sp, color = c.inkSecondary, maxLines = 2, overflow = TextOverflow.Ellipsis)
                }
                Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, contentDescription = null, tint = c.inkTertiary)
            }
        }
    }
}
