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

    private var currentYear: Int { Calendar.current.component(.year, from: Date()) }
    private var currentMonth: Int { Calendar.current.component(.month, from: Date()) }
    private var availableYears: [Int] { Array((currentYear - 4)...currentYear).reversed() }
    private var canStepForward: Bool {
        selectedYear < currentYear || (selectedYear == currentYear && selectedMonth < currentMonth)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                monthStepper

                if let slip {
                    statementHeaderCard(slip)
                    ledgerSection(
                        title: "Pendapatan",
                        items: slip.pendapatan,
                        subtotalLabel: "Total Pendapatan",
                        subtotalValue: slip.subtotalPendapatanFormatted,
                        isDeduction: false
                    )
                    ledgerSection(
                        title: "Potongan",
                        items: slip.potongan,
                        subtotalLabel: "Total Potongan",
                        subtotalValue: slip.subtotalPotonganFormatted,
                        isDeduction: true
                    )

                    if slip.infoCuti.hariKenaDenda > 0 {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Rincian Denda Cuti")
                                .font(.footnote.weight(.semibold))
                            Text("Jatah tahunan \(slip.infoCuti.jatah) hari, terpakai YTD \(slip.infoCuti.terpakaiYTD) hari (\(slip.infoCuti.hariKenaDenda) hari melebihi jatah). Rumus: (Gaji Pokok + Tunjangan) ÷ 26 × \(slip.infoCuti.hariKenaDenda) hari.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cleanCard(padding: 15)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        CleanSectionHeader(title: "Rekening Transfer")
                        HStack {
                            Text(slip.namaBank.isEmpty ? "-" : slip.namaBank)
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Text(slip.nomorRekening.isEmpty ? "-" : slip.nomorRekening)
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        .cleanCard(padding: 15)
                    }
                } else if isLoading {
                    ProgressView().controlSize(.large).padding(.top, 96)
                } else if let errorMessage {
                    Text(errorMessage)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.top, 48)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .background(DS.canvas.ignoresSafeArea())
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
            Haptics.light()
            await loadSlip()
        }
        .task {
            if slip == nil { await loadSlip() }
        }
        .onChange(of: selectedMonth) { _ in Task { await loadSlip() } }
        .onChange(of: selectedYear) { _ in Task { await loadSlip() } }
    }

    private var monthStepper: some View {
        HStack {
            Button {
                Haptics.light()
                stepMonth(by: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 36, height: 36)
            }

            Spacer()

            Menu {
                Section("Bulan") {
                    ForEach(1...12, id: \.self) { m in
                        Button(monthNames[m - 1]) { selectedMonth = m }
                    }
                }
                Section("Tahun") {
                    ForEach(availableYears, id: \.self) { y in
                        Button(String(y)) { selectedYear = y }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Text("\(monthNames[selectedMonth - 1]) \(String(selectedYear))")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.primary)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Button {
                Haptics.light()
                stepMonth(by: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(canStepForward ? .primary : .quaternary)
                    .frame(width: 36, height: 36)
            }
            .disabled(!canStepForward)
        }
        .cleanCard(padding: 4, radius: 14)
    }

    private func statementHeaderCard(_ slip: PayslipData) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Total Gaji Bersih")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("NIK \(slip.nik)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            Text(slip.gajiBersihFormatted)
                .font(.system(size: 34, weight: .bold).monospacedDigit())
                .tracking(-0.8)

            Divider().overlay(DS.hairline)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Karyawan")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(slip.nama)
                        .font(.subheadline.weight(.medium))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Tanggal Bayar")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(slip.tanggalBayar)
                        .font(.subheadline.weight(.medium))
                }
            }
        }
        .cleanCard(padding: 18)
    }

    private func ledgerSection(
        title: String,
        items: [PayslipLineItem],
        subtotalLabel: String,
        subtotalValue: String,
        isDeduction: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            CleanSectionHeader(title: title)

            VStack(spacing: 0) {
                if items.isEmpty {
                    Text(isDeduction ? "Tidak ada potongan" : "Belum ada rincian")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(15)
                } else {
                    ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                        HStack {
                            Text(item.deskripsi)
                                .font(.subheadline)
                            Spacer()
                            Text((isDeduction ? "- " : "") + item.jumlahFormatted)
                                .font(.subheadline.weight(.medium).monospacedDigit())
                                .foregroundStyle(isDeduction ? DS.danger : .primary)
                        }
                        .padding(.horizontal, 15)
                        .padding(.vertical, 12)

                        if idx < items.count - 1 {
                            Divider().overlay(DS.hairline).padding(.leading, 15)
                        }
                    }
                }

                Divider().overlay(DS.hairlineStrong)

                HStack {
                    Text(subtotalLabel)
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(subtotalValue)
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(isDeduction ? DS.danger : DS.positive)
                }
                .padding(.horizontal, 15)
                .padding(.vertical, 13)
            }
            .cleanCard(padding: 0)
        }
    }

    private func stepMonth(by delta: Int) {
        var m = selectedMonth + delta
        var y = selectedYear
        if m < 1 { m = 12; y -= 1 }
        else if m > 12 { m = 1; y += 1 }
        if y < currentYear - 4 { return }
        if y > currentYear || (y == currentYear && m > currentMonth) { return }
        selectedMonth = m
        selectedYear = y
    }

    private func buildShareSummary(_ slip: PayslipData) -> String {
        var lines = [
            "Slip Gaji Gravitti Technology — \(slip.periodeLabel)",
            "Nama: \(slip.nama) (NIK \(slip.nik))",
            "",
            "PENDAPATAN:"
        ]
        for p in slip.pendapatan { lines.append("- \(p.deskripsi): \(p.jumlahFormatted)") }
        lines.append("Subtotal Pendapatan: \(slip.subtotalPendapatanFormatted)")
        lines.append("")
        lines.append("POTONGAN:")
        if slip.potongan.isEmpty { lines.append("- Tidak ada potongan") }
        else { for pt in slip.potongan { lines.append("- \(pt.deskripsi): \(pt.jumlahFormatted)") } }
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
