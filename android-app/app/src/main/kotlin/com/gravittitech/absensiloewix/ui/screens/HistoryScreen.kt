package com.gravittitech.absensiloewix.ui.screens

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
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.CalendarMonth
import androidx.compose.material.icons.rounded.CalendarToday
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.HourglassBottom
import androidx.compose.material.icons.rounded.Schedule
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material.icons.rounded.Warning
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.gravittitech.absensiloewix.core.FormatHelper
import com.gravittitech.absensiloewix.data.AuthStore
import com.gravittitech.absensiloewix.models.AttendancePunch
import com.gravittitech.absensiloewix.models.DailyHistoryItem
import com.gravittitech.absensiloewix.models.Employee
import com.gravittitech.absensiloewix.models.MonthlyHistoryData
import com.gravittitech.absensiloewix.ui.theme.DS
import com.gravittitech.absensiloewix.ui.theme.EmptyStateView
import com.gravittitech.absensiloewix.ui.theme.FaceThumbnail
import com.gravittitech.absensiloewix.ui.theme.InlineNotice
import com.gravittitech.absensiloewix.ui.theme.LoewixCard
import com.gravittitech.absensiloewix.ui.theme.LoewixSectionHeader
import com.gravittitech.absensiloewix.ui.theme.NoticeTone
import com.gravittitech.absensiloewix.ui.theme.StatusPill
import com.gravittitech.absensiloewix.ui.theme.StepperBarCard
import com.gravittitech.absensiloewix.ui.theme.VerificationBadge
import java.time.LocalDate
import kotlin.math.roundToInt
import kotlinx.coroutines.launch

private data class DailyPenaltyRecord(
    val item: DailyHistoryItem,
    val shiftLabel: String,
    val expectedCheckIn: String,
    val lateMinutes: Int,
    val isMissingIn: Boolean,
    val isMissingOut: Boolean
) {
    val hasPenalty: Boolean get() = lateMinutes > 0 || isMissingIn || isMissingOut
    val missingCount: Int get() = (if (isMissingIn) 1 else 0) + (if (isMissingOut) 1 else 0)
    val missingFineRupiah: Double get() = missingCount * 25_000.0
}

