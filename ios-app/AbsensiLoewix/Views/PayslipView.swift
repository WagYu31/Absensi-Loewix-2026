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
        ScrollView {
            VStack(spacing: 16) {
                filterBar

                if let slip {
                    heroCard(slip)
                    sectionCard(
                        title: "Pendapatan",
                        icon: "arrow.down.circle.fill",
                        tint: .green,
                        items: slip.pendapatan,
                        subtotalLabel: "Total Pendapatan",
                        subtotalValue: slip.subtotalPendapatanFormatted,
                        isDeduction: false
                    )
                    sectionCard(
                        title: "Potongan",
                        icon: "arrow.up.circle.fill",
                        tint: .red,
                        items: slip.potongan,
                        subtotalLabel: "Total Potongan",
                        subtotalValue: slip.subtotalPotonganFormatted,
                        isDeduction: true
                    )

                    if slip.infoCuti.hariKenaDenda > 0 {
                        leavePenaltyNotice(slip.infoCuti)
                    }

                    bankInfoCard(slip)
                } else if isLoading {
                    ProgressView("Memuat slip gaji...")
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
        .navigationTitle("Slip Gaji")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let slip {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: buildShareSummary(slip)) {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
            }
        }
        .refreshable {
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

    private func heroCard(_ slip: PayslipData) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("GRAVITTI TECHNOLOGY")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white.opacity(0.75))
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
                    .background(Color.white.opacity(0.16), in: Capsule())
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("TOTAL GAJI BERSIH (TAKE HOME PAY)")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white.opacity(0.7))
                Text(slip.gajiBersihFormatted)
                    .font(.system(size: 32, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
            }

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("KARYAWAN")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.65))
                    Text(slip.nama)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("TANGGAL BAYAR")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.65))
                    Text(slip.tanggalBayar)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                }
            }
            .padding(12)
            .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .padding(18)
        .background(
            LinearGradient(
                colors: [Color(red: 0.016, green: 0.251, blue: 0.165), Color(red: 0.024, green: 0.173, blue: 0.129)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
    }

    private func sectionCard(
        title: String,
        icon: String,
        tint: Color,
        items: [PayslipLineItem],
        subtotalLabel: String,
        subtotalValue: String,
        isDeduction: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: icon)
                .font(.headline)
                .foregroundStyle(tint)

            if items.isEmpty {
                Text(isDeduction ? "Tidak ada potongan pada periode ini." : "Belum ada rincian.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            } else {
                ForEach(items) { item in
                    HStack {
                        Text(item.deskripsi)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                        Spacer()
                        Text((isDeduction ? "- " : "") + item.jumlahFormatted)
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(isDeduction ? .red : .primary)
                    }
                }
            }

            Divider()

            HStack {
                Text(subtotalLabel)
                    .font(.subheadline.weight(.bold))
                Spacer()
                Text(subtotalValue)
                    .font(.subheadline.weight(.heavy).monospacedDigit())
                    .foregroundStyle(tint)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func leavePenaltyNotice(_ info: PayslipLeaveMeta) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 3) {
                Text("Rincian Denda Cuti")
                    .font(.caption.weight(.bold))
                Text("Jatah cuti tahunan \(info.jatah) hari, terpakai YTD \(info.terpakaiYTD) hari (cuti bulan lalu \(info.terpakaiBulanLalu) hari → \(info.hariKenaDenda) hari melebihi jatah). Rumus: (Gaji Pokok + Tunjangan) ÷ 26 × \(info.hariKenaDenda) hari.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func bankInfoCard(_ slip: PayslipData) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Rekening Tujuan")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
            HStack {
                Image(systemName: "building.columns.fill")
                    .foregroundStyle(Color.accentColor)
                Text("\(slip.namaBank.isEmpty ? "-" : slip.namaBank) • \(slip.nomorRekening.isEmpty ? "-" : slip.nomorRekening)")
                    .font(.subheadline.weight(.semibold))
                Spacer()
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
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
