import SwiftUI

struct CashbonView: View {
    @EnvironmentObject private var authStore: AuthStore

    @State private var data: CashbonData?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showCreateSheet = false

    var body: some View {
        ZStack {
            AtmosphericBackground(tint: DS.amber)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    if let data {
                        plafonHeroCard(data)

                        if data.items.isEmpty {
                            emptyState
                        } else {
                            VStack(alignment: .leading, spacing: 11) {
                                SectionEyebrow(title: "Riwayat Cashbon", trailing: "\(data.items.count) pengajuan")

                                LazyVStack(spacing: 12) {
                                    ForEach(data.items) { item in
                                        cashbonCard(item)
                                    }
                                }
                            }
                        }
                    } else if isLoading {
                        ProgressView("Memuat data cashbon...")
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
        .navigationTitle("Cashbon")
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
                .disabled(data?.hasActiveRequest ?? false)
            }
        }
        .refreshable {
            Haptics.light()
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

    private func plafonHeroCard(_ data: CashbonData) -> some View {
        ZStack(alignment: .topTrailing) {
            Circle()
                .fill(DS.amber.opacity(0.24))
                .frame(width: 180, height: 180)
                .blur(radius: 42)
                .offset(x: 45, y: -45)

            VStack(alignment: .leading, spacing: 15) {
                HStack {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(Color(hex: 0xFCD34D))
                        Text("FASILITAS 0% BUNGA")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.9)
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.10), in: Capsule())

                    Spacer()

                    Text("1–12 Bulan")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white.opacity(0.75))
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("PLAFON MAKSIMAL")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.9)
                        .foregroundStyle(.white.opacity(0.62))
                    Text(data.maxLimitFormatted)
                        .font(.system(size: 32, weight: .heavy, design: .rounded).monospacedDigit())
                        .tracking(-0.5)
                        .foregroundStyle(.white)
                }

                if data.hasActiveRequest {
                    HStack(spacing: 8) {
                        Image(systemName: "hourglass")
                            .foregroundStyle(Color(hex: 0xFCD34D))
                        Text("Anda masih memiliki pengajuan cashbon yang sedang diproses atau belum lunas.")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.86))
                    }
                    .padding(12)
                    .background(Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                } else {
                    Button {
                        Haptics.medium()
                        showCreateSheet = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "plus")
                                .font(.caption.weight(.bold))
                            Text("Ajukan Cashbon Baru")
                                .font(.subheadline.weight(.bold))
                        }
                        .foregroundStyle(Color(hex: 0x261408))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
            }
            .padding(20)
        }
        .background(
            RoundedRectangle(cornerRadius: DS.radiusHero, style: .continuous)
                .fill(DS.titaniumAmberGradient)
        )
        .clipShape(RoundedRectangle(cornerRadius: DS.radiusHero, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusHero, style: .continuous)
                .strokeBorder(DS.specularRim, lineWidth: 1)
        )
        .shadow(color: Color(hex: 0x261408, alpha: 0.34), radius: 20, y: 10)
    }

    private func cashbonCard(_ item: CashbonItem) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                HStack(spacing: 10) {
                    IconSquircle(systemName: "banknote.fill", tint: DS.amber, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.jumlahFormatted)
                            .font(.system(.headline, design: .rounded).weight(.heavy).monospacedDigit())
                        Text("\(item.cicil)x cicilan · \(item.cicilanPerBulanFormatted)/bln")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                WorkflowStatusBadge(status: item.status)
            }

            Text(item.keterangan)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineSpacing(2)
                .lineLimit(3)

            Text("Diajukan \(item.tanggalID)")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .bentoCard(padding: 15, radius: 20)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            IconSquircle(systemName: "banknote", tint: DS.amber, size: 52)
            Text("Belum Ada Riwayat Cashbon")
                .font(.headline)
            Text("Belum ada pengajuan pinjaman dana. Ketuk Ajukan Cashbon Baru bila membutuhkan.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
        .bentoCard()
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
                                    Haptics.light()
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
                                .foregroundStyle(DS.cobalt)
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
                            .foregroundStyle(DS.coral)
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
                        Haptics.medium()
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
