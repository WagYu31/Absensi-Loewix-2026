import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var authStore: AuthStore

    @State private var selectedMonth: Int
    @State private var selectedYear: Int
    @State private var historyData: MonthlyHistoryData?
    @State private var isLoading = false
    @State private var errorMessage: String?

    init() {
        let cal = Calendar.current
        let now = Date()
        _selectedMonth = State(initialValue: cal.component(.month, from: now))
        _selectedYear = State(initialValue: cal.component(.year, from: now))
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    monthStepper

                    if let errorMessage {
                        InlineNotice(text: errorMessage, tone: .error)
                    }

                    if let data = historyData {
                        monthlySummaryCard(data)

                        if data.items.isEmpty {
                            EmptyStateView(
                                icon: "calendar.badge.exclamationmark",
                                title: "Belum Ada Riwayat",
                                message: "Tidak ada data presensi tercatat pada \(data.periodeLabel)."
                            )
                        } else {
                            VStack(spacing: 12) {
                                ForEach(data.items) { item in
                                    dayCard(item)
                                }
                            }
                        }
                    } else if isLoading {
                        VStack(spacing: 12) {
                            RoundedRectangle(cornerRadius: DS.radiusCard).fill(DS.surfaceMuted).frame(height: 92)
                            ForEach(0..<3, id: \.self) { _ in
                                RoundedRectangle(cornerRadius: DS.radiusCard).fill(DS.surfaceMuted).frame(height: 150)
                            }
                        }
                        .redacted(reason: .placeholder)
                    }
                }
                .padding(.horizontal, DS.pagePadding)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(DS.canvas.ignoresSafeArea())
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

            VStack(spacing: 1) {
                Text("\(FormatHelper.monthName(selectedMonth)) \(String(selectedYear))")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(DS.ink)
                Text("Rekap Kehadiran Bulanan")
                    .font(.system(size: 11))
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

    // MARK: - Monthly Summary Card

    private func monthlySummaryCard(_ data: MonthlyHistoryData) -> some View {
        let onTime = max(data.totalHadir - data.totalTerlambat, 0)
        let onTimeRatio = data.totalHadir > 0 ? Double(onTime) / Double(data.totalHadir) : 0

        return VStack(spacing: 14) {
            HStack(spacing: 0) {
                summaryMetric(value: "\(data.totalHadir)", unit: "hari", label: "Hadir", accent: DS.emerald)
                Rectangle().fill(DS.border).frame(width: 0.75, height: 36)
                summaryMetric(
                    value: "\(data.totalTerlambat)",
                    unit: "kali",
                    label: "Terlambat",
                    accent: data.totalTerlambat > 0 ? DS.warning : DS.inkTertiary
                )
                Rectangle().fill(DS.border).frame(width: 0.75, height: 36)
                summaryMetric(value: data.totalJamKerja, unit: "", label: "Jam Kerja", accent: DS.cerulean)
            }

            if data.totalHadir > 0 {
                VStack(spacing: 5) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(DS.warningTint).frame(height: 6)
                            Capsule()
                                .fill(DS.emerald)
                                .frame(width: max(0, geo.size.width * onTimeRatio), height: 6)
                        }
                    }
                    .frame(height: 6)

                    HStack {
                        Text("Tepat waktu: \(onTime) hari")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(DS.emerald)
                        Spacer()
                        Text("\(Int((onTimeRatio * 100).rounded()))% disiplin")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(DS.inkSecondary)
                    }
                }
            }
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

    private func dayCard(_ item: DailyHistoryItem) -> some View {
        let dayNum = String(item.tanggal.suffix(2))
        let monthShort = String(FormatHelper.monthName(selectedMonth).prefix(3)).uppercased()
        let hasDuration = item.durasiKerja != "-" && !item.durasiKerja.isEmpty

        return VStack(spacing: 12) {
            HStack(spacing: 12) {
                VStack(spacing: 1) {
                    Text(dayNum)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(DS.cerulean)
                        .monospacedDigit()
                    Text(monthShort)
                        .font(.system(size: 9.5, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(DS.cerulean.opacity(0.8))
                }
                .frame(width: 44, height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(DS.ceruleanTint)
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.hari)
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundStyle(DS.ink)
                    Text(item.tanggalID)
                        .font(.system(size: 12))
                        .foregroundStyle(DS.inkSecondary)
                }

                Spacer()

                if hasDuration {
                    HStack(spacing: 4) {
                        Image(systemName: "hourglass")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(item.durasiKerja)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .monospacedDigit()
                    }
                    .foregroundStyle(DS.emerald)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(DS.emeraldTint))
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
        do {
            historyData = try await APIClient.shared.fetchHistory(token: token, month: selectedMonth, year: selectedYear)
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
            errorMessage = error.localizedDescription
        }
    }
}
