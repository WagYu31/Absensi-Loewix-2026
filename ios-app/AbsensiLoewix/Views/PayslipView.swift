import SwiftUI

struct PayslipView: View {
    @EnvironmentObject private var authStore: AuthStore

    @State private var selectedMonth: Int = Calendar.current.component(.month, from: Date())
    @State private var selectedYear: Int = Calendar.current.component(.year, from: Date())
    @State private var slip: PayslipData?
    @State private var isLoading = false
    @State private var errorMessage: String?

    private let monthNames = [
        "Januari", "Februari", "Maret", "April", "Mei", "Juni",
        "Juli", "Agustus", "September", "Oktober", "November", "Desember"
    ]

    private var availableYears: [Int] {
        let current = Calendar.current.component(.year, from: Date())
        return Array((current - 4)...current).reversed()
    }

    var body: some View {
        ZStack {
            AtmosphericBackground(tint: DS.emerald)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    filterPillBar

                    if let slip {
                        statementHeroCard(slip)
                        ledgerCard(
                            title: "Pendapatan",
                            icon: "arrow.down.left.circle.fill",
                            tint: DS.emerald,
                            items: slip.pendapatan,
                            subtotalLabel: "Total Pendapatan",
                            subtotalValue: slip.subtotalPendapatanFormatted,
                            isDeduction: false
                        )
                        ledgerCard(
                            title: "Potongan",
                            icon: "arrow.up.right.circle.fill",
                            tint: DS.coral,
                            items: slip.potongan,
                            subtotalLabel: "Total Potongan",
                            subtotalValue: slip.subtotalPotonganFormatted,
                            isDeduction: true
                        )

                        if slip.infoCuti.hariKenaDenda > 0 {
                            leavePenaltyNotice(slip.infoCuti)
                        }

                        bankTransferCard(slip)
                    } else if isLoading {
                        ProgressView("Memuat slip gaji...")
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
        .navigationTitle("Slip Gaji")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let slip {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: buildShareSummary(slip)) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.subheadline.weight(.semibold))
                    }
                }
            }
        }
        .refreshable {
            Haptics.light()
            await loadSlip()
        }
        .task {
            if slip == nil {
                await loadSlip()
            }
        }
        .onChange(of: selectedMonth) { _ in
            Task { await loadSlip() }
        }
        .onChange(of: selectedYear) { _ in
            Task { await loadSlip() }
        }
    }

    private var filterPillBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "calendar")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(DS.emerald)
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

    private func statementHeroCard(_ slip: PayslipData) -> some View {
        ZStack(alignment: .topTrailing) {
            Circle()
                .fill(DS.mintGlow.opacity(0.18))
                .frame(width: 180, height: 180)
                .blur(radius: 40)
                .offset(x: 40, y: -50)

            VStack(alignment: .leading, spacing: 15) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("GRAVITTI TECHNOLOGY")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(1.0)
                            .foregroundStyle(DS.mintGlow)
                        Text("Slip Gaji \(slip.periodeLabel)")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    Text("NIK \(slip.nik)")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.12), in: Capsule())
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("TOTAL GAJI BERSIH")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.9)
                        .foregroundStyle(.white.opacity(0.65))
                    Text(slip.gajiBersihFormatted)
                        .font(.system(size: 34, weight: .heavy, design: .rounded).monospacedDigit())
                        .tracking(-0.6)
                        .foregroundStyle(.white)
                }

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("KARYAWAN")
                            .font(.system(size: 9.5, weight: .bold))
                            .tracking(0.7)
                            .foregroundStyle(.white.opacity(0.58))
                        Text(slip.nama)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("TANGGAL BAYAR")
                            .font(.system(size: 9.5, weight: .bold))
                            .tracking(0.7)
                            .foregroundStyle(.white.opacity(0.58))
                        Text(slip.tanggalBayar)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .padding(20)
        }
        .background(
            RoundedRectangle(cornerRadius: DS.radiusHero, style: .continuous)
                .fill(DS.walletEmeraldGradient)
        )
        .clipShape(RoundedRectangle(cornerRadius: DS.radiusHero, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusHero, style: .continuous)
                .strokeBorder(DS.specularRim, lineWidth: 1)
        )
        .shadow(color: Color(hex: 0x05281F, alpha: 0.34), radius: 20, y: 10)
    }

    private func ledgerCard(
        title: String,
        icon: String,
        tint: Color,
        items: [PayslipLineItem],
        subtotalLabel: String,
        subtotalValue: String,
        isDeduction: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                IconSquircle(systemName: icon, tint: tint, size: 34)
                Text(title)
                    .font(.system(.headline, design: .rounded).weight(.bold))
                Spacer()
            }

            if items.isEmpty {
                Text(isDeduction ? "Tidak ada potongan pada periode ini." : "Belum ada rincian.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 4)
            } else {
                VStack(spacing: 10) {
                    ForEach(items) { item in
                        HStack {
                            Text(item.deskripsi)
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                            Spacer()
                            Text((isDeduction ? "- " : "") + item.jumlahFormatted)
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(isDeduction ? DS.coral : .primary)
                        }
                    }
                }
            }

            Divider().overlay(DS.hairlineStrong)

            HStack {
                Text(subtotalLabel)
                    .font(.subheadline.weight(.bold))
                Spacer()
                Text(subtotalValue)
                    .font(.system(.subheadline, design: .rounded).weight(.heavy).monospacedDigit())
                    .foregroundStyle(tint)
            }
        }
        .bentoCard(padding: 18)
    }

    private func leavePenaltyNotice(_ info: PayslipLeaveMeta) -> some View {
        HStack(alignment: .top, spacing: 12) {
            IconSquircle(systemName: "info.circle.fill", tint: DS.amber, size: 36)
            VStack(alignment: .leading, spacing: 4) {
                Text("Rincian Denda Cuti")
                    .font(.subheadline.weight(.bold))
                Text("Jatah cuti tahunan \(info.jatah) hari, terpakai YTD \(info.terpakaiYTD) hari (cuti bulan lalu \(info.terpakaiBulanLalu) hari → \(info.hariKenaDenda) hari melebihi jatah). Rumus: (Gaji Pokok + Tunjangan) ÷ 26 × \(info.hariKenaDenda) hari.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
            }
        }
        .bentoCard(padding: 15, radius: 18)
    }

    private func bankTransferCard(_ slip: PayslipData) -> some View {
        HStack(spacing: 12) {
            IconSquircle(systemName: "building.columns.fill", tint: DS.cobalt, size: 42)
            VStack(alignment: .leading, spacing: 3) {
                Text("REKENING TRANSFER")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                Text("\(slip.namaBank.isEmpty ? "-" : slip.namaBank) · \(slip.nomorRekening.isEmpty ? "-" : slip.nomorRekening)")
                    .font(.subheadline.weight(.bold).monospacedDigit())
            }
            Spacer()
        }
        .bentoCard(padding: 15, radius: 18)
    }

    private func buildShareSummary(_ slip: PayslipData) -> String {
        var lines = [
            "Slip Gaji Gravitti Technology — \(slip.periodeLabel)",
            "Nama: \(slip.nama) (NIK \(slip.nik))",
            "Jabatan: \(slip.jabatan)",
            "",
            "PENDAPATAN:"
        ]
        for p in slip.pendapatan {
            lines.append("- \(p.deskripsi): \(p.jumlahFormatted)")
        }
        lines.append("Subtotal Pendapatan: \(slip.subtotalPendapatanFormatted)")
        lines.append("")
        lines.append("POTONGAN:")
        if slip.potongan.isEmpty {
            lines.append("- Tidak ada potongan")
        } else {
            for pt in slip.potongan {
                lines.append("- \(pt.deskripsi): \(pt.jumlahFormatted)")
            }
        }
        lines.append("Subtotal Potongan: \(slip.subtotalPotonganFormatted)")
        lines.append("")
        lines.append("TOTAL GAJI BERSIH: \(slip.gajiBersihFormatted)")
        lines.append("Tanggal Bayar: \(slip.tanggalBayar)")
        return lines.joined(separator: "\n")
    }

    private func loadSlip() async {
        guard let token = authStore.token else { return }
        isLoading = true
        errorMessage = nil
        do {
            slip = try await APIClient.shared.fetchPayslip(token: token, month: selectedMonth, year: selectedYear)
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
