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

    private var availableYears: [Int] {
        let current = Calendar.current.component(.year, from: Date())
        return Array((current - 3)...current).reversed()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    filterBar

                    if let history {
                        kpiRow(history)

                        if history.items.isEmpty {
                            emptyStateView
                        } else {
                            LazyVStack(spacing: 12) {
                                ForEach(history.items) { item in
                                    historyDayCard(item)
                                }
                            }
                        }
                    } else if isLoading {
                        ProgressView("Memuat riwayat presensi...")
                            .padding(.top, 60)
                    } else if let errorMessage {
                        Text(errorMessage)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.top, 48)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Riwayat")
            .refreshable {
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
                                    image
                                        .resizable()
                                        .scaledToFit()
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

    private var filterBar: some View {
        HStack(spacing: 10) {
            Picker("Bulan", selection: $selectedMonth) {
                ForEach(1...12, id: \.self) { m in
                    Text(monthNames[m - 1]).tag(m)
                }
            }
            .pickerStyle(.menu)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            Picker("Tahun", selection: $selectedYear) {
                ForEach(availableYears, id: \.self) { y in
                    Text(String(y)).tag(y)
                }
            }
            .pickerStyle(.menu)
            .frame(width: 110)
            .padding(.vertical, 6)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private func kpiRow(_ data: MonthlyHistoryData) -> some View {
        HStack(spacing: 10) {
            kpiCard(title: "Hadir", value: "\(data.totalHadir)", unit: "Hari", color: .green)
            kpiCard(title: "Terlambat", value: "\(data.totalTerlambat)", unit: "Kali", color: .orange)
            kpiCard(title: "Jam Kerja", value: data.totalJamKerja, unit: "", color: .blue)
        }
    }

    private func kpiCard(title: String, value: String, unit: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.headline.weight(.bold).monospacedDigit())
                    .foregroundStyle(color)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func historyDayCard(_ item: DailyHistoryItem) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.hari)
                        .font(.subheadline.weight(.bold))
                    Text(item.tanggalID)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("Durasi \(item.durasiKerja)")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.blue)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.blue.opacity(0.10), in: Capsule())
            }

            HStack(spacing: 10) {
                punchColumn(label: "Masuk", punch: item.masuk)
                punchColumn(label: "Pulang", punch: item.pulang)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func punchColumn(label: String, punch: AttendancePunch?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if let punch {
                    VerifBadge(status: punch.verif, compact: true)
                }
            }

            if let punch {
                Text(String(punch.jam.prefix(5)) + " WIB")
                    .font(.subheadline.weight(.bold).monospacedDigit())

                Text(punch.lokasiAbsen)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                if let urlStr = punch.photoURL, let url = URL(string: urlStr), !urlStr.isEmpty {
                    Button {
                        previewPhotoURL = url
                    } label: {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let img):
                                img.resizable().scaledToFill()
                            default:
                                Color(.quaternarySystemFill)
                                    .overlay(Image(systemName: "photo").foregroundStyle(.secondary))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 82)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Text("Belum absen")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, minHeight: 54, alignment: .center)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var emptyStateView: some View {
        VStack(spacing: 10) {
            Image(systemName: "calendar.badge.exclamationmark")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text("Belum Ada Riwayat Presensi")
                .font(.headline)
            Text("Tidak ada catatan presensi pada bulan dan tahun yang dipilih.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 48)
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
