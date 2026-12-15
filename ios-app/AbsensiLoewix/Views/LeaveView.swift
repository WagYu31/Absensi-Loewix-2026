import PhotosUI
import SwiftUI
import UIKit

struct LeaveView: View {
    @EnvironmentObject private var authStore: AuthStore

    @State private var selectedYear: Int
    @State private var leavesData: LeavesData?
    @State private var isLoading = false
    @State private var noticeText: String?
    @State private var noticeTone: InlineNotice.Tone = .info
    @State private var showCreateSheet = false

    init() {
        _selectedYear = State(initialValue: Calendar.current.component(.year, from: Date()))
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                yearStepper

                if let noticeText {
                    InlineNotice(text: noticeText, tone: noticeTone)
                }

                if let data = leavesData {
                    quotaCard(data.stats)

                    Button {
                        Haptics.light()
                        showCreateSheet = true
                    } label: {
                        Label("Ajukan Cuti / Izin", systemImage: "plus.circle.fill")
                    }
                    .buttonStyle(LoewixPrimaryButtonStyle(tone: .cerulean))

                    VStack(alignment: .leading, spacing: 10) {
                        LoewixSectionHeader(title: "Riwayat Pengajuan", dotColor: DS.warning, trailingText: "\(data.items.count) data")

                        if data.items.isEmpty {
                            EmptyStateView(
                                icon: "calendar.badge.checkmark",
                                title: "Belum Ada Pengajuan",
                                message: "Belum ada pengajuan cuti atau izin tercatat di tahun \(selectedYear)."
                            )
                        } else {
                            VStack(spacing: 10) {
                                ForEach(data.items) { item in
                                    leaveRow(item)
                                }
                            }
                        }
                    }
                } else if isLoading {
                    RoundedRectangle(cornerRadius: DS.radiusCard).fill(DS.surfaceMuted).frame(height: 150)
                        .redacted(reason: .placeholder)
                }
            }
            .padding(.horizontal, DS.pagePadding)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .background(DS.canvas.ignoresSafeArea())
        .navigationTitle("Cuti & Izin")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await loadLeaves() }
        .task(id: selectedYear) { await loadLeaves() }
        .sheet(isPresented: $showCreateSheet) {
            CreateLeaveSheet { message in
                noticeTone = .success
                noticeText = message
                Task { await loadLeaves() }
            }
            .environmentObject(authStore)
        }
    }

    private var yearStepper: some View {
        HStack {
            Button {
                Haptics.light()
                selectedYear -= 1
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(DS.cerulean)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(DS.ceruleanTint))
            }
            .buttonStyle(.plain)

            Spacer()

            Text("Tahun \(String(selectedYear))")
                .font(.system(size: 15.5, weight: .bold))
                .foregroundStyle(DS.ink)

            Spacer()

            Button {
                Haptics.light()
                selectedYear += 1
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

    private func quotaCard(_ stats: LeaveStats) -> some View {
        let usedRatio = stats.jatah > 0 ? min(Double(stats.terpakaiPotong) / Double(stats.jatah), 1.0) : 0
        let barColor: Color = stats.sisa <= 0 ? DS.danger : (stats.sisa <= 3 ? DS.warning : DS.cerulean)

        return VStack(spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("SISA JATAH CUTI")
                        .font(.system(size: 10.5, weight: .bold))
                        .tracking(0.9)
                        .foregroundStyle(DS.inkSecondary)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(stats.sisa)")
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .foregroundStyle(barColor)
                            .monospacedDigit()
                        Text(stats.sisa < 0 ? "hari (kelebihan potong gaji)" : "hari tersisa")
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundStyle(DS.inkSecondary)
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("Total Kuota")
                        .font(.system(size: 11))
                        .foregroundStyle(DS.inkTertiary)
                    Text("\(stats.jatah) hari")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(DS.ink)
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(DS.surfaceMuted).frame(height: 8)
                    Capsule()
                        .fill(barColor)
                        .frame(width: max(0, geo.size.width * usedRatio), height: 8)
                }
            }
            .frame(height: 8)

            HStack(spacing: 0) {
                quotaStat(value: "\(stats.terpakaiPotong)", label: "Potong Kuota", accent: DS.warning)
                Rectangle().fill(DS.border).frame(width: 0.75, height: 28)
                quotaStat(value: "\(stats.tidakPotong)", label: "Non-Kuota", accent: DS.emerald)
                Rectangle().fill(DS.border).frame(width: 0.75, height: 28)
                quotaStat(value: "\(stats.cutiKhusus)", label: "Khusus", accent: DS.cerulean)
            }

            if (stats.isNewRule ?? false) || (stats.potongAbsensi ?? 0) > 0 || (stats.sisaMenitCarry ?? 0) > 0 {
                VStack(alignment: .leading, spacing: 6) {
                    if stats.isNewRule ?? false {
                        HStack(spacing: 6) {
                            Image(systemName: "calendar.badge.plus")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(DS.emerald)
                            Text(
                                (stats.prorateYTD ?? 0) > 0
                                    ? "Batas gabungan bln ini: maks \(stats.batasBulanan ?? 0) hr (sisa \(stats.sisaHakBulan ?? 0) hr) · Pro-rate YTD \(stats.prorateYTD ?? 0) hr"
                                    : "Batas gabungan bln ini: maks \(stats.batasBulanan ?? 0) hr · terpakai \(stats.terpakaiBulanan ?? 0) hr · sisa \(stats.sisaHakBulan ?? 0) hr"
                            )
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(DS.inkSecondary)
                            Spacer(minLength: 0)
                        }
                    }

                    HStack(spacing: 6) {
                        Image(systemName: "clock.badge.exclamationmark")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(DS.cerulean)
                        Text(
                            (stats.free300Aktif ?? false)
                                ? "Absensi: \(stats.potongAbsensi ?? 0) hr (\(stats.potongTelat ?? 0) telat, \(stats.potongLupa ?? 0) lupa msk) · Free 300m sisa \(stats.free300Sisa ?? 0)m"
                                : "Absensi: \(stats.potongAbsensi ?? 0) hr (\(stats.potongTelat ?? 0) telat, \(stats.potongLupa ?? 0) lupa msk) · Sisa telat \(stats.sisaMenitCarry ?? 0)/480 mnt"
                        )
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(DS.inkSecondary)
                        Spacer(minLength: 0)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(DS.ceruleanTint.opacity(0.65))
                )
            }
        }
        .loewixCard(padding: 16)
    }

    private func quotaStat(value: String, label: String, accent: Color) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(accent)
                .monospacedDigit()
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(DS.inkSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func leaveRow(_ item: LeaveItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.jenisLabel)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(DS.ink)
                    Text("\(item.tglMulaiID) – \(item.tglSelesaiID)  ·  \(item.durasiHari) hari")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(DS.cerulean)
                }
                Spacer(minLength: 6)
                WorkflowStatusBadge(status: item.verif)
            }

            if !item.keterangan.isEmpty {
                Text(item.keterangan)
                    .font(.system(size: 13))
                    .foregroundStyle(DS.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Text(item.potongGaji ? "Potong kuota / gaji" : "Tidak potong gaji")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(item.potongGaji ? DS.warning : DS.emerald)
                Spacer()
                Text(item.createdAtLabel)
                    .font(.system(size: 11))
                    .foregroundStyle(DS.inkTertiary)
            }
        }
        .loewixCard(padding: 14)
    }

    private func loadLeaves() async {
        guard let token = authStore.token else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            leavesData = try await APIClient.shared.fetchLeaves(token: token, year: selectedYear)
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
            noticeTone = .error
            noticeText = error.localizedDescription
        }
    }
}

