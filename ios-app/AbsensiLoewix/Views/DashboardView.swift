import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var authStore: AuthStore
    let onOpenAttendance: () -> Void

    @State private var dashboard: DashboardData?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var hideSalary = false
    @State private var showPayrollBreakdown = false
    @State private var selectedAnnouncement: AnnouncementItem?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if let data = dashboard {
                        headerGreetingCard(data)
                        todayStatusCard(data)
                        payrollCard(data.payrollEstimate)
                        if let ann = data.latestAnnouncement {
                            latestAnnouncementSection(ann)
                        }
                        lastMonthSummaryCard(data.attendanceSummary)
                    } else if isLoading {
                        ProgressView("Memuat dashboard...")
                            .padding(.top, 80)
                    } else if let errorMessage {
                        errorStateView(errorMessage)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Beranda")
            .refreshable {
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

    private func headerGreetingCard(_ data: DashboardData) -> some View {
        HStack(spacing: 14) {
            EmployeeAvatar(
                photoURL: data.employee.photoURL,
                initials: data.employee.initials,
                size: 56
            )
            VStack(alignment: .leading, spacing: 3) {
                Text(data.serverDateLabel)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Text(data.employee.nama)
                    .font(.title3.weight(.bold))
                    .lineLimit(1)
                Text("\(data.employee.jabatan) • NIK \(data.employee.nik)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func todayStatusCard(_ data: DashboardData) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Presensi Hari Ini")
                        .font(.headline)
                    Text("Shift \(data.shift.name) • \(data.shift.schedule)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(action: onOpenAttendance) {
                    Label("Presensi", systemImage: "camera.fill")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .clipShape(Capsule())
            }

            HStack(spacing: 12) {
                punchBox(title: "Masuk", icon: "arrow.right.circle.fill", tint: .blue, punch: data.today.masuk)
                punchBox(title: "Pulang", icon: "arrow.left.circle.fill", tint: .indigo, punch: data.today.pulang)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func punchBox(title: String, icon: String, tint: Color, punch: AttendancePunch?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(title, systemImage: icon)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(tint)
                Spacer()
                if let punch {
                    VerifBadge(status: punch.verif, compact: true)
                }
            }
            if let punch {
                Text(String(punch.jam.prefix(5)) + " WIB")
                    .font(.title3.weight(.bold).monospacedDigit())
                Text(punch.lokasiAbsen)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            } else {
                Text("--:--")
                    .font(.title3.weight(.bold).monospacedDigit())
                    .foregroundStyle(.tertiary)
                Text("Belum tercatat")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func payrollCard(_ payroll: PayrollEstimate) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Info Gaji Bulan Ini", systemImage: "wallet.pass.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.92))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.14), in: Capsule())

                Spacer()

                Text(payroll.periode)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.8))
            }

            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("ESTIMASI GAJI BERSIH (TAKE HOME PAY)")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white.opacity(0.72))
                    Text(hideSalary ? "Rp ••••••••" : payroll.gajiBersihFormatted)
                        .font(.system(size: 30, weight: .heavy, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                }
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        hideSalary.toggle()
                    }
                } label: {
                    Image(systemName: hideSalary ? "eye.slash.fill" : "eye.fill")
                        .font(.subheadline)
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(Color.white.opacity(0.16), in: Circle())
                }
                .accessibilityLabel(hideSalary ? "Tampilkan nominal gaji" : "Sembunyikan nominal gaji")
            }

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("GAJI POKOK")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.65))
                    Text(hideSalary ? "Rp •••••••" : payroll.gajiPokokFormatted)
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(.white)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("ESTIMASI TANGGAL BAYAR")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.65))
                    Text(payroll.tanggalBayar)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                }
            }
            .padding(12)
            .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            HStack {
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        showPayrollBreakdown.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(showPayrollBreakdown ? "Tutup Rincian" : "Rincian")
                        Image(systemName: showPayrollBreakdown ? "chevron.up" : "chevron.down")
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.9))
                }

                Spacer()

                NavigationLink(destination: PayslipView()) {
                    HStack(spacing: 4) {
                        Text("Detail Slip Gaji")
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color(red: 0.016, green: 0.251, blue: 0.165))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.white, in: Capsule())
                }
            }

            if showPayrollBreakdown && !hideSalary {
                VStack(spacing: 6) {
                    payrollRow("Tunjangan Jabatan", payroll.tunjanganJabatan, isDeduction: false)
                    payrollRow("Tunjangan Masa Kerja", payroll.tunjanganMasaKerja, isDeduction: false)
                    payrollRow("Tunjangan Lainnya / Bonus", payroll.tunjanganLainnya, isDeduction: false)
                    Divider().overlay(Color.white.opacity(0.2))
                    payrollRow("Denda Keterlambatan", payroll.totalDenda, isDeduction: true)
                    payrollRow("Denda Kelebihan Cuti", payroll.dendaCuti, isDeduction: true)
                    payrollRow("Potongan Cashbon", payroll.totalCashbon, isDeduction: true)
                }
                .font(.caption)
                .padding(12)
                .background(Color.black.opacity(0.18), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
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
        .shadow(color: Color.black.opacity(0.14), radius: 14, y: 8)
    }

    private func payrollRow(_ label: String, _ amount: Double, isDeduction: Bool) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(.white.opacity(0.8))
            Spacer()
            let prefix = isDeduction && amount > 0 ? "- " : ""
            Text(prefix + RupiahFormatter.string(from: amount))
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(isDeduction && amount > 0 ? Color(red: 1.0, green: 0.72, blue: 0.72) : .white)
        }
    }

    private func latestAnnouncementSection(_ ann: AnnouncementItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Pengumuman Terbaru", systemImage: "megaphone.fill")
                    .font(.headline)
                Spacer()
                NavigationLink("Semua", destination: AnnouncementsView())
                    .font(.caption.weight(.semibold))
            }
            .padding(.horizontal, 4)

            Button {
                selectedAnnouncement = ann
            } label: {
                AnnouncementFeedCard(item: ann)
            }
            .buttonStyle(.plain)
        }
    }

    private func lastMonthSummaryCard(_ summary: AttendanceSummary) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Ringkasan Absensi")
                    .font(.headline)
                Spacer()
                Text(summary.periode)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                metricTile(
                    title: "Hadir",
                    value: "\(summary.jumlahHadir) / \(summary.totalHariKerja)",
                    subtitle: "Hari kerja efektif",
                    icon: "checkmark.seal.fill",
                    color: .green
                )
                metricTile(
                    title: "Cuti / Izin",
                    value: "\(summary.jumlahIzinSakit) Hari",
                    subtitle: "Disetujui bulan lalu",
                    icon: "calendar.badge.checkmark",
                    color: .blue
                )
                metricTile(
                    title: "Total Terlambat",
                    value: "\(summary.totalMenitTerlambat) mnt",
                    subtitle: "Akumulasi menit",
                    icon: "clock.badge.exclamationmark",
                    color: summary.totalMenitTerlambat > 0 ? .orange : .green
                )
                metricTile(
                    title: "Hari Kerja",
                    value: "\(summary.totalHariKerja) Hari",
                    subtitle: "Non-Minggu & libur",
                    icon: "briefcase.fill",
                    color: .indigo
                )
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func metricTile(title: String, value: String, subtitle: String, icon: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(color)
                Spacer()
            }
            Text(value)
                .font(.headline.weight(.bold).monospacedDigit())
            Text(title)
                .font(.caption.weight(.semibold))
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func errorStateView(_ message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Coba Lagi") {
                Task { await loadDashboard() }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(.top, 64)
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
