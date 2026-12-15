import SwiftUI

// MARK: - Fine Calculation Engine (Matches ssll.id-giti.com/karyawan/absen.php)

private struct DailyPenaltyRecord: Identifiable {
    var id: String { item.id }
    let item: DailyHistoryItem
    let shiftLabel: String
    let expectedCheckIn: String
    let lateMinutes: Int
    let isMissingIn: Bool
    let isMissingOut: Bool

    var hasPenalty: Bool {
        lateMinutes > 0 || isMissingIn || isMissingOut
    }

    var missingCount: Int {
        (isMissingIn ? 1 : 0) + (isMissingOut ? 1 : 0)
    }

    var missingFineRupiah: Double {
        Double(missingCount) * 25_000
    }
}

private struct MonthlyFineSummary {
    let isNewRule: Bool
    let carryInMinutes: Int
    let totalMinutesCombined: Int
    let leaveFromLate: Int
    let carryOutMinutes: Int
    let leaveFromMissing: Int
    let totalLeaveDeducted: Int
    let free300Aktif: Bool
    let free300Sisa: Int

    let isWahyuSpecialQuota: Bool
    let freeQuotaMinutes: Int     // b1 (60 for Wahyu NIK 577, 20 for others)
    let tier1MaxMinutes: Int      // b2 = b1 + 60
    let tier2MaxMinutes: Int      // b3 = b1 + 120

    let totalLateMinutes: Int
    let lateDayCount: Int
    let missingInCount: Int
    let missingOutCount: Int
    let lateFineRupiah: Double
    let missingFineRupiah: Double
    let totalAttendanceFineRupiah: Double

    let dayRecords: [String: DailyPenaltyRecord]
    let penaltyDays: [DailyPenaltyRecord]

    var totalMissingCount: Int { missingInCount + missingOutCount }

    /// 0 = Gratis, 1 = Rp 300/m, 2 = Rp 600/m, 3 = Rp 2.000/m
    var activeTierIndex: Int {
        if totalLateMinutes <= freeQuotaMinutes { return 0 }
        if totalLateMinutes <= tier1MaxMinutes { return 1 }
        if totalLateMinutes <= tier2MaxMinutes { return 2 }
        return 3
    }

    var activeTierLabel: String {
        switch activeTierIndex {
        case 0:
            let rem = max(freeQuotaMinutes - totalLateMinutes, 0)
            return totalLateMinutes == 0
                ? "Bebas telat · Kuota \(freeQuotaMinutes) mnt utuh"
                : "Dalam kuota gratis · Sisa \(rem) mnt"
        case 1:
            return "Tarif aktif · Rp 300 / menit"
        case 2:
            return "Tarif aktif · Rp 600 / menit"
        default:
            return "Tarif aktif · Rp 2.000 / menit"
        }
    }

    static func compute(from history: MonthlyHistoryData, employee: Employee?) -> MonthlyFineSummary {
        let nik = employee?.nik.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let nip = employee?.nip.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() ?? ""
        let nama = employee?.nama ?? ""
        let baseShift = employee?.shifting.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() ?? "N"
        let isBypass = (nip == "TEST001" || baseShift == "TEST")

        let isWahyu = (nik == "577" || nama.localizedCaseInsensitiveContains("Wahyu Utomo"))
        let b1 = isWahyu ? 60 : 20
        let b2 = b1 + 60
        let b3 = b1 + 120

        let todayYMD = wibTodayYMD()

        var totalLateMin = 0
        var lateDays = 0
        var missIn = 0
        var missOut = 0
        var map: [String: DailyPenaltyRecord] = [:]
        var penalized: [DailyPenaltyRecord] = []

        for item in history.items {
            let isSaturday = item.hari.localizedCaseInsensitiveContains("sabtu")
            let effShift = effectiveShiftCode(base: baseShift, isSaturday: isSaturday)
            let expected = expectedCheckInTime(for: effShift)
            let shiftBadge = shiftShortName(for: effShift, expected: expected)

            if isBypass {
                let rec = DailyPenaltyRecord(
                    item: item,
                    shiftLabel: shiftBadge,
                    expectedCheckIn: expected,
                    lateMinutes: 0,
                    isMissingIn: false,
                    isMissingOut: false
                )
                map[item.tanggal] = rec
                continue
            }

            let isPastDate = item.tanggal < todayYMD
            let masukSec = item.masuk.flatMap { parseTimeSeconds($0.jam) }
            let pulangSec = item.pulang.flatMap { parseTimeSeconds($0.jam) }

            var isErrorMasuk = false
            var isErrorPulang = false

            switch (masukSec, pulangSec) {
            case (.some(let mSec), .none):
                // Single punch only: >= 12:00 counts as check-out without check-in (matching absen.php)
                if mSec >= 12 * 3600 {
                    isErrorMasuk = true
                } else if isPastDate {
                    isErrorPulang = true
                }
            case (.none, .some):
                isErrorMasuk = true
            case (.some(let mSec), .some(let pSec)):
                if mSec > 13 * 3600 {
                    isErrorMasuk = true
                }
                if pSec < 11 * 3600 {
                    isErrorPulang = true
                }
            case (.none, .none):
                break
            }

            var lateMin = 0
            if !isErrorMasuk, let mSec = masukSec, let expSec = parseTimeSeconds(expected) {
                if mSec > expSec {
                    lateMin = (mSec - expSec) / 60
                }
            }

            if lateMin > 0 {
                totalLateMin += lateMin
                lateDays += 1
            }
            if isErrorMasuk { missIn += 1 }
            if isErrorPulang { missOut += 1 }

            let rec = DailyPenaltyRecord(
                item: item,
                shiftLabel: shiftBadge,
                expectedCheckIn: expected,
                lateMinutes: lateMin,
                isMissingIn: isErrorMasuk,
                isMissingOut: isErrorPulang
            )
            map[item.tanggal] = rec
            if rec.hasPenalty {
                penalized.append(rec)
            }
        }

        let skema = history.skemaDenda
        let isNewRule = skema?.isNewRule ?? (history.tahun >= 2027)
        let effLateTotal = skema?.rawTelatMenit ?? totalLateMin
        let carryIn = skema?.carryInMenit ?? 0
        let combinedMin = skema?.totalMenitTerhitung ?? (carryIn + effLateTotal)
        let cutiTelat = skema?.potongCutiTelat ?? (combinedMin / 480)
        let carryOut = skema?.carryOutMenit ?? (combinedMin % 480)
        let effMissIn = skema?.tidakAbsenMasuk ?? missIn
        let effMissOut = skema?.tidakAbsenPulang ?? missOut
        let leaveFromMiss = isNewRule ? (skema?.potongCutiLupa ?? effMissIn) : 0
        let totalLeaveDed = skema?.potongCutiBulan ?? (cutiTelat + leaveFromMiss)

        // Progressive late fine calculation (legacy <= Dec 2026)
        let rate1: Double = 300
        let rate2: Double = 600
        let rate3: Double = 2_000
        let rateMiss: Double = 25_000

        let lateFine: Double
        if isNewRule {
            lateFine = 0
        } else if effLateTotal <= b1 {
            lateFine = 0
        } else if effLateTotal <= b2 {
            lateFine = Double(effLateTotal - b1) * rate1
        } else if effLateTotal <= b3 {
            lateFine = (60 * rate1) + Double(effLateTotal - b2) * rate2
        } else {
            lateFine = (60 * rate1) + (60 * rate2) + Double(effLateTotal - b3) * rate3
        }

        let missFine = isNewRule ? 0 : Double(effMissIn + effMissOut) * rateMiss

        return MonthlyFineSummary(
            isNewRule: isNewRule,
            carryInMinutes: carryIn,
            totalMinutesCombined: combinedMin,
            leaveFromLate: cutiTelat,
            carryOutMinutes: carryOut,
            leaveFromMissing: leaveFromMiss,
            totalLeaveDeducted: totalLeaveDed,
            free300Aktif: skema?.free300Aktif ?? false,
            free300Sisa: skema?.free300Sisa ?? 0,
            isWahyuSpecialQuota: isWahyu,
            freeQuotaMinutes: b1,
            tier1MaxMinutes: b2,
            tier2MaxMinutes: b3,
            totalLateMinutes: effLateTotal,
            lateDayCount: lateDays,
            missingInCount: effMissIn,
            missingOutCount: effMissOut,
            lateFineRupiah: lateFine,
            missingFineRupiah: missFine,
            totalAttendanceFineRupiah: lateFine + missFine,
            dayRecords: map,
            penaltyDays: penalized
        )
    }

