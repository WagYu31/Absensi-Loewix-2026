import SwiftUI

struct PerformanceView: View {
    @EnvironmentObject private var authStore: AuthStore

    @State private var filterType: String = "monthly"
    @State private var selectedMonth: Int = Calendar.current.component(.month, from: Date())
    @State private var selectedYear: Int = max(2026, Calendar.current.component(.year, from: Date()))
    @State private var leaderboardTab: LeaderboardTab = .performance
    @State private var data: PerformanceData?
    @State private var isLoading = false
    @State private var errorMessage: String?

    enum LeaderboardTab: String, CaseIterable, Identifiable {
        case performance = "Peringkat"
        case telat = "Terlambat"
        case cuti = "Cuti"
        var id: String { rawValue }
    }

    private let monthNames = [
        "Januari", "Februari", "Maret", "April", "Mei", "Juni",
        "Juli", "Agustus", "September", "Oktober", "November", "Desember"
    ]

    private var currentYear: Int { max(2026, Calendar.current.component(.year, from: Date())) }
    private var currentMonth: Int { Calendar.current.component(.month, from: Date()) }
    private var canStepForward: Bool {
        if filterType == "yearly" { return selectedYear < currentYear }
        return selectedYear < currentYear || (selectedYear == currentYear && selectedMonth < currentMonth)
    }
    private var canStepBackward: Bool {
        if filterType == "yearly" { return selectedYear > 2026 }
        return selectedYear > 2026 || selectedMonth > 1
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                filterBar

                if let data {
                    if let me = data.myPerformance {
                        myScoreCard(me, data: data)
                    }
                    if !data.topPerformance.isEmpty {
                        topChartCard(data)
                    }
                    leaderboardCard(data)
                } else if isLoading {
                    ProgressView().controlSize(.large).padding(.top, 96)
                } else if let errorMessage {
                    Text(errorMessage).font(.subheadline).foregroundStyle(.secondary).padding(.top, 48)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .background(DS.canvas.ignoresSafeArea())
        .navigationTitle("Kinerja Saya")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            Haptics.light()
            await loadPerformance()
        }
        .task {
            if data == nil { await loadPerformance() }
        }
        .onChange(of: filterType) { _ in Task { await loadPerformance() } }
        .onChange(of: selectedMonth) { _ in Task { await loadPerformance() } }
        .onChange(of: selectedYear) { _ in Task { await loadPerformance() } }
    }

    private var filterBar: some View {
        VStack(spacing: 10) {
            Picker("Mode", selection: $filterType) {
                Text("Bulanan").tag("monthly")
                Text("Tahunan").tag("yearly")
            }
            .pickerStyle(.segmented)
            .onChange(of: filterType) { _ in Haptics.light() }

            HStack {
                Button {
                    Haptics.light()
                    stepPeriod(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(canStepBackward ? .primary : .quaternary)
                        .frame(width: 36, height: 36)
                }
                .disabled(!canStepBackward)

                Spacer()
                Text(filterType == "yearly" ? "Tahun \(String(selectedYear))" : "\(monthNames[selectedMonth - 1]) \(String(selectedYear))")
                    .font(.system(size: 16, weight: .semibold))
                Spacer()

                Button {
                    Haptics.light()
                    stepPeriod(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(canStepForward ? .primary : .quaternary)
                        .frame(width: 36, height: 36)
                }
                .disabled(!canStepForward)
            }
            .cleanCard(padding: 4, radius: 14)
        }
    }

    private func myScoreCard(_ me: EmployeePerformance, data: PerformanceData) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Peringkat #\(me.rank) dari \(data.totalEmployees)")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("Rata-rata tim \(String(format: "%.1f", data.teamAvgScore))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(String(format: "%.1f", me.performanceScore))
                    .font(.system(size: 40, weight: .bold).monospacedDigit())
                    .tracking(-1.0)
                Text("poin")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Divider().overlay(DS.hairline)

            HStack(spacing: 0) {
                miniStat("\(me.hadirCount)", "Hadir")
                Rectangle().fill(DS.hairline).frame(width: 0.7, height: 32)
                miniStat("\(me.totalJamKerja)j", "Kerja")
                Rectangle().fill(DS.hairline).frame(width: 0.7, height: 32)
                miniStat("\(me.totalOvertime)j", "Lembur")
                Rectangle().fill(DS.hairline).frame(width: 0.7, height: 32)
                miniStat("\(me.totalTelatMenit)m", "Telat")
            }
        }
        .cleanCard(padding: 18)
    }