private data class MonthlyFineSummary(
    val freeQuotaMinutes: Int,
    val tier1MaxMinutes: Int,
    val tier2MaxMinutes: Int,
    val totalLateMinutes: Int,
    val lateDayCount: Int,
    val missingInCount: Int,
    val missingOutCount: Int,
    val lateFineRupiah: Double,
    val missingFineRupiah: Double,
    val totalAttendanceFineRupiah: Double,
    val dayRecords: Map<String, DailyPenaltyRecord>,
    val penaltyDays: List<DailyPenaltyRecord>
) {
    val totalMissingCount: Int get() = missingInCount + missingOutCount

    val activeTierLabel: String
        get() = when {
            totalLateMinutes <= freeQuotaMinutes -> {
                val rem = (freeQuotaMinutes - totalLateMinutes).coerceAtLeast(0)
                if (totalLateMinutes == 0) "Bebas telat · Kuota $freeQuotaMinutes mnt utuh"
                else "Dalam kuota gratis · Sisa $rem mnt"
            }
            totalLateMinutes <= tier1MaxMinutes -> "Tarif aktif · Rp 300 / menit"
            totalLateMinutes <= tier2MaxMinutes -> "Tarif aktif · Rp 600 / menit"
            else -> "Tarif aktif · Rp 2.000 / menit"
        }

    companion object {
        fun compute(history: MonthlyHistoryData, employee: Employee?): MonthlyFineSummary {
            val nik = employee?.nik?.trim().orEmpty()
            val nip = employee?.nip?.trim()?.uppercase().orEmpty()
            val nama = employee?.nama.orEmpty()
            val baseShift = employee?.shifting?.trim()?.uppercase()?.ifEmpty { "N" } ?: "N"
            val isBypass = (nip == "TEST001" || baseShift == "TEST")

            val isWahyu = (nik == "577" || nama.contains("Wahyu Utomo", ignoreCase = true))
            val b1 = if (isWahyu) 60 else 20
            val b2 = b1 + 60
            val b3 = b1 + 120
            val todayYmd = FormatHelper.todayYmdWib()

            var totalLateMin = 0
            var lateDays = 0
            var missIn = 0
            var missOut = 0
            val map = mutableMapOf<String, DailyPenaltyRecord>()
            val penalized = mutableListOf<DailyPenaltyRecord>()

            for (item in history.items) {
                val isSaturday = item.hari.contains("sabtu", ignoreCase = true)
                val effShift = when {
                    !isSaturday -> baseShift
                    baseShift == "P" -> "P8"
                    baseShift == "N" || baseShift == "S" -> "M"
                    else -> baseShift
                }
                val expected = when (effShift) {
                    "P" -> "07:00"
                    "P8" -> "08:00"
                    "M" -> "08:30"
                    "S" -> "09:30"
                    "T" -> "09:10"
                    else -> "09:00"
                }
                val shiftBadge = "${FormatHelper.shiftDisplayName(effShift)} · $expected"

                if (isBypass) {
                    map[item.tanggal] = DailyPenaltyRecord(item, shiftBadge, expected, 0, false, false)
                    continue
                }

                val isPastDate = item.tanggal < todayYmd
                val masukSec = FormatHelper.parseWibSeconds(item.masuk?.jam)
                val pulangSec = FormatHelper.parseWibSeconds(item.pulang?.jam)

                var errMasuk = false
                var errPulang = false

                when {
                    masukSec != null && pulangSec == null -> {
                        if (masukSec >= 12 * 3600) errMasuk = true
                        else if (isPastDate) errPulang = true
                    }
                    masukSec == null && pulangSec != null -> errMasuk = true
                    masukSec != null && pulangSec != null -> {
                        if (masukSec > 13 * 3600) errMasuk = true
                        if (pulangSec < 11 * 3600) errPulang = true
                    }
                }

                var lateMin = 0
                if (!errMasuk && masukSec != null) {
                    val expSec = FormatHelper.parseWibSeconds(expected)
                    if (expSec != null && masukSec > expSec) {
                        lateMin = (masukSec - expSec) / 60
                    }
                }

                if (lateMin > 0) {
                    totalLateMin += lateMin
                    lateDays += 1
                }
                if (errMasuk) missIn += 1
                if (errPulang) missOut += 1

                val rec = DailyPenaltyRecord(item, shiftBadge, expected, lateMin, errMasuk, errPulang)
                map[item.tanggal] = rec
                if (rec.hasPenalty) penalized.add(rec)
            }

            val lateFine = when {
                totalLateMin <= b1 -> 0.0
                totalLateMin <= b2 -> (totalLateMin - b1) * 300.0
                totalLateMin <= b3 -> (60 * 300.0) + (totalLateMin - b2) * 600.0
                else -> (60 * 300.0) + (60 * 600.0) + (totalLateMin - b3) * 2_000.0
            }
            val missingFine = (missIn + missOut) * 25_000.0

            return MonthlyFineSummary(
                freeQuotaMinutes = b1,
                tier1MaxMinutes = b2,
                tier2MaxMinutes = b3,
                totalLateMinutes = totalLateMin,
                lateDayCount = lateDays,
                missingInCount = missIn,
                missingOutCount = missOut,
                lateFineRupiah = lateFine,
                missingFineRupiah = missingFine,
                totalAttendanceFineRupiah = lateFine + missingFine,
                dayRecords = map,
                penaltyDays = penalized
            )
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun HistoryScreen(authStore: AuthStore) {
    val c = DS.colors
    val scope = rememberCoroutineScope()
    val token by authStore.token.collectAsState()
    val employee by authStore.employee.collectAsState()

    val now = remember { LocalDate.now(FormatHelper.wibZone) }
    var selectedMonth by remember { mutableIntStateOf(now.monthValue) }
    var selectedYear by remember { mutableIntStateOf(now.year) }
    var selectedTab by remember { mutableIntStateOf(0) } // 0 = Presensi, 1 = History Denda
    var history by remember { mutableStateOf<MonthlyHistoryData?>(null) }
    var isLoading by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }

    fun stepMonth(delta: Int) {
        var m = selectedMonth + delta
        var y = selectedYear
        if (m < 1) { m = 12; y-- } else if (m > 12) { m = 1; y++ }
        selectedMonth = m
        selectedYear = y
    }

    suspend fun loadHistory() {
        val tok = token ?: return
        isLoading = true
        errorMessage = null
        try {
            history = authStore.api.fetchHistory(tok, selectedMonth, selectedYear)
        } catch (err: Throwable) {
            authStore.handleUnauthorizedIfNeeded(err)
            errorMessage = err.message ?: "Gagal memuat riwayat."
        } finally {
            isLoading = false
        }
    }

    LaunchedEffect(token, selectedYear, selectedMonth) {
        if (token != null) loadHistory()
    }

    val fineSummary = remember(history, employee) {
        history?.let { MonthlyFineSummary.compute(it, employee) }
    }

    PullToRefreshBox(
        isRefreshing = isLoading,
        onRefresh = { scope.launch { loadHistory() } },
        modifier = Modifier
            .fillMaxSize()
            .background(c.canvas)
    ) {
        Box(modifier = Modifier.fillMaxSize()) {
            // Soft sky-wash gradient top atmosphere matching iOS HistoryView
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(230.dp)
                    .background(
                        Brush.verticalGradient(
                            if (c.isDark) listOf(Color(0xFF111E36), Color(0xFF0E1626), c.canvas)
                            else listOf(Color(0xFFE6F3FF), Color(0xFFF4F9FF), c.canvas)
                        )
                    )
            )

            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .verticalScroll(rememberScrollState())
                    .statusBarsPadding()
                    .padding(horizontal = 18.dp)
                    .padding(top = 8.dp, bottom = 124.dp),
                verticalArrangement = Arrangement.spacedBy(15.dp)
            ) {
                Text("Riwayat", fontSize = 28.sp, fontWeight = FontWeight.Bold, color = c.ink)

                StepperBarCard(
                    title = "${FormatHelper.monthName(selectedMonth)} $selectedYear",
                    subtitle = if (selectedTab == 0) "Rekap Kehadiran Bulanan" else "Rincian Denda & Keterlambatan",
                    onPrevious = { stepMonth(-1) },
                    onNext = { stepMonth(1) }
                )

                // Flagship Capsule Sliding Switcher matching iOS segmentSwitcher
                val penaltyCount = fineSummary?.penaltyDays?.size ?: 0
                Surface(
                    shape = CircleShape,
                    color = if (c.isDark) c.surfaceMuted else Color(0xFFEAF2FC),
                    border = BorderStroke(0.75.dp, c.border.copy(alpha = 0.75f))
                ) {
                    Row(modifier = Modifier.fillMaxWidth().padding(4.dp), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                        listOf("Presensi", "History Denda").forEachIndexed { idx, label ->
                            val active = selectedTab == idx
                            Surface(
                                modifier = Modifier
                                    .weight(1f)
                                    .height(40.dp)
                                    .clip(CircleShape)
                                    .clickable { selectedTab = idx },
                                shape = CircleShape,
                                color = if (active) c.surface else Color.Transparent,
                                border = if (active) BorderStroke(0.7.dp, c.border.copy(alpha = 0.9f)) else null,
                                shadowElevation = if (active) 3.dp else 0.dp
                            ) {
                                Row(
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.Center
                                ) {
                                    Icon(
                                        imageVector = if (idx == 0) Icons.Rounded.CalendarMonth else Icons.Rounded.Warning,
                                        contentDescription = null,
                                        tint = if (active) {
                                            if (idx == 1 && penaltyCount > 0) c.danger else c.cerulean
                                        } else c.inkSecondary,
                                        modifier = Modifier.size(15.dp)
                                    )
                                    Spacer(Modifier.width(6.dp))
                                    Text(
                                        text = label,
                                        fontSize = 13.5.sp,
                                        fontWeight = if (active) FontWeight.Bold else FontWeight.SemiBold,
                                        color = if (active) c.ink else c.inkSecondary
                                    )
                                    if (idx == 1 && history != null) {
                                        Spacer(Modifier.width(5.dp))
                                        if (penaltyCount > 0) {
                                            Surface(
                                                shape = CircleShape,
                                                color = if ((fineSummary?.totalAttendanceFineRupiah ?: 0.0) > 0) c.danger else c.warning
                                            ) {
                                                Text(
                                                    text = "$penaltyCount",
                                                    fontSize = 10.sp,
                                                    fontWeight = FontWeight.Bold,
                                                    color = Color.White,
                                                    modifier = Modifier.padding(horizontal = 6.dp, vertical = 1.5.dp)
                                                )
                                            }
                                        } else {
                                            Icon(Icons.Rounded.CheckCircle, null, tint = c.emerald, modifier = Modifier.size(14.dp))
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                if (errorMessage != null) {
                    InlineNotice(text = errorMessage!!, tone = NoticeTone.ERROR)
                }

                val data = history
                if (data != null && fineSummary != null) {
                    if (selectedTab == 0) {
                        val lateCount = fineSummary.lateDayCount
                        val onTime = (data.totalHadir - lateCount).coerceAtLeast(0)
                        val onTimeRatio = if (data.totalHadir > 0) onTime.toDouble() / data.totalHadir.toDouble() else 0.0

                        // Monthly Summary Card with Discipline Bar + Quick Jump Strip
                        LoewixCard(padding = 15.dp) {
                            Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
                                Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                                    SummaryMetricCol("${data.totalHadir}", "hari", "Hadir", c.emerald, Modifier.weight(1f))
                                    Box(Modifier.width(0.8.dp).height(34.dp).background(c.border))
                                    SummaryMetricCol("$lateCount", "kali", "Terlambat", if (lateCount > 0) c.warning else c.inkTertiary, Modifier.weight(1f))
                                    Box(Modifier.width(0.8.dp).height(34.dp).background(c.border))
                                    SummaryMetricCol(data.totalJamKerja, "", "Jam Kerja", c.cerulean, Modifier.weight(1f))
                                }

                                if (data.totalHadir > 0) {
                                    Column(verticalArrangement = Arrangement.spacedBy(5.dp)) {
                                        Box(
                                            modifier = Modifier
                                                .fillMaxWidth()
                                                .height(6.5.dp)
                                                .clip(CircleShape)
                                                .background(c.warningTint)
                                        ) {
                                            if (onTimeRatio > 0) {
                                                Box(
                                                    modifier = Modifier
                                                        .fillMaxWidth(onTimeRatio.toFloat().coerceIn(0f, 1f))
                                                        .height(6.5.dp)
                                                        .clip(CircleShape)
                                                        .background(Brush.horizontalGradient(listOf(Color(0xFF26E2A3), c.emerald)))
                                                )
                                            }
                                        }
                                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                            Text("Tepat waktu: $onTime hari", fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, color = c.emerald)
                                            Text("${(onTimeRatio * 100).roundToInt()}% disiplin", fontSize = 11.5.sp, fontWeight = FontWeight.Bold, color = c.inkSecondary)
                                        }
                                    }
                                }

                                val hasFine = fineSummary.totalAttendanceFineRupiah > 0
                                val hasNotice = fineSummary.penaltyDays.isNotEmpty()
                                val stripColor = if (hasFine) c.danger else if (hasNotice) c.warning else c.emerald
                                val stripBg = if (hasFine) c.dangerTint else if (hasNotice) c.warningTint else c.emeraldTint

                                Surface(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clip(RoundedCornerShape(13.dp))
                                        .clickable { selectedTab = 1 },
                                    shape = RoundedCornerShape(13.dp),
                                    color = stripBg,
                                    border = BorderStroke(0.8.dp, stripColor.copy(alpha = 0.22f))
                                ) {
                                    Row(
                                        modifier = Modifier.padding(horizontal = 11.dp, vertical = 9.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(10.dp)
                                    ) {
                                        Box(
                                            modifier = Modifier.size(30.dp).clip(CircleShape).background(c.surface.copy(alpha = 0.85f)),
                                            contentAlignment = Alignment.Center
                                        ) {
                                            Icon(
                                                imageVector = if (hasFine) Icons.Rounded.Warning else if (hasNotice) Icons.Rounded.Schedule else Icons.Rounded.VerifiedUser,
                                                contentDescription = null,
                                                tint = stripColor,
                                                modifier = Modifier.size(16.dp)
                                            )
                                        }
                                        Column(modifier = Modifier.weight(1f)) {
                                            Text(
                                                text = if (hasFine) "Est. Denda ${FormatHelper.rupiah(fineSummary.totalAttendanceFineRupiah)}"
                                                else if (hasNotice) "Total Telat ${fineSummary.totalLateMinutes} mnt · Bebas Denda"
                                                else "Tidak Ada Denda Bulan Ini",
                                                fontSize = 12.5.sp,
                                                fontWeight = FontWeight.Bold,
                                                color = c.ink
                                            )
                                            Text(
                                                text = if (hasNotice) "${fineSummary.penaltyDays.size} tanggal tercatat · Ketuk untuk lihat rincian"
                                                else "Ketuk untuk cek kuota gratis & skema denda",
                                                fontSize = 11.sp,
                                                color = c.inkSecondary
                                            )
                                        }
                                        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = stripColor, modifier = Modifier.size(17.dp))
                                    }
                                }
                            }
                        }

                        if (data.items.isEmpty()) {
                            EmptyStateView(
                                icon = Icons.Rounded.CalendarToday,
                                title = "Belum Ada Catatan",
                                message = "Belum ada presensi tercatat pada periode ${data.periodeLabel}."
                            )
                        } else {
                            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                                data.items.forEach { item ->
                                    DailyHistoryCard(
                                        item = item,
                                        selectedMonth = selectedMonth,
                                        penalty = fineSummary.dayRecords[item.tanggal]
                                    )
                                }
                            }
                        }
                    } else {
                        // History Denda Tab
                        LoewixCard(padding = 16.dp) {
                            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text("TOTAL DENDA KEHADIRAN", fontSize = 10.sp, fontWeight = FontWeight.Bold, letterSpacing = 1.sp, color = c.inkTertiary)
                                        Text(
                                            text = FormatHelper.rupiah(fineSummary.totalAttendanceFineRupiah),
                                            fontSize = 26.sp,
                                            fontWeight = FontWeight.Bold,
                                            color = if (fineSummary.totalAttendanceFineRupiah > 0) c.danger else c.emerald
                                        )
                                    }
                                    StatusPill(
                                        text = if (fineSummary.totalAttendanceFineRupiah == 0.0) "Bersih" else "${fineSummary.penaltyDays.size} hari",
                                        textColor = if (fineSummary.totalAttendanceFineRupiah == 0.0) c.emerald else c.danger,
                                        backgroundColor = if (fineSummary.totalAttendanceFineRupiah == 0.0) c.emeraldTint else c.dangerTint
                                    )
                                }

                                HorizontalDivider(color = c.border)

                                Row(modifier = Modifier.fillMaxWidth()) {
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text("Telat (${fineSummary.totalLateMinutes} mnt)", fontSize = 11.5.sp, color = c.inkSecondary)
                                        Text(FormatHelper.rupiah(fineSummary.lateFineRupiah), fontSize = 14.sp, fontWeight = FontWeight.Bold, color = c.ink)
                                    }
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text("Tidak Absen (${fineSummary.totalMissingCount}x)", fontSize = 11.5.sp, color = c.inkSecondary)
                                        Text(FormatHelper.rupiah(fineSummary.missingFineRupiah), fontSize = 14.sp, fontWeight = FontWeight.Bold, color = c.ink)
                                    }
                                }

                                val quotaRatio = (fineSummary.totalLateMinutes.toFloat() / fineSummary.freeQuotaMinutes.toFloat()).coerceIn(0f, 1f)
                                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                    Box(
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .height(8.dp)
                                            .clip(CircleShape)
                                            .background(c.surfaceMuted)
                                    ) {
                                        if (quotaRatio > 0f) {
                                            Box(
                                                modifier = Modifier
                                                    .fillMaxWidth(quotaRatio)
                                                    .height(8.dp)
                                                    .clip(CircleShape)
                                                    .background(if (fineSummary.totalLateMinutes <= fineSummary.freeQuotaMinutes) c.emerald else c.warning)
                                            )
                                        }
                                    }
                                    Text(fineSummary.activeTierLabel, fontSize = 12.sp, fontWeight = FontWeight.Medium, color = c.inkSecondary)
                                }
                            }
                        }

                        LoewixSectionHeader(
                            title = "Rincian Pelanggaran Harian",
                            dotColor = c.danger,
                            trailingText = "${fineSummary.penaltyDays.size} catatan"
                        )

                        if (fineSummary.penaltyDays.isEmpty()) {
                            EmptyStateView(
                                icon = Icons.Rounded.CheckCircle,
                                title = "Bebas Denda",
                                message = "Tidak ada keterlambatan atau absen kosong di periode ini.",
                                tint = c.emerald
                            )
                        } else {
                            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                                fineSummary.penaltyDays.forEach { rec ->
                                    LoewixCard(padding = 14.dp) {
                                        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                            Row(verticalAlignment = Alignment.CenterVertically) {
                                                Column(modifier = Modifier.weight(1f)) {
                                                    Text("${rec.item.hari}, ${rec.item.tanggalId}", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = c.ink)
                                                    Text(rec.shiftLabel, fontSize = 11.5.sp, color = c.inkSecondary)
                                                }
                                                if (rec.missingFineRupiah > 0) {
                                                    StatusPill(FormatHelper.rupiah(rec.missingFineRupiah), c.danger, c.dangerTint)
                                                } else if (rec.lateMinutes > 0) {
                                                    StatusPill("+${rec.lateMinutes} mnt", c.warning, c.warningTint)
                                                }
                                            }
                                            if (rec.isMissingIn) {
                                                Text("· Tidak absen masuk (denda Rp 25.000)", fontSize = 12.5.sp, color = c.danger)
                                            }
                                            if (rec.isMissingOut) {
                                                Text("· Tidak absen pulang (denda Rp 25.000)", fontSize = 12.5.sp, color = c.danger)
                                            }
                                            if (rec.lateMinutes > 0) {
                                                Text(
                                                    "· Masuk pukul ${FormatHelper.shortTime(rec.item.masuk?.jam)} WIB (telat ${rec.lateMinutes} menit)",
                                                    fontSize = 12.5.sp,
                                                    color = c.warning
                                                )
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
    }
}

@Composable
private fun SummaryMetricCol(value: String, unit: String, label: String, accent: Color, modifier: Modifier = Modifier) {
    val c = DS.colors
    Column(modifier = modifier, horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(3.dp)) {
        Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(value, fontSize = 19.sp, fontWeight = FontWeight.Bold, color = accent)
            if (unit.isNotEmpty()) {
                Text(unit, fontSize = 11.sp, color = c.inkTertiary, modifier = Modifier.padding(bottom = 2.dp))
            }
        }
        Text(label, fontSize = 11.5.sp, fontWeight = FontWeight.Medium, color = c.inkSecondary)
    }
}

@Composable
private fun DailyHistoryCard(item: DailyHistoryItem, selectedMonth: Int, penalty: DailyPenaltyRecord?) {
    val c = DS.colors
    val dayNum = item.tanggal.takeLast(2)
    val monthShort = FormatHelper.shortMonthName(selectedMonth).uppercase()
    val hasDuration = item.durasiKerja != "-" && item.durasiKerja.isNotEmpty()
    val hasMissing = penalty?.isMissingIn == true || penalty?.isMissingOut == true
    val isLate = (penalty?.lateMinutes ?: 0) > 0

    val badgeFg = when {
        hasMissing -> c.danger
        isLate -> c.warning
        else -> c.cerulean
    }
    val badgeBg = when {
        hasMissing -> c.dangerTint
        isLate -> c.warningTint
        else -> c.ceruleanTint
    }

    LoewixCard(padding = 14.dp) {
        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                // Iconic iOS-style "10 DES" square date badge
                Surface(
                    modifier = Modifier.size(44.dp),
                    shape = RoundedCornerShape(12.dp),
                    color = badgeBg
                ) {
                    Column(
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.Center
                    ) {
                        Text(dayNum, fontSize = 17.sp, fontWeight = FontWeight.Bold, color = badgeFg)
                        Text(monthShort, fontSize = 9.sp, fontWeight = FontWeight.Bold, letterSpacing = 0.6.sp, color = badgeFg.copy(alpha = 0.85f))
                    }
                }

                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text(item.hari, fontSize = 15.5.sp, fontWeight = FontWeight.Bold, color = c.ink)
                    Text(item.tanggalId, fontSize = 12.sp, color = c.inkSecondary)
                }

                Column(horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(5.dp)) {
                    if (hasDuration) {
                        Surface(shape = CircleShape, color = c.emeraldTint) {
                            Row(
                                modifier = Modifier.padding(horizontal = 9.dp, vertical = 4.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(4.dp)
                            ) {
                                Icon(Icons.Rounded.HourglassBottom, contentDescription = null, tint = c.emerald, modifier = Modifier.size(11.dp))
                                Text(item.durasiKerja, fontSize = 11.5.sp, fontWeight = FontWeight.Bold, color = c.emerald)
                            }
                        }
                    }
                    if (penalty != null && penalty.hasPenalty) {
                        val penText = when {
                            penalty.isMissingIn && penalty.isMissingOut -> "Lupa Masuk & Pulang"
                            penalty.isMissingIn -> "Lupa Masuk"
                            penalty.isMissingOut && penalty.lateMinutes > 0 -> "Telat ${penalty.lateMinutes}m · Lupa Pulang"
                            penalty.isMissingOut -> "Lupa Pulang"
                            else -> "Telat ${penalty.lateMinutes}m"
                        }
                        Surface(shape = CircleShape, color = if (hasMissing) c.dangerTint else c.warningTint) {
                            Text(
                                text = penText,
                                fontSize = 10.sp,
                                fontWeight = FontWeight.Bold,
                                color = if (hasMissing) c.danger else c.warning,
                                modifier = Modifier.padding(horizontal = 8.dp, vertical = 3.dp)
                            )
                        }
                    }
                }
            }

            HorizontalDivider(color = c.border)
            HistoryPunchLine("Masuk", item.masuk, c.cerulean)
            HistoryPunchLine("Pulang", item.pulang, c.emerald)
        }
    }
}

@Composable
private fun HistoryPunchLine(label: String, punch: AttendancePunch?, accentColor: Color) {
    val c = DS.colors
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        FaceThumbnail(urlString = punch?.photoUrl, size = 46.dp, cornerRadius = 11.dp)
        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(label, fontSize = 12.5.sp, fontWeight = FontWeight.SemiBold, color = c.inkSecondary)
                if (punch != null) {
                    Text("· ${FormatHelper.shortTime(punch.jam)} WIB", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = accentColor)
                }
            }
            Text(
                text = punch?.lokasiAbsen ?: "Belum tercatat",
                fontSize = 12.sp,
                color = if (punch != null) c.inkSecondary else c.inkTertiary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }
        if (punch != null) {
            VerificationBadge(punch.verif)
        }
    }
}
