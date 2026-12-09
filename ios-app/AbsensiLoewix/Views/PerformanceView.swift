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

    private var currentYear: Int {
        max(2026, Calendar.current.component(.year, from: Date()))
    }

    private var currentMonth: Int {
        Calendar.current.component(.month, from: Date())
    }

    private var canStepForward: Bool {
        if filterType == "yearly" {
            return selectedYear < currentYear
        }
        return selectedYear < currentYear || (selectedYear == currentYear && selectedMonth < currentMonth)
    }

    var body: some View {
        ZStack {
            AtmosphericBackground(tint: DS.sky)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    filterControls

                    if let data {
                        if let me = data.myPerformance {
                            myPerformanceHeroCard(me, data: data)
                        }

                        if !data.topPerformance.isEmpty {
                            topScoreBarChartCard(data)
                        }

                        leaderboardSection(data)
                    } else if isLoading {
                        VStack(spacing: 12) {
                            ProgressView().controlSize(.large)
                            Text("Menghitung analitik kinerja tim...")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 76)
                    } else if let errorMessage {
                        Text(errorMessage)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.top, 48)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
        }
        .navigationTitle("Kinerja Saya")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            Haptics.light()
            await loadPerformance()
        }
        .task {
            if data == nil {
                await loadPerformance()
            }
        }
        .onChange(of: filterType) { _ in
            Task { await loadPerformance() }
        }
        .onChange(of: selectedMonth) { _ in
            Task { await loadPerformance() }
        }
        .onChange(of: selectedYear) { _ in
            Task { await loadPerformance() }
        }
    }

    // MARK: - Filter Controls

    private var filterControls: some View {
        VStack(spacing: 10) {
            Picker("Mode", selection: $filterType) {
                Text("Bulanan").tag("monthly")
                Text("Tahunan").tag("yearly")
            }
            .pickerStyle(.segmented)
            .onChange(of: filterType) { _ in Haptics.light() }

            HStack(spacing: 10) {
                Button {
                    Haptics.light()
                    stepPeriod(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(canStepBackward ? .primary : .quaternary)
                        .frame(width: 38, height: 38)
                        .background(DS.surface, in: Circle())
                        .overlay(Circle().strokeBorder(DS.hairline, lineWidth: 0.9))
                }
                .disabled(!canStepBackward)

                HStack(spacing: 6) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(DS.sky)
                    Text(filterType == "yearly" ? "Tahun \(String(selectedYear))" : "\(monthNames[selectedMonth - 1]) \(String(selectedYear))")
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 38)
                .background(DS.surface, in: Capsule())
                .overlay(Capsule().strokeBorder(DS.hairline, lineWidth: 0.9))

                Button {
                    Haptics.light()
                    stepPeriod(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(canStepForward ? .primary : .quaternary)
                        .frame(width: 38, height: 38)
                        .background(DS.surface, in: Circle())
                        .overlay(Circle().strokeBorder(DS.hairline, lineWidth: 0.9))
                }
                .disabled(!canStepForward)
            }
        }
    }

    private var canStepBackward: Bool {
        if filterType == "yearly" {
            return selectedYear > 2026
        }
        return selectedYear > 2026 || selectedMonth > 1
    }

    // MARK: - My Performance Signature Hero Card

    private func myPerformanceHeroCard(_ me: EmployeePerformance, data: PerformanceData) -> some View {
        let topScore = max(data.topPerformance.first?.performanceScore ?? 1, 1)
        let ratio = min(me.performanceScore / topScore, 1.0)
        let aboveAvg = me.performanceScore >= data.teamAvgScore

        return ZStack(alignment: .topTrailing) {
            Circle()
                .fill(DS.sky.opacity(0.28))
                .frame(width: 190, height: 190)
                .blur(radius: 44)
                .offset(x: 45, y: -55)

            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    HStack(spacing: 6) {
                        Image(systemName: "trophy.fill")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(Color(hex: 0xFCD34D))
                        Text("PERINGKAT #\(me.rank) DARI \(data.totalEmployees)")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.9)
                            .foregroundStyle(.white.opacity(0.9))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.12), in: Capsule())

                    Spacer()

                    Text(aboveAvg ? "Di Atas Rata-rata" : "Terus Tingkatkan")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(aboveAvg ? DS.mintGlow : Color(hex: 0xFCD34D))
                }

                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("SKOR KINERJA SAYA")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(.white.opacity(0.65))
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(String(format: "%.1f", me.performanceScore))
                                .font(.system(size: 38, weight: .heavy, design: .rounded).monospacedDigit())
                                .foregroundStyle(.white)
                            Text("poin")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.7))
                        }
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        Text("RATA-RATA TIM")
                            .font(.system(size: 9.5, weight: .bold))
                            .tracking(0.6)
                            .foregroundStyle(.white.opacity(0.58))
                        Text(String(format: "%.1f", data.teamAvgScore))
                            .font(.title3.weight(.bold).monospacedDigit())
                            .foregroundStyle(DS.mintGlow)
                    }
                }

                // Score Bar vs #1
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.12))
                            .frame(height: 6)
                        Capsule()
                            .fill(LinearGradient(colors: [DS.mintGlow, DS.sky], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(10, geo.size.width * ratio), height: 6)
                    }
                }
                .frame(height: 6)

                // 4-Column Translucent Stats
                HStack(spacing: 8) {
                    heroMicroMetric(value: "\(me.hadirCount)", label: "Hadir")
                    heroMicroMetric(value: "\(me.totalJamKerja)j", label: "Jam Kerja")
                    heroMicroMetric(value: "\(me.totalOvertime)j", label: "Lembur")
                    heroMicroMetric(value: "\(me.totalTelatMenit)m", label: "Telat")
                }
            }
            .padding(20)
        }
        .background(
            RoundedRectangle(cornerRadius: DS.radiusHero, style: .continuous)
                .fill(DS.horologySapphireGradient)
        )
        .clipShape(RoundedRectangle(cornerRadius: DS.radiusHero, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: DS.radiusHero, style: .continuous).strokeBorder(DS.specularRim, lineWidth: 1))
        .shadow(color: DS.sapphire.opacity(0.30), radius: 20, y: 10)
    }

    private func heroMicroMetric(value: String, label: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(.subheadline, design: .rounded).weight(.heavy).monospacedDigit())
                .foregroundStyle(.white)
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.68))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 9)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - Top 5 Score Comparison Bar Chart

    private func topScoreBarChartCard(_ data: PerformanceData) -> some View {
        let maxScore = max(data.topPerformance.first?.performanceScore ?? 1, 1)

        return VStack(alignment: .leading, spacing: 14) {
            SectionEyebrow(title: "Grafik Top 5 Kinerja", trailing: data.periodeLabel)

            VStack(spacing: 12) {
                ForEach(data.topPerformance) { emp in
                    let barRatio = max(0.06, emp.performanceScore / maxScore)
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            HStack(spacing: 6) {
                                Text("#\(emp.rank)")
                                    .font(.caption2.weight(.heavy).monospacedDigit())
                                    .foregroundStyle(rankColor(emp.rank))
                                Text(emp.nama)
                                    .font(.caption.weight(emp.isMe ? .heavy : .semibold))
                                    .lineLimit(1)
                                if emp.isMe {
                                    Text("Anda")
                                        .font(.system(size: 9.5, weight: .bold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(DS.cobalt, in: Capsule())
                                }
                            }
                            Spacer()
                            Text(String(format: "%.1f", emp.performanceScore))
                                .font(.caption.weight(.bold).monospacedDigit())
                                .foregroundStyle(emp.isMe ? DS.emerald : .primary)
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(DS.surfaceMuted)
                                    .frame(height: 8)
                                Capsule()
                                    .fill(
                                        emp.isMe
                                            ? LinearGradient(colors: [DS.emerald, DS.mintGlow], startPoint: .leading, endPoint: .trailing)
                                            : LinearGradient(colors: [DS.cobalt, DS.sky], startPoint: .leading, endPoint: .trailing)
                                    )
                                    .frame(width: geo.size.width * barRatio, height: 8)
                            }
                        }
                        .frame(height: 8)
                    }
                }
            }
        }
        .bentoCard(padding: 18)
    }

    // MARK: - Interactive Leaderboard Tabs

    private func leaderboardSection(_ data: PerformanceData) -> some View {
        let list: [EmployeePerformance] = {
            switch leaderboardTab {
            case .performance: return data.fullLeaderboard
            case .telat: return data.topTelat
            case .cuti: return data.topCuti
            }
        }()

        return VStack(alignment: .leading, spacing: 12) {
            SectionEyebrow(title: "Papan Peringkat", trailing: "\(list.count) karyawan")

            Picker("Kategori", selection: $leaderboardTab) {
                ForEach(LeaderboardTab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: leaderboardTab) { _ in Haptics.light() }

            LazyVStack(spacing: 10) {
                ForEach(list) { emp in
                    leaderboardRow(emp)
                }
            }
        }
    }

    private func leaderboardRow(_ emp: EmployeePerformance) -> some View {
        HStack(spacing: 12) {
            // Rank Medallion
            ZStack {
                Circle()
                    .fill(rankColor(emp.rank).opacity(emp.rank <= 3 ? 0.16 : 0.08))
                    .frame(width: 32, height: 32)
                Text("\(emp.rank)")
                    .font(.system(size: 13, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(emp.rank <= 3 ? rankColor(emp.rank) : .secondary)
            }

            EmployeeAvatar(photoURL: emp.photoURL, initials: emp.initials, size: 42)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(emp.nama)
                        .font(.subheadline.weight(emp.isMe ? .heavy : .semibold))
                        .lineLimit(1)
                    if emp.isMe {
                        Text("Anda")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(DS.cobalt, in: Capsule())
                    }
                }
                Text("\(emp.totalJamKerja)j kerja · \(emp.totalOvertime)j lembur · \(emp.hadirCount) hr")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            VStack(alignment: .trailing, spacing: 2) {
                switch leaderboardTab {
                case .performance:
                    Text(String(format: "%.1f", emp.performanceScore))
                        .font(.system(.subheadline, design: .rounded).weight(.heavy).monospacedDigit())
                        .foregroundStyle(DS.cobalt)
                    Text("poin")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                case .telat:
                    Text("\(emp.totalTelatMenit) mnt")
                        .font(.system(.subheadline, design: .rounded).weight(.heavy).monospacedDigit())
                        .foregroundStyle(emp.totalTelatMenit > 0 ? DS.coral : DS.emerald)
                    Text("terlambat")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                case .cuti:
                    Text("\(emp.totalCutiDays) hr")
                        .font(.system(.subheadline, design: .rounded).weight(.heavy).monospacedDigit())
                        .foregroundStyle(DS.amber)
                    Text("cuti")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(13)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(DS.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(emp.isMe ? DS.cobalt.opacity(0.65) : DS.hairline, lineWidth: emp.isMe ? 1.5 : 0.8)
        )
    }

    private func rankColor(_ rank: Int) -> Color {
        switch rank {
        case 1: return DS.amber
        case 2: return Color(hex: 0x94A3B8)
        case 3: return Color(hex: 0xCD7F32)
        default: return DS.cobalt
        }
    }

    private func stepPeriod(by delta: Int) {
        if filterType == "yearly" {
            let next = selectedYear + delta
            if next >= 2026 && next <= currentYear {
                selectedYear = next
            }
            return
        }
        var m = selectedMonth + delta
        var y = selectedYear
        if m < 1 {
            m = 12
            y -= 1
        } else if m > 12 {
            m = 1
            y += 1
        }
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
