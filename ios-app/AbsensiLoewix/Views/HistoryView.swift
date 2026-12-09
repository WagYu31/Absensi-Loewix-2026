import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var authStore: AuthStore

    @State private var selectedMonth: Int = Calendar.current.component(.month, from: Date())
    @State private var selectedYear: Int = Calendar.current.component(.year, from: Date())
    @State private var history: MonthlyHistoryData?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var previewPhotoURL: URL?

    private let monthNames = [
        "Januari", "Februari", "Maret", "April", "Mei", "Juni",
        "Juli", "Agustus", "September", "Oktober", "November", "Desember"
    ]

    private let shortMonths = [
        "JAN", "FEB", "MAR", "APR", "MEI", "JUN",
        "JUL", "AGU", "SEP", "OKT", "NOV", "DES"
    ]

    private var currentYear: Int {
        Calendar.current.component(.year, from: Date())
    }

    private var currentMonth: Int {
        Calendar.current.component(.month, from: Date())
    }

    private var availableYears: [Int] {
        Array((currentYear - 3)...currentYear).reversed()
    }

    private var canStepForward: Bool {
        selectedYear < currentYear || (selectedYear == currentYear && selectedMonth < currentMonth)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AtmosphericBackground(tint: DS.cobalt)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        calendarStepperBar

                        if let history {
                            monthlySummaryHeroCard(history)

                            if history.items.isEmpty {
                                emptyStateView
                            } else {
                                VStack(alignment: .leading, spacing: 11) {
                                    SectionEyebrow(
                                        title: "Catatan Harian",
                                        trailing: "\(history.items.count) hari"
                                    )

                                    LazyVStack(spacing: 14) {
                                        ForEach(history.items) { item in
                                            dailyTimelineCard(item)
                                        }
                                    }
                                }
                            }
                        } else if isLoading {
                            VStack(spacing: 12) {
                                ProgressView()
                                    .controlSize(.large)
                                Text("Memuat riwayat presensi...")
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
                    .padding(.top, 6)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("Riwayat")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                Haptics.light()
                await loadHistory()
            }
            .task {
                if history == nil {
                    await loadHistory()
                }
            }
            .onChange(of: selectedMonth) { _ in
                Task { await loadHistory() }
            }
            .onChange(of: selectedYear) { _ in
                Task { await loadHistory() }
            }
            .sheet(isPresented: Binding(
                get: { previewPhotoURL != nil },
                set: { if !$0 { previewPhotoURL = nil } }
            )) {
                if let url = previewPhotoURL {
                    photoLightbox(url: url)
                }
            }
        }
    }

    // MARK: - Apple Calendar-style Month Stepper Bar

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
            .accessibilityLabel("Bulan Sebelumnya")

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
                        .foregroundStyle(DS.cobalt)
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
                    .foregroundStyle(canStepForward ? .primary : .quaternary)
                    .frame(width: 40, height: 40)
                    .background(DS.surface, in: Circle())
                    .overlay(Circle().strokeBorder(DS.hairline, lineWidth: 0.9))
            }
            .disabled(!canStepForward)
            .accessibilityLabel("Bulan Berikutnya")
        }
    }

    // MARK: - Executive Sapphire Monthly Summary Hero Card

    private func monthlySummaryHeroCard(_ data: MonthlyHistoryData) -> some View {
        let onTimeCount = max(0, data.totalHadir - data.totalTerlambat)
        let onTimeRate = data.totalHadir > 0 ? Double(onTimeCount) / Double(data.totalHadir) : 1.0

        return ZStack(alignment: .topTrailing) {
            Circle()
                .fill(DS.sky.opacity(0.24))
                .frame(width: 180, height: 180)
                .blur(radius: 44)
                .offset(x: 45, y: -55)

            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    HStack(spacing: 6) {
                        Image(systemName: "chart.bar.fill")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(DS.mintGlow)
                        Text("RINGKASAN \(data.periodeLabel.uppercased())")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.9)
                            .foregroundStyle(.white.opacity(0.82))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.10), in: Capsule())

                    Spacer()

                    if data.totalHadir > 0 {
                        Text("\(Int((onTimeRate * 100).rounded()))% Tepat Waktu")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(onTimeRate >= 0.8 ? DS.mintGlow : Color(hex: 0xFCD34D))
                    }
                }

                // 3-Column Unified Precision Metrics
                HStack(spacing: 0) {
                    heroStatColumn(
                        value: "\(data.totalHadir)",
                        unit: "Hari",
                        label: "Total Hadir",
                        accent: DS.mintGlow
                    )

                    Rectangle()
                        .fill(Color.white.opacity(0.14))
                        .frame(width: 1, height: 38)

                    heroStatColumn(
                        value: "\(data.totalTerlambat)",
                        unit: "Kali",
                        label: "Terlambat",
                        accent: data.totalTerlambat > 0 ? Color(hex: 0xFCD34D) : DS.mintGlow
                    )

                    Rectangle()
                        .fill(Color.white.opacity(0.14))
                        .frame(width: 1, height: 38)

                    heroStatColumn(
                        value: data.totalJamKerja,
                        unit: "",
                        label: "Jam Kerja",
                        accent: .white
                    )
                }

                // Subtle On-Time Progress Bar
                if data.totalHadir > 0 {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.12))
                                .frame(height: 5)
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [DS.mintGlow, DS.sky],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(8, geo.size.width * onTimeRate), height: 5)
                        }
                    }
                    .frame(height: 5)
                }
            }
            .padding(20)
        }
        .background(
            RoundedRectangle(cornerRadius: DS.radiusHero, style: .continuous)
                .fill(DS.horologySapphireGradient)
        )
        .clipShape(RoundedRectangle(cornerRadius: DS.radiusHero, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusHero, style: .continuous)
                .strokeBorder(DS.specularRim, lineWidth: 1)
        )
        .shadow(color: DS.sapphire.opacity(0.28), radius: 20, y: 10)
    }

    private func heroStatColumn(value: String, unit: String, label: String, accent: Color) -> some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(size: 22, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.65))
                }
            }
            Text(label)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.65))
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Full-Width Timeline Daily Card (Zero Cropped Faces, Equal Symmetry)

    private func dailyTimelineCard(_ item: DailyHistoryItem) -> some View {
        let dayNum = String(item.tanggal.suffix(2))
        let monthIdx = max(1, min(12, Int(item.tanggal.dropFirst(5).prefix(2)) ?? selectedMonth))
        let monthShort = shortMonths[monthIdx - 1]
        let hasDuration = item.durasiKerja != "-" && !item.durasiKerja.isEmpty

        return VStack(alignment: .leading, spacing: 14) {
            // Card Header
            HStack(spacing: 12) {
                VStack(spacing: 0) {
                    Text(dayNum)
                        .font(.system(size: 18, weight: .heavy, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                    Text(monthShort)
                        .font(.system(size: 9, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(.white.opacity(0.8))
                }
                .frame(width: 44, height: 44)
                .background(
                    LinearGradient(
                        colors: [DS.cobalt, DS.sapphire],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: RoundedRectangle(cornerRadius: 13, style: .continuous)
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.hari)
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                    Text(item.tanggalID)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                // Smart Duration / Status Pill (never awkward "-")
                if hasDuration {
                    HStack(spacing: 4) {
                        Image(systemName: "timer")
                            .font(.system(size: 10, weight: .bold))
                        Text(item.durasiKerja)
                            .font(.caption.weight(.bold).monospacedDigit())
                    }
                    .foregroundStyle(DS.cobalt)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(DS.cobalt.opacity(0.11), in: Capsule())
                } else {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(DS.amber)
                            .frame(width: 6, height: 6)
                        Text("Belum Pulang")
                            .font(.caption2.weight(.bold))
                    }
                    .foregroundStyle(DS.amber)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(DS.amber.opacity(0.13), in: Capsule())
                }
            }

            // Timeline Rows Container
            VStack(spacing: 0) {
                timelinePunchRow(
                    label: "MASUK",
                    tint: DS.cobalt,
                    punch: item.masuk,
                    emptyText: "Belum absen masuk",
                    showBottomRail: true
                )

                Divider()
                    .overlay(DS.hairline)
                    .padding(.leading, 84)

                timelinePunchRow(
                    label: "PULANG",
                    tint: DS.violet,
                    punch: item.pulang,
                    emptyText: "Belum absen pulang",
                    showBottomRail: false
                )
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(DS.surfaceMuted, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(DS.hairline, lineWidth: 0.7))
        }
        .bentoCard(padding: 16, radius: 24)
    }

    private func timelinePunchRow(
        label: String,
        tint: Color,
        punch: AttendancePunch?,
        emptyText: String,
        showBottomRail: Bool
    ) -> some View {
        HStack(alignment: .center, spacing: 12) {
            // Timeline Dot + Rail Indicator
            VStack(spacing: 0) {
                Circle()
                    .fill(punch != nil ? tint : Color.gray.opacity(0.35))
                    .frame(width: 9, height: 9)
                    .overlay(
                        Circle()
                            .stroke(punch != nil ? tint.opacity(0.28) : Color.clear, lineWidth: 4)
                    )
            }
            .frame(width: 14)

            // Face-Centered Square Portrait Thumbnail (56x56 — NEVER crops forehead/chin!)
            if let urlStr = punch?.photoURL, let url = URL(string: urlStr), !urlStr.isEmpty {
                Button {
                    Haptics.light()
                    previewPhotoURL = url
                } label: {
                    ZStack(alignment: .bottomTrailing) {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let img):
                                img
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 56, height: 56, alignment: .top)
                                    .clipped()
                            default:
                                DS.surface
                                    .overlay(Image(systemName: "person.fill").foregroundStyle(.tertiary))
                            }
                        }
                        .frame(width: 56, height: 56)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(DS.hairlineStrong, lineWidth: 0.8)
                        )

                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(3.5)
                            .background(Color.black.opacity(0.55), in: Circle())
                            .padding(3)
                    }
                }
                .buttonStyle(.plain)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(DS.surface.opacity(0.75))
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(
                            DS.hairlineStrong,
                            style: StrokeStyle(lineWidth: 1, dash: [4, 3])
                        )
                    Image(systemName: punch == nil ? "clock" : "building.2.fill")
                        .font(.subheadline)
                        .foregroundStyle(punch == nil ? .tertiary : .secondary)
                }
                .frame(width: 56, height: 56)
            }

            // Full-Width Time + Readable Location + Badge
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(label)
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.8)
                        .foregroundStyle(punch != nil ? tint : .secondary)

                    Spacer(minLength: 4)

                    if let punch {
                        VerifBadge(status: punch.verif, compact: true)
                    }
                }

                if let punch {
                    Text(String(punch.jam.prefix(5)))
                        .font(.system(size: 20, weight: .heavy, design: .rounded).monospacedDigit())
                        .foregroundColor(.primary)
                        + Text(" WIB")
                        .font(.caption2.weight(.bold))
                        .foregroundColor(.secondary)

                    HStack(spacing: 4) {
                        Image(systemName: "mappin.and.ellipse")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                        Text(punch.lokasiAbsen)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                } else {
                    Text("--:--")
                        .font(.system(size: 19, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.quaternary)
                    Text(emptyText)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(.vertical, 10)
    }

    private var emptyStateView: some View {
        VStack(spacing: 12) {
            IconSquircle(systemName: "calendar.badge.exclamationmark", tint: DS.cobalt, size: 54)
            Text("Belum Ada Riwayat Presensi")
                .font(.headline)
            Text("Tidak ada catatan presensi pada \(monthNames[selectedMonth - 1]) \(String(selectedYear)).")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 42)
        .bentoCard()
    }

    private func photoLightbox(url: URL) -> some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFit()
                    case .failure:
                        Label("Foto tidak tersedia", systemImage: "photo")
                            .foregroundStyle(.white)
                    default:
                        ProgressView().tint(.white)
                    }
                }
            }
            .navigationTitle("Foto Presensi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tutup") { previewPhotoURL = nil }
                }
            }
        }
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
        if y < currentYear - 3 { return }
        if y > currentYear || (y == currentYear && m > currentMonth) { return }
        selectedMonth = m
        selectedYear = y
    }

    private func loadHistory() async {
        guard let token = authStore.token else { return }
        isLoading = true
        errorMessage = nil
        do {
            history = try await APIClient.shared.fetchHistory(token: token, month: selectedMonth, year: selectedYear)
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
