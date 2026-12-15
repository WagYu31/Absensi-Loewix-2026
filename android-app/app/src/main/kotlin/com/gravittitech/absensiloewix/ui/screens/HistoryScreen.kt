package com.gravittitech.absensiloewix.ui.screens

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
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
import androidx.compose.material.icons.rounded.Balance
import androidx.compose.material.icons.rounded.CalendarMonth
import androidx.compose.material.icons.rounded.CalendarToday
import androidx.compose.material.icons.rounded.Cancel
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.HourglassBottom
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.PersonOff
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
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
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
import com.gravittitech.absensiloewix.models.PayslipData
import com.gravittitech.absensiloewix.ui.theme.DS
import com.gravittitech.absensiloewix.ui.theme.EmptyStateView
import com.gravittitech.absensiloewix.ui.theme.FaceThumbnail
import com.gravittitech.absensiloewix.ui.theme.InlineNotice
import com.gravittitech.absensiloewix.ui.theme.LoewixCard
import com.gravittitech.absensiloewix.ui.theme.LoewixSectionHeader
import com.gravittitech.absensiloewix.ui.theme.NoticeTone
import com.gravittitech.absensiloewix.ui.theme.SkeletonBlock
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
    val isNewRule: Boolean,
    val carryInMinutes: Int,
    val totalMinutesCombined: Int,
    val leaveFromLate: Int,
    val carryOutMinutes: Int,
    val leaveFromMissing: Int,
    val totalLeaveDeducted: Int,
    val free300Aktif: Boolean,
    val free300Sisa: Int,
    val isWahyuSpecialQuota: Boolean,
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

    val activeTierIndex: Int
        get() = when {
            totalLateMinutes <= freeQuotaMinutes -> 0
            totalLateMinutes <= tier1MaxMinutes -> 1
            totalLateMinutes <= tier2MaxMinutes -> 2
            else -> 3
        }

    val activeTierLabel: String
        get() = when (activeTierIndex) {
            0 -> {
                val rem = (freeQuotaMinutes - totalLateMinutes).coerceAtLeast(0)
                if (totalLateMinutes == 0) "Bebas telat · Kuota $freeQuotaMinutes mnt utuh"
                else "Dalam kuota gratis · Sisa $rem mnt"
            }
            1 -> "Tarif aktif · Rp 300 / menit"
            2 -> "Tarif aktif · Rp 600 / menit"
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

            val skema = history.skemaDenda
            val isNewRule = skema?.isNewRule ?: (history.tahun >= 2027)
            val effLateTotal = skema?.rawTelatMenit ?: totalLateMin
            val carryIn = skema?.carryInMenit ?: 0
            val combinedMin = skema?.totalMenitTerhitung ?: (carryIn + effLateTotal)
            val cutiTelat = skema?.potongCutiTelat ?: (combinedMin / 480)
            val carryOut = skema?.carryOutMenit ?: (combinedMin % 480)
            val effMissIn = skema?.tidakAbsenMasuk ?: missIn
            val effMissOut = skema?.tidakAbsenPulang ?: missOut
            val leaveFromMiss = if (isNewRule) (skema?.potongCutiLupa ?: effMissIn) else 0
            val totalLeaveDed = skema?.potongCutiBulan ?: (cutiTelat + leaveFromMiss)

            val lateFine = if (isNewRule) {
                0.0
            } else when {
                effLateTotal <= b1 -> 0.0
                effLateTotal <= b2 -> (effLateTotal - b1) * 300.0
                effLateTotal <= b3 -> (60 * 300.0) + (effLateTotal - b2) * 600.0
                else -> (60 * 300.0) + (60 * 600.0) + (effLateTotal - b3) * 2_000.0
            }
            val missingFine = if (isNewRule) 0.0 else (effMissIn + effMissOut) * 25_000.0

            return MonthlyFineSummary(
                isNewRule = isNewRule,
                carryInMinutes = carryIn,
                totalMinutesCombined = combinedMin,
                leaveFromLate = cutiTelat,
                carryOutMinutes = carryOut,
                leaveFromMissing = leaveFromMiss,
                totalLeaveDeducted = totalLeaveDed,
                free300Aktif = skema?.free300Aktif ?: false,
                free300Sisa = skema?.free300Sisa ?: 0,
                isWahyuSpecialQuota = isWahyu,
                freeQuotaMinutes = b1,
                tier1MaxMinutes = b2,
                tier2MaxMinutes = b3,
                totalLateMinutes = effLateTotal,
                lateDayCount = lateDays,
                missingInCount = effMissIn,
                missingOutCount = effMissOut,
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
    var payslip by remember { mutableStateOf<PayslipData?>(null) }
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
            payslip = try { authStore.api.fetchPayslip(tok, selectedMonth, selectedYear) } catch (_: Throwable) { null }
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

                // Flagship Sliding Capsule Switcher matching iOS matchedGeometryEffect
                val penaltyCount = fineSummary?.penaltyDays?.size ?: 0
                Surface(
                    shape = CircleShape,
                    color = if (c.isDark) c.surfaceMuted else Color(0xFFEAF2FC),
                    border = BorderStroke(0.75.dp, c.border.copy(alpha = 0.75f))
                ) {
                    BoxWithConstraints(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(4.dp)
                    ) {
                        val slotWidth = (maxWidth - 4.dp) / 2
                        val pillOffset by animateDpAsState(
                            targetValue = if (selectedTab == 0) 0.dp else slotWidth + 4.dp,
                            animationSpec = spring(dampingRatio = 0.82f, stiffness = Spring.StiffnessMediumLow),
                            label = "segmentSlide"
                        )
                        Surface(
                            modifier = Modifier
                                .offset(x = pillOffset)
                                .width(slotWidth)
                                .height(40.dp),
                            shape = CircleShape,
                            color = c.surface,
                            border = BorderStroke(0.7.dp, c.border.copy(alpha = 0.9f)),
                            shadowElevation = 3.dp
                        ) {}

                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                            listOf("Presensi", "History Denda").forEachIndexed { idx, label ->
                                val active = selectedTab == idx
                                Box(
                                    modifier = Modifier
                                        .weight(1f)
                                        .height(40.dp)
                                        .clip(CircleShape)
                                        .clickable { selectedTab = idx },
                                    contentAlignment = Alignment.Center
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
                }

                if (errorMessage != null) {
                    InlineNotice(text = errorMessage!!, tone = NoticeTone.ERROR)
                }

                val data = history
                if (data != null && fineSummary != null) {
                    Crossfade(
                        targetState = selectedTab,
                        animationSpec = tween(220),
                        label = "historyTabFade"
                    ) { tabIdx ->
                        Column(verticalArrangement = Arrangement.spacedBy(15.dp)) {
                            if (tabIdx == 0) {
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
                                                text = if (fineSummary.isNewRule) {
                                                    if (fineSummary.totalLeaveDeducted > 0) "Potong Cuti ${fineSummary.totalLeaveDeducted} Hari · Sisa ${fineSummary.carryOutMinutes}/480m"
                                                    else if (hasNotice || fineSummary.totalMinutesCombined > 0) "Telat ${fineSummary.totalMinutesCombined}/480 mnt · Belum Potong Cuti"
                                                    else "Disiplin Baik · 0 Potong Cuti"
                                                } else {
                                                    if (hasFine) "Est. Denda ${FormatHelper.rupiah(fineSummary.totalAttendanceFineRupiah)}"
                                                    else if (hasNotice) "Total Telat ${fineSummary.totalLateMinutes} mnt · Bebas Denda"
                                                    else "Tidak Ada Denda Bulan Ini"
                                                },
                                                fontSize = 12.5.sp,
                                                fontWeight = FontWeight.Bold,
                                                color = c.ink
                                            )
                                            Text(
                                                text = if (hasNotice) "${fineSummary.penaltyDays.size} tanggal tercatat · Ketuk untuk lihat rincian"
                                                else if (fineSummary.isNewRule) "Ketuk untuk cek progres 480 menit & aturan cuti"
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
                            DendaHeroCard(data = data, fines = fineSummary)
                            DendaBreakdownGrid(fines = fineSummary)

                            payslip?.takeIf { it.potongan.isNotEmpty() }?.let { ps ->
                                RecordedPayslipDeductionsCard(payslip = ps)
                            }

                            LoewixSectionHeader(
                                title = "Rincian Pelanggaran Harian",
                                dotColor = c.danger,
                                trailingText = "${fineSummary.penaltyDays.size} catatan"
                            )

                            if (fineSummary.penaltyDays.isEmpty()) {
                                LoewixCard(padding = 8.dp) {
                                    EmptyStateView(
                                        icon = Icons.Rounded.CheckCircle,
                                        title = "Mantap! Bebas Denda",
                                        message = "Tidak ada keterlambatan atau absen kosong di periode ini.",
                                        tint = c.emerald
                                    )
                                }
                            } else {
                                Column(verticalArrangement = Arrangement.spacedBy(11.dp)) {
                                    fineSummary.penaltyDays.forEach { rec ->
                                        PenaltyDayCard(
                                            record = rec,
                                            selectedMonth = selectedMonth,
                                            isNewRule = fineSummary.isNewRule
                                        )
                                    }
                                }
                            }

                            FineSchemeCollapsibleCard(fines = fineSummary)
                        }
                        }
                    }
                } else if (isLoading) {
                    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        SkeletonBlock(Modifier.fillMaxWidth().height(110.dp), cornerRadius = 20.dp)
                        SkeletonBlock(Modifier.fillMaxWidth().height(160.dp), cornerRadius = 20.dp)
                        SkeletonBlock(Modifier.fillMaxWidth().height(160.dp), cornerRadius = 20.dp)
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
                            Row(
                                modifier = Modifier.padding(horizontal = 8.dp, vertical = 3.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(4.dp)
                            ) {
                                Icon(
                                    imageVector = if (hasMissing) Icons.Rounded.Warning else Icons.Rounded.Schedule,
                                    contentDescription = null,
                                    tint = if (hasMissing) c.danger else c.warning,
                                    modifier = Modifier.size(11.dp)
                                )
                                Text(
                                    text = penText,
                                    fontSize = 10.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = if (hasMissing) c.danger else c.warning
                                )
                            }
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

@Composable
private fun DendaHeroCard(data: MonthlyHistoryData, fines: MonthlyFineSummary) {
    val hasFine = if (fines.isNewRule) fines.totalLeaveDeducted > 0 else fines.totalAttendanceFineRupiah > 0
    val hasLateWithinQuota = if (fines.isNewRule) (!hasFine && fines.totalMinutesCombined > 0) else (!hasFine && fines.totalLateMinutes > 0)
    val gradColors = when {
        hasFine -> listOf(Color(0xFFE11D48), Color(0xFFF43F5E), Color(0xFFFB7185))
        hasLateWithinQuota -> listOf(Color(0xFFD97706), Color(0xFFF59E0B), Color(0xFFFBBF24))
        else -> listOf(Color(0xFF08B281), Color(0xFF16D296), Color(0xFF2CE6AE))
    }
    val glowColor = when {
        hasFine -> Color(0xFFFDA4AF)
        hasLateWithinQuota -> Color(0xFFFEF08A)
        else -> Color(0xFFA8FFE6)
    }
    val statusPill = when {
        fines.isNewRule && fines.totalLeaveDeducted > 0 -> "Potong ${fines.totalLeaveDeducted} Hari Cuti"
        fines.isNewRule && fines.totalMinutesCombined > 0 -> "Akumulasi Berjalan"
        fines.isNewRule -> "Disiplin Baik"
        hasFine -> "Kena Denda"
        hasLateWithinQuota -> "Dalam Kuota Gratis"
        else -> "Bebas Denda"
    }
    val quotaRatio = if (fines.isNewRule) {
        (fines.carryOutMinutes.toFloat() / 480f).coerceIn(0f, 1f)
    } else {
        (fines.totalLateMinutes.toFloat() / fines.freeQuotaMinutes.coerceAtLeast(1).toFloat()).coerceIn(0f, 1f)
    }

    Surface(
        modifier = Modifier
            .fillMaxWidth()
            .shadow(12.dp, RoundedCornerShape(24.dp), ambientColor = gradColors.first(), spotColor = gradColors.first()),
        shape = RoundedCornerShape(24.dp),
        color = Color.Transparent,
        border = BorderStroke(0.9.dp, Color.White.copy(alpha = 0.24f))
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .background(Brush.linearGradient(gradColors, start = Offset(0f, 900f), end = Offset(900f, 0f)))
        ) {
            Box(
                modifier = Modifier
                    .matchParentSize()
                    .background(Brush.radialGradient(listOf(glowColor.copy(alpha = 0.52f), Color.Transparent), center = Offset(860f, 90f), radius = 580f))
            )
            Column(modifier = Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
                Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Surface(shape = CircleShape, color = Color.White.copy(alpha = 0.22f)) {
                        Row(
                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 5.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(5.dp)
                        ) {
                            Icon(
                                imageVector = if (hasFine) Icons.Rounded.Warning else if (hasLateWithinQuota) Icons.Rounded.Schedule else Icons.Rounded.VerifiedUser,
                                contentDescription = null,
                                tint = Color.White,
                                modifier = Modifier.size(13.dp)
                            )
                            Text(if (fines.isNewRule) "POTONGAN CUTI ABSENSI" else "AKUMULASI DENDA", fontSize = 10.sp, fontWeight = FontWeight.ExtraBold, letterSpacing = 0.9.sp, color = Color.White)
                        }
                    }
                    Spacer(Modifier.weight(1f))
                    Surface(shape = CircleShape, color = Color.Black.copy(alpha = 0.16f)) {
                        Text(statusPill, fontSize = 11.sp, fontWeight = FontWeight.Bold, color = Color.White, modifier = Modifier.padding(horizontal = 10.dp, vertical = 5.dp))
                    }
                }

                Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                    Text(
                        if (fines.isNewRule) "${fines.totalLeaveDeducted} Hari Cuti" else FormatHelper.rupiah(fines.totalAttendanceFineRupiah),
                        fontSize = 32.sp,
                        fontWeight = FontWeight.ExtraBold,
                        color = Color.White,
                        maxLines = 1
                    )
                    Text(
                        if (fines.isNewRule) "Konversi telat & lupa absen periode ${data.periodeLabel}"
                        else "Estimasi denda presensi periode ${data.periodeLabel}",
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Medium,
                        color = Color.White.copy(alpha = 0.9f)
                    )
                }

                Surface(
                    shape = RoundedCornerShape(14.dp),
                    color = Color.Black.copy(alpha = 0.14f),
                    border = BorderStroke(0.75.dp, Color.White.copy(alpha = 0.18f))
                ) {
                    if (fines.isNewRule) {
                        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(7.dp)) {
                            Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                                Text("Akumulasi Telat (480m = 1 Cuti)", fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, color = Color.White.copy(alpha = 0.92f))
                                Spacer(Modifier.weight(1f))
                                Text("${fines.carryOutMinutes} / 480 mnt", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Color.White)
                            }
                            Box(modifier = Modifier.fillMaxWidth().height(7.dp).clip(CircleShape).background(Color.Black.copy(alpha = 0.20f))) {
                                if (fines.carryOutMinutes > 0) {
                                    Box(modifier = Modifier.fillMaxWidth(quotaRatio.coerceAtLeast(0.04f)).height(7.dp).clip(CircleShape).background(Color.White))
                                }
                            }
                            Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                                Text(
                                    text = if (fines.free300Aktif) "Bonus Free 300m aktif · Sisa ${fines.free300Sisa}/300 mnt"
                                    else if (fines.carryInMinutes > 0) "Carry-in +${fines.carryInMinutes} mnt · Total ${fines.totalMinutesCombined} mnt"
                                    else "Tanpa kuota gratis · Dibawa ke bln berikut",
                                    fontSize = 11.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = Color.White.copy(alpha = 0.92f),
                                    modifier = Modifier.weight(1f)
                                )
                                if (fines.leaveFromLate > 0) {
                                    Text("${fines.leaveFromLate} cuti telat", fontSize = 11.sp, fontWeight = FontWeight.Bold, color = Color.White)
                                }
                            }
                        }
                    } else {
                        Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(7.dp)) {
                            Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                                    Text("Kuota Gratis", fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, color = Color.White.copy(alpha = 0.92f))
                                    if (fines.isWahyuSpecialQuota) {
                                        Surface(shape = CircleShape, color = Color.White.copy(alpha = 0.24f)) {
                                            Text("KHUSUS 60m", fontSize = 9.sp, fontWeight = FontWeight.ExtraBold, color = Color.White, modifier = Modifier.padding(horizontal = 6.dp, vertical = 2.dp))
                                        }
                                    }
                                }
                                Spacer(Modifier.weight(1f))
                                Text("${fines.totalLateMinutes} / ${fines.freeQuotaMinutes} mnt", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Color.White)
                            }

                            Box(modifier = Modifier.fillMaxWidth().height(7.dp).clip(CircleShape).background(Color.Black.copy(alpha = 0.20f))) {
                                if (fines.totalLateMinutes > 0) {
                                    Box(modifier = Modifier.fillMaxWidth(quotaRatio.coerceAtLeast(0.04f)).height(7.dp).clip(CircleShape).background(Color.White))
                                }
                            }

                            Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                                Text(fines.activeTierLabel, fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = Color.White.copy(alpha = 0.92f), modifier = Modifier.weight(1f))
                                if (fines.totalLateMinutes > fines.freeQuotaMinutes) {
                                    Text("+${fines.totalLateMinutes - fines.freeQuotaMinutes} mnt kena denda", fontSize = 11.sp, fontWeight = FontWeight.Bold, color = Color.White)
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
private fun DendaBreakdownGrid(fines: MonthlyFineSummary) {
    val c = DS.colors
    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        BentoFineTile(
            icon = Icons.Rounded.Schedule,
            title = if (fines.isNewRule) "Keterlambatan" else "Denda Telat",
            primaryMetric = "${fines.totalLateMinutes}",
            unit = "menit",
            subtitle = if (fines.lateDayCount > 0) "${fines.lateDayCount} hari terlambat" else "Tidak ada telat",
            amountText = if (fines.isNewRule) "${fines.leaveFromLate} Hari Cuti · +${fines.carryOutMinutes}m" else FormatHelper.rupiah(fines.lateFineRupiah),
            accent = if (fines.isNewRule) (if (fines.leaveFromLate > 0 || fines.carryOutMinutes > 0) c.warning else c.inkSecondary) else (if (fines.lateFineRupiah > 0) c.warning else c.inkSecondary),
            iconBg = c.warningTint,
            iconColor = c.warning,
            modifier = Modifier.weight(1f)
        )
        BentoFineTile(
            icon = Icons.Rounded.PersonOff,
            title = "Tidak Absen",
            primaryMetric = "${fines.totalMissingCount}",
            unit = "kali",
            subtitle = if (fines.totalMissingCount > 0) "${fines.missingInCount} masuk · ${fines.missingOutCount} pulang" else "Lengkap masuk & pulang",
            amountText = if (fines.isNewRule) "${fines.leaveFromMissing} Hari Cuti" else FormatHelper.rupiah(fines.missingFineRupiah),
            accent = if (fines.isNewRule) (if (fines.leaveFromMissing > 0) c.danger else c.inkSecondary) else (if (fines.missingFineRupiah > 0) c.danger else c.inkSecondary),
            iconBg = c.dangerTint,
            iconColor = c.danger,
            modifier = Modifier.weight(1f)
        )
    }
}

@Composable
private fun BentoFineTile(
    icon: ImageVector,
    title: String,
    primaryMetric: String,
    unit: String,
    subtitle: String,
    amountText: String,
    accent: Color,
    iconBg: Color,
    iconColor: Color,
    modifier: Modifier = Modifier
) {
    val c = DS.colors
    LoewixCard(modifier = modifier, padding = 14.dp, radius = 18.dp) {
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                Box(modifier = Modifier.size(28.dp).clip(RoundedCornerShape(8.dp)).background(iconBg), contentAlignment = Alignment.Center) {
                    Icon(icon, contentDescription = null, tint = iconColor, modifier = Modifier.size(16.dp))
                }
                Text(title, fontSize = 12.5.sp, fontWeight = FontWeight.Bold, color = c.ink, maxLines = 1)
            }
            Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(primaryMetric, fontSize = 24.sp, fontWeight = FontWeight.ExtraBold, color = c.ink)
                Text(unit, fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, color = c.inkSecondary, modifier = Modifier.padding(bottom = 3.dp))
            }
            Text(subtitle, fontSize = 11.sp, color = c.inkTertiary, maxLines = 1, overflow = TextOverflow.Ellipsis)
            HorizontalDivider(color = c.border)
            Text(amountText, fontSize = 13.5.sp, fontWeight = FontWeight.Bold, color = accent, maxLines = 1)
        }
    }
}

@Composable
private fun RecordedPayslipDeductionsCard(payslip: PayslipData) {
    val c = DS.colors
    LoewixCard(padding = 14.dp, radius = 18.dp) {
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Box(modifier = Modifier.size(30.dp).clip(RoundedCornerShape(9.dp)).background(c.ceruleanTint), contentAlignment = Alignment.Center) {
                    Icon(Icons.Rounded.Description, contentDescription = null, tint = c.cerulean, modifier = Modifier.size(17.dp))
                }
                Column(modifier = Modifier.weight(1f)) {
                    Text("Tercatat di Slip Gaji ${payslip.periodeLabel}", fontSize = 13.5.sp, fontWeight = FontWeight.Bold, color = c.ink)
                    Text("Potongan resmi yang masuk ke slip gaji", fontSize = 11.5.sp, color = c.inkSecondary)
                }
            }
            HorizontalDivider(color = c.border)
            payslip.potongan.forEach { row ->
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    Text(row.deskripsi, fontSize = 13.sp, color = c.inkSecondary, modifier = Modifier.weight(1f))
                    Text("-${row.jumlahFormatted}", fontSize = 13.sp, fontWeight = FontWeight.Bold, color = c.danger)
                }
            }
        }
    }
}

