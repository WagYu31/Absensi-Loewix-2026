package com.gravittitech.absensiloewix.ui.screens

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.rounded.Logout
import androidx.compose.material.icons.rounded.AccountBalanceWallet
import androidx.compose.material.icons.rounded.ArrowDownward
import androidx.compose.material.icons.rounded.ArrowUpward
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.BarChart
import androidx.compose.material.icons.rounded.CameraAlt
import androidx.compose.material.icons.rounded.Campaign
import androidx.compose.material.icons.rounded.DarkMode
import androidx.compose.material.icons.rounded.DateRange
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.EditCalendar
import androidx.compose.material.icons.rounded.EventAvailable
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.KeyboardArrowUp
import androidx.compose.material.icons.rounded.LightMode
import androidx.compose.material.icons.rounded.LocalFireDepartment
import androidx.compose.material.icons.rounded.NorthEast
import androidx.compose.material.icons.rounded.Notifications
import androidx.compose.material.icons.rounded.Payments
import androidx.compose.material.icons.rounded.Schedule
import androidx.compose.material.icons.rounded.SouthWest
import androidx.compose.material.icons.rounded.Verified
import androidx.compose.material.icons.rounded.Visibility
import androidx.compose.material.icons.rounded.VisibilityOff
import androidx.compose.material.icons.rounded.WifiOff
import androidx.compose.material.icons.rounded.WifiTethering
import androidx.compose.material3.ExperimentalMaterial3Api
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
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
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
import com.gravittitech.absensiloewix.models.AttendancePunch
import com.gravittitech.absensiloewix.models.AttendanceSummary
import com.gravittitech.absensiloewix.models.DashboardData
import com.gravittitech.absensiloewix.models.PayrollEstimate
import com.gravittitech.absensiloewix.ui.theme.BrightFintechCardSurface
import com.gravittitech.absensiloewix.ui.theme.DS
import com.gravittitech.absensiloewix.ui.theme.DualCircleCardMark
import com.gravittitech.absensiloewix.ui.theme.EMVSmartChip
import com.gravittitech.absensiloewix.ui.theme.EmployeeAvatar
import com.gravittitech.absensiloewix.ui.theme.EmptyStateView
import com.gravittitech.absensiloewix.ui.theme.FaceThumbnail
import com.gravittitech.absensiloewix.ui.theme.FintechBrandGlyph
import com.gravittitech.absensiloewix.ui.theme.InlineNotice
import com.gravittitech.absensiloewix.ui.theme.LoewixIcons
import com.gravittitech.absensiloewix.ui.theme.LoewixWordmark
import com.gravittitech.absensiloewix.ui.theme.NoticeTone
import com.gravittitech.absensiloewix.ui.theme.ShiftTimelineBar
import com.gravittitech.absensiloewix.ui.theme.SkeletonBlock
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
            // Soft airy sky-wash header atmosphere tying Home directly to iOS bright aesthetic
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(290.dp)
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
                    .padding(horizontal = 18.dp)
                    .padding(top = 4.dp, bottom = 114.dp),
                verticalArrangement = Arrangement.spacedBy(15.dp)
            ) {
                // Brand Top Bar + Greeting Row
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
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
                                color = if (c.isDark) c.ceruleanTint else Color.White.copy(alpha = 0.85f),
                                border = BorderStroke(0.75.dp, c.cerulean.copy(alpha = 0.20f))
                            ) {
                                Text(
                                    text = "HR",
                                    fontSize = 9.5.sp,
                                    fontWeight = FontWeight.ExtraBold,
                                    letterSpacing = 1.1.sp,
                                    color = c.cerulean,
                                    modifier = Modifier.padding(horizontal = 7.dp, vertical = 3.dp)
                                )
                            }
                        }

                        Spacer(Modifier.weight(1f))

                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            Surface(
                                modifier = Modifier
                                    .size(36.dp)
                                    .shadow(if (c.isDark) 0.dp else 4.dp, CircleShape, ambientColor = c.cerulean, spotColor = c.cerulean)
                                    .clip(CircleShape)
                                    .clickable {
                                        authStore.setThemeMode(if (c.isDark) AppThemeMode.LIGHT else AppThemeMode.DARK)
                                    },
                                shape = CircleShape,
                                color = c.surface,
                                border = BorderStroke(0.8.dp, if (c.isDark) c.border else Color.White)
                            ) {
                                Box(contentAlignment = Alignment.Center) {
                                    Icon(
                                        imageVector = if (c.isDark) Icons.Rounded.LightMode else Icons.Rounded.DarkMode,
                                        contentDescription = "Ganti Tema",
                                        tint = c.cerulean,
                                        modifier = Modifier.size(17.dp)
                                    )
                                }
                            }

                            Box {
                                Surface(
                                    modifier = Modifier
                                        .size(36.dp)
                                        .shadow(if (c.isDark) 0.dp else 4.dp, CircleShape, ambientColor = c.cerulean, spotColor = c.cerulean)
                                        .clip(CircleShape)
                                        .clickable { onNavigateService(ServiceRoute.ANNOUNCEMENTS) },
                                    shape = CircleShape,
                                    color = c.surface,
                                    border = BorderStroke(0.8.dp, if (c.isDark) c.border else Color.White)
                                ) {
                                    Box(contentAlignment = Alignment.Center) {
                                        Icon(
                                            imageVector = Icons.Rounded.Notifications,
                                            contentDescription = "Pengumuman",
                                            tint = c.cerulean,
                                            modifier = Modifier.size(17.dp)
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

                    // Revolut / Apple-Style Sculpted Quick Action Orbs
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(vertical = 2.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        SculptedActionOrb(
                            title = "Slip Gaji",
                            icon = Icons.Rounded.Description,
                            colors = listOf(Color(0xFF2CE6AE), Color(0xFF09B382)),
                            shadowColor = Color(0xFF0FB87E),
                            modifier = Modifier.weight(1f),
                            onClick = { onNavigateService(ServiceRoute.PAYSLIP) }
                        )
                        SculptedActionOrb(
                            title = "Cuti",
                            icon = LoewixIcons.CalendarPlus,
                            colors = listOf(Color(0xFFFFB830), Color(0xFFF57C00)),
                            shadowColor = Color(0xFFF59E0B),
                            modifier = Modifier.weight(1f),
                            onClick = { onNavigateService(ServiceRoute.LEAVE) }
                        )
                        SculptedActionOrb(
                            title = "Cashbon",
                            icon = LoewixIcons.Banknote,
                            colors = listOf(Color(0xFF3CB4FF), Color(0xFF1277EB)),
                            shadowColor = Color(0xFF1882F5),
                            modifier = Modifier.weight(1f),
                            onClick = { onNavigateService(ServiceRoute.CASHBON) }
                        )
                        SculptedActionOrb(
                            title = "Kinerja",
                            icon = Icons.Rounded.BarChart,
                            colors = listOf(Color(0xFF7C74FF), Color(0xFF4F46E5)),
                            shadowColor = Color(0xFF5B54F0),
                            modifier = Modifier.weight(1f),
                            onClick = { onNavigateService(ServiceRoute.PERFORMANCE) }
                        )
                    }

                    // Bento Today Presence Card (Matches iOS Bento Punch Tiles + Pill CTA)
                    BentoTodayPresenceSection(data = data, onOpenAttendance = onOpenAttendance)

                    // Bento Attendance Summary Grid
                    BentoAttendanceSummarySection(data.attendanceSummary)

                    // Editorial Announcement Spotlight Card with Right Thumbnail
                    data.latestAnnouncement?.let { latest ->
                        EditorialAnnouncementSection(latest) {
                            onNavigateService(ServiceRoute.ANNOUNCEMENTS)
                        }
                    }
                } else if (isLoading) {
                    Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
                        SkeletonBlock(Modifier.fillMaxWidth().height(195.dp), 24.dp)
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            repeat(4) { SkeletonBlock(Modifier.weight(1f).height(76.dp), 20.dp) }
                        }
                        SkeletonBlock(Modifier.fillMaxWidth().height(210.dp), 24.dp)
                    }
                } else if (!isLoading) {
                    EmptyStateView(
                        icon = Icons.Rounded.WifiOff,
                        title = "Belum Ada Data",
                        message = "Tarik ke bawah untuk memuat ringkasan beranda terbaru."
                    )
                }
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
    BrightFintechCardSurface(cornerRadius = 24.dp) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 18.dp, vertical = 16.dp),
            verticalArrangement = Arrangement.spacedBy(11.dp)
        ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    FintechBrandGlyph()
                    Spacer(Modifier.width(8.dp))
                    Text(
                        text = "GAJI BERSIH",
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
                        imageVector = LoewixIcons.ContactlessWave,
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

                Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                    Text(
                        text = if (showSalary) payroll.gajiBersihFormatted else "Rp ••••••••",
                        fontSize = 31.sp,
                        fontWeight = FontWeight.Bold,
                        color = Color.White,
                        maxLines = 1
                    )
                    Text(
                        text = "Gaji Pokok ${if (showSalary) payroll.gajiPokokFormatted else "••••••••"}",
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.Medium,
                        color = Color.White.copy(alpha = 0.88f)
                    )
                }

                AnimatedVisibility(visible = showDetails) {
                    Surface(
                        shape = RoundedCornerShape(13.dp),
                        color = Color.White.copy(alpha = 0.16f),
                        border = BorderStroke(0.75.dp, Color.White.copy(alpha = 0.24f))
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
                                PayrollRow("Denda Keterlambatan", if (showSalary) "-${FormatHelper.rupiah(payroll.totalDenda)}" else "••••••••", Color(0xFFFFE4E6))
                            }
                            if (payroll.dendaCuti > 0) {
                                PayrollRow("Potongan Cuti", if (showSalary) "-${FormatHelper.rupiah(payroll.dendaCuti)}" else "••••••••", Color(0xFFFFE4E6))
                            }
                            if (payroll.totalCashbon > 0) {
                                PayrollRow("Cicilan Cashbon", if (showSalary) "-${FormatHelper.rupiah(payroll.totalCashbon)}" else "••••••••", Color(0xFFFFE4E6))
                            }
                        }
                    }
                }

                // Footer matching iOS: Frosted KARYAWAN pill + TGL BAYAR + DualCircleCardMark
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    Surface(
                        shape = RoundedCornerShape(11.dp),
                        color = Color.White.copy(alpha = 0.17f),
                        border = BorderStroke(0.75.dp, Color.White.copy(alpha = 0.28f)),
                        modifier = Modifier.widthIn(min = 122.dp, max = 168.dp)
                    ) {
                        Column(
                            modifier = Modifier.padding(horizontal = 12.dp, vertical = 7.dp),
                            verticalArrangement = Arrangement.spacedBy(2.dp)
                        ) {
                            Text("KARYAWAN", fontSize = 8.5.sp, fontWeight = FontWeight.Bold, letterSpacing = 1.sp, color = Color.White.copy(alpha = 0.78f))
                            Text(holderName, fontSize = 11.5.sp, fontWeight = FontWeight.Bold, color = Color.White, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        }
                    }

                    if (payroll.tanggalBayar.isNotEmpty()) {
                        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                            Text("TGL GAJIAN", fontSize = 8.5.sp, fontWeight = FontWeight.Bold, letterSpacing = 1.sp, color = Color.White.copy(alpha = 0.78f))
                            Text(
                                text = FormatHelper.compactIndonesianDate(payroll.tanggalBayar),
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.Bold,
                                color = Color.White,
                                maxLines = 1
                            )
                        }
                    }

                    Spacer(Modifier.weight(1f))

                    Box(modifier = Modifier.clickable { onOpenSlip() }) {
                        DualCircleCardMark(size = 25.dp)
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
private fun SculptedActionOrb(
    title: String,
    icon: ImageVector,
    colors: List<Color>,
    shadowColor: Color,
    modifier: Modifier = Modifier,
    onClick: () -> Unit
) {
    val c = DS.colors
    Column(
        modifier = modifier
            .clip(RoundedCornerShape(14.dp))
            .clickable { onClick() }
            .padding(vertical = 2.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        Box(
            modifier = Modifier
                .size(54.dp)
                .shadow(
                    elevation = if (c.isDark) 3.dp else 10.dp,
                    shape = CircleShape,
                    ambientColor = shadowColor,
                    spotColor = shadowColor
                )
                .clip(CircleShape)
                .background(Brush.linearGradient(colors))
                .border(
                    width = 1.2.dp,
                    brush = Brush.linearGradient(listOf(Color.White.copy(alpha = 0.65f), Color.White.copy(alpha = 0.08f))),
                    shape = CircleShape
                ),
            contentAlignment = Alignment.Center
        ) {
            Icon(icon, contentDescription = title, tint = Color.White, modifier = Modifier.size(21.dp))
        }
        Text(title, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = c.ink, maxLines = 1)
    }
}

@Composable
private fun BentoTodayPresenceSection(data: DashboardData, onOpenAttendance: () -> Unit) {
    val c = DS.colors
    val masuk = data.today.masuk
    val pulang = data.today.pulang
    val hasMasuk = masuk != null
    val hasPulang = pulang != null
    val bothDone = hasMasuk && hasPulang
    val beforeCheckOut = data.shift.isBeforeCheckOut
    val canAlsoDirectCheckout = !hasMasuk && !hasPulang && !beforeCheckOut

    val liveText = when {
        bothDone -> "Selesai Hari Ini"
        hasPulang -> "Pulang Tercatat"
        hasMasuk -> "Sedang Bekerja"
        else -> "Siap Presensi"
    }
    val liveColor = when {
        bothDone || hasPulang -> c.emerald
        hasMasuk -> c.cerulean
        else -> c.warning
    }
    val liveBg = when {
        bothDone || hasPulang -> c.emeraldTint
        hasMasuk -> c.ceruleanTint
        else -> c.warningTint
    }

    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Text("Presensi Hari Ini", fontSize = 17.5.sp, fontWeight = FontWeight.Bold, color = c.ink)
            Spacer(Modifier.weight(1f))
            Surface(
                modifier = Modifier
                    .clip(CircleShape)
                    .clickable { onOpenAttendance() },
                shape = CircleShape,
                color = c.ceruleanTint
            ) {
                Row(
                    modifier = Modifier.padding(horizontal = 10.dp, vertical = 5.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(2.dp)
                ) {
                    Text("Buka Peta", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = c.cerulean)
                    Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, contentDescription = null, tint = c.cerulean, modifier = Modifier.size(15.dp))
                }
            }
        }

        Surface(
            modifier = Modifier
                .fillMaxWidth()
                .shadow(if (c.isDark) 0.dp else 10.dp, RoundedCornerShape(24.dp), ambientColor = Color(0xFF0E3A78), spotColor = Color(0xFF0E3A78)),
            shape = RoundedCornerShape(24.dp),
            color = c.surface,
            border = BorderStroke(0.8.dp, c.border.copy(alpha = 0.85f))
        ) {
            Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(11.dp)) {
                Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Surface(shape = CircleShape, color = liveBg) {
                        Row(
                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.5.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(7.dp)
                                    .clip(CircleShape)
                                    .background(liveColor)
                            )
                            Text(liveText, fontSize = 11.5.sp, fontWeight = FontWeight.Bold, color = liveColor)
                        }
                    }
                    Spacer(Modifier.weight(1f))
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                        Icon(Icons.Rounded.Schedule, contentDescription = null, tint = c.inkTertiary, modifier = Modifier.size(13.dp))
                        Text("${data.shift.name} · ${data.shift.schedule}", fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, color = c.inkSecondary)
                    }
                }

                // Dual Sculpted Bento Punch Tiles
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    BentoPunchTile(
                        title = "Absen Masuk",
                        icon = Icons.Rounded.SouthWest,
                        punch = masuk,
                        accent = c.cerulean,
                        tintBg = if (c.isDark) Color(0xFF15243A) else Color(0xFFF0F7FF),
                        modifier = Modifier.weight(1f)
                    )
                    BentoPunchTile(
                        title = "Absen Pulang",
                        icon = Icons.Rounded.NorthEast,
                        punch = pulang,
                        accent = c.emerald,
                        tintBg = if (c.isDark) Color(0xFF122A23) else Color(0xFFEDFCF5),
                        modifier = Modifier.weight(1f)
                    )
                }

                ShiftTimelineBar(
                    schedule = data.shift.schedule,
                    masukJam = masuk?.jam,
                    pulangJam = pulang?.jam
                )

                if (!hasPulang) {
                    val isCheckIn = !hasMasuk
                    val grad = if (isCheckIn) listOf(Color(0xFF2FA8FF), Color(0xFF1275E8)) else listOf(Color(0xFF1ED898), Color(0xFF07A674))
                    val shadowTint = if (isCheckIn) c.cerulean else c.emerald

                    Surface(
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(45.dp)
                            .shadow(if (c.isDark) 2.dp else 10.dp, CircleShape, ambientColor = shadowTint, spotColor = shadowTint)
                            .clip(CircleShape)
                            .clickable { onOpenAttendance() },
                        shape = CircleShape,
                        color = Color.Transparent
                    ) {
                        Row(
                            modifier = Modifier
                                .fillMaxSize()
                                .background(Brush.horizontalGradient(grad))
                                .padding(start = 16.dp, end = 9.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Icon(
                                imageVector = if (isCheckIn) Icons.Rounded.CameraAlt else Icons.AutoMirrored.Rounded.Logout,
                                contentDescription = null,
                                tint = Color.White,
                                modifier = Modifier.size(18.dp)
                            )
                            Spacer(Modifier.width(10.dp))
                            Text(
                                text = if (isCheckIn) "Absen Masuk Sekarang" else "Absen Pulang Sekarang",
                                fontSize = 14.5.sp,
                                fontWeight = FontWeight.Bold,
                                color = Color.White,
                                modifier = Modifier.weight(1f)
                            )
                            Box(
                                modifier = Modifier
                                    .size(28.dp)
                                    .clip(CircleShape)
                                    .background(Color.White.copy(alpha = 0.24f)),
                                contentAlignment = Alignment.Center
                            ) {
                                Icon(Icons.AutoMirrored.Rounded.ArrowForward, contentDescription = null, tint = Color.White, modifier = Modifier.size(15.dp))
                            }
                        }
                    }

                    if (canAlsoDirectCheckout) {
                        Surface(
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(45.dp)
                                .shadow(if (c.isDark) 2.dp else 10.dp, CircleShape, ambientColor = c.emerald, spotColor = c.emerald)
                                .clip(CircleShape)
                                .clickable { onOpenAttendance() },
                            shape = CircleShape,
                            color = Color.Transparent
                        ) {
                            Row(
                                modifier = Modifier
                                    .fillMaxSize()
                                    .background(Brush.horizontalGradient(listOf(Color(0xFF1ED898), Color(0xFF07A674))))
                                    .padding(start = 16.dp, end = 9.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Icon(
                                    imageVector = Icons.AutoMirrored.Rounded.Logout,
                                    contentDescription = null,
                                    tint = Color.White,
                                    modifier = Modifier.size(18.dp)
                                )
                                Spacer(Modifier.width(10.dp))
                                Text(
                                    text = "Absen Pulang Sekarang",
                                    fontSize = 14.5.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = Color.White,
                                    modifier = Modifier.weight(1f)
                                )
                                Box(
                                    modifier = Modifier
                                        .size(28.dp)
                                        .clip(CircleShape)
                                        .background(Color.White.copy(alpha = 0.24f)),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Icon(Icons.AutoMirrored.Rounded.ArrowForward, contentDescription = null, tint = Color.White, modifier = Modifier.size(15.dp))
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
private fun BentoPunchTile(
    title: String,
    icon: ImageVector,
    punch: AttendancePunch?,
    accent: Color,
    tintBg: Color,
    modifier: Modifier = Modifier
) {
    val c = DS.colors
    val recorded = punch != null
    Surface(
        modifier = modifier,
        shape = RoundedCornerShape(17.dp),
        color = if (recorded) tintBg else c.surfaceMuted.copy(alpha = 0.72f),
        border = BorderStroke(0.8.dp, if (recorded) accent.copy(alpha = 0.20f) else c.border.copy(alpha = 0.6f))
    ) {
        Column(modifier = Modifier.padding(11.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Box(
                    modifier = Modifier.size(18.dp).clip(CircleShape).background(if (recorded) accent else c.inkTertiary.copy(alpha = 0.3f)),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(icon, contentDescription = null, tint = Color.White, modifier = Modifier.size(11.dp))
                }
                Text(title, fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, color = c.inkSecondary, maxLines = 1)
            }

            if (punch != null) {
                Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(3.dp)) {
                    Text(FormatHelper.shortTime(punch.jam), fontSize = 21.sp, fontWeight = FontWeight.Bold, color = c.ink)
                    Text("WIB", fontSize = 10.5.sp, fontWeight = FontWeight.Bold, color = c.inkSecondary, modifier = Modifier.padding(bottom = 2.dp))
                }
                VerificationBadge(punch.verif)
            } else {
                Text("--:--", fontSize = 21.sp, fontWeight = FontWeight.Bold, color = c.inkTertiary)
                Text("Belum absen", fontSize = 11.sp, fontWeight = FontWeight.Medium, color = c.inkTertiary)
            }
        }
    }
}

@Composable
private fun BentoAttendanceSummarySection(summary: AttendanceSummary) {
    val c = DS.colors
    val ratio = if (summary.totalHariKerja > 0) (summary.jumlahHadir.toDouble() / summary.totalHariKerja.toDouble()).coerceIn(0.0, 1.0) else 0.0
    val pct = (ratio * 100).toInt()
    val ringColors = when {
        pct >= 85 -> listOf(Color(0xFF2CE6AE), Color(0xFF09B382))
        pct >= 60 -> listOf(Color(0xFF35B2FF), Color(0xFF1674EB))
        else -> listOf(Color(0xFFFFB830), Color(0xFFF57C00))
    }

    Column(verticalArrangement = Arrangement.spacedBy(11.dp)) {
        Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Text("Ringkasan Kehadiran", fontSize = 17.5.sp, fontWeight = FontWeight.Bold, color = c.ink)
            Spacer(Modifier.weight(1f))
            Surface(shape = CircleShape, color = c.surfaceMuted) {
                Text(summary.periode, fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, color = c.inkSecondary, modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.5.dp))
            }
        }

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .height(IntrinsicSize.Min),
            horizontalArrangement = Arrangement.spacedBy(11.dp)
        ) {
            // Left Hero Ring Tile
            Surface(
                modifier = Modifier
                    .weight(1f)
                    .fillMaxHeight()
                    .shadow(if (c.isDark) 0.dp else 8.dp, RoundedCornerShape(22.dp), ambientColor = Color(0xFF0E3A78), spotColor = Color(0xFF0E3A78)),
                shape = RoundedCornerShape(22.dp),
                color = c.surface,
                border = BorderStroke(0.8.dp, c.border.copy(alpha = 0.85f))
            ) {
                Column(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(
                            Brush.linearGradient(
                                if (c.isDark) listOf(c.surface, Color(0xFF132036))
                                else listOf(Color.White, Color(0xFFF4F9FF))
                            )
                        )
                        .padding(vertical = 16.dp, horizontal = 10.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.SpaceBetween
                ) {
                    Box(modifier = Modifier.size(96.dp), contentAlignment = Alignment.Center) {
                        val track = c.surfaceMuted
                        Canvas(modifier = Modifier.fillMaxSize()) {
                            val stroke = 11.dp.toPx()
                            val inset = stroke / 2f
                            val arcSize = Size(size.width - stroke, size.height - stroke)
                            drawArc(track, -90f, 360f, false, Offset(inset, inset), arcSize, style = Stroke(stroke, cap = StrokeCap.Round))
                            drawArc(
                                brush = Brush.sweepGradient(ringColors + ringColors.first()),
                                startAngle = -90f,
                                sweepAngle = (360f * ratio.toFloat()),
                                useCenter = false,
                                topLeft = Offset(inset, inset),
                                size = arcSize,
                                style = Stroke(stroke, cap = StrokeCap.Round)
                            )
                        }
                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            Text("$pct%", fontSize = 22.sp, fontWeight = FontWeight.Bold, color = c.ink)
                            Text("Hadir", fontSize = 10.5.sp, fontWeight = FontWeight.SemiBold, color = c.inkSecondary)
                        }
                    }
                    Spacer(Modifier.height(8.dp))
                    Text("${summary.jumlahHadir} dari ${summary.totalHariKerja} hari", fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, color = c.inkSecondary)
                }
            }

            // Right Bento Column
            Column(
                modifier = Modifier
                    .weight(1f)
                    .fillMaxHeight(),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    BentoStatChip(
                        icon = Icons.Rounded.Verified,
                        label = "Hadir",
                        value = "${summary.jumlahHadir}",
                        unit = "hr",
                        accent = c.cerulean,
                        bg = if (c.isDark) Color(0xFF15253D) else Color(0xFFEEF6FF),
                        modifier = Modifier.weight(1f)
                    )
                    BentoStatChip(
                        icon = Icons.Rounded.EventAvailable,
                        label = "Cuti/Izin",
                        value = "${summary.jumlahIzinSakit}",
                        unit = "hr",
                        accent = c.emerald,
                        bg = if (c.isDark) Color(0xFF122B24) else Color(0xFFEAFBF3),
                        modifier = Modifier.weight(1f)
                    )
                }

                val isLate = summary.totalMenitTerlambat > 0
                val lateAccent = if (isLate) c.warning else c.emerald
                val lateBg = if (isLate) {
                    if (c.isDark) Color(0xFF2C2211) else Color(0xFFFFF8EB)
                } else {
                    if (c.isDark) Color(0xFF122B24) else Color(0xFFEAFBF3)
                }
                Surface(
                    modifier = Modifier.fillMaxWidth().weight(1f),
                    shape = RoundedCornerShape(18.dp),
                    color = lateBg,
                    border = BorderStroke(0.8.dp, lateAccent.copy(alpha = 0.22f))
                ) {
                    Row(
                        modifier = Modifier.padding(horizontal = 12.dp, vertical = 11.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        Box(
                            modifier = Modifier.size(34.dp).clip(RoundedCornerShape(10.dp)).background(lateAccent.copy(alpha = 0.16f)),
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(if (isLate) Icons.Rounded.Schedule else Icons.Rounded.AutoAwesome, null, tint = lateAccent, modifier = Modifier.size(17.dp))
                        }
                        Column {
                            Text(if (isLate) "Terlambat" else "Kedisiplinan", fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = c.inkSecondary)
                            if (isLate) {
                                Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(3.dp)) {
                                    Text("${summary.totalMenitTerlambat}", fontSize = 18.sp, fontWeight = FontWeight.Bold, color = lateAccent)
                                    Text("menit", fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = lateAccent.copy(alpha = 0.85f), modifier = Modifier.padding(bottom = 1.dp))
                                }
                            } else {
                                Text("Tepat Waktu", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = lateAccent)
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun BentoStatChip(
    icon: ImageVector,
    label: String,
    value: String,
    unit: String,
    accent: Color,
    bg: Color,
    modifier: Modifier = Modifier
) {
    val c = DS.colors
    Surface(
        modifier = modifier,
        shape = RoundedCornerShape(18.dp),
        color = bg,
        border = BorderStroke(0.8.dp, accent.copy(alpha = 0.18f))
    ) {
        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Box(
                modifier = Modifier.size(28.dp).clip(CircleShape).background(accent.copy(alpha = 0.15f)),
                contentAlignment = Alignment.Center
            ) {
                Icon(icon, contentDescription = null, tint = accent, modifier = Modifier.size(14.dp))
            }
            Column(verticalArrangement = Arrangement.spacedBy(1.dp)) {
                Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text(value, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = c.ink)
                    Text(unit, fontSize = 10.5.sp, fontWeight = FontWeight.SemiBold, color = c.inkSecondary, modifier = Modifier.padding(bottom = 2.dp))
                }
                Text(label, fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = c.inkSecondary, maxLines = 1)
            }
        }
    }
}

@Composable
private fun EditorialAnnouncementSection(item: AnnouncementItem, onClick: () -> Unit) {
    val c = DS.colors
    val isUrgent = item.jenis.equals("urgent", ignoreCase = true)
    val accent = if (isUrgent) c.danger else c.cerulean
    val pillBg = if (isUrgent) c.dangerTint else c.ceruleanTint

    Column(verticalArrangement = Arrangement.spacedBy(11.dp)) {
        Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Text("Pengumuman", fontSize = 17.5.sp, fontWeight = FontWeight.Bold, color = c.ink)
            Spacer(Modifier.weight(1f))
            Row(
                modifier = Modifier
                    .clip(RoundedCornerShape(8.dp))
                    .clickable { onClick() }
                    .padding(horizontal = 4.dp, vertical = 2.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text("Lihat Semua", fontSize = 12.5.sp, fontWeight = FontWeight.SemiBold, color = c.cerulean)
                Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, contentDescription = null, tint = c.cerulean, modifier = Modifier.size(16.dp))
            }
        }

        Surface(
            modifier = Modifier
                .fillMaxWidth()
                .shadow(if (c.isDark) 0.dp else 10.dp, RoundedCornerShape(24.dp), ambientColor = Color(0xFF0E3A78), spotColor = Color(0xFF0E3A78))
                .clip(RoundedCornerShape(24.dp))
                .clickable { onClick() },
            shape = RoundedCornerShape(24.dp),
            color = c.surface,
            border = BorderStroke(0.8.dp, c.border.copy(alpha = 0.85f))
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(
                        Brush.radialGradient(
                            colors = listOf(accent.copy(alpha = if (c.isDark) 0.12f else 0.065f), Color.Transparent),
                            center = Offset(0f, 0f),
                            radius = 520f
                        )
                    )
                    .padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                Row(verticalAlignment = Alignment.Top, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(7.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            Surface(shape = CircleShape, color = pillBg) {
                                Row(
                                    modifier = Modifier.padding(horizontal = 8.5.dp, vertical = 3.5.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(4.dp)
                                ) {
                                    Icon(if (isUrgent) Icons.Rounded.LocalFireDepartment else Icons.Rounded.Campaign, null, tint = accent, modifier = Modifier.size(11.dp))
                                    Text(item.jenisLabel.uppercase(), fontSize = 9.5.sp, fontWeight = FontWeight.ExtraBold, letterSpacing = 0.8.sp, color = accent)
                                }
                            }
                            Text(item.createdAtLabel, fontSize = 11.sp, color = c.inkTertiary, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        }
                        Text(item.judul, fontSize = 15.5.sp, fontWeight = FontWeight.Bold, color = c.ink, maxLines = 2, overflow = TextOverflow.Ellipsis)
                        if (item.snippet.isNotEmpty()) {
                            Text(item.snippet, fontSize = 12.5.sp, color = c.inkSecondary, lineHeight = 17.sp, maxLines = 2, overflow = TextOverflow.Ellipsis)
                        }
                    }

                    if (!item.gambarUrl.isNullOrBlank()) {
                        Box(modifier = Modifier.shadow(4.dp, RoundedCornerShape(16.dp), ambientColor = Color(0xFF0E3A78), spotColor = Color(0xFF0E3A78))) {
                            FaceThumbnail(urlString = item.gambarUrl, size = 78.dp, cornerRadius = 16.dp)
                        }
                    }
                }

                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                    Text("Baca selengkapnya", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = accent)
                    Icon(Icons.AutoMirrored.Rounded.ArrowForward, contentDescription = null, tint = accent, modifier = Modifier.size(13.dp))
                }
            }
        }
    }
}
