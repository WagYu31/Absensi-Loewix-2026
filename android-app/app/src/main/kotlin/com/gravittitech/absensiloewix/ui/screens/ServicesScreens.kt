package com.gravittitech.absensiloewix.ui.screens

import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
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
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.AccountBalanceWallet
import androidx.compose.material.icons.rounded.AddCircle
import androidx.compose.material.icons.rounded.BarChart
import androidx.compose.material.icons.rounded.Cake
import androidx.compose.material.icons.rounded.CalendarMonth
import androidx.compose.material.icons.rounded.Campaign
import androidx.compose.material.icons.rounded.DateRange
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.OpenInNew
import androidx.compose.material.icons.rounded.PhotoLibrary
import androidx.compose.material.icons.rounded.Visibility
import androidx.compose.material.icons.rounded.VisibilityOff
import androidx.compose.material.icons.rounded.WifiTethering
import androidx.compose.material3.DatePicker
import androidx.compose.material3.DatePickerDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.material3.rememberDatePickerState
import androidx.compose.runtime.Composable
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
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil3.compose.SubcomposeAsyncImage
import com.gravittitech.absensiloewix.core.FormatHelper
import com.gravittitech.absensiloewix.data.AuthStore
import com.gravittitech.absensiloewix.models.AnnouncementItem
import com.gravittitech.absensiloewix.models.CalendarData
import com.gravittitech.absensiloewix.models.CalendarEvent
import com.gravittitech.absensiloewix.models.CashbonData
import com.gravittitech.absensiloewix.models.EmployeePerformance
import com.gravittitech.absensiloewix.models.LeavesData
import com.gravittitech.absensiloewix.models.PayslipData
import com.gravittitech.absensiloewix.models.PayslipLineItem
import com.gravittitech.absensiloewix.models.PerformanceData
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
import com.gravittitech.absensiloewix.ui.theme.NoticeTone
import com.gravittitech.absensiloewix.ui.theme.StatusPill
import com.gravittitech.absensiloewix.ui.theme.StepperBarCard
import com.gravittitech.absensiloewix.ui.theme.WorkflowStatusBadge
import java.io.ByteArrayOutputStream
import java.time.Instant
import java.time.LocalDate
import java.time.YearMonth
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter
import kotlinx.coroutines.launch

@Composable
fun ServicesHubScreen(onNavigate: (ServiceRoute) -> Unit) {
    val c = DS.colors
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(c.canvas)
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(220.dp)
                .background(
                    Brush.verticalGradient(
                        listOf(
                            c.cerulean.copy(alpha = if (c.isDark) 0.14f else 0.08f),
                            c.canvas.copy(alpha = 0f)
                        )
                    )
                )
        )
        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .statusBarsPadding()
                .padding(start = 18.dp, end = 18.dp, top = 12.dp, bottom = 124.dp),
            verticalArrangement = Arrangement.spacedBy(20.dp)
        ) {
            Text("Layanan", fontSize = 28.sp, fontWeight = FontWeight.Bold, color = c.ink)

            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                FeaturedServiceCard(
                    eyebrow = "KEUANGAN",
                    title = "Slip Gaji",
                    subtitle = "Rincian & potongan",
                    icon = Icons.Rounded.Description,
                    colors = listOf(Color(0xFF15BD7B), Color(0xFF07895C)),
                    modifier = Modifier.weight(1f),
                    onClick = { onNavigate(ServiceRoute.PAYSLIP) }
                )
                FeaturedServiceCard(
                    eyebrow = "EVALUASI",
                    title = "Kinerja Saya",
                    subtitle = "Skor & peringkat tim",
                    icon = Icons.Rounded.BarChart,
                    colors = listOf(Color(0xFF2FA0FF), Color(0xFF1271E5)),
                    modifier = Modifier.weight(1f),
                    onClick = { onNavigate(ServiceRoute.PERFORMANCE) }
                )
            }

            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                LoewixSectionHeader("Pengajuan & Keuangan", dotColor = c.emerald)
                LoewixCard(padding = 0.dp) {
                    ServiceListRow(
                        icon = Icons.Rounded.DateRange,
                        tint = c.warning,
                        bg = c.warningTint,
                        title = "Cuti & Izin",
                        subtitle = "Pantau kuota tahunan dan ajukan izin",
                        onClick = { onNavigate(ServiceRoute.LEAVE) }
                    )
                    HorizontalDivider(color = c.border)
                    ServiceListRow(
                        icon = Icons.Rounded.AccountBalanceWallet,
                        tint = c.emerald,
                        bg = c.emeraldTint,
                        title = "Cashbon",
                        subtitle = "Pengajuan pinjaman karyawan & cicilan",
                        onClick = { onNavigate(ServiceRoute.CASHBON) }
                    )
                }
            }

            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                LoewixSectionHeader("Jadwal & Informasi", dotColor = c.cerulean)
                LoewixCard(padding = 0.dp) {
                    ServiceListRow(
                        icon = Icons.Rounded.CalendarMonth,
                        tint = c.cerulean,
                        bg = c.ceruleanTint,
                        title = "Kalender Kerja",
                        subtitle = "Hari libur nasional, acara kantor & ulang tahun",
                        onClick = { onNavigate(ServiceRoute.CALENDAR) }
                    )
                    HorizontalDivider(color = c.border)
                    ServiceListRow(
                        icon = Icons.Rounded.Campaign,
                        tint = c.danger,
                        bg = c.dangerTint,
                        title = "Pengumuman",
                        subtitle = "Info penting dan pembaruan internal perusahaan",
                        onClick = { onNavigate(ServiceRoute.ANNOUNCEMENTS) }
                    )
                }
            }
        }
    }
}