@Composable
private fun PenaltyDayCard(record: DailyPenaltyRecord, selectedMonth: Int, isNewRule: Boolean) {
    val c = DS.colors
    val item = record.item
    val dayNum = item.tanggal.takeLast(2)
    val monthShort = FormatHelper.monthName(selectedMonth).take(3).uppercase()
    val isSevere = record.isMissingIn || record.isMissingOut
    val toneColor = if (isSevere) c.danger else c.warning
    val toneTint = if (isSevere) c.dangerTint else c.warningTint

    LoewixCard(padding = 14.dp, radius = 18.dp) {
        Column(verticalArrangement = Arrangement.spacedBy(11.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Surface(modifier = Modifier.size(44.dp), shape = RoundedCornerShape(12.dp), color = toneTint) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
                        Text(dayNum, fontSize = 17.sp, fontWeight = FontWeight.Bold, color = toneColor)
                        Text(monthShort, fontSize = 9.sp, fontWeight = FontWeight.Bold, letterSpacing = 0.6.sp, color = toneColor.copy(alpha = 0.85f))
                    }
                }
                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                    Text("${item.hari}, ${item.tanggalId}", fontSize = 14.5.sp, fontWeight = FontWeight.Bold, color = c.ink)
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        Surface(shape = CircleShape, color = c.ceruleanTint) {
                            Text(record.shiftLabel, fontSize = 10.5.sp, fontWeight = FontWeight.SemiBold, color = c.cerulean, modifier = Modifier.padding(horizontal = 8.dp, vertical = 2.5.dp))
                        }
                        if (item.durasiKerja != "-" && item.durasiKerja.isNotEmpty()) {
                            Text("Kerja ${item.durasiKerja}", fontSize = 11.sp, color = c.inkTertiary)
                        }
                    }
                }
            }

            Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                TimeMiniBox(
                    label = "Masuk",
                    time = item.masuk?.let { "${FormatHelper.shortTime(it.jam)} WIB" } ?: "Tidak absen",
                    isError = record.isMissingIn,
                    isWarning = !record.isMissingIn && record.lateMinutes > 0,
                    modifier = Modifier.weight(1f)
                )
                Icon(Icons.AutoMirrored.Rounded.ArrowForward, contentDescription = null, tint = c.inkTertiary, modifier = Modifier.size(13.dp))
                TimeMiniBox(
                    label = "Pulang",
                    time = item.pulang?.let { "${FormatHelper.shortTime(it.jam)} WIB" } ?: if (record.isMissingOut) "Tidak absen" else "Belum tercatat",
                    isError = record.isMissingOut,
                    isWarning = false,
                    modifier = Modifier.weight(1f)
                )
            }

            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                if (record.lateMinutes > 0) {
                    PenaltyDetailTag(
                        icon = Icons.Rounded.Schedule,
                        title = "Terlambat ${record.lateMinutes} menit",
                        trailing = "Jadwal ${record.expectedCheckIn}",
                        fg = c.warning,
                        bg = c.warningTint
                    )
                }
                if (record.isMissingIn) {
                    PenaltyDetailTag(
                        icon = Icons.Rounded.Cancel,
                        title = "Tidak Absen Masuk",
                        trailing = if (isNewRule) "Potong 1 Cuti" else "Rp 25.000",
                        fg = c.danger,
                        bg = c.dangerTint
                    )
                }
                if (record.isMissingOut) {
                    PenaltyDetailTag(
                        icon = Icons.Rounded.Cancel,
                        title = "Tidak Absen Pulang",
                        trailing = if (isNewRule) "Tidak Potong Cuti" else "Rp 25.000",
                        fg = if (isNewRule) c.inkSecondary else c.danger,
                        bg = if (isNewRule) c.surfaceMuted else c.dangerTint
                    )
                }
            }
        }
    }
}

