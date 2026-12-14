import SwiftUI

struct PayslipView: View {
    @EnvironmentObject private var authStore: AuthStore

    @State private var selectedMonth: Int
    @State private var selectedYear: Int
    @State private var slip: PayslipData?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showSalary = false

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
        VStack(alignment: .leading, spacing: 15) {
            HStack(alignment: .center, spacing: 8) {
                FintechBrandGlyph()

                Text("TAKE HOME PAY")
                    .font(.system(size: 10.5, weight: .heavy))
                    .tracking(1.2)
                    .foregroundStyle(Color.white.opacity(0.94))

                Spacer()

                Text(slip.periodeLabel)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.92))

                Button {
                    Haptics.light()
                    withAnimation(.easeInOut(duration: 0.20)) {
                        showSalary.toggle()
                    }
                } label: {
                    Image(systemName: showSalary ? "eye.fill" : "eye.slash.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Color.white.opacity(0.22)))
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.32), lineWidth: 0.75))
                }
                .buttonStyle(.plain)
            }

            HStack(alignment: .center, spacing: 10) {
                EMVSmartChipView()

                Image(systemName: "wave.3.right")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.88))

                Spacer()

                Text("NIK \(slip.nik)")
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color.white.opacity(0.20)))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.30), lineWidth: 0.75))
            }

            Text(showSalary ? slip.gajiBersihFormatted : "Rp ••••••••")
                .font(.system(size: 31, weight: .bold, design: .rounded))
                .tracking(0.8)
                .foregroundStyle(.white)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .shadow(color: Color(hex: 0x045B40, opacity: 0.24), radius: 2, y: 1)

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2.5) {
                    Text(slip.jabatan.uppercased())
                        .font(.system(size: 8.5, weight: .bold))
                        .tracking(0.9)
                        .foregroundStyle(Color.white.opacity(0.78))
                        .lineLimit(1)
                    Text(slip.nama.uppercased())
                        .font(.system(size: 12, weight: .bold))
                        .tracking(0.5)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7.5)
                .frame(maxWidth: 172, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Color.white.opacity(0.17))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.75)
                        )
                )

                VStack(alignment: .leading, spacing: 2.5) {
                    Text("TGL BAYAR")
                        .font(.system(size: 8.5, weight: .bold))
                        .tracking(1.0)
                        .foregroundStyle(Color.white.opacity(0.78))
                    Text(compactIndonesianDate(slip.tanggalBayar))
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                DualCircleCardMark(size: 25)
            }
        }
        .padding(19)
        .background(BrightFintechCardSurface())
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.55), Color.white.opacity(0.16)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
        )
        .shadow(color: Color(hex: 0x10C990, opacity: 0.26), radius: 18, x: 0, y: 9)
    }

    private func compactIndonesianDate(_ raw: String) -> String {
        let months: [(String, String)] = [
            ("Januari", "Jan"), ("Februari", "Feb"), ("Maret", "Mar"),
            ("April", "Apr"), ("Agustus", "Agu"), ("September", "Sep"),
            ("Oktober", "Okt"), ("November", "Nov"), ("Desember", "Des")
        ]
        var result = raw
        for (full, short) in months {
            result = result.replacingOccurrences(of: full, with: short)
        }
        return result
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
                            Text(showSalary ? item.jumlahFormatted : "Rp ••••••••")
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
                    Text(showSalary ? totalValue : "Rp ••••••••")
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
            VStack(spacing: 10) {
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
                if (meta.isNewRule ?? false) || (meta.potongAbsensiBulanLalu ?? 0) > 0 || (meta.sisaMenitCarry ?? 0) > 0 {
                    Text(
                        (meta.free300Aktif ?? false)
                            ? "Termasuk absensi bln lalu: \(meta.potongAbsensiBulanLalu ?? 0) hr · Bonus Free 300m sisa \(meta.free300Sisa ?? 0) mnt"
                            : "Termasuk potongan absensi bln lalu: \(meta.potongAbsensiBulanLalu ?? 0) hr · Sisa akumulasi telat: \(meta.sisaMenitCarry ?? 0)/480 mnt"
                    )
                        .font(.system(size: 11.5))
                        .foregroundStyle(DS.inkSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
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
