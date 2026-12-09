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

    private var currentYear: Int { Calendar.current.component(.year, from: Date()) }
    private var currentMonth: Int { Calendar.current.component(.month, from: Date()) }
    private var availableYears: [Int] { Array((currentYear - 3)...currentYear).reversed() }
    private var canStepForward: Bool {
        selectedYear < currentYear || (selectedYear == currentYear && selectedMonth < currentMonth)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    monthStepperBar

                    if let history {
                        monthlySummaryCard(history)

                        if history.items.isEmpty {
                            emptyStateView
                        } else {
                            LazyVStack(spacing: 18) {
                                ForEach(history.items) { item in
                                    daySection(item)
                                }
                            }
                        }
                    } else if isLoading {
                        ProgressView()
                            .controlSize(.large)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 96)
                    } else if let errorMessage {
                        Text(errorMessage)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.top, 48)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 32)
            }
            .background(DS.canvas.ignoresSafeArea())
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
            .onChange(of: selectedMonth) { _ in Task { await loadHistory() } }
            .onChange(of: selectedYear) { _ in Task { await loadHistory() } }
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

    // MARK: - Clean Inline Month Stepper

    private var monthStepperBar: some View {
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
                Section("Tahun") {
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
                    .foregroundStyle(canStepForward ? .primary : .quaternary)
                    .frame(width: 36, height: 36)
            }
            .disabled(!canStepForward)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .cleanCard(padding: 4, radius: 14)
    }

    // MARK: - Crisp 3-Column Summary Card (Apple Wallet / Health style — Zero dark banner)

    private func monthlySummaryCard(_ data: MonthlyHistoryData) -> some View {
        HStack(spacing: 0) {
            summaryMetric(value: "\(data.totalHadir)", label: "Hari Hadir", tint: .primary)
            Rectangle().fill(DS.hairline).frame(width: 0.7, height: 38)
            summaryMetric(
                value: "\(data.totalTerlambat)",
                label: "Terlambat",
                tint: data.totalTerlambat > 0 ? DS.warning : DS.positive
            )
            Rectangle().fill(DS.hairline).frame(width: 0.7, height: 38)
            summaryMetric(value: data.totalJamKerja, label: "Jam Kerja", tint: .primary)
        }
        .cleanCard(padding: 16)
    }

    private func summaryMetric(value: String, label: String, tint: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 21, weight: .bold).monospacedDigit())
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Apple Wallet Transaction-Style Daily Section

    private func daySection(_ item: DailyHistoryItem) -> some View {
        let hasDuration = item.durasiKerja != "-" && !item.durasiKerja.isEmpty

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(item.hari), \(item.tanggalID)")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(hasDuration ? item.durasiKerja : "Belum pulang")
                    .font(.caption.weight(.medium).monospacedDigit())
                    .foregroundStyle(hasDuration ? Color.secondary : DS.warning)
            }
            .padding(.horizontal, 4)

            VStack(spacing: 0) {
                punchRow(label: "Masuk", punch: item.masuk)
                Divider()
                    .overlay(DS.hairline)
                    .padding(.leading, 72)
                punchRow(label: "Pulang", punch: item.pulang)
            }
            .cleanCard(padding: 0)
        }
    }

    private func punchRow(label: String, punch: AttendancePunch?) -> some View {
        HStack(spacing: 13) {
            FaceThumbnail(
                urlString: punch?.photoURL,
                size: 46,
                cornerRadius: 11,
                fallbackIcon: punch == nil ? "clock" : "building.2",
                onTap: { previewPhotoURL = $0 }
            )

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(label)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let punch {
                        VerifBadge(status: punch.verif, compact: true)
                    }
                }

                if let punch {
                    Text(String(punch.jam.prefix(5)) + " WIB")
                        .font(.system(size: 17, weight: .semibold).monospacedDigit())
                    Text(punch.lokasiAbsen)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else {
                    Text("—")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(.quaternary)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private var emptyStateView: some View {
        VStack(spacing: 8) {
            Image(systemName: "calendar")
                .font(.title2)
                .foregroundStyle(.tertiary)
            Text("Belum ada riwayat presensi")
                .font(.subheadline.weight(.semibold))
            Text("Tidak ada catatan pada \(monthNames[selectedMonth - 1]) \(String(selectedYear)).")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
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
        if m < 1 { m = 12; y -= 1 }
        else if m > 12 { m = 1; y += 1 }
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
