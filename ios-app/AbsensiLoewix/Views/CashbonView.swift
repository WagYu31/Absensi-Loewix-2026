import SwiftUI

struct CashbonView: View {
    @EnvironmentObject private var authStore: AuthStore

    @State private var data: CashbonData?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showCreateSheet = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let data {
                    summaryCard(data)

                    if data.items.isEmpty {
                        emptyState
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Riwayat Cashbon")
                                .font(.headline)
                                .padding(.horizontal, 4)

                            LazyVStack(spacing: 12) {
                                ForEach(data.items) { item in
                                    cashbonCard(item)
                                }
                            }
                        }
                    }
                } else if isLoading {
                    ProgressView("Memuat data cashbon...")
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
        .navigationTitle("Cashbon")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showCreateSheet = true
                } label: {
                    Label("Ajukan", systemImage: "plus.circle.fill")
                }
                .disabled(data?.hasActiveRequest ?? false)
            }
        }
        .refreshable {
            await loadCashbon()
        }
        .task {
            if data == nil {
                await loadCashbon()
            }
        }
        .sheet(isPresented: $showCreateSheet) {
            CreateCashbonSheet(maxLimit: Int(data?.maxLimit ?? 5_000_000)) {
                Task { await loadCashbon() }
            }
        }
    }

    private func summaryCard(_ data: CashbonData) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("PLAFON MAKSIMAL")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                    Text(data.maxLimitFormatted)
                        .font(.title2.weight(.heavy).monospacedDigit())
                }
                Spacer()
                Button {
                    showCreateSheet = true
                } label: {
                    Label("Ajukan", systemImage: "plus")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .clipShape(Capsule())
                .disabled(data.hasActiveRequest)
            }

            if data.hasActiveRequest {
                Label("Anda masih memiliki pengajuan cashbon yang sedang diproses atau belum lunas.", systemImage: "info.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            } else {
                Label("Fasilitas pinjaman tanpa bunga dengan potongan gaji bulanan (1–12 bulan).", systemImage: "checkmark.shield.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func cashbonCard(_ item: CashbonItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(item.jumlahFormatted)
                    .font(.headline.weight(.bold).monospacedDigit())
                Spacer()
                WorkflowStatusBadge(status: item.status)
            }

            HStack(spacing: 12) {
                Label("\(item.cicil) bulan", systemImage: "calendar")
                Label("\(item.cicilanPerBulanFormatted)/bln", systemImage: "banknote")
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)

            Text(item.keterangan)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(3)

            Text("Tanggal pengajuan: \(item.tanggalID)")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "banknote")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text("Belum Ada Riwayat Cashbon")
                .font(.headline)
            Text("Anda belum pernah mengajukan cashbon. Ketuk Ajukan di atas bila membutuhkan.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 40)
    }

    private func loadCashbon() async {
        guard let token = authStore.token else { return }
        isLoading = data == nil
        errorMessage = nil
        do {
            data = try await APIClient.shared.fetchCashbon(token: token)
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}

private struct CreateCashbonSheet: View {
    @EnvironmentObject private var authStore: AuthStore
    @Environment(\.dismiss) private var dismiss

    let maxLimit: Int
    let onSuccess: () -> Void

    @State private var jumlahText = "500000"
    @State private var cicil = 3
    @State private var keterangan = ""
    @State private var agreedSnK = false
    @State private var isSubmitting = false
    @State private var errorMessage: String?

    private var parsedAmount: Int {
        Int(jumlahText.filter(\.isNumber)) ?? 0
    }

    private var monthlyInstallment: Double {
        guard parsedAmount > 0, cicil > 0 else { return 0 }
        return Double(parsedAmount) / Double(cicil)
    }

    private let quickAmounts = [500_000, 1_000_000, 2_000_000, 3_000_000]

    var body: some View {
        NavigationStack {
            Form {
                Section("Nominal Pinjaman") {
                    TextField("Contoh: 1000000", text: $jumlahText)
                        .keyboardType(.numberPad)
                        .font(.title3.weight(.bold).monospacedDigit())

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(quickAmounts.filter { $0 <= max(maxLimit, 500_000) }, id: \.self) { amt in
                                Button(RupiahFormatter.string(from: Double(amt))) {
                                    jumlahText = String(amt)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    Picker("Rencana Cicilan", selection: $cicil) {
                        ForEach(1...12, id: \.self) { m in
                            Text("\(m) Bulan").tag(m)
                        }
                    }

                    if parsedAmount >= 50_000 {
                        HStack {
                            Text("Estimasi Potongan / Bulan")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(RupiahFormatter.string(from: monthlyInstallment))
                                .font(.subheadline.weight(.bold).monospacedDigit())
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                }

                Section("Alasan Pengajuan") {
                    TextField("Jelaskan keperluan pengajuan cashbon...", text: $keterangan, axis: .vertical)
                        .lineLimit(3...6)
                }

                Section {
                    Toggle("Saya menyetujui Syarat & Ketentuan Cashbon (potong gaji bulanan, tanpa bunga)", isOn: $agreedSnK)
                        .font(.footnote)
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Ajukan Cashbon")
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
                    .disabled(isSubmitting || parsedAmount < 50_000 || !agreedSnK || keterangan.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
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
            _ = try await APIClient.shared.createCashbon(
                token: token,
                jumlah: parsedAmount,
                cicil: cicil,
                keterangan: keterangan.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            onSuccess()
            dismiss()
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
            errorMessage = error.localizedDescription
        }
    }
}