@Composable
private fun TimeMiniBox(
    label: String,
    time: String,
    isError: Boolean,
    isWarning: Boolean,
    modifier: Modifier = Modifier
) {
    val c = DS.colors
    val fg = when {
        isError -> c.danger
        isWarning -> c.warning
        else -> c.ink
    }
    val bg = when {
        isError -> c.dangerTint.copy(alpha = 0.55f)
        isWarning -> c.warningTint.copy(alpha = 0.55f)
        else -> c.surfaceMuted
    }
    Surface(modifier = modifier, shape = RoundedCornerShape(10.dp), color = bg) {
        Column(modifier = Modifier.padding(horizontal = 10.dp, vertical = 7.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(label, fontSize = 10.sp, fontWeight = FontWeight.Medium, color = c.inkTertiary)
            Text(time, fontSize = 12.sp, fontWeight = FontWeight.Bold, color = fg, maxLines = 1)
        }
    }
}

@Composable
private fun PenaltyDetailTag(
    icon: ImageVector,
    title: String,
    trailing: String,
    fg: Color,
    bg: Color
) {
    Surface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(10.dp), color = bg) {
        Row(
            modifier = Modifier.padding(horizontal = 10.dp, vertical = 7.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(7.dp)
        ) {
            Icon(icon, contentDescription = null, tint = fg, modifier = Modifier.size(14.dp))
            Text(title, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = fg, modifier = Modifier.weight(1f))
            Text(trailing, fontSize = 11.5.sp, fontWeight = FontWeight.Bold, color = fg)
        }
    }
}

@Composable
private fun FineSchemeCollapsibleCard(fines: MonthlyFineSummary) {
    val c = DS.colors
    var expanded by remember { mutableStateOf(false) }
    val arrowRot by animateFloatAsState(if (expanded) 180f else 0f, label = "fineRot")
    val b1 = fines.freeQuotaMinutes
    val b2 = fines.tier1MaxMinutes
    val b3 = fines.tier2MaxMinutes

    LoewixCard(padding = 14.dp, radius = 18.dp) {
        Column {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clickable { expanded = !expanded },
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Box(modifier = Modifier.size(32.dp).clip(RoundedCornerShape(10.dp)).background(c.ceruleanTint), contentAlignment = Alignment.Center) {
                    Icon(Icons.Rounded.Balance, contentDescription = null, tint = c.cerulean, modifier = Modifier.size(17.dp))
                }
                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(1.dp)) {
                    Text(if (fines.isNewRule) "Aturan Potong Cuti Absensi" else "Skema Perhitungan Denda", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = c.ink)
                    Text(
                        text = if (fines.isNewRule) "Berlaku mulai 1 Jan 2027 · 480 mnt = 1 Cuti"
                        else if (fines.isWahyuSpecialQuota) "Kuota khusus 60 mnt gratis · Ketuk untuk detail"
                        else "Kuota $b1 mnt gratis · Tarif progresif",
                        fontSize = 11.5.sp,
                        color = c.inkSecondary
                    )
                }
                Icon(Icons.Rounded.KeyboardArrowDown, contentDescription = null, tint = c.inkTertiary, modifier = Modifier.rotate(arrowRot))
            }

            AnimatedVisibility(visible = expanded) {
                Column(modifier = Modifier.padding(top = 12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    HorizontalDivider(color = c.border)
                    if (fines.isNewRule) {
                        SchemeTierRow("Kuota gratis telat bulanan", "Tidak ada", true, c.cerulean)
                        SchemeTierRow("Akumulasi keterlambatan", "480 mnt = 1 Cuti", fines.leaveFromLate > 0, c.warning)
                        SchemeTierRow("Sisa menit (< 480 mnt)", "Dibawa ke bln depan", fines.carryOutMinutes > 0, c.emerald)
                        SchemeTierRow("Tidak absen masuk", "1 Cuti / kejadian", fines.missingInCount > 0, c.danger)
                        SchemeTierRow("Lupa absen pulang", "Tidak potong cuti", false, c.emerald)
                        SchemeTierRow("Jatah cuti tahunan (12 + 3 free)", "15 Hari / thn", true, c.cerulean)
                        SchemeTierRow("Batas gabungan/bln (Bln 1=3, 2=4, 3=5, 4–12=6)", "Lebih = Pro-rate /25", true, c.cerulean)
                        SchemeTierRow("Saat 15 cuti habis (Bonus + Potong)", "Free 300m -> Gapok/25", fines.free300Aktif, c.danger)
                    } else {
                        SchemeTierRow("Telat 0 s/d $b1 menit pertama", "Gratis", fines.activeTierIndex == 0, c.emerald)
                        SchemeTierRow("Menit ke-${b1 + 1} s/d $b2", "Rp 300 / mnt", fines.activeTierIndex == 1, c.warning)
                        SchemeTierRow("Menit ke-${b2 + 1} s/d $b3", "Rp 600 / mnt", fines.activeTierIndex == 2, c.warning)
                        SchemeTierRow("Setelah $b3 menit", "Rp 2.000 / mnt", fines.activeTierIndex == 3, c.danger)
                        SchemeTierRow("Tidak absen (masuk / pulang)", "Rp 25.000 / kejadian", fines.totalMissingCount > 0, c.danger)
                    }
                }
            }
        }
    }
}

@Composable
private fun SchemeTierRow(label: String, rate: String, isActive: Boolean, accent: Color) {
    val c = DS.colors
    Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Box(modifier = Modifier.size(6.5.dp).clip(CircleShape).background(if (isActive) accent else c.inkTertiary.copy(alpha = 0.45f)))
        Text(label, fontSize = 12.5.sp, fontWeight = if (isActive) FontWeight.Bold else FontWeight.Medium, color = if (isActive) c.ink else c.inkSecondary, modifier = Modifier.weight(1f))
        Text(rate, fontSize = 12.sp, fontWeight = FontWeight.Bold, color = if (isActive) accent else c.inkSecondary)
    }
}
