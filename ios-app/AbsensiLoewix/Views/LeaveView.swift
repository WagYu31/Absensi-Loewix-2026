import PhotosUI
import SwiftUI

struct LeaveView: View {
    @EnvironmentObject private var authStore: AuthStore

    @State private var data: LeavesData?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showCreateSheet = false
    @State private var previewURL: URL?

    private var currentYear: Int { Calendar.current.component(.year, from: Date()) }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                if let data {
                    quotaCard(data.stats)

                    Button {
                        Haptics.medium()
                        showCreateSheet = true
                    } label: {
                        Label("Ajukan Cuti Baru", systemImage: "plus")
                    }
                    .buttonStyle(SolidPrimaryButtonStyle())

                    if data.items.isEmpty {
                        VStack(spacing: 6) {
                            Text("Belum ada pengajuan cuti")
                                .font(.subheadline.weight(.semibold))
                            Text("Riwayat pengajuan cuti Anda akan muncul di sini.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 36)
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            CleanSectionHeader(title: "Riwayat Pengajuan", trailing: "\(data.items.count) data")

                            VStack(spacing: 0) {
                                ForEach(Array(data.items.enumerated()), id: \.element.id) { idx, item in
                                    leaveRow(item)
                                    if idx < data.items.count - 1 {
                                        Divider().overlay(DS.hairline).padding(.leading, 15)
                                    }
                                }
                            }
                            .cleanCard(padding: 0)
                        }
                    }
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
        .navigationTitle("Cuti & Izin")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Haptics.light()
                    showCreateSheet = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .refreshable {
            Haptics.light()
            await loadLeaves()
        }
        .task {
            if data == nil { await loadLeaves() }
        }
        .sheet(isPresented: $showCreateSheet) {
            CreateLeaveSheet { Task { await loadLeaves() } }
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
                            case .success(let img): img.resizable().scaledToFit()
                            case .failure: Link("Buka di Safari", destination: url).buttonStyle(.borderedProminent)
                            default: ProgressView().tint(.white)
                            }
                        }
                    }
                    .navigationTitle("Lampiran")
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

    private func quotaCard(_ stats: LeaveStats) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Kuota Cuti \(String(stats.tahun))")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)

            HStack(spacing: 0) {
                quotaCol(value: "\(stats.jatah)", label: "Jatah", tint: .primary)
                Rectangle().fill(DS.hairline).frame(width: 0.7, height: 38)
                quotaCol(value: "\(stats.terpakaiPotong)", label: "Terpakai", tint: .primary)
                Rectangle().fill(DS.hairline).frame(width: 0.7, height: 38)
                quotaCol(
                    value: "\(stats.sisa)",
                    label: "Sisa",
                    tint: stats.sisa < 0 ? DS.danger : DS.positive
                )
            }

            if stats.sisa < 0 {
                Divider().overlay(DS.hairline)
                Text("Jatah cuti tahunan terlampaui. Cuti berstatus potong berikutnya dikenakan potongan proporsional.")
                    .font(.caption)
                    .foregroundStyle(DS.danger)
            }
        }
        .cleanCard(padding: 16)
    }

    private func quotaCol(value: String, label: String, tint: Color) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 24, weight: .bold).monospacedDigit())
                .foregroundStyle(tint)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func leaveRow(_ item: LeaveItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(item.jenisLabel)
                    .font(.subheadline.weight(.semibold))
                Text("· \(item.durasiHari) hr")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                WorkflowStatusBadge(status: item.verif)
            }

            Text(item.tglMulai == item.tglSelesai ? item.tglMulaiID : "\(item.tglMulaiID) – \(item.tglSelesaiID)")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)

            Text(item.keterangan)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)

            if let bukti = item.buktiURL, let url = URL(string: bukti), !bukti.isEmpty {
                Button {
                    Haptics.light()
                    previewURL = url
                } label: {
                    Label("Lihat Lampiran", systemImage: "paperclip")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(DS.accent)
                }
                .padding(.top, 2)
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 13)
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
                Section("Periode") {
                    DatePicker("Tanggal Mulai", selection: $startDate, displayedComponents: .date)
                        .onChange(of: startDate) { newStart in
                            if endDate < newStart { endDate = newStart }
                        }
                    DatePicker("Tanggal Selesai", selection: $endDate, in: startDate..., displayedComponents: .date)
                }
                Section("Detail") {
                    Picker("Jenis Cuti", selection: $jenis) {
                        Text("Cuti Lainnya (Potong Jatah/Gaji)").tag("dipotong")
                        Text("Cuti Khusus").tag("khusus")
                    }
                    TextField("Alasan / keterangan cuti", text: $keterangan, axis: .vertical)
                        .lineLimit(3...6)
                }
                Section("Lampiran Bukti (Opsional)") {
                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        HStack {
                            Label(selectedImageData == nil ? "Pilih Foto Bukti" : "Ganti Foto Bukti", systemImage: "paperclip")
                            Spacer()
                            if selectedImageData != nil {
                                Image(systemName: "checkmark").foregroundStyle(DS.positive)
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
                }
                if let errorMessage {
                    Section { Text(errorMessage).font(.footnote).foregroundStyle(DS.danger) }
                }
            }
            .navigationTitle("Ajukan Cuti")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") { dismiss() }.disabled(isSubmitting)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Haptics.medium()
                        Task { await submit() }
                    } label: {
                        if isSubmitting { ProgressView() } else { Text("Kirim").fontWeight(.semibold) }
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
            Haptics.success()
            onSuccess()
            dismiss()
        } catch {
            Haptics.warning()
            authStore.handleUnauthorizedIfNeeded(error)
            errorMessage = error.localizedDescription
        }
    }
}