@Composable
private fun FeaturedServiceCard(
    eyebrow: String,
    title: String,
    subtitle: String,
    icon: ImageVector,
    colors: List<Color>,
    modifier: Modifier,
    onClick: () -> Unit
) {
    Surface(
        modifier = modifier
            .clip(RoundedCornerShape(22.dp))
            .clickable { onClick() },
        shape = RoundedCornerShape(22.dp),
        color = Color.Transparent,
        shadowElevation = 6.dp
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .background(Brush.linearGradient(colors))
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
                Box(
                    modifier = Modifier
                        .size(36.dp)
                        .clip(RoundedCornerShape(10.dp))
                        .background(Color.White.copy(alpha = 0.22f)),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(icon, contentDescription = null, tint = Color.White, modifier = Modifier.size(19.dp))
                }
                Text(eyebrow, fontSize = 9.5.sp, fontWeight = FontWeight.ExtraBold, letterSpacing = 1.sp, color = Color.White.copy(alpha = 0.85f))
            }
            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(title, fontSize = 16.5.sp, fontWeight = FontWeight.Bold, color = Color.White)
                Text(subtitle, fontSize = 11.5.sp, color = Color.White.copy(alpha = 0.85f))
            }
        }
    }
}

@Composable
private fun ServiceListRow(
    icon: ImageVector,
    tint: Color,
    bg: Color,
    title: String,
    subtitle: String,
    onClick: () -> Unit
) {
    val c = DS.colors
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable { onClick() }
            .padding(horizontal = 16.dp, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Box(
            modifier = Modifier
                .size(40.dp)
                .clip(RoundedCornerShape(11.dp))
                .background(bg),
            contentAlignment = Alignment.Center
        ) {
            Icon(icon, contentDescription = null, tint = tint, modifier = Modifier.size(20.dp))
        }
        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(title, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = c.ink)
            Text(subtitle, fontSize = 12.sp, color = c.inkSecondary)
        }
        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, contentDescription = null, tint = c.inkTertiary)
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ServiceDetailScaffold(
    title: String,
    onBack: () -> Unit,
    content: @Composable () -> Unit
) {
    val c = DS.colors
    Column(modifier = Modifier.fillMaxSize().background(c.canvas)) {
        TopAppBar(
            title = { Text(title, fontWeight = FontWeight.Bold, fontSize = 18.sp) },
            navigationIcon = {
                IconButton(onClick = onBack) {
                    Icon(Icons.AutoMirrored.Rounded.ArrowBack, contentDescription = "Kembali")
                }
            },
            colors = TopAppBarDefaults.topAppBarColors(
                containerColor = c.surface,
                titleContentColor = c.ink,
                navigationIconContentColor = c.cerulean
            )
        )
        HorizontalDivider(color = c.border)
        Box(modifier = Modifier.fillMaxSize()) { content() }
    }
}

// MARK: - 1. Slip Gaji

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PayslipScreen(authStore: AuthStore, onBack: () -> Unit) {
    val c = DS.colors
    val scope = rememberCoroutineScope()
    val token by authStore.token.collectAsState()
    val now = remember { LocalDate.now(FormatHelper.wibZone) }
    var month by remember { mutableIntStateOf(now.monthValue) }
    var year by remember { mutableIntStateOf(now.year) }
    var slip by remember { mutableStateOf<PayslipData?>(null) }
    var isLoading by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    var showSalary by remember { mutableStateOf(false) }

    suspend fun load() {
        val tok = token ?: return
        isLoading = true; error = null
        try {
            slip = authStore.api.fetchPayslip(tok, month, year)
        } catch (err: Throwable) {
            authStore.handleUnauthorizedIfNeeded(err)
            error = err.message ?: "Gagal memuat slip gaji."
        } finally { isLoading = false }
    }

    LaunchedEffect(token, month, year) { if (token != null) load() }

    ServiceDetailScaffold("Slip Gaji", onBack) {
        PullToRefreshBox(isRefreshing = isLoading, onRefresh = { scope.launch { load() } }) {
            Column(
                modifier = Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(18.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                StepperBarCard(
                    title = "${FormatHelper.monthName(month)} $year",
                    accentColor = c.emerald,
                    tintColor = c.emeraldTint,
                    onPrevious = { if (month == 1) { month = 12; year-- } else month-- },
                    onNext = { if (month == 12) { month = 1; year++ } else month++ }
                )

                if (error != null) InlineNotice(error!!, NoticeTone.ERROR)

                slip?.let { s ->
                    Surface(
                        modifier = Modifier.fillMaxWidth(),
                        shape = RoundedCornerShape(24.dp),
                        color = Color.Transparent,
                        shadowElevation = 8.dp
                    ) {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .background(Brush.linearGradient(listOf(Color(0xFF08B281), Color(0xFF16D296), Color(0xFF2CE6AE))))
                                .padding(18.dp),
                            verticalArrangement = Arrangement.spacedBy(14.dp)
                        ) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                FintechBrandGlyph()
                                Spacer(Modifier.width(8.dp))
                                Text("TAKE HOME PAY", fontSize = 10.5.sp, fontWeight = FontWeight.ExtraBold, letterSpacing = 1.2.sp, color = Color.White, modifier = Modifier.weight(1f))
                                Text(s.periodeLabel, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Color.White.copy(alpha = 0.9f))
                                Spacer(Modifier.width(8.dp))
                                Box(
                                    modifier = Modifier.size(30.dp).clip(CircleShape).background(Color.White.copy(alpha = 0.22f)).clickable { showSalary = !showSalary },
                                    contentAlignment = Alignment.Center
                                ) {
                                    Icon(if (showSalary) Icons.Rounded.Visibility else Icons.Rounded.VisibilityOff, null, tint = Color.White, modifier = Modifier.size(16.dp))
                                }
                            }
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                EMVSmartChip()
                                Icon(Icons.Rounded.WifiTethering, null, tint = Color.White.copy(alpha = 0.88f), modifier = Modifier.size(18.dp))
                                Spacer(Modifier.weight(1f))
                                Surface(shape = CircleShape, color = Color.White.copy(alpha = 0.2f)) {
                                    Text("NIK ${s.nik}", fontSize = 11.sp, fontWeight = FontWeight.Bold, color = Color.White, modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp))
                                }
                            }
                            Text(if (showSalary) s.gajiBersihFormatted else "Rp ••••••••", fontSize = 30.sp, fontWeight = FontWeight.Bold, color = Color.White)
                            Text("${s.nama.uppercase()} · Bayar ${s.tanggalBayar}", fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, color = Color.White.copy(alpha = 0.9f))
                        }
                    }

                    BreakdownCard("Pendapatan", c.emerald, s.pendapatan, "Total Pendapatan", s.subtotalPendapatanFormatted, c.emerald)
                    BreakdownCard("Potongan", c.danger, s.potongan, "Total Potongan", s.subtotalPotonganFormatted, c.danger, emptyText = "Tidak ada potongan bulan ini.")

                    LoewixCard(padding = 15.dp) {
                        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            LoewixSectionHeader("Kuota Cuti Tahunan", dotColor = c.warning)
                            Spacer(Modifier.height(2.dp))
                            KeyValueRow("Jatah Tahunan", "${s.infoCuti.jatah} hari")
                            KeyValueRow("Terpakai YTD", "${s.infoCuti.terpakaiYtd} hari")
                            KeyValueRow("Hari Kena Denda", "${s.infoCuti.hariKenaDenda} hari")
                        }
                    }
                    LoewixCard(padding = 15.dp) {
                        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            LoewixSectionHeader("Rekening Pembayaran", dotColor = c.cerulean)
                            Spacer(Modifier.height(2.dp))
                            KeyValueRow("Bank", s.namaBank)
                            KeyValueRow("No. Rekening", s.nomorRekening)
                            KeyValueRow("Jabatan", s.jabatan)
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun BreakdownCard(
    title: String,
    dotColor: Color,
    items: List<PayslipLineItem>,
    totalLabel: String,
    totalValue: String,
    valueColor: Color,
    emptyText: String? = null
) {
    val c = DS.colors
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        LoewixSectionHeader(title, dotColor)
        LoewixCard(padding = 15.dp) {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                if (items.isEmpty() && emptyText != null) {
                    Text(emptyText, fontSize = 13.sp, color = c.inkTertiary)
                } else {
                    items.forEach { item ->
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                            Text(item.deskripsi, fontSize = 13.sp, color = c.inkSecondary, modifier = Modifier.weight(1f))
                            Text(item.jumlahFormatted, fontSize = 13.5.sp, fontWeight = FontWeight.SemiBold, color = c.ink)
                        }
                    }
                }
                HorizontalDivider(color = c.border)
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    Text(totalLabel, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = c.ink)
                    Text(totalValue, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = valueColor)
                }
            }
        }
    }
}

