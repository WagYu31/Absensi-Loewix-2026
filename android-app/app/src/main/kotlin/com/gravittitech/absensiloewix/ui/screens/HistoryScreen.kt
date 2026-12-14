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
import androidx.compose.material.icons.rounded.CalendarToday
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Schedule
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

                if (isBypass) continue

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
    var selectedTab by remember { mutableIntStateOf(0) } // 0 = Harian, 1 = Denda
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
        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .statusBarsPadding()
                .padding(horizontal = 18.dp, vertical = 12.dp),
            verticalArrangement = Arrangement.spacedBy(15.dp)
        ) {
            Text("Riwayat", fontSize = 28.sp, fontWeight = FontWeight.Bold, color = c.ink)

            StepperBarCard(
                title = "${FormatHelper.monthName(selectedMonth)} $selectedYear",
                onPrevious = { stepMonth(-1) },
                onNext = { stepMonth(1) }
            )

            // Segmented Tab (Riwayat Harian | History Denda)
            Surface(
                shape = RoundedCornerShape(14.dp),
                color = c.surfaceMuted,
                border = BorderStroke(0.8.dp, c.border)
            ) {
                Row(modifier = Modifier.fillMaxWidth().padding(4.dp)) {
                    listOf("Riwayat Harian", "History Denda").forEachIndexed { idx, label ->
                        val active = selectedTab == idx
                        Surface(
                            modifier = Modifier
                                .weight(1f)
                                .clip(RoundedCornerShape(11.dp))
                                .clickable { selectedTab = idx },
                            shape = RoundedCornerShape(11.dp),
                            color = if (active) c.surface else Color.Transparent,
                            shadowElevation = if (active) 2.dp else 0.dp
                        ) {
                            Box(
                                modifier = Modifier.padding(vertical = 9.dp),
                                contentAlignment = Alignment.Center
                            ) {
                                Text(
                                    text = label,
                                    fontSize = 13.sp,
                                    fontWeight = if (active) FontWeight.Bold else FontWeight.Medium,
                                    color = if (active) c.ink else c.inkSecondary
                                )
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
                    // Summary Metrics
                    LoewixCard(padding = 16.dp) {
                        Row(modifier = Modifier.fillMaxWidth()) {
                            StatColumn("${data.totalHadir}", "Hadir", c.emerald, Modifier.weight(1f))
                            StatColumn("${data.totalTerlambat}", "Terlambat", c.warning, Modifier.weight(1f))
                            StatColumn(data.totalJamKerja, "Jam Kerja", c.cerulean, Modifier.weight(1f))
                        }
                    }

                    if (data.items.isEmpty()) {
                        EmptyStateView(
                            icon = Icons.Rounded.CalendarToday,
                            title = "Belum Ada Catatan",
                            message = "Belum ada presensi tercatat pada periode ${data.periodeLabel}."
                        )
                    } else {
                        Column(verticalArrangement = Arrangement.spacedBy(11.dp)) {
                            data.items.forEach { item ->
                                DailyHistoryCard(item)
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

            Spacer(Modifier.height(14.dp))
        }
    }
}

@Composable
private fun StatColumn(value: String, label: String, color: Color, modifier: Modifier = Modifier) {
    val c = DS.colors
    Column(modifier = modifier, horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Text(value, fontSize = 19.sp, fontWeight = FontWeight.Bold, color = color)
        Text(label, fontSize = 12.sp, color = c.inkSecondary)
    }
}

@Composable
private fun DailyHistoryCard(item: DailyHistoryItem) {
    val c = DS.colors
    LoewixCard(padding = 14.dp) {
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(item.hari, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = c.ink)
                    Text(item.tanggalId, fontSize = 12.sp, color = c.inkSecondary)
                }
                if (item.durasiKerja.isNotEmpty() && item.durasiKerja != "-") {
                    StatusPill(item.durasiKerja, c.emerald, c.emeraldTint)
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
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        FaceThumbnail(urlString = punch?.photoUrl, size = 40.dp, cornerRadius = 10.dp)
        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(label, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = c.ink)
                if (punch != null) {
                    Text("· ${FormatHelper.shortTime(punch.jam)} WIB", fontSize = 13.sp, fontWeight = FontWeight.Bold, color = accentColor)
                }
            }
            Text(
                text = punch?.lokasiAbsen ?: "Belum tercatat",
                fontSize = 11.5.sp,
                color = c.inkTertiary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }
        if (punch != null) {
            VerificationBadge(punch.verif)
        }
    }
}
