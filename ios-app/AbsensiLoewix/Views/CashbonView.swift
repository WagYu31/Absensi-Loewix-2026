import SwiftUI

struct CashbonView: View {
    @EnvironmentObject private var authStore: AuthStore

    @State private var data: CashbonData?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showCreateSheet = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                if let data {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Plafon Maksimal")
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("0% Bunga · 1–12 Bln")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Text(data.maxLimitFormatted)
                            .font(.system(size: 32, weight: .bold).monospacedDigit())
                            .tracking(-0.6)

                        if data.hasActiveRequest {
                            Divider().overlay(DS.hairline)
                            Text("Anda masih memiliki pengajuan cashbon yang sedang diproses atau belum lunas.")
                                .font(.caption)
                                .foregroundStyle(DS.warning)
                        }
                    }
                    .cleanCard(padding: 18)

                    Button {
                        Haptics.medium()
                        showCreateSheet = true
                    } label: {
                        Label("Ajukan Cashbon", systemImage: "plus")
                    }
                    .buttonStyle(SolidPrimaryButtonStyle(disabled: data.hasActiveRequest))
                    .disabled(data.hasActiveRequest)

                    if data.items.isEmpty {
                        VStack(spacing: 6) {
                            Text("Belum ada riwayat cashbon")
                                .font(.subheadline.weight(.semibold))
                            Text("Pengajuan pinjaman Anda akan tercatat di sini.")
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
                                    cashbonRow(item)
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
        .navigationTitle("Cashbon")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Haptics.light()
                    showCreateSheet = true
                } label: {
                    Image(systemName: "plus")
                }
                .disabled(data?.hasActiveRequest ?? false)
            }
        }
        .refreshable {
            Haptics.light()
            await loadCashbon()
        }
        .task {
            if data == nil { await loadCashbon() }
        }
        .sheet(isPresented: $showCreateSheet) {
            CreateCashbonSheet(maxLimit: Int(data?.maxLimit ?? 5_000_000)) {
                Task { await loadCashbon() }
            }
        }
    }

    private func cashbonRow(_ item: CashbonItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(item.jumlahFormatted)
                    .font(.subheadline.weight(.bold).monospacedDigit())
                Spacer()
                WorkflowStatusBadge(status: item.status)
            }
            Text("\(item.cicil)x cicilan (\(item.cicilanPerBulanFormatted)/bln) · \(item.tanggalID)")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(item.keterangan)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 13)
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

    private var parsedAmount: Int { Int(jumlahText.filter(\.isNumber)) ?? 0 }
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
                        .font(.title3.weight(.semibold).monospacedDigit())

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(quickAmounts.filter { $0 <= max(maxLimit, 500_000) }, id: \.self) { amt in
                                Button(RupiahFormatter.string(from: Double(amt))) {
                                    Haptics.light()
                                    jumlahText = String(amt)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        }
                    }

                    Picker("Rencana Cicilan", selection: $cicil) {
                        ForEach(1...12, id: \.self) { m in Text("\(m) Bulan").tag(m) }
                    }

                    if parsedAmount >= 50_000 {
                        HStack {
                            Text("Potongan / Bulan")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(RupiahFormatter.string(from: monthlyInstallment))
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                        }
                    }
                }
                Section("Alasan") {
                    TextField("Jelaskan keperluan cashbon...", text: $keterangan, axis: .vertical)
                        .lineLimit(3...6)
                }
                Section {
                    Toggle("Saya menyetujui Syarat & Ketentuan Cashbon (potong gaji bulanan, 0% bunga)", isOn: $agreedSnK)
                        .font(.footnote)
                }
                if let errorMessage {
                    Section { Text(errorMessage).font(.footnote).foregroundStyle(DS.danger) }
                }
            }
            .navigationTitle("Ajukan Cashbon")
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
