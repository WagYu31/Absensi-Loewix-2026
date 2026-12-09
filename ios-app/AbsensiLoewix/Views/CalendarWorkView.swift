import SwiftUI

struct CalendarWorkView: View {
    @EnvironmentObject private var authStore: AuthStore

    @State private var selectedMonth: Int
    @State private var selectedYear: Int
    @State private var calendarData: CalendarData?
    @State private var selectedFilter: String = "all" // all, libur, acara, ultah
    @State private var isLoading = false
    @State private var errorMessage: String?

    private let weekdayHeaders = ["Min", "Sen", "Sel", "Rab", "Kam", "Jum", "Sab"]

    init() {
        let cal = Calendar.current
        let now = Date()
        _selectedMonth = State(initialValue: cal.component(.month, from: now))
        _selectedYear = State(initialValue: cal.component(.year, from: now))
    }

    private var filteredEvents: [CalendarEvent] {
        guard let events = calendarData?.events else { return [] }
        if selectedFilter == "all" { return events }
        return events.filter { $0.category == selectedFilter }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                monthStepper

                if let errorMessage {
                    InlineNotice(text: errorMessage, tone: .error)
                }

                if let data = calendarData {
                    if !data.todayBirthdays.isEmpty {
                        birthdayBanner(data.todayBirthdays)
                    }

                    monthGridCard(data)
                    filterStrip(data)

                    VStack(alignment: .leading, spacing: 10) {
                        LoewixSectionHeader(
                            title: "Agenda Bulan Ini",
                            dotColor: DS.cerulean,
                            trailingText: "\(filteredEvents.count) item"
                        )

                        if filteredEvents.isEmpty {
                            EmptyStateView(
                                icon: "calendar",
                                title: "Tidak Ada Agenda",
                                message: "Belum ada agenda untuk kategori ini pada \(data.periodeLabel)."
                            )
                        } else {
                            VStack(spacing: 10) {
                                ForEach(filteredEvents) { ev in
                                    eventRow(ev)
                                }
                            }
                        }
                    }
                } else if isLoading {
                    RoundedRectangle(cornerRadius: DS.radiusCard).fill(DS.surfaceMuted).frame(height: 290)
                        .redacted(reason: .placeholder)
                }
            }
            .padding(.horizontal, DS.pagePadding)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .background(DS.canvas.ignoresSafeArea())
        .navigationTitle("Kalender Kerja")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await loadCalendar() }
        .task(id: "\(selectedYear)-\(selectedMonth)") { await loadCalendar() }
    }

    private var monthStepper: some View {
        HStack {
            Button {
                Haptics.light()
                stepMonth(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(DS.cerulean)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(DS.ceruleanTint))
            }
            .buttonStyle(.plain)

            Spacer()

            Text("\(FormatHelper.monthName(selectedMonth)) \(String(selectedYear))")
                .font(.system(size: 15.5, weight: .bold))
                .foregroundStyle(DS.ink)

            Spacer()

            Button {
                Haptics.light()
                stepMonth(1)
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

    private func birthdayBanner(_ people: [BirthdayPerson]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "birthday.cake.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(DS.warning)
                Text("ULANG TAHUN HARI INI")
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(0.9)
                    .foregroundStyle(DS.warning)
            }

            ForEach(people) { p in
                HStack(spacing: 11) {
                    EmployeeAvatar(photoURL: p.photoURL, initials: p.initials, size: 40, liveRingColor: DS.warning)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.nama)
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundStyle(DS.ink)
                        Text(p.jabatan)
                            .font(.system(size: 12))
                            .foregroundStyle(DS.inkSecondary)
                    }
                    Spacer()
                    if p.umur > 0 {
                        Text("\(p.umur) thn")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(DS.warning)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(DS.surface))
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: DS.radiusCard, style: .continuous)
                .fill(DS.warningTint)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusCard, style: .continuous)
                .strokeBorder(DS.warning.opacity(0.28), lineWidth: 0.9)
        )
    }

    private func monthGridCard(_ data: CalendarData) -> some View {
        let cells = makeMonthCells(month: data.bulan, year: data.tahun)
        let eventsByDay = Dictionary(grouping: data.events, by: \.dayNumber)

        return VStack(spacing: 12) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 8) {
                ForEach(Array(weekdayHeaders.enumerated()), id: \.offset) { idx, label in
                    Text(label)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(idx == 0 ? DS.danger : DS.inkTertiary)
                }

                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if let day {
                        let ymd = String(format: "%04d-%02d-%02d", data.tahun, data.bulan, day)
                        let isToday = ymd == data.todayYMD
                        let dayEvents = eventsByDay[day] ?? []
                        let hasLibur = dayEvents.contains { $0.category == "libur" }
                        let hasAcara = dayEvents.contains { $0.category == "acara" }
                        let hasUltah = dayEvents.contains { $0.category == "ultah" }

                        VStack(spacing: 3) {
                            Text("\(day)")
                                .font(.system(size: 13.5, weight: isToday ? .bold : .medium, design: .rounded))
                                .foregroundStyle(
                                    isToday ? Color.white : (hasLibur ? DS.danger : DS.ink)
                                )
                                .frame(width: 32, height: 32)
                                .background(
                                    Circle()
                                        .fill(isToday ? DS.cerulean : (hasLibur ? DS.dangerTint : Color.clear))
                                )

                            HStack(spacing: 3) {
                                if hasLibur { Circle().fill(DS.danger).frame(width: 4.5, height: 4.5) }
                                if hasAcara { Circle().fill(DS.cerulean).frame(width: 4.5, height: 4.5) }
                                if hasUltah { Circle().fill(DS.warning).frame(width: 4.5, height: 4.5) }
                            }
                            .frame(height: 5)
                        }
                    } else {
                        Color.clear.frame(height: 40)
                    }
                }
            }

            Divider().overlay(DS.border)

            HStack(spacing: 16) {
                legendDot(color: DS.danger, label: "Libur (\(data.totalLibur))")
                legendDot(color: DS.cerulean, label: "Acara (\(data.totalAcara))")
                legendDot(color: DS.warning, label: "Ultah (\(data.totalUltah))")
                Spacer()
            }
        }
        .loewixCard(padding: 15)
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6.5, height: 6.5)
            Text(label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(DS.inkSecondary)
        }
    }

    private func filterStrip(_ data: CalendarData) -> some View {
        let tabs: [(id: String, title: String)] = [
            ("all", "Semua"),
            ("libur", "Libur"),
            ("acara", "Acara"),
            ("ultah", "Ulang Tahun")
        ]

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(tabs, id: \.id) { tab in
                    let active = selectedFilter == tab.id
                    Button {
                        Haptics.light()
                        selectedFilter = tab.id
                    } label: {
                        Text(tab.title)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(active ? .white : DS.inkSecondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                Capsule().fill(active ? DS.cerulean : DS.surface)
                            )
                            .overlay(
                                Capsule().strokeBorder(active ? Color.clear : DS.border, lineWidth: 0.75)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func eventRow(_ ev: CalendarEvent) -> some View {
        let accent: Color = {
            switch ev.category {
            case "libur": return DS.danger
            case "ultah": return DS.warning
            default: return DS.cerulean
            }
        }()
        let tintBg: Color = {
            switch ev.category {
            case "libur": return DS.dangerTint
            case "ultah": return DS.warningTint
            default: return DS.ceruleanTint
            }
        }()

        return HStack(spacing: 12) {
            VStack(spacing: 1) {
                Text(String(format: "%02d", ev.dayNumber))
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(accent)
                    .monospacedDigit()
                Text(String(ev.dayName.prefix(3)).uppercased())
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(accent.opacity(0.8))
            }
            .frame(width: 44, height: 44)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(tintBg))

            VStack(alignment: .leading, spacing: 3) {
                Text(ev.title)
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundStyle(DS.ink)
                Text("\(ev.dayName), \(ev.dateID)")
                    .font(.system(size: 12))
                    .foregroundStyle(DS.inkSecondary)
            }

            Spacer(minLength: 4)

            Text(ev.label)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(accent)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(Capsule().fill(tintBg))
        }
        .loewixCard(padding: 13)
    }

    private func makeMonthCells(month: Int, year: Int) -> [Int?] {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Jakarta") ?? .current
        guard let first = cal.date(from: DateComponents(year: year, month: month, day: 1)),
              let range = cal.range(of: .day, in: .month, for: first) else {
            return []
        }
        let firstWeekday = cal.component(.weekday, from: first) // 1 = Sun
        let leadingBlanks = max(firstWeekday - 1, 0)
        var cells: [Int?] = Array(repeating: nil, count: leadingBlanks)
        cells.append(contentsOf: range.map { Optional($0) })
        return cells
    }

    private func stepMonth(_ delta: Int) {
        var m = selectedMonth + delta
        var y = selectedYear
        if m < 1 { m = 12; y -= 1 }
        if m > 12 { m = 1; y += 1 }
        selectedMonth = m
        selectedYear = y
    }

    private func loadCalendar() async {
        guard let token = authStore.token else { return }
        isLoading = true
        defer { isLoading = false }
        errorMessage = nil
        do {
            calendarData = try await APIClient.shared.fetchCalendar(token: token, month: selectedMonth, year: selectedYear)
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
            errorMessage = error.localizedDescription
        }
    }
}