    private func miniStat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.subheadline.weight(.bold).monospacedDigit())
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func topChartCard(_ data: PerformanceData) -> some View {
        let maxScore = max(data.topPerformance.first?.performanceScore ?? 1, 1)

        return VStack(alignment: .leading, spacing: 10) {
            CleanSectionHeader(title: "Top 5 Kinerja", trailing: data.periodeLabel)

            VStack(spacing: 12) {
                ForEach(data.topPerformance) { emp in
                    let ratio = max(0.04, emp.performanceScore / maxScore)
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text("\(emp.rank). \(emp.nama)")
                                .font(.caption.weight(emp.isMe ? .bold : .medium))
                                .lineLimit(1)
                            if emp.isMe {
                                Text("(Anda)")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(DS.accent)
                            }
                            Spacer()
                            Text(String(format: "%.1f", emp.performanceScore))
                                .font(.caption.weight(.semibold).monospacedDigit())
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(DS.surfaceMuted).frame(height: 6)
                                Capsule()
                                    .fill(emp.isMe ? DS.accent : DS.ink)
                                    .frame(width: geo.size.width * ratio, height: 6)
                            }
                        }
                        .frame(height: 6)
                    }
                }
            }
            .cleanCard(padding: 16)
        }
    }

    private func leaderboardCard(_ data: PerformanceData) -> some View {
        let list: [EmployeePerformance] = {
            switch leaderboardTab {
            case .performance: return data.fullLeaderboard
            case .telat: return data.topTelat
            case .cuti: return data.topCuti
            }
        }()

        return VStack(alignment: .leading, spacing: 10) {
            CleanSectionHeader(title: "Papan Peringkat", trailing: "\(list.count) karyawan")

            Picker("Kategori", selection: $leaderboardTab) {
                ForEach(LeaderboardTab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: leaderboardTab) { _ in Haptics.light() }

            VStack(spacing: 0) {
                ForEach(Array(list.enumerated()), id: \.element.id) { idx, emp in
                    HStack(spacing: 12) {
                        Text("\(emp.rank)")
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(emp.rank <= 3 ? .primary : .secondary)
                            .frame(width: 24, alignment: .leading)

                        EmployeeAvatar(photoURL: emp.photoURL, initials: emp.initials, size: 36)

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 5) {
                                Text(emp.nama)
                                    .font(.subheadline.weight(emp.isMe ? .bold : .medium))
                                    .lineLimit(1)
                                if emp.isMe {
                                    Text("Anda")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(DS.accent)
                                }
                            }
                            Text("\(emp.totalJamKerja)j kerja · \(emp.totalOvertime)j lembur")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }

                        Spacer(minLength: 4)

                        switch leaderboardTab {
                        case .performance:
                            Text(String(format: "%.1f", emp.performanceScore))
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                        case .telat:
                            Text("\(emp.totalTelatMenit) m")
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(emp.totalTelatMenit > 0 ? DS.danger : DS.positive)
                        case .cuti:
                            Text("\(emp.totalCutiDays) hr")
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                        }
                    }
                    .padding(.horizontal, 15)
                    .padding(.vertical, 11)
                    .background(emp.isMe ? DS.accent.opacity(0.06) : Color.clear)

                    if idx < list.count - 1 {
                        Divider().overlay(DS.hairline).padding(.leading, 51)
                    }
                }
            }
            .cleanCard(padding: 0)
        }
    }

    private func stepPeriod(by delta: Int) {
        if filterType == "yearly" {
            let next = selectedYear + delta
            if next >= 2026 && next <= currentYear { selectedYear = next }
            return
        }
        var m = selectedMonth + delta
        var y = selectedYear
        if m < 1 { m = 12; y -= 1 }
        else if m > 12 { m = 1; y += 1 }
        if y < 2026 { return }
        if y > currentYear || (y == currentYear && m > currentMonth) { return }
        selectedMonth = m
        selectedYear = y
    }

    private func loadPerformance() async {
        guard let token = authStore.token else { return }
        isLoading = true
        errorMessage = nil
        do {
            data = try await APIClient.shared.fetchPerformance(
                token: token,
                type: filterType,
                month: selectedMonth,
                year: selectedYear
            )
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
