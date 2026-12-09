import SwiftUI

struct PerformanceView: View {
    @EnvironmentObject private var authStore: AuthStore

    @State private var filterType: String = "monthly" // monthly | yearly
    @State private var selectedMonth: Int
    @State private var selectedYear: Int
    @State private var boardTab: Int = 0 // 0=Top, 1=Semua, 2=Telat, 3=Cuti
    @State private var data: PerformanceData?
    @State private var isLoading = false
    @State private var errorMessage: String?

    init() {
        let cal = Calendar.current
        let now = Date()
        _selectedMonth = State(initialValue: cal.component(.month, from: now))
        _selectedYear = State(initialValue: cal.component(.year, from: now))
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                periodControls

                if let errorMessage {
                    InlineNotice(text: errorMessage, tone: .error)
                }

                if let data {
                    if let mine = data.myPerformance {
                        myScoreHeroCard(mine, totalEmployees: data.totalEmployees, teamAvg: data.teamAvgScore)
                    }

                    boardSection(data)
                } else if isLoading {
                    VStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: DS.radiusXL).fill(DS.surfaceMuted).frame(height: 170)
                        RoundedRectangle(cornerRadius: DS.radiusCard).fill(DS.surfaceMuted).frame(height: 220)
                    }
                    .redacted(reason: .placeholder)
                }
            }
            .padding(.horizontal, DS.pagePadding)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .background(DS.canvas.ignoresSafeArea())
        .navigationTitle("Kinerja Saya")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await loadPerformance() }
        .task(id: "\(filterType)-\(selectedYear)-\(selectedMonth)") { await loadPerformance() }
    }

    private var periodControls: some View {
        VStack(spacing: 10) {
            Picker("Periode", selection: $filterType) {
                Text("Bulanan").tag("monthly")
                Text("Tahunan").tag("yearly")
            }
            .pickerStyle(.segmented)

            HStack {
                Button {
                    Haptics.light()
                    stepPeriod(-1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(DS.cerulean)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(DS.ceruleanTint))
                }
                .buttonStyle(.plain)

                Spacer()

                Text(filterType == "monthly" ? "\(FormatHelper.monthName(selectedMonth)) \(String(selectedYear))" : "Tahun \(String(selectedYear))")
                    .font(.system(size: 15.5, weight: .bold))
                    .foregroundStyle(DS.ink)

                Spacer()

                Button {
                    Haptics.light()
                    stepPeriod(1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(DS.cerulean)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(DS.ceruleanTint))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .loewixCard(padding: 6, radius: DS.radiusXL)
        }
    }

    private func myScoreHeroCard(_ me: EmployeePerformance, totalEmployees: Int, teamAvg: Double) -> some View {
        let ratio = min(max(me.performanceScore / 100.0, 0), 1)
        let ringColor: Color = me.performanceScore >= 85 ? DS.emerald : (me.performanceScore >= 65 ? DS.cerulean : DS.warning)
        let diff = me.performanceScore - teamAvg

        return VStack(spacing: 16) {
            HStack(spacing: 18) {
                ZStack {
                    LoewixProgressRing(
                        progress: ratio,
                        color: ringColor,
                        lineWidth: 10,
                        size: 98
                    )
                    VStack(spacing: 1) {
                        Text(String(format: "%.1f", me.performanceScore))
                            .font(.system(size: 23, weight: .bold, design: .rounded))
                            .foregroundStyle(DS.ink)
                            .monospacedDigit()
                        Text("Skor")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(DS.inkSecondary)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("PERINGKAT ANDA")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.9)
                        .foregroundStyle(DS.cerulean)

                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("#\(me.rank)")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(DS.ink)
                            .monospacedDigit()
                        Text("dari \(totalEmployees) orang")
                            .font(.system(size: 13))
                            .foregroundStyle(DS.inkSecondary)
                    }

                    HStack(spacing: 5) {
                        Image(systemName: diff >= 0 ? "arrow.up.right" : "arrow.down.right")
                            .font(.system(size: 10.5, weight: .bold))
                        Text(String(format: "Rata-rata tim %.1f", teamAvg))
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(diff >= 0 ? DS.emerald : DS.warning)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(diff >= 0 ? DS.emeraldTint : DS.warningTint))
                }

                Spacer(minLength: 0)
            }

            Divider().overlay(DS.border)

            HStack(spacing: 0) {
                miniStat(value: "\(me.hadirCount)", label: "Hadir", accent: DS.emerald)
                Rectangle().fill(DS.border).frame(width: 0.75, height: 28)
                miniStat(value: "\(me.totalJamKerja)j", label: "Jam Kerja", accent: DS.cerulean)
                Rectangle().fill(DS.border).frame(width: 0.75, height: 28)
                miniStat(
                    value: "\(me.totalTelatMenit)m",
                    label: "Telat",
                    accent: me.totalTelatMenit > 0 ? DS.warning : DS.inkSecondary
                )
                Rectangle().fill(DS.border).frame(width: 0.75, height: 28)
                miniStat(value: "\(me.totalCutiDays)hr", label: "Cuti", accent: DS.ink)
            }
        }
        .padding(18)
        .background(
            ZStack {
                DS.surface
                OpticalRingsPattern(color: DS.cerulean, lineOpacity: 0.06, centerOffset: UnitPoint(x: 0.94, y: 0.14))
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: DS.radiusXL, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusXL, style: .continuous)
                .strokeBorder(DS.border, lineWidth: 0.75)
        )
    }

    private func miniStat(value: String, label: String, accent: Color) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 15.5, weight: .bold, design: .rounded))
                .foregroundStyle(accent)
                .monospacedDigit()
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(DS.inkSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func boardSection(_ data: PerformanceData) -> some View {
        let tabs = ["Top 5", "Semua", "Terlambat", "Cuti"]
        let list: [EmployeePerformance] = {
            switch boardTab {
            case 0: return data.topPerformance
            case 1: return data.fullLeaderboard
            case 2: return data.topTelat
            default: return data.topCuti
            }
        }()

        return VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(tabs.enumerated()), id: \.offset) { idx, title in
                        let active = boardTab == idx
                        Button {
                            Haptics.light()
                            boardTab = idx
                        } label: {
                            Text(title)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(active ? .white : DS.inkSecondary)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(Capsule().fill(active ? DS.cerulean : DS.surface))
                                .overlay(Capsule().strokeBorder(active ? Color.clear : DS.border, lineWidth: 0.75))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if list.isEmpty {
                EmptyStateView(
                    icon: "chart.bar",
                    title: "Belum Ada Data",
                    message: "Belum ada catatan kinerja pada kategori ini."
                )
            } else {
                VStack(spacing: 9) {
                    ForEach(list) { emp in
                        leaderboardRow(emp)
                    }
                }
            }
        }
    }

    private func leaderboardRow(_ emp: EmployeePerformance) -> some View {
        let scoreRatio = min(max(emp.performanceScore / 100.0, 0), 1)
        let badgeColor: Color = emp.rank == 1 ? DS.warning : (emp.rank <= 3 ? DS.cerulean : DS.inkSecondary)

        return HStack(spacing: 12) {
            Text("#\(emp.rank)")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(badgeColor)
                .monospacedDigit()
                .frame(width: 30, alignment: .leading)

            EmployeeAvatar(
                photoURL: emp.photoURL,
                initials: emp.initials,
                size: 40,
                liveRingColor: emp.isMe ? DS.cerulean : nil
            )

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(emp.nama)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(DS.ink)
                        .lineLimit(1)
                    if emp.isMe {
                        Text("Saya")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(DS.cerulean)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(DS.ceruleanTint))
                    }
                }

                if boardTab == 2 {
                    Text("\(emp.totalTelatMenit) menit terlambat · \(emp.hadirCount) hari hadir")
                        .font(.system(size: 12))
                        .foregroundStyle(DS.warning)
                } else if boardTab == 3 {
                    Text("\(emp.totalCutiDays) hari cuti · \(emp.hadirCount) hari hadir")
                        .font(.system(size: 12))
                        .foregroundStyle(DS.inkSecondary)
                } else {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(DS.surfaceMuted).frame(height: 5)
                            Capsule()
                                .fill(emp.performanceScore >= 85 ? DS.emerald : DS.cerulean)
                                .frame(width: max(0, geo.size.width * scoreRatio), height: 5)
                        }
                    }
                    .frame(height: 5)
                }
            }

            Spacer(minLength: 6)

            VStack(alignment: .trailing, spacing: 1) {
                if boardTab == 2 {
                    Text("\(emp.totalTelatMenit)m")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(DS.warning)
                        .monospacedDigit()
                } else if boardTab == 3 {
                    Text("\(emp.totalCutiDays) hr")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(DS.ink)
                        .monospacedDigit()
                } else {
                    Text(String(format: "%.1f", emp.performanceScore))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(DS.ink)
                        .monospacedDigit()
                    Text("\(emp.hadirCount) hr")
                        .font(.system(size: 10.5))
                        .foregroundStyle(DS.inkTertiary)
                }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: DS.radiusControl, style: .continuous)
                .fill(emp.isMe ? DS.ceruleanTint.opacity(0.6) : DS.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusControl, style: .continuous)
                .strokeBorder(emp.isMe ? DS.cerulean.opacity(0.45) : DS.border, lineWidth: emp.isMe ? 1.1 : 0.75)
        )
    }

    private func stepPeriod(_ delta: Int) {
        if filterType == "yearly" {
            selectedYear += delta
            return
        }
        var m = selectedMonth + delta
        var y = selectedYear
        if m < 1 { m = 12; y -= 1 }
        if m > 12 { m = 1; y += 1 }
        selectedMonth = m
        selectedYear = y
    }

    private func loadPerformance() async {
        guard let token = authStore.token else { return }
        isLoading = true
        defer { isLoading = false }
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
    }
}
