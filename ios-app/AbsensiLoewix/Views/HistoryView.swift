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

    private var availableYears: [Int] {
        let current = Calendar.current.component(.year, from: Date())
        return Array((current - 3)...current).reversed()
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AtmosphericBackground(tint: DS.cobalt)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        filterPillBar

                        if let history {
                            kpiBentoStrip(history)

                            if history.items.isEmpty {
                                emptyStateView
                            } else {
                                LazyVStack(spacing: 13) {
                                    ForEach(history.items) { item in
                                        historyTimelineCard(item)
                                    }
                                }
                            }
                        } else if isLoading {
                            ProgressView("Memuat riwayat presensi...")
                                .padding(.top, 72)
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
            }
        }
    }

    private var filterPillBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "calendar")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(DS.cobalt)
                Picker("Bulan", selection: $selectedMonth) {
                    ForEach(1...12, id: \.self) { m in
                        Text(monthNames[m - 1]).tag(m)
                    }
                }
                .pickerStyle(.menu)
                .tint(.primary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(DS.surface, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(DS.hairline, lineWidth: 0.8))

            Picker("Tahun", selection: $selectedYear) {
                ForEach(availableYears, id: \.self) { y in
                    Text(String(y)).tag(y)
                }
            }
            .pickerStyle(.menu)
            .tint(.primary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(DS.surface, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(DS.hairline, lineWidth: 0.8))
        }
    }

    private func kpiBentoStrip(_ data: MonthlyHistoryData) -> some View {
        HStack(spacing: 10) {
            kpiTile(icon: "checkmark.seal.fill", title: "Hadir", value: "\(data.totalHadir)", unit: "hr", tint: DS.emerald)
            kpiTile(icon: "clock.badge.exclamationmark", title: "Terlambat", value: "\(data.totalTerlambat)", unit: "x", tint: data.totalTerlambat > 0 ? DS.amber : DS.emerald)
            kpiTile(icon: "hourglass", title: "Jam Kerja", value: data.totalJamKerja, unit: "", tint: DS.cobalt)
        }
    }

    private func kpiTile(icon: String, title: String, value: String, unit: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            IconSquircle(systemName: icon, tint: tint, size: 32)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(value)
                        .font(.system(.headline, design: .rounded).weight(.heavy).monospacedDigit())
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    if !unit.isEmpty {
                        Text(unit)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bentoCard(padding: 13, radius: 19)
    }

    private func historyTimelineCard(_ item: DailyHistoryItem) -> some View {
        let dayNum = String(item.tanggal.suffix(2))
        let monthIdx = max(1, min(12, Int(item.tanggal.dropFirst(5).prefix(2)) ?? selectedMonth))
        let monthShort = shortMonths[monthIdx - 1]

        return VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 12) {
                // Sculpted Date Badge
                VStack(spacing: 1) {
                    Text(dayNum)
                        .font(.system(size: 18, weight: .heavy, design: .rounded).monospacedDigit())
                    Text(monthShort)
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(DS.cobalt)
                }
                .frame(width: 44, height: 44)
                .background(DS.surfaceMuted, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(DS.hairline, lineWidth: 0.7))

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.hari)
                        .font(.subheadline.weight(.bold))
                    Text(item.tanggalID)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                HStack(spacing: 4) {
                    Image(systemName: "timer")
                        .font(.system(size: 10, weight: .bold))
                    Text(item.durasiKerja)
                        .font(.caption.weight(.bold).monospacedDigit())
                }
                .foregroundStyle(DS.cobalt)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(DS.cobalt.opacity(0.12), in: Capsule())
            }

            HStack(spacing: 10) {
                punchSubCard(label: "Masuk", tint: DS.cobalt, punch: item.masuk)
                punchSubCard(label: "Pulang", tint: DS.violet, punch: item.pulang)
            }
        }
        .bentoCard(padding: 15, radius: 22)
    }

    private func punchSubCard(label: String, tint: Color, punch: AttendancePunch?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Text(label)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 4)
                if let punch {
                    VerifBadge(status: punch.verif, compact: true)
                }
            }

            if let punch {
                Text(String(punch.jam.prefix(5)) + " WIB")
                    .font(.system(.subheadline, design: .rounded).weight(.heavy).monospacedDigit())
                    .foregroundStyle(tint)

                Text(punch.lokasiAbsen)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                if let urlStr = punch.photoURL, let url = URL(string: urlStr), !urlStr.isEmpty {
                    Button {
                        Haptics.light()
                        previewPhotoURL = url
                    } label: {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let img):
                                img.resizable().scaledToFill()
                            default:
                                DS.surface
                                    .overlay(Image(systemName: "photo").foregroundStyle(.secondary))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 76)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Text("--:--")
                    .font(.system(.subheadline, design: .rounded).weight(.bold).monospacedDigit())
                    .foregroundStyle(.quaternary)
                Text("Belum absen")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .padding(.bottom, 12)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .insetCard(padding: 11, radius: 15)
    }

    private var emptyStateView: some View {
        VStack(spacing: 12) {
            IconSquircle(systemName: "calendar.badge.exclamationmark", tint: DS.cobalt, size: 52)
            Text("Belum Ada Riwayat Presensi")
                .font(.headline)
            Text("Tidak ada catatan presensi pada bulan dan tahun yang dipilih.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .bentoCard()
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
