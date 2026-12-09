import SwiftUI

struct CashbonView: View {
    @EnvironmentObject private var authStore: AuthStore

    @State private var cashbonData: CashbonData?
    @State private var isLoading = false
    @State private var noticeText: String?
    @State private var noticeTone: InlineNotice.Tone = .info
    @State private var showCreateSheet = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                if let noticeText {
                    InlineNotice(text: noticeText, tone: noticeTone)
                }

                if let data = cashbonData {
                    limitCard(data)

                    if data.eligibleTenure && !data.hasActiveRequest {
                        Button {
                            Haptics.light()
                            showCreateSheet = true
                        } label: {
                            Label("Ajukan Cashbon", systemImage: "plus.circle.fill")
                        }
                        .buttonStyle(LoewixPrimaryButtonStyle(tone: .emerald))
                    } else if !data.eligibleTenure {
                        InlineNotice(text: "Pengajuan cashbon tersedia setelah memenuhi masa kerja minimum.", tone: .warning)
                    } else if data.hasActiveRequest {
                        InlineNotice(text: "Anda masih memiliki pengajuan cashbon yang aktif / menunggu persetujuan.", tone: .info)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        LoewixSectionHeader(title: "Riwayat Cashbon", dotColor: DS.emerald, trailingText: "\(data.items.count) data")

                        if data.items.isEmpty {
                            EmptyStateView(
                                icon: "banknote",
                                title: "Belum Ada Riwayat",
                                message: "Anda belum pernah mengajukan cashbon.",
                                tint: DS.emerald
                            )
                        } else {
                            VStack(spacing: 10) {
                                ForEach(data.items) { item in
                                    cashbonRow(item)
                                }
                            }
                        }
                    }
                } else if isLoading {
                    RoundedRectangle(cornerRadius: DS.radiusXL).fill(DS.surfaceMuted).frame(height: 145)
                        .redacted(reason: .placeholder)
                }
            }
            .padding(.horizontal, DS.pagePadding)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .background(DS.canvas.ignoresSafeArea())
        .navigationTitle("Cashbon")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await loadCashbon() }
        .task { await loadCashbon() }
        .sheet(isPresented: $showCreateSheet) {
            CreateCashbonSheet(maxLimit: cashbonData?.maxLimit ?? 0) { msg in
                noticeTone = .success
                noticeText = msg
                Task { await loadCashbon() }
            }
            .environmentObject(authStore)
        }
    }

    private func limitCard(_ data: CashbonData) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("BATAS PENGAJUAN")
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(1.1)
                    .foregroundStyle(DS.champagne)
                Spacer()
                Text(data.eligibleTenure ? "Memenuhi Syarat" : "Belum Eligible")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(data.eligibleTenure ? Color(hex: 0x8CF0CA) : DS.champagne)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3.5)
                    .background(Capsule().fill(Color.white.opacity(0.11)))
            }

            Text(data.maxLimitFormatted)
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .monospacedDigit()

            Text("Cicilan dipotong otomatis melalui slip gaji bulanan.")
                .font(.system(size: 12))
                .foregroundStyle(Color.white.opacity(0.68))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ZStack {
                LinearGradient(colors: [DS.emeraldCardTop, DS.emeraldCardBottom], startPoint: .topLeading, endPoint: .bottomTrailing)
                OpticalRingsPattern(color: DS.champagne, lineOpacity: 0.14, centerOffset: UnitPoint(x: 0.90, y: 0.20))
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: DS.radiusXL, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusXL, style: .continuous)
                .strokeBorder(DS.champagne.opacity(0.24), lineWidth: 0.9)
        )
    }

    private func cashbonRow(_ item: CashbonItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.jumlahFormatted)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(DS.ink)
                        .monospacedDigit()
                    Text("\(item.cicil)x cicilan · \(item.cicilanPerBulanFormatted)/bln")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(DS.emerald)
                }
                Spacer()
                WorkflowStatusBadge(status: item.status)
            }

            if !item.keterangan.isEmpty {
                Text(item.keterangan)
                    .font(.system(size: 13))
                    .foregroundStyle(DS.inkSecondary)
            }

            Text("Tanggal pengajuan: \(item.tanggalID)")
                .font(.system(size: 11.5))
                .foregroundStyle(DS.inkTertiary)
        }
        .loewixCard(padding: 14)
    }

    private func loadCashbon() async {
        guard let token = authStore.token else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            cashbonData = try await APIClient.shared.fetchCashbon(token: token)
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
            noticeTone = .error
            noticeText = error.localizedDescription
        }
    }
}

private struct CreateCashbonSheet: View {
    @EnvironmentObject private var authStore: AuthStore
    @Environment(\.dismiss) private var dismiss

    let maxLimit: Double
    var onSuccess: (String) -> Void

    @State private var amountText = ""
    @State private var cicil = 1
    @State private var keterangan = ""
    @State private var isSubmitting = false
    @State private var errorMessage: String?

    private var parsedAmount: Int {
        Int(amountText.filter(\.isNumber)) ?? 0
    }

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

                Section("Nominal & Cicilan") {
                    TextField("Jumlah (Rp)", text: $amountText)
                        .keyboardType(.numberPad)

                    Picker("Tenor Cicilan", selection: $cicil) {
                        ForEach(1...6, id: \.self) { n in
                            Text("\(n) Bulan").tag(n)
                        }
                    }

                    if parsedAmount > 0 {
                        HStack {
                            Text("Estimasi Cicilan / Bln")
                                .foregroundStyle(DS.inkSecondary)
                            Spacer()
                            Text(FormatHelper.rupiah(Double(parsedAmount) / Double(cicil)))
                                .bold()
                                .foregroundStyle(DS.emerald)
                        }
                    }
                }

                Section("Keperluan") {
                    TextField("Tulis keperluan cashbon", text: $keterangan, axis: .vertical)
                        .lineLimit(2...5)
                }
            }
            .navigationTitle("Ajukan Cashbon")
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
                    .disabled(isSubmitting || parsedAmount <= 0 || keterangan.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func submit() async {
        guard let token = authStore.token else { return }
        if maxLimit > 0 && Double(parsedAmount) > maxLimit {
            errorMessage = "Nominal melebihi batas maksimum (\(FormatHelper.rupiah(maxLimit)))."
            return
        }
        isSubmitting = true
        defer { isSubmitting = false }
        errorMessage = nil
        do {
            let msg = try await APIClient.shared.createCashbon(
                token: token,
                jumlah: parsedAmount,
                cicil: cicil,
                keterangan: keterangan.trimmingCharacters(in: .whitespacesAndNewlines)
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
