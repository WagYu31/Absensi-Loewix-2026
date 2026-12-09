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

    private var timeGreeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 4..<11: return "Selamat Pagi"
        case 11..<15: return "Selamat Siang"
        case 15..<18: return "Selamat Sore"
        default: return "Selamat Malam"
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AtmosphericBackground(tint: DS.cobalt)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        if let data = dashboard {
                            editorialHeader(data)
                            presenceTimelineCard(data)
                            titaniumWalletCard(data.payrollEstimate)
                            attendanceFitnessBento(data.attendanceSummary)
                            if let ann = data.latestAnnouncement {
                                latestAnnouncementSection(ann)
                            }
                        } else if isLoading {
                            VStack(spacing: 14) {
                                ProgressView()
                                    .controlSize(.large)
                                Text("Menyiapkan ruang kerja Anda...")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.top, 110)
                        } else if let errorMessage {
                            errorStateView(errorMessage)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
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

    // MARK: - Editorial Header

    private func editorialHeader(_ data: DashboardData) -> some View {
        HStack(alignment: .center, spacing: 14) {
            EmployeeAvatar(
                photoURL: data.employee.photoURL,
                initials: data.employee.initials,
                size: 50,
                showHalo: true
            )

            VStack(alignment: .leading, spacing: 2) {
                Text("\(timeGreeting) • \(data.serverDateLabel)")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Text(data.employee.nama)
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .tracking(-0.4)
                    .lineLimit(1)

                Text("\(data.employee.jabatan) · NIK \(data.employee.nik)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            HStack(spacing: 8) {
                Button {
                    Haptics.light()
                    withAnimation(.easeInOut(duration: 0.25)) {
                        themeModeRaw = (currentScheme == .dark ? AppThemeMode.light : AppThemeMode.dark).rawValue
                    }
                } label: {
                    Image(systemName: currentScheme == .dark ? "sun.max.fill" : "moon.stars.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(currentScheme == .dark ? DS.amber : DS.cobalt)
                        .frame(width: 40, height: 40)
                        .background(DS.surface, in: Circle())
                        .overlay(Circle().strokeBorder(DS.hairline, lineWidth: 0.9))
                }
                .accessibilityLabel(currentScheme == .dark ? "Ganti ke Mode Terang" : "Ganti ke Mode Gelap")

                NavigationLink(destination: AnnouncementsView()) {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "bell.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 40, height: 40)
                            .background(DS.surface, in: Circle())
                            .overlay(Circle().strokeBorder(DS.hairline, lineWidth: 0.9))

                        if data.latestAnnouncement != nil {
                            Circle()
                                .fill(DS.coral)
                                .frame(width: 9, height: 9)
                                .overlay(Circle().stroke(DS.canvas, lineWidth: 1.5))
                                .offset(x: -2, y: 2)
                        }
                    }
                }
                .accessibilityLabel("Pengumuman")
            }
        }
        .padding(.top, 6)
        .padding(.bottom, 2)
    }

    // MARK: - Presence Timeline Bento Card

    private func presenceTimelineCard(_ data: DashboardData) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("PRESENSI HARI INI")
                        .font(.system(size: 10.5, weight: .bold))
                        .tracking(0.9)
                        .foregroundStyle(.secondary)

                    HStack(spacing: 6) {
                        Circle()
                            .fill(data.today.masuk != nil ? DS.emerald : DS.amber)
                            .frame(width: 7, height: 7)
                        Text("Shift \(data.shift.name)")
                            .font(.subheadline.weight(.bold))
                        Text("· \(data.shift.schedule)")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 8)

                Button {
                    Haptics.light()
                    onOpenAttendance()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "camera.viewfinder")
                            .font(.caption.weight(.bold))
                        Text("Presensi")
                            .font(.caption.weight(.bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(DS.cobaltButtonGradient, in: Capsule())
                    .shadow(color: DS.cobalt.opacity(0.28), radius: 8, y: 4)
                }
            }

            HStack(spacing: 10) {
                punchInsetTile(
                    title: "Masuk",
                    icon: "arrow.down.left.circle.fill",
                    tint: DS.cobalt,
                    punch: data.today.masuk
                )
                punchInsetTile(
                    title: "Pulang",
                    icon: "arrow.up.right.circle.fill",
                    tint: DS.violet,
                    punch: data.today.pulang
                )
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .bentoCard(padding: 18)
    }

    private func punchInsetTile(title: String, icon: String, tint: Color, punch: AttendancePunch?) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 4)
                if let punch {
                    VerifBadge(status: punch.verif, compact: true)
                }
            }

            if let punch {
                Text(String(punch.jam.prefix(5)))
                    .font(.system(size: 24, weight: .heavy, design: .rounded).monospacedDigit())
                    .tracking(-0.5)
                    + Text(" WIB")
                    .font(.caption2.weight(.bold))
                    .foregroundColor(.secondary)

                Text(punch.lokasiAbsen)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            } else {
                Text("--:--")
                    .font(.system(size: 24, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.quaternary)

                Text("Belum tercatat")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .insetCard(padding: 13)
    }

    // MARK: - Signature Titanium Emerald Wallet Card

    private func titaniumWalletCard(_ payroll: PayrollEstimate) -> some View {
        ZStack(alignment: .topTrailing) {
            // Subtle ambient emerald radiance inside the card
            Circle()
                .fill(DS.mintGlow.opacity(0.18))
                .frame(width: 190, height: 190)
                .blur(radius: 42)
                .offset(x: 45, y: -55)

            VStack(alignment: .leading, spacing: 16) {
                // Top Row
                HStack {
                    HStack(spacing: 6) {
                        Image(systemName: "creditcard.fill")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(DS.mintGlow)
                        Text("ESTIMASI PENGHASILAN")
                            .font(.system(size: 10.5, weight: .bold))
                            .tracking(0.9)
                            .foregroundStyle(.white.opacity(0.82))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.10), in: Capsule())

                    Spacer()

                    Text(payroll.periode)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.75))
                }

                // Hero Amount Row
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Take Home Pay")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.65))

                        Text(hideSalary ? "Rp ••••••••" : payroll.gajiBersihFormatted)
                            .font(.system(size: 32, weight: .heavy, design: .rounded).monospacedDigit())
                            .tracking(-0.6)
                            .foregroundStyle(.white)
                            .minimumScaleFactor(0.75)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 8)

                    Button {
                        Haptics.light()
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                            hideSalary.toggle()
                        }
                    } label: {
                        Image(systemName: hideSalary ? "eye.slash.fill" : "eye.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .background(Color.white.opacity(0.14), in: Circle())
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.7))
                    }
                    .accessibilityLabel(hideSalary ? "Tampilkan gaji" : "Sembunyikan gaji")
                }

                // Frosted Meta Bar
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("GAJI POKOK")
                            .font(.system(size: 9.5, weight: .bold))
                            .tracking(0.7)
                            .foregroundStyle(.white.opacity(0.58))
                        Text(hideSalary ? "Rp •••••••" : payroll.gajiPokokFormatted)
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(.white)
                    }

                    Spacer()

                    Rectangle()
                        .fill(Color.white.opacity(0.16))
                        .frame(width: 1, height: 28)

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        Text("TANGGAL BAYAR")
                            .font(.system(size: 9.5, weight: .bold))
                            .tracking(0.7)
                            .foregroundStyle(.white.opacity(0.58))
                        Text(payroll.tanggalBayar)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.10), lineWidth: 0.7)
                )

                // Footer Actions
                HStack {
                    Button {
                        Haptics.light()
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                            showPayrollBreakdown.toggle()
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Text(showPayrollBreakdown ? "Tutup Rincian" : "Lihat Rincian")
                            Image(systemName: showPayrollBreakdown ? "chevron.up" : "chevron.down")
                                .font(.caption2.weight(.bold))
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.88))
                    }

                    Spacer()

                    NavigationLink(destination: PayslipView()) {
                        HStack(spacing: 5) {
                            Text("Detail Slip Gaji")
                            Image(systemName: "arrow.right")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color(hex: 0x05251D))
                        .padding(.horizontal, 13)
                        .padding(.vertical, 7)
                        .background(Color.white, in: Capsule())
                    }
                }

                if showPayrollBreakdown && !hideSalary {
                    VStack(spacing: 7) {
                        payrollRow("Tunjangan Jabatan", payroll.tunjanganJabatan, isDeduction: false)
                        payrollRow("Tunjangan Masa Kerja", payroll.tunjanganMasaKerja, isDeduction: false)
                        payrollRow("Bonus & Pengganti", payroll.tunjanganLainnya, isDeduction: false)
                        Divider().overlay(Color.white.opacity(0.16))
                        payrollRow("Denda Keterlambatan", payroll.totalDenda, isDeduction: true)
                        payrollRow("Denda Kelebihan Cuti", payroll.dendaCuti, isDeduction: true)
                        payrollRow("Potongan Cashbon", payroll.totalCashbon, isDeduction: true)
                    }
                    .font(.caption)
                    .padding(13)
                    .background(Color.black.opacity(0.24), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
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
        .shadow(color: Color(hex: 0x05281F, alpha: 0.35), radius: 22, y: 12)
    }

    private func payrollRow(_ label: String, _ amount: Double, isDeduction: Bool) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(.white.opacity(0.76))
            Spacer()
            let prefix = isDeduction && amount > 0 ? "- " : ""
            Text(prefix + RupiahFormatter.string(from: amount))
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(isDeduction && amount > 0 ? Color(hex: 0xFDA4AF) : .white)
        }
    }

    // MARK: - Apple Fitness Bento Attendance Summary

    private func attendanceFitnessBento(_ summary: AttendanceSummary) -> some View {
        let ratio = summary.totalHariKerja > 0
            ? Double(summary.jumlahHadir) / Double(summary.totalHariKerja)
            : 0
        let percent = Int((min(ratio, 1.0) * 100).rounded())

        return VStack(alignment: .leading, spacing: 12) {
            SectionEyebrow(title: "Ringkasan Kehadiran", trailing: summary.periode)

            HStack(spacing: 12) {
                // Left Ring Hero Tile
                VStack(spacing: 12) {
                    ActivityRingView(
                        progress: ratio,
                        color: DS.emerald,
                        lineWidth: 10,
                        size: 92,
                        centerTitle: "\(percent)%",
                        centerSubtitle: "Hadir"
                    )

                    VStack(spacing: 2) {
                        Text("\(summary.jumlahHadir) / \(summary.totalHariKerja) Hari")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                        Text("Hari kerja efektif")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .bentoCard(padding: 16, radius: 22)

                // Right Stacked Micro-Bento Tiles
                VStack(spacing: 12) {
                    bentoMetricCompact(
                        icon: "calendar.badge.checkmark",
                        tint: DS.cobalt,
                        label: "Cuti / Izin",
                        value: "\(summary.jumlahIzinSakit) Hari",
                        footnote: "Disetujui"
                    )

                    bentoMetricCompact(
                        icon: "clock.badge.exclamationmark",
                        tint: summary.totalMenitTerlambat > 0 ? DS.amber : DS.emerald,
                        label: "Terlambat",
                        value: "\(summary.totalMenitTerlambat) mnt",
                        footnote: summary.totalMenitTerlambat == 0 ? "Tepat waktu" : "Akumulasi"
                    )
                }
                .frame(maxWidth: .infinity)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func bentoMetricCompact(icon: String, tint: Color, label: String, value: String, footnote: String) -> some View {
        HStack(spacing: 11) {
            IconSquircle(systemName: icon, tint: tint, size: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.system(.subheadline, design: .rounded).weight(.heavy).monospacedDigit())
                    .lineLimit(1)
                Text(footnote)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .bentoCard(padding: 14, radius: 20)
    }

    // MARK: - Latest Announcement Editorial Preview

    private func latestAnnouncementSection(_ ann: AnnouncementItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Pengumuman Terbaru")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                Spacer()
                NavigationLink(destination: AnnouncementsView()) {
                    HStack(spacing: 3) {
                        Text("Lihat Semua")
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.bold))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DS.cobalt)
                }
            }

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
            IconSquircle(systemName: "wifi.exclamationmark", tint: DS.amber, size: 54)
            Text("Gagal Memuat Beranda")
                .font(.headline)
            Text(message)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Coba Lagi") {
                Task { await loadDashboard() }
            }
            .buttonStyle(PrimaryActionButtonStyle())
            .frame(maxWidth: 180)
        }
        .padding(24)
        .bentoCard()
        .padding(.top, 48)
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