@Composable
private fun KeyValueRow(label: String, value: String) {
    val c = DS.colors
    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
        Text(label, fontSize = 13.sp, color = c.inkSecondary)
        Text(value.ifEmpty { "-" }, fontSize = 13.5.sp, fontWeight = FontWeight.SemiBold, color = c.ink)
    }
}

// MARK: - 2. Cuti & Izin

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LeaveScreen(authStore: AuthStore, onBack: () -> Unit) {
    val c = DS.colors
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val token by authStore.token.collectAsState()
    var year by remember { mutableIntStateOf(LocalDate.now(FormatHelper.wibZone).year) }
    var data by remember { mutableStateOf<LeavesData?>(null) }
    var isLoading by remember { mutableStateOf(false) }
    var notice by remember { mutableStateOf<String?>(null) }
    var noticeTone by remember { mutableStateOf(NoticeTone.INFO) }
    var showCreateSheet by remember { mutableStateOf(false) }

    suspend fun load() {
        val tok = token ?: return
        isLoading = true
        try { data = authStore.api.fetchLeaves(tok, year) }
        catch (err: Throwable) {
            authStore.handleUnauthorizedIfNeeded(err)
            noticeTone = NoticeTone.ERROR; notice = err.message
        } finally { isLoading = false }
    }

    LaunchedEffect(token, year) { if (token != null) load() }

    ServiceDetailScaffold("Cuti & Izin", onBack) {
        PullToRefreshBox(isRefreshing = isLoading, onRefresh = { scope.launch { load() } }) {
            Column(
                modifier = Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(18.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                StepperBarCard("Tahun $year", onPrevious = { year-- }, onNext = { year++ })
                if (notice != null) InlineNotice(notice!!, noticeTone)

                data?.let { d ->
                    val ratio = if (d.stats.jatah > 0) (d.stats.terpakaiPotong.toDouble() / d.stats.jatah.toDouble()).coerceIn(0.0, 1.0) else 0.0
                    LoewixCard(padding = 16.dp) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                            Box(contentAlignment = Alignment.Center) {
                                LoewixProgressRing(progress = ratio, color = c.warning, size = 78.dp, strokeWidth = 8.dp)
                                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                    Text("${d.stats.sisa}", fontSize = 20.sp, fontWeight = FontWeight.Bold, color = c.ink)
                                    Text("Sisa", fontSize = 10.sp, color = c.inkTertiary)
                                }
                            }
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                KeyValueRow("Jatah Tahunan", "${d.stats.jatah} hari")
                                KeyValueRow("Terpakai (Potong)", "${d.stats.terpakaiPotong} hari")
                                KeyValueRow("Cuti Khusus", "${d.stats.cutiKhusus} hari")
                            }
                        }
                    }

                    LoewixPrimaryButton("Ajukan Cuti / Izin", onClick = { showCreateSheet = true }, icon = Icons.Rounded.AddCircle)

                    LoewixSectionHeader("Riwayat Pengajuan", c.warning, "${d.items.size} data")
                    if (d.items.isEmpty()) {
                        EmptyStateView(Icons.Rounded.DateRange, "Belum Ada Pengajuan", "Belum ada pengajuan cuti atau izin tercatat di tahun $year.")
                    } else {
                        d.items.forEach { item ->
                            LoewixCard(padding = 14.dp) {
                                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                    Row(verticalAlignment = Alignment.CenterVertically) {
                                        Column(modifier = Modifier.weight(1f)) {
                                            Text(item.jenisLabel, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = c.ink)
                                            Text("${item.tglMulaiId} – ${item.tglSelesaiId} · ${item.durasiHari} hari", fontSize = 12.sp, color = c.cerulean)
                                        }
                                        WorkflowStatusBadge(item.verif)
                                    }
                                    if (item.keterangan.isNotEmpty()) Text(item.keterangan, fontSize = 13.sp, color = c.inkSecondary)
                                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                        Text(if (item.potongGaji) "Potong kuota / gaji" else "Tidak potong gaji", fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, color = if (item.potongGaji) c.warning else c.emerald)
                                        Text(item.createdAtLabel, fontSize = 11.sp, color = c.inkTertiary)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    if (showCreateSheet) {
        var jenis by remember { mutableStateOf("cuti") }
        var startDate by remember { mutableStateOf(LocalDate.now(FormatHelper.wibZone)) }
        var endDate by remember { mutableStateOf(LocalDate.now(FormatHelper.wibZone)) }
        var showStartPicker by remember { mutableStateOf(false) }
        var showEndPicker by remember { mutableStateOf(false) }
        var keterangan by remember { mutableStateOf("") }
        var buktiBytes by remember { mutableStateOf<ByteArray?>(null) }
        var submitting by remember { mutableStateOf(false) }
        var errText by remember { mutableStateOf<String?>(null) }

        val picker = rememberLauncherForActivityResult(ActivityResultContracts.GetContent()) { uri: Uri? ->
            if (uri != null) {
                buktiBytes = context.contentResolver.openInputStream(uri)?.use { stream ->
                    val bmp = BitmapFactory.decodeStream(stream) ?: return@use null
                    ByteArrayOutputStream().apply { bmp.compress(Bitmap.CompressFormat.JPEG, 82, this) }.toByteArray()
                }
            }
        }

        ModalBottomSheet(onDismissRequest = { if (!submitting) showCreateSheet = false }, containerColor = c.surface) {
            Column(modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp).padding(bottom = 28.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text("Ajukan Cuti / Izin", fontSize = 18.sp, fontWeight = FontWeight.Bold, color = c.ink)
                if (errText != null) InlineNotice(errText!!, NoticeTone.ERROR)

                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    listOf("cuti" to "Cuti", "izin" to "Izin", "sakit" to "Sakit", "cuti_khusus" to "Khusus").forEach { (code, lbl) ->
                        val active = jenis == code
                        Surface(
                            modifier = Modifier.weight(1f).clip(CircleShape).clickable { jenis = code },
                            shape = CircleShape,
                            color = if (active) c.cerulean else c.surfaceMuted
                        ) {
                            Text(lbl, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = if (active) Color.White else c.inkSecondary, textAlign = TextAlign.Center, modifier = Modifier.padding(vertical = 8.dp))
                        }
                    }
                }

                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    OutlinedButton(onClick = { showStartPicker = true }, modifier = Modifier.weight(1f)) {
                        Text("Mulai: ${FormatHelper.formatDateId(startDate)}", fontSize = 12.sp)
                    }
                    OutlinedButton(onClick = { showEndPicker = true }, modifier = Modifier.weight(1f)) {
                        Text("Selesai: ${FormatHelper.formatDateId(endDate)}", fontSize = 12.sp)
                    }
                }

                OutlinedTextField(value = keterangan, onValueChange = { keterangan = it }, label = { Text("Alasan cuti / izin") }, minLines = 2, modifier = Modifier.fillMaxWidth())

                OutlinedButton(onClick = { picker.launch("image/*") }, modifier = Modifier.fillMaxWidth()) {
                    Icon(Icons.Rounded.PhotoLibrary, null, modifier = Modifier.size(18.dp))
                    Spacer(Modifier.width(8.dp))
                    Text(if (buktiBytes == null) "Lampirkan Foto Bukti (Opsional)" else "Foto Bukti Terlampir (Ganti)")
                }

                LoewixPrimaryButton(
                    text = if (submitting) "Mengirim..." else "Kirim Pengajuan",
                    enabled = !submitting && keterangan.trim().isNotEmpty(),
                    onClick = {
                        val tok = token ?: return@LoewixPrimaryButton
                        scope.launch {
                            submitting = true; errText = null
                            try {
                                val fmt = DateTimeFormatter.ISO_LOCAL_DATE
                                val msg = authStore.api.createLeave(tok, startDate.format(fmt), endDate.format(fmt), jenis, keterangan.trim(), buktiBytes)
                                noticeTone = NoticeTone.SUCCESS; notice = msg
                                showCreateSheet = false
                                load()
                            } catch (err: Throwable) {
                                errText = err.message ?: "Gagal mengirim pengajuan."
                            } finally { submitting = false }
                        }
                    }
                )
            }
        }

        if (showStartPicker) {
            val state = rememberDatePickerState(initialSelectedDateMillis = startDate.atStartOfDay(ZoneOffset.UTC).toInstant().toEpochMilli())
            DatePickerDialog(
                onDismissRequest = { showStartPicker = false },
                confirmButton = {
                    TextButton(onClick = {
                        state.selectedDateMillis?.let { ms ->
                            val picked = Instant.ofEpochMilli(ms).atZone(ZoneOffset.UTC).toLocalDate()
                            startDate = picked
                            if (endDate.isBefore(picked)) endDate = picked
                        }
                        showStartPicker = false
                    }) { Text("Pilih") }
                },
                dismissButton = { TextButton(onClick = { showStartPicker = false }) { Text("Batal") } }
            ) { DatePicker(state = state) }
        }
        if (showEndPicker) {
            val state = rememberDatePickerState(initialSelectedDateMillis = endDate.atStartOfDay(ZoneOffset.UTC).toInstant().toEpochMilli())
            DatePickerDialog(
                onDismissRequest = { showEndPicker = false },
                confirmButton = {
                    TextButton(onClick = {
                        state.selectedDateMillis?.let { ms ->
                            val picked = Instant.ofEpochMilli(ms).atZone(ZoneOffset.UTC).toLocalDate()
                            endDate = if (picked.isBefore(startDate)) startDate else picked
                        }
                        showEndPicker = false
                    }) { Text("Pilih") }
                },
                dismissButton = { TextButton(onClick = { showEndPicker = false }) { Text("Batal") } }
            ) { DatePicker(state = state) }
        }
    }
}

// MARK: - 3. Cashbon

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CashbonScreen(authStore: AuthStore, onBack: () -> Unit) {
    val c = DS.colors
    val scope = rememberCoroutineScope()
    val token by authStore.token.collectAsState()
    var data by remember { mutableStateOf<CashbonData?>(null) }
    var isLoading by remember { mutableStateOf(false) }
    var notice by remember { mutableStateOf<String?>(null) }
    var noticeTone by remember { mutableStateOf(NoticeTone.INFO) }
    var showCreate by remember { mutableStateOf(false) }

    suspend fun load() {
        val tok = token ?: return
        isLoading = true
        try { data = authStore.api.fetchCashbon(tok) }
        catch (err: Throwable) {
            authStore.handleUnauthorizedIfNeeded(err)
            noticeTone = NoticeTone.ERROR; notice = err.message
        } finally { isLoading = false }
    }

    LaunchedEffect(token) { if (token != null) load() }

    ServiceDetailScaffold("Cashbon", onBack) {
        PullToRefreshBox(isRefreshing = isLoading, onRefresh = { scope.launch { load() } }) {
            Column(
                modifier = Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(18.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                if (notice != null) InlineNotice(notice!!, noticeTone)
                data?.let { d ->
                    Surface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(22.dp), color = Color.Transparent, shadowElevation = 6.dp) {
                        Column(
                            modifier = Modifier.fillMaxWidth().background(Brush.linearGradient(listOf(c.emeraldCardTop, c.emeraldCardBottom))).padding(18.dp),
                            verticalArrangement = Arrangement.spacedBy(10.dp)
                        ) {
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                                Text("BATAS PENGAJUAN", fontSize = 10.5.sp, fontWeight = FontWeight.Bold, letterSpacing = 1.sp, color = c.champagne)
                                Surface(shape = CircleShape, color = Color.White.copy(alpha = 0.2f)) {
                                    Text(if (d.eligibleTenure) "Memenuhi Syarat" else "Belum Eligible", fontSize = 11.sp, fontWeight = FontWeight.Bold, color = Color.White, modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp))
                                }
                            }
                            Text(d.maxLimitFormatted, fontSize = 31.sp, fontWeight = FontWeight.Bold, color = Color.White)
                            Text("Cicilan dipotong otomatis melalui slip gaji bulanan.", fontSize = 12.sp, color = Color.White.copy(alpha = 0.85f))
                        }
                    }

                    when {
                        d.eligibleTenure && !d.hasActiveRequest -> LoewixPrimaryButton("Ajukan Cashbon", onClick = { showCreate = true }, isEmerald = true, icon = Icons.Rounded.AddCircle)
                        !d.eligibleTenure -> InlineNotice("Pengajuan cashbon tersedia setelah memenuhi masa kerja minimum.", NoticeTone.WARNING)
                        d.hasActiveRequest -> InlineNotice("Anda masih memiliki pengajuan cashbon yang aktif / menunggu persetujuan.", NoticeTone.INFO)
                    }

                    LoewixSectionHeader("Riwayat Cashbon", c.emerald, "${d.items.size} data")
                    if (d.items.isEmpty()) {
                        EmptyStateView(Icons.Rounded.AccountBalanceWallet, "Belum Ada Riwayat", "Anda belum pernah mengajukan cashbon.", tint = c.emerald)
                    } else {
                        d.items.forEach { item ->
                            LoewixCard(padding = 14.dp) {
                                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                    Row(verticalAlignment = Alignment.CenterVertically) {
                                        Column(modifier = Modifier.weight(1f)) {
                                            Text(item.jumlahFormatted, fontSize = 16.sp, fontWeight = FontWeight.Bold, color = c.ink)
                                            Text("${item.tanggalId} · Tenor ${item.cicil}x (${item.cicilanPerBulanFormatted}/bln)", fontSize = 12.sp, color = c.inkSecondary)
                                        }
                                        WorkflowStatusBadge(item.status)
                                    }
                                    if (item.keterangan.isNotEmpty()) Text(item.keterangan, fontSize = 13.sp, color = c.inkSecondary)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    if (showCreate) {
        var amountStr by remember { mutableStateOf("") }
        var cicil by remember { mutableIntStateOf(3) }
        var ket by remember { mutableStateOf("") }
        var submitting by remember { mutableStateOf(false) }
        var errText by remember { mutableStateOf<String?>(null) }
        val amount = amountStr.filter { it.isDigit() }.toIntOrNull() ?: 0

        ModalBottomSheet(onDismissRequest = { if (!submitting) showCreate = false }, containerColor = c.surface) {
            Column(modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp).padding(bottom = 28.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text("Ajukan Cashbon", fontSize = 18.sp, fontWeight = FontWeight.Bold, color = c.ink)
                if (errText != null) InlineNotice(errText!!, NoticeTone.ERROR)
                OutlinedTextField(
                    value = amountStr,
                    onValueChange = { amountStr = it.filter { ch -> ch.isDigit() } },
                    label = { Text("Jumlah (Rp)") },
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    (1..6).forEach { m ->
                        val active = cicil == m
                        Surface(
                            modifier = Modifier.weight(1f).clip(CircleShape).clickable { cicil = m },
                            shape = CircleShape,
                            color = if (active) c.emerald else c.surfaceMuted
                        ) {
                            Text("${m}x", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = if (active) Color.White else c.inkSecondary, textAlign = TextAlign.Center, modifier = Modifier.padding(vertical = 8.dp))
                        }
                    }
                }
                if (amount > 0) {
                    Text("Estimasi cicilan: ${FormatHelper.rupiah(amount.toDouble() / cicil)} / bln", fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = c.emerald)
                }
                OutlinedTextField(value = ket, onValueChange = { ket = it }, label = { Text("Keperluan cashbon") }, minLines = 2, modifier = Modifier.fillMaxWidth())

                LoewixPrimaryButton(
                    text = if (submitting) "Mengirim..." else "Kirim Pengajuan",
                    isEmerald = true,
                    enabled = !submitting && amount > 0 && ket.trim().isNotEmpty(),
                    onClick = {
                        val maxL = data?.maxLimit ?: 0.0
                        if (maxL > 0 && amount > maxL) {
                            errText = "Nominal melebihi batas maksimum (${FormatHelper.rupiah(maxL)})."
                            return@LoewixPrimaryButton
                        }
                        val tok = token ?: return@LoewixPrimaryButton
                        scope.launch {
                            submitting = true; errText = null
                            try {
                                val msg = authStore.api.createCashbon(tok, amount, cicil, ket.trim())
                                noticeTone = NoticeTone.SUCCESS; notice = msg
                                showCreate = false
                                load()
                            } catch (err: Throwable) {
                                errText = err.message ?: "Gagal mengirim cashbon."
                            } finally { submitting = false }
                        }
                    }
                )
            }
        }
    }
}

// MARK: - 4. Kalender Kerja

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CalendarWorkScreen(authStore: AuthStore, onBack: () -> Unit) {
    val c = DS.colors
    val scope = rememberCoroutineScope()
    val token by authStore.token.collectAsState()
    val now = remember { LocalDate.now(FormatHelper.wibZone) }
    var month by remember { mutableIntStateOf(now.monthValue) }
    var year by remember { mutableIntStateOf(now.year) }
    var filter by remember { mutableStateOf("all") }
    var data by remember { mutableStateOf<CalendarData?>(null) }
    var isLoading by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    suspend fun load() {
        val tok = token ?: return
        isLoading = true; error = null
        try { data = authStore.api.fetchCalendar(tok, month, year) }
        catch (err: Throwable) {
            authStore.handleUnauthorizedIfNeeded(err)
            error = err.message ?: "Gagal memuat kalender."
        } finally { isLoading = false }
    }

    LaunchedEffect(token, month, year) { if (token != null) load() }

    ServiceDetailScaffold("Kalender Kerja", onBack) {
        PullToRefreshBox(isRefreshing = isLoading, onRefresh = { scope.launch { load() } }) {
            Column(
                modifier = Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(18.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                StepperBarCard(
                    title = "${FormatHelper.monthName(month)} $year",
                    onPrevious = { if (month == 1) { month = 12; year-- } else month-- },
                    onNext = { if (month == 12) { month = 1; year++ } else month++ }
                )
                if (error != null) InlineNotice(error!!, NoticeTone.ERROR)

                data?.let { d ->
                    if (d.todayBirthdays.isNotEmpty()) {
                        LoewixCard(padding = 14.dp, backgroundColor = c.warningTint) {
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                Icon(Icons.Rounded.Cake, null, tint = c.warning)
                                Text("Ulang tahun hari ini: ${d.todayBirthdays.joinToString { it.nama }}", fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = c.ink)
                            }
                        }
                    }

                    // Calendar Grid Card
                    CalendarMonthGrid(year = year, month = month, todayYmd = d.todayYmd, events = d.events)

                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        listOf("all" to "Semua", "libur" to "Libur", "acara" to "Acara", "ultah" to "Ultah").forEach { (id, label) ->
                            val active = filter == id
                            Surface(
                                modifier = Modifier.clip(CircleShape).clickable { filter = id },
                                shape = CircleShape,
                                color = if (active) c.cerulean else c.surface,
                                border = BorderStroke(0.8.dp, if (active) Color.Transparent else c.border)
                            ) {
                                Text(label, fontSize = 12.5.sp, fontWeight = FontWeight.SemiBold, color = if (active) Color.White else c.inkSecondary, modifier = Modifier.padding(horizontal = 13.dp, vertical = 7.dp))
                            }
                        }
                    }

                    val shown = if (filter == "all") d.events else d.events.filter { it.category == filter }
                    LoewixSectionHeader("Agenda Bulan Ini", c.cerulean, "${shown.size} item")
                    if (shown.isEmpty()) {
                        EmptyStateView(Icons.Rounded.CalendarMonth, "Tidak Ada Agenda", "Belum ada agenda untuk kategori ini pada ${d.periodeLabel}.")
                    } else {
                        shown.forEach { ev ->
                            val tint = when (ev.category) {
                                "libur" -> c.danger
                                "ultah" -> c.warning
                                else -> c.cerulean
                            }
                            LoewixCard(padding = 14.dp) {
                                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                                    Box(
                                        modifier = Modifier.size(44.dp).clip(RoundedCornerShape(12.dp)).background(tint.copy(alpha = 0.14f)),
                                        contentAlignment = Alignment.Center
                                    ) {
                                        Text("${ev.dayNumber}", fontSize = 16.sp, fontWeight = FontWeight.Bold, color = tint)
                                    }
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text(ev.title, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = c.ink)
                                        Text("${ev.dayName}, ${ev.dateId}", fontSize = 12.sp, color = c.inkSecondary)
                                    }
                                    StatusPill(ev.label, tint, tint.copy(alpha = 0.14f))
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
private fun CalendarMonthGrid(year: Int, month: Int, todayYmd: String, events: List<CalendarEvent>) {
    val c = DS.colors
    val ym = remember(year, month) { YearMonth.of(year, month) }
    val firstDow = ym.atDay(1).dayOfWeek.value % 7 // Sunday = 0
    val daysInMonth = ym.lengthOfMonth()
    val eventDays = remember(events) { events.groupBy { it.dayNumber } }

    LoewixCard(padding = 14.dp) {
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Row(modifier = Modifier.fillMaxWidth()) {
                listOf("Min", "Sen", "Sel", "Rab", "Kam", "Jum", "Sab").forEach { d ->
                    Text(d, fontSize = 11.5.sp, fontWeight = FontWeight.Bold, color = c.inkTertiary, textAlign = TextAlign.Center, modifier = Modifier.weight(1f))
                }
            }
            val totalCells = ((firstDow + daysInMonth + 6) / 7) * 7
            for (rowStart in 0 until totalCells step 7) {
                Row(modifier = Modifier.fillMaxWidth()) {
                    for (col in 0 until 7) {
                        val idx = rowStart + col
                        val day = idx - firstDow + 1
                        Box(modifier = Modifier.weight(1f).height(38.dp), contentAlignment = Alignment.Center) {
                            if (day in 1..daysInMonth) {
                                val ymd = "%04d-%02d-%02d".format(year, month, day)
                                val isToday = ymd == todayYmd
                                val dayEvents = eventDays[day].orEmpty()
                                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                    Box(
                                        modifier = Modifier
                                            .size(26.dp)
                                            .clip(CircleShape)
                                            .background(if (isToday) c.cerulean else Color.Transparent),
                                        contentAlignment = Alignment.Center
                                    ) {
                                        Text(
                                            text = "$day",
                                            fontSize = 12.5.sp,
                                            fontWeight = if (isToday || dayEvents.isNotEmpty()) FontWeight.Bold else FontWeight.Normal,
                                            color = if (isToday) Color.White else if (col == 0) c.danger else c.ink
                                        )
                                    }
                                    if (dayEvents.isNotEmpty()) {
                                        val dotColor = when (dayEvents.first().category) {
                                            "libur" -> c.danger
                                            "ultah" -> c.warning
                                            else -> c.cerulean
                                        }
                                        Box(Modifier.size(4.5.dp).clip(CircleShape).background(dotColor))
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - 5. Kinerja Saya

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PerformanceScreen(authStore: AuthStore, onBack: () -> Unit) {
    val c = DS.colors
    val scope = rememberCoroutineScope()
    val token by authStore.token.collectAsState()
    val now = remember { LocalDate.now(FormatHelper.wibZone) }
    var filterType by remember { mutableStateOf("monthly") }
    var month by remember { mutableIntStateOf(now.monthValue) }
    var year by remember { mutableIntStateOf(now.year) }
    var boardTab by remember { mutableIntStateOf(0) }
    var data by remember { mutableStateOf<PerformanceData?>(null) }
    var isLoading by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    suspend fun load() {
        val tok = token ?: return
        isLoading = true; error = null
        try { data = authStore.api.fetchPerformance(tok, filterType, month, year) }
        catch (err: Throwable) {
            authStore.handleUnauthorizedIfNeeded(err)
            error = err.message ?: "Gagal memuat data kinerja."
        } finally { isLoading = false }
    }

    LaunchedEffect(token, filterType, month, year) { if (token != null) load() }

    ServiceDetailScaffold("Kinerja Saya", onBack) {
        PullToRefreshBox(isRefreshing = isLoading, onRefresh = { scope.launch { load() } }) {
            Column(
                modifier = Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(18.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    listOf("monthly" to "Bulanan", "yearly" to "Tahunan").forEach { (id, lbl) ->
                        val active = filterType == id
                        Surface(
                            modifier = Modifier.weight(1f).clip(CircleShape).clickable { filterType = id },
                            shape = CircleShape,
                            color = if (active) c.cerulean else c.surfaceMuted
                        ) {
                            Text(lbl, fontSize = 13.sp, fontWeight = FontWeight.Bold, color = if (active) Color.White else c.inkSecondary, textAlign = TextAlign.Center, modifier = Modifier.padding(vertical = 9.dp))
                        }
                    }
                }

                StepperBarCard(
                    title = if (filterType == "monthly") "${FormatHelper.monthName(month)} $year" else "Tahun $year",
                    onPrevious = {
                        if (filterType == "monthly") { if (month == 1) { month = 12; year-- } else month-- } else year--
                    },
                    onNext = {
                        if (filterType == "monthly") { if (month == 12) { month = 1; year++ } else month++ } else year++
                    }
                )

                if (error != null) InlineNotice(error!!, NoticeTone.ERROR)

                data?.let { d ->
                    d.myPerformance?.let { me ->
                        val ringColor = when {
                            me.performanceScore >= 85 -> c.emerald
                            me.performanceScore >= 65 -> c.cerulean
                            else -> c.warning
                        }
                        LoewixCard(padding = 16.dp) {
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                                Box(contentAlignment = Alignment.Center) {
                                    LoewixProgressRing(me.performanceScore / 100.0, ringColor, size = 94.dp, strokeWidth = 10.dp)
                                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                        Text(String.format("%.1f", me.performanceScore), fontSize = 21.sp, fontWeight = FontWeight.Bold, color = c.ink)
                                        Text("Skor", fontSize = 10.sp, color = c.inkTertiary)
                                    }
                                }
                                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                                    Text("Peringkat #${me.rank} dari ${d.totalEmployees}", fontSize = 14.5.sp, fontWeight = FontWeight.Bold, color = c.ink)
                                    Text("Rata-rata tim: ${String.format("%.1f", d.teamAvgScore)}", fontSize = 12.sp, color = c.inkSecondary)
                                    Text("Hadir ${me.hadirCount}x · Telat ${me.totalTelatMenit} mnt", fontSize = 12.sp, color = c.cerulean, fontWeight = FontWeight.SemiBold)
                                }
                            }
                        }
                    }

                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        listOf("Top", "Semua", "Telat", "Cuti").forEachIndexed { idx, lbl ->
                            val active = boardTab == idx
                            Surface(
                                modifier = Modifier.weight(1f).clip(CircleShape).clickable { boardTab = idx },
                                shape = CircleShape,
                                color = if (active) c.cerulean else c.surface,
                                border = BorderStroke(0.8.dp, if (active) Color.Transparent else c.border)
                            ) {
                                Text(lbl, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = if (active) Color.White else c.inkSecondary, textAlign = TextAlign.Center, modifier = Modifier.padding(vertical = 8.dp))
                            }
                        }
                    }

                    val list: List<EmployeePerformance> = when (boardTab) {
                        0 -> d.topPerformance
                        1 -> d.fullLeaderboard
                        2 -> d.topTelat
                        else -> d.topCuti
                    }
                    list.forEach { emp ->
                        LoewixCard(
                            padding = 13.dp,
                            backgroundColor = if (emp.isMe) c.ceruleanTint else c.surface
                        ) {
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                Text("#${emp.rank}", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = c.cerulean, modifier = Modifier.width(30.dp))
                                EmployeeAvatar(emp.photoUrl, emp.initials, size = 38.dp)
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(emp.nama, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = c.ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                    Text("${emp.jabatan} · Telat ${emp.totalTelatMenit} mnt", fontSize = 11.5.sp, color = c.inkSecondary, maxLines = 1)
                                }
                                Text(String.format("%.1f", emp.performanceScore), fontSize = 15.sp, fontWeight = FontWeight.Bold, color = c.emerald)
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - 6. Pengumuman

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AnnouncementsScreen(authStore: AuthStore, onBack: () -> Unit) {
    val c = DS.colors
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val token by authStore.token.collectAsState()
    var items by remember { mutableStateOf<List<AnnouncementItem>>(emptyList()) }
    var filter by remember { mutableStateOf("all") }
    var selected by remember { mutableStateOf<AnnouncementItem?>(null) }
    var isLoading by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    suspend fun load() {
        val tok = token ?: return
        isLoading = true; error = null
        try { items = authStore.api.fetchAnnouncements(tok) }
        catch (err: Throwable) {
            authStore.handleUnauthorizedIfNeeded(err)
            error = err.message ?: "Gagal memuat pengumuman."
        } finally { isLoading = false }
    }

    LaunchedEffect(token) { if (token != null) load() }

    val filtered = remember(items, filter) {
        when (filter) {
            "urgent" -> items.filter { it.jenis.equals("urgent", ignoreCase = true) }
            "info" -> items.filter { !it.jenis.equals("urgent", ignoreCase = true) }
            else -> items
        }
    }

    ServiceDetailScaffold("Pengumuman", onBack) {
        PullToRefreshBox(isRefreshing = isLoading, onRefresh = { scope.launch { load() } }) {
            Column(
                modifier = Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(18.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp)
            ) {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    listOf("all" to "Semua", "urgent" to "Penting", "info" to "Informasi").forEach { (id, lbl) ->
                        val active = filter == id
                        Surface(
                            modifier = Modifier.clip(CircleShape).clickable { filter = id },
                            shape = CircleShape,
                            color = if (active) c.cerulean else c.surface,
                            border = BorderStroke(0.8.dp, if (active) Color.Transparent else c.border)
                        ) {
                            Text(lbl, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = if (active) Color.White else c.inkSecondary, modifier = Modifier.padding(horizontal = 14.dp, vertical = 8.dp))
                        }
                    }
                }

                if (error != null) InlineNotice(error!!, NoticeTone.ERROR)

                if (filtered.isEmpty() && !isLoading) {
                    EmptyStateView(Icons.Rounded.Campaign, "Belum Ada Pengumuman", "Semua pengumuman terbaru dari perusahaan akan muncul di sini.")
                } else {
                    filtered.forEach { item ->
                        val urgent = item.jenis.equals("urgent", ignoreCase = true)
                        val accent = if (urgent) c.danger else c.cerulean
                        LoewixCard(modifier = Modifier.clickable { selected = item }, padding = 14.dp) {
                            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween, modifier = Modifier.fillMaxWidth()) {
                                    StatusPill(item.jenisLabel, accent, if (urgent) c.dangerTint else c.ceruleanTint)
                                    Text(item.createdAtLabel, fontSize = 11.sp, color = c.inkTertiary)
                                }
                                Text(item.judul, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = c.ink)
                                Text(item.snippet, fontSize = 13.sp, color = c.inkSecondary, maxLines = 3, overflow = TextOverflow.Ellipsis)
                            }
                        }
                    }
                }
            }
        }
    }

    selected?.let { item ->
        ModalBottomSheet(onDismissRequest = { selected = null }, containerColor = c.surface) {
            Column(
                modifier = Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp).padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                StatusPill(item.jenisLabel, if (item.jenis.equals("urgent", true)) c.danger else c.cerulean, if (item.jenis.equals("urgent", true)) c.dangerTint else c.ceruleanTint)
                Text(item.judul, fontSize = 19.sp, fontWeight = FontWeight.Bold, color = c.ink)
                Text(item.createdAtLabel, fontSize = 12.sp, color = c.inkTertiary)
                if (!item.gambarUrl.isNullOrBlank()) {
                    SubcomposeAsyncImage(
                        model = item.gambarUrl,
                        contentDescription = null,
                        contentScale = ContentScale.FillWidth,
                        modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp))
                    )
                }
                Text(item.isiPlain, fontSize = 14.sp, color = c.ink, lineHeight = 20.sp)
                item.links.forEach { link ->
                    OutlinedButton(
                        onClick = { runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(link.url))) } },
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Icon(Icons.Rounded.OpenInNew, null, modifier = Modifier.size(16.dp))
                        Spacer(Modifier.width(8.dp))
                        Text(link.title, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    }
                }
            }
        }
    }
}