    private static func wibTodayYMD() -> String {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(identifier: "Asia/Jakarta") ?? .current
        return df.string(from: Date())
    }

    private static func effectiveShiftCode(base: String, isSaturday: Bool) -> String {
        guard isSaturday else { return base.isEmpty ? "N" : base }
        switch base {
        case "T": return "TW"
        case "P8": return "P8W"
        default: return "W"
        }
    }

    private static func expectedCheckInTime(for code: String) -> String {
        switch code {
        case "P": return "07:00"
        case "P8", "P8W": return "08:00"
        case "M", "W": return "08:30"
        case "N": return "09:00"
        case "T", "TW": return "09:10"
        case "S": return "09:30"
        default: return "09:00"
        }
    }

    private static func shiftShortName(for code: String, expected: String) -> String {
        switch code {
        case "P": return "Shift Pagi · \(expected)"
        case "P8": return "Shift P8 · \(expected)"
        case "P8W": return "Sabtu P8 · \(expected)"
        case "M": return "Shift M · \(expected)"
        case "N": return "Shift Siang · \(expected)"
        case "S": return "Shift S · \(expected)"
        case "T": return "Shift T · \(expected)"
        case "TW": return "Sabtu T · \(expected)"
        case "W": return "Sabtu · \(expected)"
        default: return "Shift \(code) · \(expected)"
        }
    }

    private static func parseTimeSeconds(_ raw: String) -> Int? {
        let comps = raw.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ":")
        guard comps.count >= 2, let h = Int(comps[0]), let m = Int(comps[1]) else { return nil }
        let s = comps.count >= 3 ? (Int(comps[2]) ?? 0) : 0
        return h * 3600 + m * 60 + s
    }
}

// MARK: - HistoryView (Riwayat Presensi & History Denda)

struct HistoryView: View {
    enum Segment: Int, CaseIterable, Identifiable {
        case presensi = 0
        case denda = 1

        var id: Int { rawValue }
        var title: String {
            switch self {
            case .presensi: return "Presensi"
            case .denda: return "History Denda"
            }
        }
        var icon: String {
            switch self {
            case .presensi: return "calendar.badge.clock"
            case .denda: return "exclamationmark.triangle.fill"
            }
        }
    }

    @EnvironmentObject private var authStore: AuthStore
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var segmentNS

    @State private var selectedSegment: Segment = .presensi
    @State private var selectedMonth: Int
    @State private var selectedYear: Int
    @State private var historyData: MonthlyHistoryData?
    @State private var payslipData: PayslipData?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showFineRules = false

    init() {
        let cal = Calendar.current
        let now = Date()
        _selectedMonth = State(initialValue: cal.component(.month, from: now))
        _selectedYear = State(initialValue: cal.component(.year, from: now))
    }

    private var fineSummary: MonthlyFineSummary? {
        guard let historyData else { return nil }
        return MonthlyFineSummary.compute(from: historyData, employee: authStore.employee)
    }

