import SwiftUI

struct CalendarWorkView: View {
    @EnvironmentObject private var authStore: AuthStore

    @State private var selectedMonth: Int = Calendar.current.component(.month, from: Date())
    @State private var selectedYear: Int = Calendar.current.component(.year, from: Date())
    @State private var selectedDay: Int? = nil
    @State private var selectedFilter: String = "semua"
    @State private var data: CalendarData?
    @State private var isLoading = false
    @State private var errorMessage: String?

    private let monthNames = [
        "Januari", "Februari", "Maret", "April", "Mei", "Juni",
        "Juli", "Agustus", "September", "Oktober", "November", "Desember"
    ]
    private let weekdayHeaders = ["Sen", "Sel", "Rab", "Kam", "Jum", "Sab", "Min"]

    private var availableYears: [Int] {
        let curr = Calendar.current.component(.year, from: Date())
        return Array((curr - 1)...(curr + 1))
    }

    private var eventsByDay: [Int: [CalendarEvent]] {
        guard let events = data?.events else { return [:] }
        return Dictionary(grouping: events, by: \.dayNumber)
    }

    private var displayedEvents: [CalendarEvent] {
        guard let events = data?.events else { return [] }
        return events.filter { ev in
            let matchDay = (selectedDay == nil) || (ev.dayNumber == selectedDay)
            let matchCat = (selectedFilter == "semua") || (ev.category == selectedFilter)
            return matchDay && matchCat
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                monthStepper

                if let data {
                    if !data.todayBirthdays.isEmpty {
                        birthdayNoticeCard(data.todayBirthdays)
                    }

                    calendarGridCard(data)

                    Picker("Filter", selection: $selectedFilter) {
                        Text("Semua").tag("semua")
                        Text("Libur").tag("libur")
                        Text("Acara").tag("acara")
                        Text("Ultah").tag("ultah")
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: selectedFilter) { _ in Haptics.light() }

                    agendaListSection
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
        .navigationTitle("Kalender Kerja")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            Haptics.light()
            await loadCalendar()
        }
        .task {
            if data == nil { await loadCalendar() }
        }
        .onChange(of: selectedMonth) { _ in
            selectedDay = nil
            Task { await loadCalendar() }
        }
        .onChange(of: selectedYear) { _ in
            selectedDay = nil
            Task { await loadCalendar() }
        }
    }

    private var monthStepper: some View {
        HStack {
            Button {
                Haptics.light()
                stepMonth(by: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 36, height: 36)
            }

            Spacer()

            Menu {
                Section("Bulan") {
                    ForEach(1...12, id: \.self) { m in
                        Button(monthNames[m - 1]) { selectedMonth = m }
                    }
                }
                Section("Tahun") {
                    ForEach(availableYears, id: \.self) { y in
                        Button(String(y)) { selectedYear = y }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Text("\(monthNames[selectedMonth - 1]) \(String(selectedYear))")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.primary)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Button {
                Haptics.light()
                stepMonth(by: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 36, height: 36)
            }
        }
        .cleanCard(padding: 4, radius: 14)
    }

    private func birthdayNoticeCard(_ people: [BirthdayPerson]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ULANG TAHUN HARI INI")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(DS.accent)
                .tracking(0.6)

            ForEach(people) { person in
                HStack(spacing: 12) {
                    EmployeeAvatar(photoURL: person.photoURL, initials: person.initials, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(person.nama).font(.subheadline.weight(.semibold))
                        Text("\(person.jabatan) · Ke-\(person.umur)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
            }
        }
        .cleanCard(padding: 15)
    }

    private func calendarGridCard(_ calData: CalendarData) -> some View {
        let cells = buildMonthCells(year: selectedYear, month: selectedMonth)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

        return VStack(spacing: 12) {
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(weekdayHeaders.enumerated()), id: \.offset) { idx, wd in
                    Text(wd)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(idx == 6 ? DS.danger : .secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(Array(cells.enumerated()), id: \.offset) { idx, day in
                    if let day {
                        let dateStr = String(format: "%04d-%02d-%02d", selectedYear, selectedMonth, day)
                        let isToday = (dateStr == calData.todayYMD)
                        let isSelected = (selectedDay == day)
                        let isSunday = (idx % 7 == 6)
                        let dayEvents = eventsByDay[day] ?? []
                        let hasLibur = dayEvents.contains { $0.category == "libur" }
                        let hasAcara = dayEvents.contains { $0.category == "acara" }
                        let hasUltah = dayEvents.contains { $0.category == "ultah" }

                        Button {
                            Haptics.light()
                            selectedDay = (selectedDay == day) ? nil : day
                        } label: {
                            VStack(spacing: 4) {
                                Text("\(day)")
                                    .font(.system(size: 14, weight: (isToday || isSelected) ? .bold : .regular).monospacedDigit())
                                    .foregroundStyle(
                                        isToday ? DS.inkInverse
                                            : ((isSunday || hasLibur) ? DS.danger : .primary)
                                    )
                                    .frame(width: 32, height: 32)
                                    .background(
                                        Circle()
                                            .fill(isToday ? DS.ink : (isSelected ? DS.surfaceMuted : Color.clear))
                                    )
                                    .overlay(
                                        Circle()
                                            .strokeBorder(isSelected && !isToday ? DS.ink : Color.clear, lineWidth: 1)
                                    )

                                HStack(spacing: 3) {
                                    if hasLibur { Circle().fill(DS.danger).frame(width: 4.5, height: 4.5) }
                                    if hasAcara { Circle().fill(DS.warning).frame(width: 4.5, height: 4.5) }
                                    if hasUltah { Circle().fill(DS.accent).frame(width: 4.5, height: 4.5) }
                                }
                                .frame(height: 5)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Color.clear.frame(height: 41)
                    }
                }
            }

            Divider().overlay(DS.hairline)

            HStack(spacing: 14) {
                legendDot(DS.danger, "Libur")
                legendDot(DS.warning, "Acara")
                legendDot(DS.accent, "Ultah")
                Spacer()
                if selectedDay != nil {
                    Button("Reset") {
                        Haptics.light()
                        selectedDay = nil
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(DS.accent)
                }
            }
        }
        .cleanCard(padding: 15)
    }

    private func legendDot(_ color: Color, _ label: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
    }

    private var agendaListSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            CleanSectionHeader(
                title: selectedDay != nil ? "Agenda Tanggal \(selectedDay!)" : "Agenda Bulan Ini",
                trailing: "\(displayedEvents.count)"
            )

            if displayedEvents.isEmpty {
                Text("Tidak ada agenda pada tanggal/filter ini.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 32)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(displayedEvents.enumerated()), id: \.element.id) { idx, ev in
                        eventRow(ev)
                        if idx < displayedEvents.count - 1 {
                            Divider().overlay(DS.hairline).padding(.leading, 15)
                        }
                    }
                }
                .cleanCard(padding: 0)
            }
        }
    }

    private func eventRow(_ ev: CalendarEvent) -> some View {
        let dot: Color = ev.category == "libur" ? DS.danger : (ev.category == "acara" ? DS.warning : DS.accent)
        return HStack(spacing: 12) {
            Circle().fill(dot).frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 2) {
                Text(ev.title)
                    .font(.subheadline.weight(.medium))
                Text("\(ev.dayName), \(ev.dateID)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(ev.label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 12)
    }

    private func buildMonthCells(year: Int, month: Int) -> [Int?] {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        guard let firstOfMonth = cal.date(from: DateComponents(year: year, month: month, day: 1)),
              let range = cal.range(of: .day, in: .month, for: firstOfMonth) else {
            return []
        }
        let wd = cal.component(.weekday, from: firstOfMonth)
        let leadingBlanks = (wd + 5) % 7
        var cells: [Int?] = Array(repeating: nil, count: leadingBlanks)
        for d in range { cells.append(d) }
        return cells
    }

    private func stepMonth(by delta: Int) {
        var m = selectedMonth + delta
        var y = selectedYear
        if m < 1 { m = 12; y -= 1 }
        else if m > 12 { m = 1; y += 1 }
        selectedMonth = m
        selectedYear = y
    }

    private func loadCalendar() async {
        guard let token = authStore.token else { return }
        isLoading = data == nil
        errorMessage = nil
        do {
            data = try await APIClient.shared.fetchCalendar(token: token, month: selectedMonth, year: selectedYear)
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
