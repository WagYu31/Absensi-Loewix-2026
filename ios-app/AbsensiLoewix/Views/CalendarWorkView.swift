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
    private let shortMonths = [
        "JAN", "FEB", "MAR", "APR", "MEI", "JUN",
        "JUL", "AGU", "SEP", "OKT", "NOV", "DES"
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
        ZStack {
            AtmosphericBackground(tint: DS.coral)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    calendarStepperBar

                    if let data {
                        if !data.todayBirthdays.isEmpty {
                            birthdayHeroBanner(data.todayBirthdays)
                        }

                        calendarGridCard(data)
                        filterChipsRow(data)
                        agendaListSection
                    } else if isLoading {
                        ProgressView("Memuat kalender kerja...")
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
        .navigationTitle("Kalender Kerja")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            Haptics.light()
            await loadCalendar()
        }
        .task {
            if data == nil {
                await loadCalendar()
            }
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

    // MARK: - Month Stepper

    private var calendarStepperBar: some View {
        HStack(spacing: 10) {
            Button {
                Haptics.light()
                stepMonth(by: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                    .frame(width: 40, height: 40)
                    .background(DS.surface, in: Circle())
                    .overlay(Circle().strokeBorder(DS.hairline, lineWidth: 0.9))
            }

            Menu {
                Section("Pilih Bulan") {
                    ForEach(1...12, id: \.self) { m in
                        Button {
                            Haptics.light()
                            selectedMonth = m
                        } label: {
                            if m == selectedMonth {
                                Label(monthNames[m - 1], systemImage: "checkmark")
                            } else {
                                Text(monthNames[m - 1])
                            }
                        }
                    }
                }
                Section("Pilih Tahun") {
                    ForEach(availableYears, id: \.self) { y in
                        Button {
                            Haptics.light()
                            selectedYear = y
                        } label: {
                            if y == selectedYear {
                                Label(String(y), systemImage: "checkmark")
                            } else {
                                Text(String(y))
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "calendar")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(DS.coral)
                    Text("\(monthNames[selectedMonth - 1]) \(String(selectedYear))")
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(.primary)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(DS.surface, in: Capsule())
                .overlay(Capsule().strokeBorder(DS.hairline, lineWidth: 0.9))
            }

            Button {
                Haptics.light()
                stepMonth(by: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                    .frame(width: 40, height: 40)
                    .background(DS.surface, in: Circle())
                    .overlay(Circle().strokeBorder(DS.hairline, lineWidth: 0.9))
            }
        }
    }

    // MARK: - Today Birthday Hero Card

    private func birthdayHeroBanner(_ people: [BirthdayPerson]) -> some View {
        ZStack(alignment: .topTrailing) {
            Circle()
                .fill(Color(hex: 0xF472B6).opacity(0.30))
                .frame(width: 150, height: 150)
                .blur(radius: 36)
                .offset(x: 35, y: -35)

            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 6) {
                    Image(systemName: "birthday.cake.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color(hex: 0xFCD34D))
                    Text("SELAMAT ULANG TAHUN HARI INI")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.9)
                        .foregroundStyle(.white.opacity(0.9))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.white.opacity(0.14), in: Capsule())

                ForEach(people) { person in
                    HStack(spacing: 12) {
                        EmployeeAvatar(photoURL: person.photoURL, initials: person.initials, size: 46)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(person.nama)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.white)
                            Text("\(person.jabatan) • Ke-\(person.umur)")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.78))
                        }
                        Spacer()
                    }
                }
            }
            .padding(18)
        }
        .background(
            RoundedRectangle(cornerRadius: DS.radiusHero, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x4C1D95), Color(hex: 0x831843)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: DS.radiusHero, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: DS.radiusHero, style: .continuous).strokeBorder(DS.specularRim, lineWidth: 1))
    }

    // MARK: - Interactive Monthly Calendar Grid

    private func calendarGridCard(_ calData: CalendarData) -> some View {
        let cells = buildMonthCells(year: selectedYear, month: selectedMonth)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

        return VStack(spacing: 14) {
            // Weekday Headers
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(weekdayHeaders.enumerated()), id: \.offset) { idx, wd in
                    Text(wd)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(idx == 6 ? DS.coral : .secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            // Day Cells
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
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                selectedDay = (selectedDay == day) ? nil : day
                            }
                        } label: {
                            VStack(spacing: 4) {
                                Text("\(day)")
                                    .font(.system(size: 14, weight: (isToday || isSelected) ? .heavy : .semibold, design: .rounded).monospacedDigit())
                                    .foregroundStyle(
                                        isToday ? .white
                                            : (isSelected ? DS.cobalt
                                                : ((isSunday || hasLibur) ? DS.coral : .primary))
                                    )
                                    .frame(width: 34, height: 34)
                                    .background(
                                        Circle()
                                            .fill(
                                                isToday ? AnyShapeStyle(DS.cobaltButtonGradient)
                                                    : (isSelected ? AnyShapeStyle(DS.cobalt.opacity(0.14)) : AnyShapeStyle(Color.clear))
                                            )
                                    )
                                    .overlay(
                                        Circle()
                                            .strokeBorder(isSelected && !isToday ? DS.cobalt : Color.clear, lineWidth: 1.4)
                                    )

                                // Multi-category event dots
                                HStack(spacing: 3) {
                                    if hasLibur {
                                        Circle().fill(DS.coral).frame(width: 5, height: 5)
                                    }
                                    if hasAcara {
                                        Circle().fill(DS.amber).frame(width: 5, height: 5)
                                    }
                                    if hasUltah {
                                        Circle().fill(DS.sky).frame(width: 5, height: 5)
                                    }
                                }
                                .frame(height: 5)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Color.clear.frame(height: 43)
                    }
                }
            }

            Divider().overlay(DS.hairline)

            // Legend + Reset Selected Day
            HStack(spacing: 14) {
                legendDot(color: DS.coral, label: "Libur")
                legendDot(color: DS.amber, label: "Acara")
                legendDot(color: DS.sky, label: "Ulang Tahun")
                Spacer()
                if selectedDay != nil {
                    Button("Tampilkan Semua") {
                        Haptics.light()
                        withAnimation { selectedDay = nil }
                    }
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(DS.cobalt)
                }
            }
        }
        .bentoCard(padding: 16, radius: 24)
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Filter Chips

    private func filterChipsRow(_ calData: CalendarData) -> some View {
        let chips: [(id: String, label: String)] = [
            ("semua", "Semua (\(calData.events.count))"),
            ("libur", "Libur (\(calData.totalLibur))"),
            ("acara", "Acara (\(calData.totalAcara))"),
            ("ultah", "Ultah (\(calData.totalUltah))")
        ]

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(chips, id: \.id) { chip in
                    let active = selectedFilter == chip.id
                    Button {
                        Haptics.light()
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            selectedFilter = chip.id
                        }
                    } label: {
                        Text(chip.label)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(active ? .white : .secondary)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 8)
                            .background(
                                active ? AnyShapeStyle(DS.cobaltButtonGradient) : AnyShapeStyle(DS.surface),
                                in: Capsule()
                            )
                            .overlay(Capsule().strokeBorder(active ? Color.clear : DS.hairline, lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Agenda List

    private var agendaListSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            SectionEyebrow(
                title: selectedDay != nil ? "Agenda Tanggal \(selectedDay!)" : "Agenda Bulan Ini",
                trailing: "\(displayedEvents.count) agenda"
            )

            if displayedEvents.isEmpty {
                VStack(spacing: 10) {
                    IconSquircle(systemName: "calendar.badge.checkmark", tint: DS.emerald, size: 46)
                    Text("Tidak Ada Agenda")
                        .font(.subheadline.weight(.bold))
                    Text(selectedDay != nil ? "Tidak ada hari libur, acara, atau ulang tahun pada tanggal yang dipilih." : "Belum ada jadwal libur atau acara pada bulan ini.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
                .bentoCard()
            } else {
                LazyVStack(spacing: 11) {
                    ForEach(displayedEvents) { ev in
                        eventRowCard(ev)
                    }
                }
            }
        }
    }

    private func eventRowCard(_ ev: CalendarEvent) -> some View {
        let tint: Color = ev.category == "libur" ? DS.coral : (ev.category == "acara" ? DS.amber : DS.sky)
        let icon: String = ev.category == "libur" ? "sun.horizon.fill" : (ev.category == "acara" ? "sparkles" : "birthday.cake.fill")

        return HStack(spacing: 13) {
            VStack(spacing: 0) {
                Text(String(format: "%02d", ev.dayNumber))
                    .font(.system(size: 17, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(tint)
                Text(shortMonths[selectedMonth - 1])
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(tint.opacity(0.8))
            }
            .frame(width: 44, height: 44)
            .background(tint.opacity(0.13), in: RoundedRectangle(cornerRadius: 13, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(ev.title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    Text("\(ev.dayName), \(ev.dateID)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 4)

            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .bold))
                Text(ev.label)
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
            }
            .foregroundStyle(tint)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(tint.opacity(0.13), in: Capsule())
            .fixedSize(horizontal: true, vertical: false)
        }
        .bentoCard(padding: 14, radius: 19)
    }

    private func buildMonthCells(year: Int, month: Int) -> [Int?] {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2 // Senin
        guard let firstOfMonth = cal.date(from: DateComponents(year: year, month: month, day: 1)),
              let range = cal.range(of: .day, in: .month, for: firstOfMonth) else {
            return []
        }
        // Weekday: 1 = Sun, 2 = Mon ... 7 = Sat -> convert to Mon=0 .. Sun=6
        let wd = cal.component(.weekday, from: firstOfMonth)
        let leadingBlanks = (wd + 5) % 7
        var cells: [Int?] = Array(repeating: nil, count: leadingBlanks)
        for d in range {
            cells.append(d)
        }
        return cells
    }

    private func stepMonth(by delta: Int) {
        var m = selectedMonth + delta
        var y = selectedYear
        if m < 1 {
            m = 12
            y -= 1
        } else if m > 12 {
            m = 1
            y += 1
        }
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
