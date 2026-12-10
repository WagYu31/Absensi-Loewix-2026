import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var authStore: AuthStore
    @EnvironmentObject private var networkMonitor: NetworkMonitor
    @EnvironmentObject private var checkoutReminder: CheckoutReminderManager
    @AppStorage(AppThemeMode.storageKey) private var themeModeRaw: String = AppThemeMode.light.rawValue
    @Environment(\.colorScheme) private var colorScheme

    var onOpenAttendance: () -> Void

    @State private var dashboard: DashboardData?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showSalary = false
    @State private var showSalaryDetails = false

    private var employee: Employee? {
        dashboard?.employee ?? authStore.employee
    }

    private var firstName: String {
        employee?.nama.split(separator: " ").first.map(String.init) ?? "Karyawan"
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    brandTopBar
                    greetingRow

                    if let errorMessage {
                        InlineNotice(text: errorMessage, tone: .error)
                    }

                    if let data = dashboard {
                        brightPayrollCard(data.payrollEstimate)
                        quickShortcutsRow
                        todayTimelineSection(data)
                        attendanceRingSection(data.attendanceSummary)

                        if let latest = data.latestAnnouncement {
                            announcementSection(latest)
                        }
                    } else if isLoading {
                        loadingSkeleton
                    } else {
                        EmptyStateView(
                            icon: "wifi.exclamationmark",
                            title: "Belum Ada Data",
                            message: "Tarik ke bawah untuk memuat ringkasan beranda terbaru."
                        )
                    }
                }
                .padding(.horizontal, DS.pagePadding)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(DS.canvas.ignoresSafeArea())
            .navigationBarHidden(true)
            .refreshable {
                await loadDashboard(force: true)
            }
            .task {
                if dashboard == nil {
                    await loadDashboard(force: false)
                }
            }
        }
    }

    // MARK: - Brand Header

    private var brandTopBar: some View {
        HStack(alignment: .center) {
            HStack(spacing: 8) {
                LoewixWordmark(height: 23)
                Text("HR")
                    .font(.system(size: 10, weight: .heavy))
                    .tracking(1)
                    .foregroundStyle(DS.cerulean)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(DS.ceruleanTint))
            }

            Spacer()

            HStack(spacing: 8) {
                Button {
                    Haptics.light()
                    themeModeRaw = (colorScheme == .dark) ? AppThemeMode.light.rawValue : AppThemeMode.dark.rawValue
                } label: {
                    Image(systemName: colorScheme == .dark ? "sun.max.fill" : "moon.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(DS.cerulean)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(DS.surface))
                        .overlay(Circle().strokeBorder(DS.border, lineWidth: 0.8))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Ganti Tema")

                NavigationLink {
                    AnnouncementsView()
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "bell.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(DS.cerulean)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(DS.surface))
                            .overlay(Circle().strokeBorder(DS.border, lineWidth: 0.8))

                        if dashboard?.latestAnnouncement != nil {
                            Circle()
                                .fill(DS.danger)
                                .frame(width: 8.5, height: 8.5)
                                .overlay(Circle().strokeBorder(DS.surface, lineWidth: 1.5))
                                .offset(x: -1, y: 1)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Pengumuman")
            }
        }
    }

    private var greetingRow: some View {
        HStack(spacing: 13) {
            EmployeeAvatar(
                photoURL: employee?.photoURL ?? "",
                initials: employee?.initials ?? "LW",
                size: 48,
                liveRingColor: dashboard?.today.masuk != nil ? DS.emerald : DS.cerulean
            )

            VStack(alignment: .leading, spacing: 2) {
                Text("\(FormatHelper.greetingNow()), \(firstName)")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(DS.ink)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(dashboard?.serverDateLabel ?? "Memuat jadwal...")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(DS.inkSecondary)
                        .lineLimit(1)
                    if let role = employee?.jabatan, !role.isEmpty {
                        Text("·")
                            .foregroundStyle(DS.inkTertiary)
                        Text(role)
                            .font(.system(size: 12.5))
                            .foregroundStyle(DS.cerulean)
                            .lineLimit(1)
                    }
                }
            }

            Spacer(minLength: 0)
        }
    }

    // MARK: - Bright Luminous Fintech Payroll Card

    private func brightPayrollCard(_ payroll: PayrollEstimate) -> some View {
        let holderName = (employee?.nama ?? "Karyawan").uppercased()

        return VStack(alignment: .leading, spacing: 15) {
            // Row 1: Top-left iridescent brand mark + title, top-right period + eye toggle
            HStack(alignment: .center, spacing: 8) {
                FintechBrandGlyph()

                Text("ESTIMASI GAJI")
                    .font(.system(size: 10.5, weight: .heavy))
                    .tracking(1.2)
                    .foregroundStyle(Color.white.opacity(0.94))

                Spacer()

                Text(payroll.periode)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.92))

                Button {
                    Haptics.light()
                    withAnimation(.easeInOut(duration: 0.20)) {
                        showSalary.toggle()
                        if !showSalary { showSalaryDetails = false }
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

            // Row 2: Metallic Silver EMV Chip + Contactless NFC Waves + Quick Actions
            HStack(alignment: .center, spacing: 10) {
                EMVSmartChipView()

                Image(systemName: "wave.3.right")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.88))

                Spacer(minLength: 6)

                Button {
                    Haptics.light()
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        showSalaryDetails.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(showSalaryDetails ? "Tutup" : "Rincian")
                            .font(.system(size: 11.5, weight: .bold))
                        Image(systemName: showSalaryDetails ? "chevron.up" : "chevron.down")
                            .font(.system(size: 9.5, weight: .heavy))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.white.opacity(0.20)))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.30), lineWidth: 0.75))
                }
                .buttonStyle(.plain)

                NavigationLink {
                    PayslipView()
                } label: {
                    HStack(spacing: 4) {
                        Text("Slip")
                            .font(.system(size: 11.5, weight: .bold))
                        Image(systemName: "arrow.right")
                            .font(.system(size: 9.5, weight: .heavy))
                    }
                    .foregroundStyle(Color(hex: 0x047857))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(.white))
                    .shadow(color: Color.black.opacity(0.08), radius: 3, y: 1)
                }
                .buttonStyle(.plain)
            }

            // Row 3: Center Hero Embossed-Style Amount
            VStack(alignment: .leading, spacing: 3) {
                Text(showSalary ? payroll.gajiBersihFormatted : "Rp ••••••••")
                    .font(.system(size: 31, weight: .bold, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(.white)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .shadow(color: Color(hex: 0x045B40, opacity: 0.24), radius: 2, y: 1)

                Text("Gaji pokok \(showSalary ? payroll.gajiPokokFormatted : "••••••••")")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.88))
                    .lineLimit(1)
            }
            .padding(.top, 2)

            // Expandable Frosted Breakdown Drawer
            if showSalaryDetails {
                VStack(spacing: 7) {
                    payrollDetailRow(
                        "Gaji Pokok",
                        showSalary ? FormatHelper.rupiah(payroll.gajiPokok) : "Rp ••••••••",
                        valueColor: .white
                    )
                    if payroll.tunjanganJabatan > 0 {
                        payrollDetailRow(
                            "Tunjangan Jabatan",
                            showSalary ? "+\(FormatHelper.rupiah(payroll.tunjanganJabatan))" : "••••••••",
                            valueColor: DS.champagne
                        )
                    }
                    if payroll.tunjanganMasaKerja > 0 {
                        payrollDetailRow(
                            "Tunjangan Masa Kerja",
                            showSalary ? "+\(FormatHelper.rupiah(payroll.tunjanganMasaKerja))" : "••••••••",
                            valueColor: DS.champagne
                        )
                    }
                    if payroll.tunjanganLainnya > 0 {
                        payrollDetailRow(
                            "Tunjangan Lainnya",
                            showSalary ? "+\(FormatHelper.rupiah(payroll.tunjanganLainnya))" : "••••••••",
                            valueColor: DS.champagne
                        )
                    }
                    if payroll.totalDenda > 0 {
                        payrollDetailRow(
                            "Denda Keterlambatan",
                            showSalary ? "-\(FormatHelper.rupiah(payroll.totalDenda))" : "••••••••",
                            valueColor: Color(hex: 0xFFE4E6)
                        )
                    }
                    if payroll.dendaCuti > 0 {
                        payrollDetailRow(
                            "Potongan Cuti",
                            showSalary ? "-\(FormatHelper.rupiah(payroll.dendaCuti))" : "••••••••",
                            valueColor: Color(hex: 0xFFE4E6)
                        )
                    }
                    if payroll.totalCashbon > 0 {
                        payrollDetailRow(
                            "Cicilan Cashbon",
                            showSalary ? "-\(FormatHelper.rupiah(payroll.totalCashbon))" : "••••••••",
                            valueColor: Color(hex: 0xFFE4E6)
                        )
                    }
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(Color.white.opacity(0.16))
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.75)
                        )
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            // Row 4: Fintech Card Footer — Frosted Cardholder Pill + Pay Date + Dual Circles Emblem
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2.5) {
                    Text("KARYAWAN")
                        .font(.system(size: 8.5, weight: .bold))
                        .tracking(1.0)
                        .foregroundStyle(Color.white.opacity(0.78))
                    Text(holderName)
                        .font(.system(size: 12, weight: .bold))
                        .tracking(0.5)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7.5)
                .frame(maxWidth: 168, alignment: .leading)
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
                    Text(compactIndonesianDate(payroll.tanggalBayar))
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }

                Spacer(minLength: 4)

                NavigationLink {
                    PayslipView()
                } label: {
                    DualCircleCardMark(size: 25)
                }
                .buttonStyle(.plain)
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
        .shadow(
            color: colorScheme == .light ? Color(hex: 0x10C990, opacity: 0.28) : Color.black.opacity(0.32),
            radius: 18, x: 0, y: 9
        )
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

    private func payrollDetailRow(_ label: String, _ value: String, valueColor: Color) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12.5))
                .foregroundStyle(Color.white.opacity(0.84))
            Spacer()
            Text(value)
                .font(.system(size: 12.5, weight: .bold))
                .foregroundStyle(valueColor)
                .monospacedDigit()
        }
    }

    // MARK: - Bright Quick Shortcuts

    private var quickShortcutsRow: some View {
        HStack(spacing: 10) {
            quickShortcutItem(title: "Slip Gaji", icon: "doc.text.fill", tint: DS.emerald, bg: DS.emeraldTint) {
                PayslipView()
            }
            quickShortcutItem(title: "Cuti", icon: "calendar.badge.plus", tint: DS.warning, bg: DS.warningTint) {
                LeaveView()
            }
            quickShortcutItem(title: "Cashbon", icon: "banknote.fill", tint: DS.cerulean, bg: DS.ceruleanTint) {
                CashbonView()
            }
            quickShortcutItem(title: "Kinerja", icon: "chart.bar.xaxis", tint: DS.indigo, bg: DS.indigoTint) {
                PerformanceView()
            }
        }
    }

    private func quickShortcutItem<Dest: View>(
        title: String,
        icon: String,
        tint: Color,
        bg: Color,
        @ViewBuilder destination: () -> Dest
    ) -> some View {
        NavigationLink(destination: destination) {
            VStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(bg)
                        .frame(width: 44, height: 44)
                    Image(systemName: icon)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(tint)
                }
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(DS.ink)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: DS.radiusCard, style: .continuous)
                    .fill(DS.surface)
                    .shadow(
                        color: colorScheme == .light ? Color(hex: 0x1864C8, opacity: 0.055) : .clear,
                        radius: 10, x: 0, y: 4
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusCard, style: .continuous)
                    .strokeBorder(DS.border, lineWidth: 0.8)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Shift Timeline & Today Presence

    private func todayTimelineSection(_ data: DashboardData) -> some View {
        let bothDone = data.today.masuk != nil && data.today.pulang != nil

        return VStack(alignment: .leading, spacing: 10) {
            LoewixSectionHeader(
                title: "Presensi Hari Ini",
                dotColor: bothDone ? DS.emerald : DS.cerulean,
                trailingText: "Buka Presensi",
                trailingAction: {
                    Haptics.light()
                    onOpenAttendance()
                }
            )

            VStack(spacing: 14) {
                HStack(alignment: .center) {
                    HStack(spacing: 6) {
                        Image(systemName: "clock.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(DS.cerulean)
                        Text(data.shift.name)
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(DS.cerulean)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(DS.ceruleanTint))

                    Text(data.shift.schedule)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(DS.inkSecondary)
                        .monospacedDigit()

                    Spacer()

                    if bothDone {
                        Text("Lengkap")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(DS.emerald)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(DS.emeraldTint))
                    }
                }

                ShiftTimelineBar(
                    schedule: data.shift.schedule,
                    hasMasuk: data.today.masuk != nil,
                    hasPulang: data.today.pulang != nil,
                    masukJam: data.today.masuk?.jam,
                    pulangJam: data.today.pulang?.jam
                )

                Divider().overlay(DS.border)

                HStack(spacing: 0) {
                    punchColumn(title: "Masuk", punch: data.today.masuk, accent: DS.cerulean)
                    Rectangle()
                        .fill(DS.border)
                        .frame(width: 0.8)
                        .padding(.vertical, 4)
                    punchColumn(title: "Pulang", punch: data.today.pulang, accent: DS.emerald)
                        .padding(.leading, 14)
                }

                if !bothDone {
                    let isCheckIn = data.today.masuk == nil
                    Button {
                        Haptics.light()
                        onOpenAttendance()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: isCheckIn ? "camera.viewfinder" : "rectangle.portrait.and.arrow.right")
                                .font(.system(size: 14, weight: .semibold))
                            Text(isCheckIn ? "Absen Masuk Sekarang" : "Absen Pulang Sekarang")
                                .font(.system(size: 14, weight: .bold))
                            Spacer()
                            Image(systemName: "arrow.right")
                                .font(.system(size: 12, weight: .bold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: isCheckIn
                                            ? [Color(hex: 0x2FA0FF), Color(hex: 0x1277EB)]
                                            : [Color(hex: 0x16C17F), Color(hex: 0x079361)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .loewixCard(padding: 16)
        }
    }

    private func punchColumn(title: String, punch: AttendancePunch?, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Circle()
                    .fill(punch != nil ? accent : DS.border)
                    .frame(width: 6.5, height: 6.5)
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(DS.inkSecondary)
            }

            if let punch {
                Text("\(FormatHelper.shortTime(punch.jam)) WIB")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(DS.ink)
                    .monospacedDigit()
                VerifBadge(status: punch.verif)
            } else {
                Text("--:--")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(DS.inkTertiary)
                    .monospacedDigit()
                Text("Belum absen")
                    .font(.system(size: 11.5))
                    .foregroundStyle(DS.inkTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Circular Attendance Ring Card

    private func attendanceRingSection(_ summary: AttendanceSummary) -> some View {
        let ratio = summary.totalHariKerja > 0
            ? Double(summary.jumlahHadir) / Double(summary.totalHariKerja)
            : 0.0
        let pct = Int((min(max(ratio, 0), 1) * 100).rounded())
        let ringColor: Color = pct >= 85 ? DS.emerald : (pct >= 60 ? DS.cerulean : DS.warning)

        return VStack(alignment: .leading, spacing: 10) {
            LoewixSectionHeader(
                title: "Ringkasan Kehadiran",
                dotColor: DS.cerulean,
                trailingText: summary.periode
            )

            HStack(spacing: 18) {
                ZStack {
                    LoewixProgressRing(
                        progress: ratio,
                        color: ringColor,
                        lineWidth: 9.5,
                        size: 88
                    )
                    VStack(spacing: 1) {
                        Text("\(pct)%")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(DS.ink)
                            .monospacedDigit()
                        Text("Hadir")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(DS.inkSecondary)
                    }
                }

                VStack(spacing: 10) {
                    metricLine(
                        dot: DS.cerulean,
                        label: "Hari Hadir",
                        value: "\(summary.jumlahHadir) / \(summary.totalHariKerja) hari",
                        valueColor: DS.ink
                    )
                    Divider().overlay(DS.border)
                    metricLine(
                        dot: DS.emerald,
                        label: "Cuti / Izin",
                        value: "\(summary.jumlahIzinSakit) hari",
                        valueColor: DS.ink
                    )
                    Divider().overlay(DS.border)
                    metricLine(
                        dot: summary.totalMenitTerlambat > 0 ? DS.warning : DS.inkTertiary,
                        label: "Terlambat",
                        value: "\(summary.totalMenitTerlambat) menit",
                        valueColor: summary.totalMenitTerlambat > 0 ? DS.warning : DS.ink
                    )
                }
                .frame(maxWidth: .infinity)
            }
            .loewixCard(padding: 16)
        }
    }

    private func metricLine(dot: Color, label: String, value: String, valueColor: Color) -> some View {
        HStack {
            Circle().fill(dot).frame(width: 6.5, height: 6.5)
            Text(label)
                .font(.system(size: 13))
                .foregroundStyle(DS.inkSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                .foregroundStyle(valueColor)
                .monospacedDigit()
        }
    }

    // MARK: - Editorial Announcement Card

    private func announcementSection(_ item: AnnouncementItem) -> some View {
        let isUrgent = item.jenis.lowercased() == "urgent"
        let barColor = isUrgent ? DS.danger : DS.cerulean

        return VStack(alignment: .leading, spacing: 10) {
            LoewixSectionHeader(title: "Pengumuman Terbaru", dotColor: barColor)

            NavigationLink {
                AnnouncementsView()
            } label: {
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(barColor)
                        .frame(width: 4)
                        .padding(.vertical, 2)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Text(item.jenisLabel.uppercased())
                                .font(.system(size: 10, weight: .heavy))
                                .tracking(0.7)
                                .foregroundStyle(barColor)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2.5)
                                .background(
                                    Capsule().fill(isUrgent ? DS.dangerTint : DS.ceruleanTint)
                                )
                            Text(item.createdAtLabel)
                                .font(.system(size: 11.5))
                                .foregroundStyle(DS.inkTertiary)
                                .lineLimit(1)
                        }

                        Text(item.judul)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(DS.ink)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)

                        if !item.snippet.isEmpty {
                            Text(item.snippet)
                                .font(.system(size: 12.5))
                                .foregroundStyle(DS.inkSecondary)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                    }

                    Spacer(minLength: 0)

                    if let img = item.gambarURL, !img.isEmpty {
                        FaceThumbnail(urlString: img, size: 62, cornerRadius: 12, fallbackIcon: "megaphone")
                    }
                }
                .loewixCard(padding: 14)
            }
            .buttonStyle(.plain)
        }
    }

    private var loadingSkeleton: some View {
        VStack(spacing: 14) {
            RoundedRectangle(cornerRadius: DS.radiusXL).fill(DS.surfaceMuted).frame(height: 156)
            HStack(spacing: 10) {
                ForEach(0..<4, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: DS.radiusCard).fill(DS.surfaceMuted).frame(height: 82)
                }
            }
            RoundedRectangle(cornerRadius: DS.radiusCard).fill(DS.surfaceMuted).frame(height: 160)
        }
        .redacted(reason: .placeholder)
    }

    private func loadDashboard(force: Bool) async {
        guard let token = authStore.token else { return }
        if !force { isLoading = true }
        defer { isLoading = false }
        errorMessage = nil

        do {
            let data = try await APIClient.shared.fetchDashboard(token: token)
            dashboard = data
            authStore.employee = data.employee
            checkoutReminder.syncTodayAttendance(today: data.today, shift: data.shift)
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
            if let apiErr = error as? APIError, case .network = apiErr {
                networkMonitor.reportUnstableConnection()
            }
            errorMessage = error.localizedDescription
        }
    }
}