private struct CreateLeaveSheet: View {
    @EnvironmentObject private var authStore: AuthStore
    @Environment(\.dismiss) private var dismiss

    var onSuccess: (String) -> Void

    @State private var jenis = "cuti"
    @State private var tglMulai = Date()
    @State private var tglSelesai = Date()
    @State private var keterangan = ""
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var buktiImage: UIImage?
    @State private var isSubmitting = false
    @State private var errorMessage: String?

    private let jenisOptions: [(code: String, label: String)] = [
        ("cuti", "Cuti Tahunan"),
        ("izin", "Izin"),
        ("sakit", "Sakit (dengan surat)"),
        ("cuti_khusus", "Cuti Khusus")
    ]

    private static let ymdFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = TimeZone(identifier: "Asia/Jakarta")
        return f
    }()

    var body: some View {
        NavigationStack {
            Form {
                if let errorMessage {
                    Section {
                        InlineNotice(text: errorMessage, tone: .error)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                }

                Section {
                    InlineNotice(
                        text: "Mulai 2027 batas gabungan per bulan (cuti + telat 480m + lupa masuk): Bln 1 maks 3 hr, Bln 2 maks 4 hr, Bln 3 maks 5 hr, Bln 4–12 maks 6 hr/bln. Kelebihan dikenakan pro-rate Gaji Pokok / 25.",
                        tone: .info
                    )
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }

                Section("Detail Pengajuan") {
                    Picker("Jenis", selection: $jenis) {
                        ForEach(jenisOptions, id: \.code) { opt in
                            Text(opt.label).tag(opt.code)
                        }
                    }

                    DatePicker("Tanggal Mulai", selection: $tglMulai, displayedComponents: .date)
                    DatePicker("Tanggal Selesai", selection: $tglSelesai, in: tglMulai..., displayedComponents: .date)
                }

                Section("Keterangan") {
                    TextField("Alasan cuti / izin", text: $keterangan, axis: .vertical)
                        .lineLimit(3...6)
                }

                Section("Lampiran Bukti (Opsional)") {
                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        HStack {
                            Image(systemName: "photo.on.rectangle.angled")
                                .foregroundStyle(DS.cerulean)
                            Text(buktiImage == nil ? "Pilih Foto Surat / Bukti" : "Ganti Foto Bukti")
                                .foregroundStyle(DS.ink)
                        }
                    }

                    if let buktiImage {
                        Image(uiImage: buktiImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 170)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
            .navigationTitle("Ajukan Cuti / Izin")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task { await submit() }
                    } label: {
                        if isSubmitting {
                            ProgressView()
                        } else {
                            Text("Kirim").bold()
                        }
                    }
                    .disabled(isSubmitting || keterangan.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onChange(of: selectedPhotoItem) { newItem in
                Task {
                    if let data = try? await newItem?.loadTransferable(type: Data.self),
                       let img = UIImage(data: data) {
                        buktiImage = img.resizedForAttendance(maxDimension: 1280)
                    }
                }
            }
        }
    }

    private func submit() async {
        guard let token = authStore.token else { return }
        isSubmitting = true
        defer { isSubmitting = false }
        errorMessage = nil
        do {
            let msg = try await APIClient.shared.createLeave(
                token: token,
                tglMulai: Self.ymdFormatter.string(from: tglMulai),
                tglSelesai: Self.ymdFormatter.string(from: tglSelesai),
                jenis: jenis,
                keterangan: keterangan.trimmingCharacters(in: .whitespacesAndNewlines),
                buktiImageData: buktiImage?.jpegData(compressionQuality: 0.78)
            )
            Haptics.success()
            onSuccess(msg)
            dismiss()
        } catch {
            Haptics.error()
            authStore.handleUnauthorizedIfNeeded(error)
            errorMessage = error.localizedDescription
        }
    }
}
