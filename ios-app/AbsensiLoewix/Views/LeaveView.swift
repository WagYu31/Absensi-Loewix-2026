import PhotosUI
import SwiftUI

struct LeaveView: View {
    @EnvironmentObject private var authStore: AuthStore

    @State private var data: LeavesData?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showCreateSheet = false
    @State private var previewURL: URL?

    private var currentYear: Int {
        Calendar.current.component(.year, from: Date())
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let data {
                    quotaSummaryCard(data.stats)

                    if data.items.isEmpty {
                        emptyState
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Riwayat Pengajuan")
                                .font(.headline)
                                .padding(.horizontal, 4)

                            LazyVStack(spacing: 12) {
                                ForEach(data.items) { item in
                                    leaveRowCard(item)
                                }
                            }
                        }
                    }
                } else if isLoading {
                    ProgressView("Memuat data cuti...")
                        .padding(.top, 64)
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
        .navigationTitle("Cuti & Izin")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showCreateSheet = true
                } label: {
                    Label("Ajukan", systemImage: "plus.circle.fill")
                }
            }
        }
        .refreshable {
            await loadLeaves()
        }
        .task {
            if data == nil {
                await loadLeaves()
            }
        }
        .sheet(isPresented: $showCreateSheet) {
            CreateLeaveSheet {
                Task { await loadLeaves() }
            }
        }
        .sheet(isPresented: Binding(
            get: { previewURL != nil },
            set: { if !$0 { previewURL = nil } }
        )) {
            if let url = previewURL {
                NavigationStack {
                    ZStack {
                        Color.black.ignoresSafeArea()
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let img):
                                img.resizable().scaledToFit()
                            case .failure:
                                Link("Buka Lampiran di Safari", destination: url)
                                    .buttonStyle(.borderedProminent)
                            default:
                                ProgressView().tint(.white)
                            }
                        }
                    }
                    .navigationTitle("Lampiran Bukti")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Tutup") { previewURL = nil }
                        }
                    }
                }
            }
        }
    }

    private func quotaSummaryCard(_ stats: LeaveStats) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Kuota Cuti \(String(stats.tahun))")
                    .font(.headline)
                Spacer()
                Button {
                    showCreateSheet = true
                } label: {
                    Label("Ajukan Cuti", systemImage: "plus")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .clipShape(Capsule())
            }

            HStack(spacing: 10) {
                statTile(label: "Jatah", value: "\(stats.jatah)", color: .blue)
                statTile(label: "Terpakai", value: "\(stats.terpakaiPotong)", color: .orange)
                statTile(label: "Sisa", value: "\(stats.sisa)", color: stats.sisa < 0 ? .red : .green)
            }

            if stats.sisa < 0 {
                Label("Jatah cuti tahunan telah terlampaui. Cuti berstatus potong berikutnya akan memotong gaji proporsional.", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption2)
                    .foregroundStyle(.red)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func statTile(label: String, value: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title2.weight(.heavy).monospacedDigit())
                .foregroundStyle(color)
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func leaveRowCard(_ item: LeaveItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(item.jenisLabel)
                    .font(.subheadline.weight(.bold))
                Text("• \(item.durasiHari) hari")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                WorkflowStatusBadge(status: item.verif)
            }

            HStack(spacing: 6) {
                Image(systemName: "calendar")
                    .font(.caption)
                    .foregroundStyle(Color.accentColor)
                Text(item.tglMulai == item.tglSelesai ? item.tglMulaiID : "\(item.tglMulaiID) – \(item.tglSelesaiID)")
                    .font(.caption.weight(.semibold))
            }

            Text(item.keterangan)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(3)

            HStack {
                Text("Diajukan \(item.createdAtLabel)")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                Spacer()
                if let bukti = item.buktiURL, let url = URL(string: bukti), !bukti.isEmpty {
                    Button {
                        previewURL = url
                    } label: {
                        Label("Lihat Bukti", systemImage: "paperclip")
                            .font(.caption2.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "calendar.badge.checkmark")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text("Belum Ada Pengajuan Cuti")
                .font(.headline)
            Text("Ketuk tombol Ajukan Cuti di atas jika Anda perlu mengajukan cuti atau izin.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 40)
    }

    private func loadLeaves() async {
        guard let token = authStore.token else { return }
        isLoading = data == nil
        errorMessage = nil
        do {
            data = try await APIClient.shared.fetchLeaves(token: token, year: currentYear)
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}

private struct CreateLeaveSheet: View {
    @EnvironmentObject private var authStore: AuthStore
    @Environment(\.dismiss) private var dismiss

    let onSuccess: () -> Void

    @State private var startDate = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
    @State private var endDate = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
    @State private var jenis = "dipotong"
    @State private var keterangan = ""
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var selectedImageData: Data?
    @State private var isSubmitting = false
    @State private var errorMessage: String?

    private static let ymdFormatter: DateFormatter = {
        let df = DateFormatter()
        df.timeZone = TimeZone(identifier: "Asia/Jakarta")
        df.dateFormat = "yyyy-MM-dd"
        return df
    }()

    var body: some View {
        NavigationStack {
            Form {
                Section("Periode Cuti") {
                    DatePicker("Tanggal Mulai", selection: $startDate, displayedComponents: .date)
                        .onChange(of: startDate) { newStart in
                            if endDate < newStart {
                                endDate = newStart
                            }
                        }
                    DatePicker("Tanggal Selesai", selection: $endDate, in: startDate..., displayedComponents: .date)
                }

                Section("Detail Cuti") {
                    Picker("Jenis Cuti", selection: $jenis) {
                        Text("Cuti Lainnya (Potong Jatah/Gaji)").tag("dipotong")
                        Text("Cuti Khusus").tag("khusus")
                    }

                    TextField("Alasan / keterangan cuti", text: $keterangan, axis: .vertical)
                        .lineLimit(3...6)
                }

                Section {
                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        HStack {
                            Label(selectedImageData == nil ? "Pilih Foto Bukti (Opsional)" : "Ganti Foto Bukti", systemImage: "paperclip")
                            Spacer()
                            if selectedImageData != nil {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                            }
                        }
                    }
                    .onChange(of: selectedPhotoItem) { newItem in
                        Task {
                            if let raw = try? await newItem?.loadTransferable(type: Data.self),
                               let uiImg = UIImage(data: raw) {
                                selectedImageData = uiImg.resizedForAttendance(maxDimension: 1400).jpegData(compressionQuality: 0.78)
                            }
                        }
                    }

                    if selectedImageData != nil {
                        Button("Hapus Lampiran", role: .destructive) {
                            selectedPhotoItem = nil
                            selectedImageData = nil
                        }
                    }
                } header: {
                    Text("Lampiran (Surat Dokter / Undangan)")
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Ajukan Cuti")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") { dismiss() }
                        .disabled(isSubmitting)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task { await submit() }
                    } label: {
                        if isSubmitting {
                            ProgressView()
                        } else {
                            Text("Kirim").fontWeight(.semibold)
                        }
                    }
                    .disabled(isSubmitting || keterangan.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func submit() async {
        guard let token = authStore.token else { return }
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        do {
            _ = try await APIClient.shared.createLeave(
                token: token,
                tglMulai: Self.ymdFormatter.string(from: startDate),
                tglSelesai: Self.ymdFormatter.string(from: endDate),
                jenis: jenis,
                keterangan: keterangan.trimmingCharacters(in: .whitespacesAndNewlines),
                buktiImageData: selectedImageData
            )
            onSuccess()
            dismiss()
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
            errorMessage = error.localizedDescription
        }
    }
}
