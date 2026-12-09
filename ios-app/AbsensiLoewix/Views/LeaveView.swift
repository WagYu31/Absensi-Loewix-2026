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
        ZStack {
            AtmosphericBackground(tint: DS.cobalt)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    if let data {
                        quotaRingHeroCard(data.stats)

                        if data.items.isEmpty {
                            emptyState
                        } else {
                            VStack(alignment: .leading, spacing: 11) {
                                SectionEyebrow(title: "Riwayat Pengajuan", trailing: "\(data.items.count) data")

                                LazyVStack(spacing: 12) {
                                    ForEach(data.items) { item in
                                        leaveTimelineCard(item)
                                    }
                                }
                            }
                        }
                    } else if isLoading {
                        ProgressView("Memuat data cuti...")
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
        .navigationTitle("Cuti & Izin")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Haptics.light()
                    showCreateSheet = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                }
            }
        }
        .refreshable {
            Haptics.light()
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

    private func quotaRingHeroCard(_ stats: LeaveStats) -> some View {
        let remainingRatio: Double = stats.jatah > 0
            ? max(0, Double(stats.sisa)) / Double(stats.jatah)
            : 0
        let ringColor: Color = stats.sisa < 0 ? DS.coral : (stats.sisa <= 2 ? DS.amber : DS.emerald)

        return VStack(spacing: 16) {
            HStack(spacing: 18) {
                ActivityRingView(
                    progress: remainingRatio,
                    color: ringColor,
                    lineWidth: 10,
                    size: 98,
                    centerTitle: "\(stats.sisa)",
                    centerSubtitle: "Sisa Hari"
                )

                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("KUOTA CUTI \(String(stats.tahun))")
                            .font(.system(size: 10.5, weight: .bold))
                            .tracking(0.9)
                            .foregroundStyle(.secondary)
                        Text(stats.sisa < 0 ? "Melebihi Jatah Tahunan" : "Kuota Tahunan Tersedia")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(stats.sisa < 0 ? DS.coral : .primary)
                    }

                    HStack(spacing: 8) {
                        miniPill(label: "Jatah", value: "\(stats.jatah) hr", tint: DS.cobalt)
                        miniPill(label: "Terpakai", value: "\(stats.terpakaiPotong) hr", tint: DS.amber)
                    }
                }
                Spacer(minLength: 0)
            }

            if stats.sisa < 0 {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(DS.coral)
                    Text("Cuti potong gaji berikutnya akan dikenakan potongan proporsional di slip gaji.")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(DS.coral.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            Button {
                Haptics.medium()
                showCreateSheet = true
            } label: {
                Label("Ajukan Cuti Baru", systemImage: "plus")
            }
            .buttonStyle(PrimaryActionButtonStyle())
        }
        .bentoCard(padding: 18, radius: DS.radiusHero)
    }

    private func miniPill(label: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.heavy).monospacedDigit())
                .foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .insetCard(padding: 10, radius: 13)
    }

    private func leaveTimelineCard(_ item: LeaveItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 8) {
                    IconSquircle(systemName: "calendar", tint: DS.cobalt, size: 32)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.jenisLabel)
                            .font(.subheadline.weight(.bold))
                        Text("\(item.durasiHari) hari kerja")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                WorkflowStatusBadge(status: item.verif)
            }

            HStack(spacing: 6) {
                Image(systemName: "clock")
                    .font(.caption2)
                    .foregroundStyle(DS.cobalt)
                Text(item.tglMulai == item.tglSelesai ? item.tglMulaiID : "\(item.tglMulaiID) – \(item.tglSelesaiID)")
                    .font(.caption.weight(.bold))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(DS.surfaceMuted, in: Capsule())

            Text(item.keterangan)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineSpacing(2)
                .lineLimit(3)

            HStack {
                Text("Diajukan \(item.createdAtLabel)")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                Spacer()
                if let bukti = item.buktiURL, let url = URL(string: bukti), !bukti.isEmpty {
                    Button {
                        Haptics.light()
                        previewURL = url
                    } label: {
                        Label("Lampiran", systemImage: "paperclip")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(DS.cobalt)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(DS.cobalt.opacity(0.12), in: Capsule())
                    }
                }
            }
        }
        .bentoCard(padding: 15, radius: 20)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            IconSquircle(systemName: "calendar.badge.checkmark", tint: DS.cobalt, size: 52)
            Text("Belum Ada Pengajuan Cuti")
                .font(.headline)
            Text("Ketuk tombol Ajukan Cuti Baru jika Anda berencana mengambil cuti atau izin.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
        .bentoCard()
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
                                    .foregroundStyle(DS.emerald)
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
                            .foregroundStyle(DS.coral)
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
                        Haptics.medium()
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
