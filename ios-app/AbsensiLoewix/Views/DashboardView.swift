import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var authStore: AuthStore
    @AppStorage(AppThemeMode.storageKey) private var themeModeRaw: String = AppThemeMode.light.rawValue
    @Environment(\.colorScheme) private var currentScheme
    let onOpenAttendance: () -> Void

    @State private var dashboard: DashboardData?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var hideSalary = false
    @State private var showPayrollBreakdown = false
    @State private var selectedAnnouncement: AnnouncementItem?

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    if let data = dashboard {
                        topHeaderRow(data)
                        titaniumPayrollCard(data.payrollEstimate)
                        todayPresenceCard(data)
                        monthlySummaryStrip(data.attendanceSummary)
                        if let ann = data.latestAnnouncement {
                            announcementPreviewSection(ann)
                        }
                    } else if isLoading {
                        ProgressView()
                            .controlSize(.large)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 120)
                    } else if let errorMessage {
                        errorStateView(errorMessage)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .background(DS.canvas.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .refreshable {
                Haptics.light()
                await loadDashboard()
            }
            .task {
                if dashboard == nil {
                    await loadDashboard()
                }
            }
            .sheet(item: $selectedAnnouncement) { ann in
                AnnouncementDetailSheet(item: ann)
            }
        }
    }

    // MARK: - Clean Minimal Top Header

    private func topHeaderRow(_ data: DashboardData) -> some View {
        HStack(spacing: 12) {
            EmployeeAvatar(photoURL: data.employee.photoURL, initials: data.employee.initials, size: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text(data.employee.nama)
                    .font(.system(size: 19, weight: .bold))
                    .lineLimit(1)
                Text("\(data.serverDateLabel) · \(data.employee.jabatan)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            HStack(spacing: 16) {
                Button {
                    Haptics.light()
                    withAnimation(.easeInOut(duration: 0.2)) {
                        themeModeRaw = (currentScheme == .dark ? AppThemeMode.light : AppThemeMode.dark).rawValue
                    }
                } label: {
                    Image(systemName: currentScheme == .dark ? "sun.max" : "moon")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(.primary)
                }
                .accessibilityLabel("Ganti Tema")

                NavigationLink(destination: AnnouncementsView()) {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "bell")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(.primary)
                        if data.latestAnnouncement != nil {
                            Circle()
                                .fill(DS.danger)
                                .frame(width: 7, height: 7)
                                .offset(x: 2, y: -1)
                        }
                    }
                }
                .accessibilityLabel("Pengumuman")
            }
        }
        .padding(.top, 6)
    }

    // MARK: - Matte Titanium Payroll Card (Monochrome Apple Card / Revolut Metal style — ZERO glow orbs)

    private func titaniumPayrollCard(_ payroll: PayrollEstimate) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Estimasi Gaji · \(payroll.periode)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.65))
                Spacer()
                Button {
                    Haptics.light()
                    withAnimation(.easeInOut(duration: 0.18)) {
                        hideSalary.toggle()
                    }
                } label: {
                    Image(systemName: hideSalary ? "eye.slash" : "eye")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.75))
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(hideSalary ? "Rp ••••••••" : payroll.gajiBersihFormatted)
                    .font(.system(size: 34, weight: .bold, design: .default).monospacedDigit())
                    .tracking(-0.8)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Text("Gaji pokok \(hideSalary ? "Rp •••••••" : payroll.gajiPokokFormatted) · Bayar \(payroll.tanggalBayar)")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.60))
            }

            Divider().overlay(Color.white.opacity(0.14))

            HStack {
                Button {
                    Haptics.light()
                    withAnimation(.easeInOut(duration: 0.22)) {
                        showPayrollBreakdown.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(showPayrollBreakdown ? "Tutup rincian" : "Rincian")
                        Image(systemName: showPayrollBreakdown ? "chevron.up" : "chevron.down")
                            .font(.caption2.weight(.semibold))
                    }
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.white.opacity(0.8))
                }

                Spacer()

                NavigationLink(destination: PayslipView()) {
                    HStack(spacing: 4) {
                        Text("Detail Slip Gaji")
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                }
            }

            if showPayrollBreakdown && !hideSalary {
                VStack(spacing: 8) {
                    payrollRow("Tunjangan Jabatan", payroll.tunjanganJabatan, isDeduction: false)
                    payrollRow("Tunjangan Masa Kerja", payroll.tunjanganMasaKerja, isDeduction: false)
                    payrollRow("Bonus & Pengganti", payroll.tunjanganLainnya, isDeduction: false)
                    Divider().overlay(Color.white.opacity(0.12))
                    payrollRow("Denda Keterlambatan", payroll.totalDenda, isDeduction: true)
                    payrollRow("Denda Kelebihan Cuti", payroll.dendaCuti, isDeduction: true)
                    payrollRow("Potongan Cashbon", payroll.totalCashbon, isDeduction: true)
                }
                .font(.caption)
                .padding(.top, 2)
            }
        }
        .padding(20)
        .background(DS.titaniumCard, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.white.opacity(0.10), lineWidth: 0.6)
        )
    }

    private func payrollRow(_ label: String, _ amount: Double, isDeduction: Bool) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(.white.opacity(0.68))
            Spacer()
            let prefix = isDeduction && amount > 0 ? "- " : ""
            Text(prefix + RupiahFormatter.string(from: amount))
                .fontWeight(.medium)
                .monospacedDigit()
                .foregroundStyle(isDeduction && amount > 0 ? Color(hex: 0xFF8A8A) : .white.opacity(0.92))
        }
    }

    // MARK: - Today Presence (Clean Split Hairline Card — No nested sub-cards)

    private func todayPresenceCard(_ data: DashboardData) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("HARI INI")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .tracking(0.5)
                Spacer()
                Button {
                    Haptics.light()
                    onOpenAttendance()
                } label: {
                    HStack(spacing: 3) {
                        Text("Buka Presensi")
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                    }
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(DS.accent)
                }
            }
            .padding(.horizontal, 4)

            VStack(spacing: 14) {
                HStack {
                    Text("Shift \(data.shift.name)")
                        .font(.footnote.weight(.semibold))
                    Text("· \(data.shift.schedule)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Spacer()
                }

                Divider().overlay(DS.hairline)

                HStack(spacing: 0) {
                    todayColumn(label: "Masuk", punch: data.today.masuk)
                    Rectangle()
                        .fill(DS.hairline)
                        .frame(width: 0.7, height: 52)
                        .padding(.horizontal, 14)
                    todayColumn(label: "Pulang", punch: data.today.pulang)
                }
            }
            .cleanCard(padding: 16)
        }
    }

    private func todayColumn(label: String, punch: AttendancePunch?) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)

            if let punch {
                Text(String(punch.jam.prefix(5)) + " WIB")
                    .font(.system(size: 20, weight: .bold).monospacedDigit())
                VerifBadge(status: punch.verif, compact: true)
            } else {
                Text("--:--")
                    .font(.system(size: 20, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.quaternary)
                Text("Belum absen")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Monthly Attendance Summary Strip (One Clean Card, 3 Typographic Columns)

    private func monthlySummaryStrip(_ summary: AttendanceSummary) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            CleanSectionHeader(title: "Kehadiran", trailing: summary.periode)

            HStack(spacing: 0) {
                statCol(
                    value: "\(summary.jumlahHadir)/\(summary.totalHariKerja)",
                    label: "Hari Hadir",
                    valueColor: .primary
                )

                Rectangle()
                    .fill(DS.hairline)
                    .frame(width: 0.7, height: 38)

                statCol(
                    value: "\(summary.jumlahIzinSakit) hr",
                    label: "Cuti / Izin",
                    valueColor: .primary
                )

                Rectangle()
                    .fill(DS.hairline)
                    .frame(width: 0.7, height: 38)

                statCol(
                    value: "\(summary.totalMenitTerlambat) m",
                    label: "Terlambat",
                    valueColor: summary.totalMenitTerlambat > 0 ? DS.warning : DS.positive
                )
            }
            .cleanCard(padding: 16)
        }
    }

    private func statCol(value: String, label: String, valueColor: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 20, weight: .bold).monospacedDigit())
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Latest Announcement

    private func announcementPreviewSection(_ ann: AnnouncementItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("PENGUMUMAN")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .tracking(0.5)
                Spacer()
                NavigationLink(destination: AnnouncementsView()) {
                    HStack(spacing: 3) {
                        Text("Semua")
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                    }
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(DS.accent)
                }
            }
            .padding(.horizontal, 4)

            Button {
                Haptics.light()
                selectedAnnouncement = ann
            } label: {
                AnnouncementFeedCard(item: ann)
            }
            .buttonStyle(.plain)
        }
    }

    private func errorStateView(_ message: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "wifi.exclamationmark")
                .font(.title)
                .foregroundStyle(.secondary)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Coba Lagi") {
                Task { await loadDashboard() }
            }
            .buttonStyle(SolidPrimaryButtonStyle())
            .frame(maxWidth: 160)
        }
        .padding(.top, 90)
        .padding(.horizontal, 24)
    }

    private func loadDashboard() async {
        guard let token = authStore.token else { return }
        isLoading = dashboard == nil
        errorMessage = nil
        do {
            let res = try await APIClient.shared.fetchDashboard(token: token)
            self.dashboard = res
            authStore.employee = res.employee
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
