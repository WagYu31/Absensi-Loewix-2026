import SwiftUI

struct PayslipView: View {
    @EnvironmentObject private var authStore: AuthStore

    @State private var selectedMonth: Int
    @State private var selectedYear: Int
    @State private var slip: PayslipData?
    @State private var isLoading = false
    @State private var errorMessage: String?

    init() {
        let cal = Calendar.current
        let now = Date()
        _selectedMonth = State(initialValue: cal.component(.month, from: now))
        _selectedYear = State(initialValue: cal.component(.year, from: now))
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                monthStepper

                if let errorMessage {
                    InlineNotice(text: errorMessage, tone: .error)
                }

                if let slip {
                    emeraldHeroCard(slip)
                    breakdownCard(
                        title: "Pendapatan",
                        dotColor: DS.emerald,
                        items: slip.pendapatan,
                        totalLabel: "Total Pendapatan",
                        totalValue: slip.subtotalPendapatanFormatted,
                        valueColor: DS.emerald
                    )
                    breakdownCard(
                        title: "Potongan",
                        dotColor: DS.danger,
                        items: slip.potongan,
                        totalLabel: "Total Potongan",
                        totalValue: slip.subtotalPotonganFormatted,
                        valueColor: DS.danger,
                        emptyText: "Tidak ada potongan bulan ini."
                    )
                    leaveQuotaCard(slip.infoCuti)
                    bankCard(slip)
                } else if isLoading {
                    VStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: DS.radiusXL).fill(DS.surfaceMuted).frame(height: 150)
                        RoundedRectangle(cornerRadius: DS.radiusCard).fill(DS.surfaceMuted).frame(height: 180)
                    }
                    .redacted(reason: .placeholder)
                }
            }
            .padding(.horizontal, DS.pagePadding)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .background(DS.canvas.ignoresSafeArea())
        .navigationTitle("Slip Gaji")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await loadSlip() }
        .task(id: "\(selectedYear)-\(selectedMonth)") { await loadSlip() }
    }

    private var monthStepper: some View {
        HStack {
            Button {
                Haptics.light()
                stepMonth(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(DS.emerald)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(DS.emeraldTint))
            }
            .buttonStyle(.plain)

            Spacer()

            Text("\(FormatHelper.monthName(selectedMonth)) \(String(selectedYear))")
                .font(.system(size: 15.5, weight: .bold))
                .foregroundStyle(DS.ink)

            Spacer()

            Button {
                Haptics.light()
                stepMonth(1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(DS.emerald)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(DS.emeraldTint))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .loewixCard(padding: 6, radius: DS.radiusXL)
    }

    private func emeraldHeroCard(_ slip: PayslipData) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("TAKE HOME PAY")
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(1.1)
                    .foregroundStyle(DS.champagne)
                Spacer()
                Text(slip.periodeLabel)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.76))
            }

            Text(slip.gajiBersihFormatted)
                .font(.system(size: 33, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Rectangle().fill(DS.champagne.opacity(0.24)).frame(height: 0.75)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(slip.nama)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("\(slip.jabatan) · NIK \(slip.nik)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Color.white.opacity(0.68))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Tanggal Bayar")
                        .font(.system(size: 10.5))
                        .foregroundStyle(Color.white.opacity(0.62))
                    Text(slip.tanggalBayar)
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(DS.champagne)
                }
            }
        }
        .padding(19)
        .background(
            ZStack {
                LinearGradient(colors: [DS.emeraldCardTop, DS.emeraldCardBottom], startPoint: .topLeading, endPoint: .bottomTrailing)
                OpticalRingsPattern(color: DS.champagne, lineOpacity: 0.14, centerOffset: UnitPoint(x: 0.90, y: 0.18))
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: DS.radiusXL, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusXL, style: .continuous)
                .strokeBorder(DS.champagne.opacity(0.24), lineWidth: 0.9)
        )
    }

    private func breakdownCard(
        title: String,
        dotColor: Color,
        items: [PayslipLineItem],
        totalLabel: String,
        totalValue: String,
        valueColor: Color,
        emptyText: String = "Tidak ada data."
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            LoewixSectionHeader(title: title, dotColor: dotColor)

            VStack(spacing: 10) {
                if items.isEmpty {
                    Text(emptyText)
                        .font(.system(size: 13.5))
                        .foregroundStyle(DS.inkSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    ForEach(items) { item in
                        HStack(alignment: .top, spacing: 12) {
                            Text(item.deskripsi)
                                .font(.system(size: 13.5))
                                .foregroundStyle(DS.ink)
                            Spacer()
                            Text(item.jumlahFormatted)
                                .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(DS.ink)
                                .monospacedDigit()
                        }
                    }
                }

                Divider().overlay(DS.border)

                HStack {
                    Text(totalLabel)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(DS.ink)
                    Spacer()
                    Text(totalValue)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(valueColor)
                        .monospacedDigit()
                }
            }
            .loewixCard(padding: 16)
        }
    }

    private func leaveQuotaCard(_ meta: PayslipLeaveMeta) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            LoewixSectionHeader(title: "Catatan Cuti Periode Ini", dotColor: DS.warning)
            HStack(spacing: 0) {
                statCol(value: "\(meta.jatah)", label: "Jatah / Thn", accent: DS.ink)
                Rectangle().fill(DS.border).frame(width: 0.75, height: 30)
                statCol(value: "\(meta.terpakaiYTD)", label: "Terpakai YTD", accent: DS.cerulean)
                Rectangle().fill(DS.border).frame(width: 0.75, height: 30)
                statCol(
                    value: "\(meta.hariKenaDenda)",
                    label: "Kena Potong",
                    accent: meta.hariKenaDenda > 0 ? DS.danger : DS.emerald
                )
            }
            .loewixCard(padding: 14)
        }
    }

    private func statCol(value: String, label: String, accent: Color) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(accent)
                .monospacedDigit()
            Text(label)
                .font(.system(size: 11.5))
                .foregroundStyle(DS.inkSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func bankCard(_ slip: PayslipData) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(DS.emeraldTint)
                    .frame(width: 40, height: 40)
                Image(systemName: "building.columns.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(DS.emerald)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Rekening Tujuan Transfer")
                    .font(.system(size: 11.5))
                    .foregroundStyle(DS.inkSecondary)
                Text(slip.namaBank.isEmpty ? "Belum terdaftar" : "\(slip.namaBank) · \(slip.nomorRekening)")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(DS.ink)
                    .monospacedDigit()
            }
            Spacer()
        }
        .loewixCard(padding: 14)
    }

    private func stepMonth(_ delta: Int) {
        var m = selectedMonth + delta
        var y = selectedYear
        if m < 1 { m = 12; y -= 1 }
        if m > 12 { m = 1; y += 1 }
        selectedMonth = m
        selectedYear = y
    }

    private func loadSlip() async {
        guard let token = authStore.token else { return }
        isLoading = true
        defer { isLoading = false }
        errorMessage = nil
        do {
            slip = try await APIClient.shared.fetchPayslip(token: token, month: selectedMonth, year: selectedYear)
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
            errorMessage = error.localizedDescription
        }
    }
}