    private var payslipPenaltyItems: [PayslipLineItem] {
        guard let slip = payslipData else { return [] }
        return slip.potongan.filter { item in
            let lower = item.deskripsi.lowercased()
            return lower.contains("denda") || lower.contains("potongan cuti")
        }
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                DS.canvas.ignoresSafeArea()

                // Soft sky-wash top atmosphere consistent with redesigned Home & Presensi
                LinearGradient(
                    colors: colorScheme == .light
                        ? [Color(hex: 0xE6F3FF), Color(hex: 0xF4F9FF), DS.canvas]
                        : [Color(hex: 0x111E36), Color(hex: 0x0E1626), DS.canvas],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 240)
                .ignoresSafeArea(edges: .top)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        monthStepper
                        segmentSwitcher

                        if let errorMessage {
                            InlineNotice(text: errorMessage, tone: .error)
                        }

                        if let data = historyData, let fines = fineSummary {
                            if selectedSegment == .presensi {
                                presensiContent(data: data, fines: fines)
                                    .transition(.opacity)
                            } else {
                                historyDendaContent(data: data, fines: fines)
                                    .transition(.opacity)
                            }
                        } else if isLoading {
                            loadingSkeleton
                        }
                    }
                    .padding(.horizontal, DS.pagePadding)
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                }
            }
            .navigationTitle("Riwayat")
            .navigationBarTitleDisplayMode(.large)
            .refreshable { await loadHistory() }
            .task(id: "\(selectedYear)-\(selectedMonth)") { await loadHistory() }
        }
    }

    // MARK: - Month Stepper

    private var monthStepper: some View {
        HStack {
            Button {
                Haptics.light()
                stepMonth(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(DS.cerulean)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(DS.ceruleanTint))
            }
            .buttonStyle(.plain)

            Spacer()

            VStack(spacing: 2) {
                Text("\(FormatHelper.monthName(selectedMonth)) \(String(selectedYear))")
                    .font(.system(size: 16.5, weight: .bold, design: .rounded))
                    .foregroundStyle(DS.ink)
                Text(selectedSegment == .presensi ? "Rekap Kehadiran Bulanan" : "Rincian Denda & Keterlambatan")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(DS.inkTertiary)
            }

            Spacer()

            Button {
                Haptics.light()
                stepMonth(1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(DS.cerulean)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(DS.ceruleanTint))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .loewixCard(padding: 4, radius: DS.radiusXL)
    }

    // MARK: - Flagship Sliding Segment Switcher

    private var segmentSwitcher: some View {
        let penaltyCount = fineSummary?.penaltyDays.count ?? 0

        return HStack(spacing: 4) {
            ForEach(Segment.allCases) { tab in
                let isSelected = (selectedSegment == tab)
                Button {
                    guard selectedSegment != tab else { return }
                    Haptics.light()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        selectedSegment = tab
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(
                                isSelected
                                    ? (tab == .denda && penaltyCount > 0 ? DS.danger : DS.cerulean)
                                    : DS.inkSecondary
                            )

                        Text(tab.title)
                            .font(.system(size: 13.5, weight: isSelected ? .bold : .semibold))
                            .foregroundStyle(isSelected ? DS.ink : DS.inkSecondary)

                        if tab == .denda, historyData != nil {
                            if penaltyCount > 0 {
                                Text("\(penaltyCount)")
                                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 6.5)
                                    .padding(.vertical, 2)
                                    .background(
                                        Capsule().fill(
                                            (fineSummary?.totalAttendanceFineRupiah ?? 0) > 0
                                                ? DS.danger
                                                : DS.warning
                                        )
                                    )
                            } else {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(DS.emerald)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(DS.surface)
                                .shadow(
                                    color: colorScheme == .light
                                        ? Color(hex: 0x1864C8, opacity: 0.11)
                                        : Color.black.opacity(0.32),
                                    radius: 8,
                                    y: 3
                                )
                                .overlay(
                                    Capsule()
                                        .strokeBorder(DS.border.opacity(0.9), lineWidth: 0.7)
                                )
                                .matchedGeometryEffect(id: "history_segment_pill", in: segmentNS)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            Capsule()
                .fill(colorScheme == .light ? Color(hex: 0xEAF2FC) : DS.surfaceMuted)
        )
        .overlay(
            Capsule()
                .strokeBorder(DS.border.opacity(0.75), lineWidth: 0.7)
        )
    }

    // MARK: - Tab 0: Presensi Content

    @ViewBuilder
    private func presensiContent(data: MonthlyHistoryData, fines: MonthlyFineSummary) -> some View {
        monthlySummaryCard(data, fines: fines)

        if data.items.isEmpty {
            EmptyStateView(
                icon: "calendar.badge.exclamationmark",
                title: "Belum Ada Riwayat",
                message: "Tidak ada data presensi tercatat pada \(data.periodeLabel)."
            )
        } else {
            VStack(spacing: 12) {
                ForEach(data.items) { item in
                    dayCard(item, penalty: fines.dayRecords[item.tanggal])
                }
            }
        }
    }

    private func monthlySummaryCard(_ data: MonthlyHistoryData, fines: MonthlyFineSummary) -> some View {
        let lateCount = fines.lateDayCount
        let onTime = max(data.totalHadir - lateCount, 0)
        let onTimeRatio = data.totalHadir > 0 ? Double(onTime) / Double(data.totalHadir) : 0

        return VStack(spacing: 14) {
            HStack(spacing: 0) {
                summaryMetric(value: "\(data.totalHadir)", unit: "hari", label: "Hadir", accent: DS.emerald)
                Rectangle().fill(DS.border).frame(width: 0.75, height: 36)
                summaryMetric(
                    value: "\(lateCount)",
                    unit: "kali",
                    label: "Terlambat",
                    accent: lateCount > 0 ? DS.warning : DS.inkTertiary
                )
                Rectangle().fill(DS.border).frame(width: 0.75, height: 36)
                summaryMetric(value: data.totalJamKerja, unit: "", label: "Jam Kerja", accent: DS.cerulean)
            }

            if data.totalHadir > 0 {
                VStack(spacing: 5) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(DS.warningTint).frame(height: 6.5)
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [Color(hex: 0x26E2A3), DS.emerald],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(0, geo.size.width * onTimeRatio), height: 6.5)
                        }
                    }
                    .frame(height: 6.5)

                    HStack {
                        Text("Tepat waktu: \(onTime) hari")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(DS.emerald)
                        Spacer()
                        Text("\(Int((onTimeRatio * 100).rounded()))% disiplin")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(DS.inkSecondary)
                    }
                }
            }

            // Quick jump strip into History Denda
            Button {
                Haptics.light()
                withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                    selectedSegment = .denda
                }
            } label: {
                let hasIssue = fines.isNewRule ? (fines.totalLeaveDeducted > 0) : (fines.totalAttendanceFineRupiah > 0)
                let hasNotice = !fines.penaltyDays.isEmpty || fines.totalMinutesCombined > 0
                let accentColor: Color = hasIssue ? DS.danger : (hasNotice ? DS.warning : DS.emerald)
                let bgColor: Color = hasIssue ? DS.dangerTint : (hasNotice ? DS.warningTint : DS.emeraldTint)

                HStack(spacing: 10) {
                    Image(systemName: hasIssue ? "exclamationmark.triangle.fill" : (hasNotice ? "clock.badge.exclamationmark" : "checkmark.shield.fill"))
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(accentColor)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(DS.surface.opacity(colorScheme == .light ? 0.9 : 0.35)))

                    VStack(alignment: .leading, spacing: 1) {
                        Text(
                            fines.isNewRule
                                ? (fines.totalLeaveDeducted > 0
                                    ? "Potong Cuti \(fines.totalLeaveDeducted) Hari · Sisa \(fines.carryOutMinutes)/480m"
                                    : (hasNotice ? "Telat \(fines.totalMinutesCombined)/480 mnt · Belum Potong Cuti" : "Disiplin Baik · 0 Potong Cuti"))
                                : (hasIssue
                                    ? "Est. Denda \(FormatHelper.rupiah(fines.totalAttendanceFineRupiah))"
                                    : (hasNotice ? "Total Telat \(fines.totalLateMinutes) mnt · Bebas Denda" : "Tidak Ada Denda Bulan Ini"))
                        )
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(DS.ink)

                        Text(
                            hasNotice
                                ? "\(fines.penaltyDays.count) tanggal tercatat · Ketuk untuk lihat rincian"
                                : (fines.isNewRule ? "Ketuk untuk cek progres 480 menit & aturan cuti" : "Ketuk untuk cek kuota gratis & skema denda")
                        )
                        .font(.system(size: 11))
                        .foregroundStyle(DS.inkSecondary)
                    }

                    Spacer(minLength: 4)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(accentColor)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(bgColor)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(accentColor.opacity(0.22), lineWidth: 0.8)
                )
            }
            .buttonStyle(.plain)
        }
        .loewixCard(padding: 15)
    }

    private func summaryMetric(value: String, unit: String, label: String, accent: Color) -> some View {
        VStack(spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(accent)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(DS.inkTertiary)
                }
            }
            Text(label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(DS.inkSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Daily Attendance Card

    private func dayCard(_ item: DailyHistoryItem, penalty: DailyPenaltyRecord?) -> some View {
        let dayNum = String(item.tanggal.suffix(2))
        let monthShort = String(FormatHelper.monthName(selectedMonth).prefix(3)).uppercased()
        let hasDuration = item.durasiKerja != "-" && !item.durasiKerja.isEmpty
        let hasMissing = (penalty?.isMissingIn == true || penalty?.isMissingOut == true)
        let isLate = (penalty?.lateMinutes ?? 0) > 0

        let badgeFg: Color = hasMissing ? DS.danger : (isLate ? DS.warning : DS.cerulean)
        let badgeBg: Color = hasMissing ? DS.dangerTint : (isLate ? DS.warningTint : DS.ceruleanTint)

        return VStack(spacing: 12) {
            HStack(spacing: 12) {
                VStack(spacing: 1) {
                    Text(dayNum)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(badgeFg)
                        .monospacedDigit()
                    Text(monthShort)
                        .font(.system(size: 9.5, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(badgeFg.opacity(0.8))
                }
                .frame(width: 44, height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(badgeBg)
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.hari)
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundStyle(DS.ink)
                    Text(item.tanggalID)
                        .font(.system(size: 12))
                        .foregroundStyle(DS.inkSecondary)
                }

                Spacer(minLength: 6)

                VStack(alignment: .trailing, spacing: 5) {
                    if hasDuration {
                        HStack(spacing: 4) {
                            Image(systemName: "hourglass")
                                .font(.system(size: 10, weight: .semibold))
                            Text(item.durasiKerja)
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .monospacedDigit()
                        }
                        .foregroundStyle(DS.emerald)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(DS.emeraldTint))
                    }

                    if let penalty, penalty.hasPenalty {
                        HStack(spacing: 4) {
                            Image(systemName: hasMissing ? "exclamationmark.circle.fill" : "clock.badge.exclamationmark")
                                .font(.system(size: 10, weight: .bold))
                            Text(compactPenaltyBadgeText(penalty))
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                .monospacedDigit()
                        }
                        .foregroundStyle(hasMissing ? DS.danger : DS.warning)
                        .padding(.horizontal, 8.5)
                        .padding(.vertical, 3.5)
                        .background(Capsule().fill(hasMissing ? DS.dangerTint : DS.warningTint))
                    }
                }
            }

            Divider().overlay(DS.border)

            VStack(spacing: 10) {
                punchRow(label: "Masuk", punch: item.masuk, accent: DS.cerulean)
                punchRow(label: "Pulang", punch: item.pulang, accent: DS.emerald)
            }
        }
        .loewixCard(padding: 14)
    }

    private func compactPenaltyBadgeText(_ penalty: DailyPenaltyRecord) -> String {
        if penalty.isMissingIn && penalty.isMissingOut {
            return "Lupa Masuk & Pulang"
        }
        if penalty.isMissingIn {
            return "Lupa Masuk"
        }
        if penalty.isMissingOut && penalty.lateMinutes > 0 {
            return "Telat \(penalty.lateMinutes)m · Lupa Pulang"
        }
        if penalty.isMissingOut {
            return "Lupa Pulang"
        }
        return "Telat \(penalty.lateMinutes)m"
    }

    private func punchRow(label: String, punch: AttendancePunch?, accent: Color) -> some View {
        HStack(spacing: 12) {
            FaceThumbnail(
                urlString: punch?.photoURL,
                size: 46,
                cornerRadius: 11,
                fallbackIcon: punch == nil ? "clock" : "person.crop.square"
            )

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(label)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(DS.inkSecondary)
                    if let punch {
                        Text("·")
                            .foregroundStyle(DS.inkTertiary)
                        Text("\(FormatHelper.shortTime(punch.jam)) WIB")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(accent)
                            .monospacedDigit()
                    }
                }

                if let punch {
                    Text(punch.lokasiAbsen.isEmpty ? "Lokasi tidak tercatat" : punch.lokasiAbsen)
                        .font(.system(size: 12))
                        .foregroundStyle(DS.inkSecondary)
                        .lineLimit(1)
                } else {
                    Text("Belum tercatat")
                        .font(.system(size: 12.5))
                        .foregroundStyle(DS.inkTertiary)
                }
            }

            Spacer(minLength: 4)

            if let punch {
                VerifBadge(status: punch.verif)
            }
        }
    }

    // MARK: - Tab 1: History Denda Content

    @ViewBuilder
    private func historyDendaContent(data: MonthlyHistoryData, fines: MonthlyFineSummary) -> some View {
        dendaHeroCard(data: data, fines: fines)
        dendaBreakdownGrid(fines: fines)

        if !payslipPenaltyItems.isEmpty, let slip = payslipData {
            payslipRecordedPenaltyCard(slip: slip, items: payslipPenaltyItems)
        }

        VStack(alignment: .leading, spacing: 12) {
            LoewixSectionHeader(
                title: "Rincian Tanggal Kena Denda",
                dotColor: fines.penaltyDays.isEmpty ? DS.emerald : DS.danger,
                trailingText: fines.penaltyDays.isEmpty ? "Bersih" : "\(fines.penaltyDays.count) hari"
            )

            if fines.penaltyDays.isEmpty {
                cleanMonthPenaltyCard(period: data.periodeLabel)
            } else {
                VStack(spacing: 11) {
                    ForEach(fines.penaltyDays) { record in
                        penaltyDayCard(record)
                    }
                }
            }
        }

        fineSchemeCard(fines: fines)
    }

    // MARK: - Hero Akumulasi Denda Card

    private func dendaHeroCard(data: MonthlyHistoryData, fines: MonthlyFineSummary) -> some View {
        let hasFine = fines.isNewRule ? (fines.totalLeaveDeducted > 0) : (fines.totalAttendanceFineRupiah > 0)
        let hasLateWithinQuota = fines.isNewRule
            ? (!hasFine && (fines.totalMinutesCombined > 0))
            : (!hasFine && fines.totalLateMinutes > 0)

        let bgGradient: [Color] = {
            if hasFine {
                return [Color(hex: 0xE11D48), Color(hex: 0xF43F5E), Color(hex: 0xFB7185)]
            } else if hasLateWithinQuota {
                return [Color(hex: 0xD97706), Color(hex: 0xF59E0B), Color(hex: 0xFBBF24)]
            } else {
                return [Color(hex: 0x08B281), Color(hex: 0x16D296), Color(hex: 0x2CE6AE)]
            }
        }()

        let glowColor: Color = hasFine
            ? Color(hex: 0xFDA4AF, opacity: 0.55)
            : (hasLateWithinQuota ? Color(hex: 0xFEF08A, opacity: 0.55) : Color(hex: 0xA8FFE6, opacity: 0.62))

        let statusPillText: String = {
            if fines.isNewRule {
                if fines.totalLeaveDeducted > 0 { return "Potong \(fines.totalLeaveDeducted) Hari Cuti" }
                if fines.totalMinutesCombined > 0 { return "Akumulasi Berjalan" }
                return "Disiplin Baik"
            }
            return hasFine
                ? "Kena Denda"
                : (hasLateWithinQuota ? "Dalam Kuota Gratis" : "Bebas Denda")
        }()

        let quotaRatio: Double = fines.isNewRule
            ? min(max(Double(fines.carryOutMinutes) / 480.0, 0), 1.0)
            : min(max(Double(fines.totalLateMinutes) / Double(max(fines.freeQuotaMinutes, 1)), 0), 1.0)

        return ZStack {
            LinearGradient(colors: bgGradient, startPoint: .bottomLeading, endPoint: .topTrailing)

            RadialGradient(
                colors: [glowColor, Color.clear],
                center: UnitPoint(x: 0.92, y: 0.14),
                startRadius: 8,
                endRadius: 200
            )
            .allowsHitTesting(false)

            RadialGradient(
                colors: [Color.white.opacity(0.18), Color.clear],
                center: UnitPoint(x: 0.08, y: 0.08),
                startRadius: 4,
                endRadius: 150
            )
            .allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center) {
                    HStack(spacing: 6) {
                        Image(systemName: hasFine ? "exclamationmark.triangle.fill" : (hasLateWithinQuota ? "clock.fill" : "checkmark.seal.fill"))
                            .font(.system(size: 11.5, weight: .bold))
                        Text(fines.isNewRule ? "POTONGAN CUTI ABSENSI" : "AKUMULASI DENDA")
                            .font(.system(size: 10.5, weight: .heavy))
                            .tracking(1.0)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color.white.opacity(0.22)))

                    Spacer()

                    Text(statusPillText)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.black.opacity(0.16)))
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(fines.isNewRule ? "\(fines.totalLeaveDeducted) Hari Cuti" : FormatHelper.rupiah(fines.totalAttendanceFineRupiah))
                        .font(.system(size: 34, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                        .minimumScaleFactor(0.75)
                        .lineLimit(1)

                    Text(
                        fines.isNewRule
                            ? "Konversi telat & lupa absen periode \(data.periodeLabel)"
                            : "Estimasi denda presensi periode \(data.periodeLabel)"
                    )
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.88))
                }

                // Visual Progress Meter
                if fines.isNewRule {
                    VStack(spacing: 7) {
                        HStack {
                            Text("Akumulasi Telat (480m = 1 Cuti)")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(Color.white.opacity(0.92))
                            Spacer()
                            Text("\(fines.carryOutMinutes) / 480 mnt")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .monospacedDigit()
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.black.opacity(0.20))
                                    .frame(height: 7)
                                Capsule()
                                    .fill(Color.white)
                                    .frame(width: max(fines.carryOutMinutes > 0 ? 8 : 0, geo.size.width * quotaRatio), height: 7)
                            }
                        }
                        .frame(height: 7)

                        HStack {
                            Text(
                                fines.free300Aktif
                                    ? "Bonus Free 300m aktif · Sisa \(fines.free300Sisa)/300 mnt"
                                    : (fines.carryInMinutes > 0
                                        ? "Carry-in +\(fines.carryInMinutes) mnt · Total \(fines.totalMinutesCombined) mnt"
                                        : "Tanpa kuota gratis · Dibawa ke bln berikut")
                            )
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.92))
                            Spacer()
                            if fines.leaveFromLate > 0 {
                                Text("\(fines.leaveFromLate) cuti telat")
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                            }
                        }
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.black.opacity(0.14))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.75)
                    )
                } else {
                    VStack(spacing: 7) {
                        HStack {
                            HStack(spacing: 5) {
                                Text("Kuota Gratis")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(Color.white.opacity(0.92))
                                if fines.isWahyuSpecialQuota {
                                    Text("KHUSUS 60m")
                                        .font(.system(size: 9, weight: .heavy))
                                        .tracking(0.5)
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(Color.white.opacity(0.24)))
                                }
                            }
                            Spacer()
                            Text("\(fines.totalLateMinutes) / \(fines.freeQuotaMinutes) mnt")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .monospacedDigit()
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.black.opacity(0.20))
                                    .frame(height: 7)
                                Capsule()
                                    .fill(Color.white)
                                    .frame(width: max(fines.totalLateMinutes > 0 ? 8 : 0, geo.size.width * quotaRatio), height: 7)
                            }
                        }
                        .frame(height: 7)

                        HStack {
                            Text(fines.activeTierLabel)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Color.white.opacity(0.92))
                            Spacer()
                            if fines.totalLateMinutes > fines.freeQuotaMinutes {
                                Text("+\(fines.totalLateMinutes - fines.freeQuotaMinutes) mnt kena denda")
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                                    .monospacedDigit()
                            }
                        }
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.black.opacity(0.14))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.75)
                    )
                }
            }
            .padding(18)
        }
        .clipShape(RoundedRectangle(cornerRadius: DS.radiusXL, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusXL, style: .continuous)
                .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.9)
        )
        .shadow(
            color: colorScheme == .light
                ? (hasFine ? Color(hex: 0xE11D48, opacity: 0.24) : (hasLateWithinQuota ? Color(hex: 0xD97706, opacity: 0.22) : Color(hex: 0x0FB87E, opacity: 0.22)))
                : Color.black.opacity(0.32),
            radius: 16,
            y: 8
        )
    }

    // MARK: - 2-Column Bento Fine Breakdown Tiles

    private func dendaBreakdownGrid(fines: MonthlyFineSummary) -> some View {
        HStack(spacing: 12) {
            bentoFineTile(
                icon: "clock.badge.exclamationmark.fill",
                title: fines.isNewRule ? "Keterlambatan" : "Denda Telat",
                primaryMetric: "\(fines.totalLateMinutes)",
                unit: "menit",
                subtitle: fines.lateDayCount > 0 ? "\(fines.lateDayCount) hari terlambat" : "Tidak ada telat",
                amountText: fines.isNewRule
                    ? "\(fines.leaveFromLate) Hari Cuti · +\(fines.carryOutMinutes)m"
                    : FormatHelper.rupiah(fines.lateFineRupiah),
                accent: (fines.isNewRule ? (fines.leaveFromLate > 0 || fines.carryOutMinutes > 0) : fines.lateFineRupiah > 0) ? DS.warning : DS.inkSecondary,
                iconBg: DS.warningTint,
                iconColor: DS.warning
            )

            bentoFineTile(
                icon: "person.crop.circle.badge.xmark",
                title: "Tidak Absen",
                primaryMetric: "\(fines.totalMissingCount)",
                unit: "kali",
                subtitle: missingSubtitle(fines),
                amountText: fines.isNewRule
                    ? "\(fines.leaveFromMissing) Hari Cuti"
                    : FormatHelper.rupiah(fines.missingFineRupiah),
                accent: (fines.isNewRule ? fines.leaveFromMissing > 0 : fines.missingFineRupiah > 0) ? DS.danger : DS.inkSecondary,
                iconBg: DS.dangerTint,
                iconColor: DS.danger
            )
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func missingSubtitle(_ fines: MonthlyFineSummary) -> String {
        if fines.totalMissingCount == 0 { return "Absen lengkap" }
        var parts: [String] = []
        if fines.missingInCount > 0 { parts.append("\(fines.missingInCount) masuk") }
        if fines.missingOutCount > 0 { parts.append("\(fines.missingOutCount) pulang") }
        return parts.joined(separator: " · ")
    }

    private func bentoFineTile(
        icon: String,
        title: String,
        primaryMetric: String,
        unit: String,
        subtitle: String,
        amountText: String,
        accent: Color,
        iconBg: Color,
        iconColor: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(iconColor)
                    .frame(width: 32, height: 32)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(iconBg)
                    )
                Text(title)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(DS.inkSecondary)
                    .lineLimit(1)
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(primaryMetric)
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundStyle(DS.ink)
                        .monospacedDigit()
                    Text(unit)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(DS.inkTertiary)
                }
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(DS.inkTertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            Divider().overlay(DS.border)

            Text(amountText)
                .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                .foregroundStyle(accent)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .loewixCard(padding: 14)
    }

    // MARK: - Recorded HR Payslip Penalties Card (Optional)

    private func payslipRecordedPenaltyCard(slip: PayslipData, items: [PayslipLineItem]) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Image(systemName: "doc.text.fill")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(DS.indigo)
                    .frame(width: 28, height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                            .fill(DS.indigoTint)
                    )

                VStack(alignment: .leading, spacing: 1) {
                    Text("Tercatat di Slip Gaji \(slip.periodeLabel)")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(DS.ink)
                    Text("Nominal resmi yang dipotong pada penggajian bulan ini")
                        .font(.system(size: 11))
                        .foregroundStyle(DS.inkTertiary)
                }

                Spacer(minLength: 0)
            }

            Divider().overlay(DS.border)

            VStack(spacing: 8) {
                ForEach(items) { line in
                    HStack {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(line.deskripsi.lowercased().contains("cuti") ? DS.warning : DS.danger)
                                .frame(width: 6, height: 6)
                            Text(line.deskripsi)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(DS.ink)
                        }
                        Spacer()
                        Text("-\(line.jumlahFormatted)")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .foregroundStyle(DS.danger)
                            .monospacedDigit()
                    }
                }
            }
        }
        .loewixCard(padding: 14)
    }

    // MARK: - Per-Day Penalty Card

    private func penaltyDayCard(_ record: DailyPenaltyRecord) -> some View {
        let item = record.item
        let dayNum = String(item.tanggal.suffix(2))
        let monthShort = String(FormatHelper.monthName(selectedMonth).prefix(3)).uppercased()
        let isSevere = record.isMissingIn || record.isMissingOut
        let toneColor = isSevere ? DS.danger : DS.warning
        let toneTint = isSevere ? DS.dangerTint : DS.warningTint

        return VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 12) {
                VStack(spacing: 1) {
                    Text(dayNum)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(toneColor)
                        .monospacedDigit()
                    Text(monthShort)
                        .font(.system(size: 9.5, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(toneColor.opacity(0.85))
                }
                .frame(width: 44, height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(toneTint)
                )

                VStack(alignment: .leading, spacing: 2.5) {
                    Text("\(item.hari), \(item.tanggalID)")
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundStyle(DS.ink)

                    HStack(spacing: 6) {
                        Text(record.shiftLabel)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(DS.cerulean)
                            .padding(.horizontal, 7.5)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(DS.ceruleanTint))

                        if item.durasiKerja != "-" && !item.durasiKerja.isEmpty {
                            Text("Kerja \(item.durasiKerja)")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(DS.inkTertiary)
                        }
                    }
                }

                Spacer(minLength: 0)
            }

            // Compact Check-in / Check-out timeline strip
            HStack(spacing: 10) {
                timeMiniBox(
                    label: "Masuk",
                    time: item.masuk.map { "\(FormatHelper.shortTime($0.jam)) WIB" } ?? "Tidak absen",
                    isError: record.isMissingIn,
                    isWarning: !record.isMissingIn && record.lateMinutes > 0
                )

                Image(systemName: "arrow.right")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(DS.inkTertiary)

                timeMiniBox(
                    label: "Pulang",
                    time: item.pulang.map { "\(FormatHelper.shortTime($0.jam)) WIB" } ?? (record.isMissingOut ? "Tidak absen" : "Belum tercatat"),
                    isError: record.isMissingOut,
                    isWarning: false
                )
            }

            // Explicit Penalty Tags
            VStack(alignment: .leading, spacing: 6) {
                if record.lateMinutes > 0 {
                    penaltyDetailTag(
                        icon: "clock.badge.exclamationmark.fill",
                        title: "Terlambat \(record.lateMinutes) menit",
                        trailing: "Jadwal \(record.expectedCheckIn)",
                        fg: DS.warning,
                        bg: DS.warningTint
                    )
                }

                if record.isMissingIn {
                    penaltyDetailTag(
                        icon: "xmark.circle.fill",
                        title: "Tidak Absen Masuk",
                        trailing: selectedYear >= 2027 ? "Potong 1 Cuti" : "Rp 25.000",
                        fg: DS.danger,
                        bg: DS.dangerTint
                    )
                }

                if record.isMissingOut {
                    penaltyDetailTag(
                        icon: selectedYear >= 2027 ? "info.circle.fill" : "xmark.circle.fill",
                        title: "Tidak Absen Pulang",
                        trailing: selectedYear >= 2027 ? "Tidak Potong Cuti" : "Rp 25.000",
                        fg: selectedYear >= 2027 ? DS.inkSecondary : DS.danger,
                        bg: selectedYear >= 2027 ? DS.surfaceMuted : DS.dangerTint
                    )
                }
            }
        }
        .loewixCard(padding: 14)
    }

    private func timeMiniBox(label: String, time: String, isError: Bool, isWarning: Bool) -> some View {
        let fg: Color = isError ? DS.danger : (isWarning ? DS.warning : DS.ink)
        return VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(DS.inkTertiary)
            Text(time)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(fg)
                .monospacedDigit()
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 7.5)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(DS.surfaceMuted)
        )
    }

    private func penaltyDetailTag(icon: String, title: String, trailing: String, fg: Color, bg: Color) -> some View {
        HStack(spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(fg)
            Text(title)
                .font(.system(size: 12.5, weight: .bold))
                .foregroundStyle(DS.ink)
            Spacer(minLength: 4)
            Text(trailing)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(fg)
                .monospacedDigit()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7.5)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(bg)
        )
    }

    // MARK: - Clean Month Empty State

    private func cleanMonthPenaltyCard(period: String) -> some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(DS.emeraldTint)
                    .frame(width: 56, height: 56)
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(DS.emerald)
            }
            Text("Mantap! Bebas Denda")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(DS.ink)
            Text("Tidak ada keterlambatan maupun lupa absen yang tercatat pada \(period).")
                .font(.system(size: 13))
                .foregroundStyle(DS.inkSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
        .padding(.horizontal, 16)
        .loewixCard(padding: 0)
    }

    // MARK: - Collapsible Fine Rules Reference Card

    private func fineSchemeCard(fines: MonthlyFineSummary) -> some View {
        let b1 = fines.freeQuotaMinutes
        let b2 = fines.tier1MaxMinutes
        let b3 = fines.tier2MaxMinutes

        return VStack(spacing: 0) {
            Button {
                Haptics.light()
                withAnimation(.spring(response: 0.30, dampingFraction: 0.85)) {
                    showFineRules.toggle()
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "scalemass.fill")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(DS.cerulean)
                        .frame(width: 32, height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(DS.ceruleanTint)
                        )

                    VStack(alignment: .leading, spacing: 1.5) {
                        Text("Skema Perhitungan Denda")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(DS.ink)
                        Text(fines.isWahyuSpecialQuota ? "Kuota khusus 60 mnt gratis · Ketuk untuk detail" : "Kuota \(b1) mnt gratis · Tarif progresif")
                            .font(.system(size: 11.5))
                            .foregroundStyle(DS.inkSecondary)
                    }

                    Spacer()

                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(DS.inkTertiary)
                        .rotationEffect(.degrees(showFineRules ? 180 : 0))
                }
            }
            .buttonStyle(.plain)

            if showFineRules {
                VStack(spacing: 8) {
                    Divider()
                        .overlay(DS.border)
                        .padding(.top, 12)
                        .padding(.bottom, 4)

                    if fines.isNewRule {
                        schemeRow(
                            label: "Kuota gratis telat bulanan",
                            rate: "Tidak ada",
                            isActive: true,
                            accent: DS.cerulean
                        )
                        schemeRow(
                            label: "Akumulasi keterlambatan",
                            rate: "480 mnt = 1 Cuti",
                            isActive: fines.leaveFromLate > 0,
                            accent: DS.warning
                        )
                        schemeRow(
                            label: "Sisa menit (< 480 mnt)",
                            rate: "Dibawa ke bln depan",
                            isActive: fines.carryOutMinutes > 0,
                            accent: DS.emerald
                        )
                        schemeRow(
                            label: "Tidak absen masuk",
                            rate: "1 Cuti / kejadian",
                            isActive: fines.missingInCount > 0,
                            accent: DS.danger
                        )
                        schemeRow(
                            label: "Lupa absen pulang",
                            rate: "Tidak potong cuti",
                            isActive: false,
                            accent: DS.emerald
                        )
                        schemeRow(
                            label: "Jatah cuti tahunan (12 + 3 free)",
                            rate: "15 Hari / thn",
                            isActive: true,
                            accent: DS.cerulean
                        )
                        schemeRow(
                            label: "Batas gabungan/bln (Bln 1=3, 2=4, 3=5, 4–12=6)",
                            rate: "Lebih = Pro-rate /25",
                            isActive: true,
                            accent: DS.cerulean
                        )
                        schemeRow(
                            label: "Saat 15 cuti habis (Bonus + Potong)",
                            rate: "Free 300m -> Gapok/25",
                            isActive: fines.free300Aktif,
                            accent: DS.danger
                        )
                    } else {
                        schemeRow(
                            label: "Telat 0 s/d \(b1) menit pertama",
                            rate: "Gratis",
                            isActive: fines.activeTierIndex == 0,
                            accent: DS.emerald
                        )
                        schemeRow(
                            label: "Menit ke-\(b1 + 1) s/d \(b2)",
                            rate: "Rp 300 / mnt",
                            isActive: fines.activeTierIndex == 1,
                            accent: DS.warning
                        )
                        schemeRow(
                            label: "Menit ke-\(b2 + 1) s/d \(b3)",
                            rate: "Rp 600 / mnt",
                            isActive: fines.activeTierIndex == 2,
                            accent: DS.warning
                        )
                        schemeRow(
                            label: "Setelah \(b3) menit",
                            rate: "Rp 2.000 / mnt",
                            isActive: fines.activeTierIndex == 3,
                            accent: DS.danger
                        )
                        schemeRow(
                            label: "Tidak absen (masuk / pulang)",
                            rate: "Rp 25.000 / kejadian",
                            isActive: fines.totalMissingCount > 0,
                            accent: DS.danger
                        )
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .loewixCard(padding: 14)
    }

    private func schemeRow(label: String, rate: String, isActive: Bool, accent: Color) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(isActive ? accent : DS.inkTertiary.opacity(0.45))
                .frame(width: 6.5, height: 6.5)

            Text(label)
                .font(.system(size: 12.5, weight: isActive ? .bold : .medium))
                .foregroundStyle(isActive ? DS.ink : DS.inkSecondary)

            Spacer(minLength: 6)

            Text(rate)
                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                .foregroundStyle(isActive ? accent : DS.inkSecondary)
                .monospacedDigit()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isActive ? accent.opacity(colorScheme == .light ? 0.10 : 0.18) : DS.surfaceMuted.opacity(0.65))
        )
    }

    // MARK: - Loading Skeleton

    private var loadingSkeleton: some View {
        VStack(spacing: 12) {
            RoundedRectangle(cornerRadius: DS.radiusXL).fill(DS.surfaceMuted).frame(height: 126)
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: DS.radiusCard).fill(DS.surfaceMuted).frame(height: 148)
            }
        }
        .redacted(reason: .placeholder)
    }

    // MARK: - Helpers

    private func stepMonth(_ delta: Int) {
        var m = selectedMonth + delta
        var y = selectedYear
        if m < 1 { m = 12; y -= 1 }
        if m > 12 { m = 1; y += 1 }
        selectedMonth = m
        selectedYear = y
    }

    private func loadHistory() async {
        guard let token = authStore.token else { return }
        isLoading = true
        defer { isLoading = false }
        errorMessage = nil

        async let historyTask = APIClient.shared.fetchHistory(token: token, month: selectedMonth, year: selectedYear)
        async let payslipTask: PayslipData? = try? APIClient.shared.fetchPayslip(token: token, month: selectedMonth, year: selectedYear)

        do {
            historyData = try await historyTask
            payslipData = await payslipTask
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
            errorMessage = error.localizedDescription
        }
    }
}
