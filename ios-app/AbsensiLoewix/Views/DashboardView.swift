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
            ZStack(alignment: .top) {
                DS.canvas.ignoresSafeArea()

                // Soft airy sky-wash header atmosphere tying Home directly to Login's bright aesthetic
                LinearGradient(
                    colors: colorScheme == .light
                        ? [Color(hex: 0xE3F1FF), Color(hex: 0xF3F8FF), DS.canvas]
                        : [Color(hex: 0x111E36), Color(hex: 0x0E1626), DS.canvas],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 310)
                .ignoresSafeArea(edges: .top)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 22) {
                        VStack(spacing: 14) {
                            brandTopBar
                            greetingRow
                        }

                        if let errorMessage {
                            InlineNotice(text: errorMessage, tone: .error)
                        }

                        if let data = dashboard {
                            brightPayrollCard(data.payrollEstimate)
                            sculptedShortcutsDock
                            bentoTodayPresenceSection(data)
                            bentoAttendanceSummarySection(data.attendanceSummary)

                            if let latest = data.latestAnnouncement {
                                editorialAnnouncementSection(latest)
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
                    .padding(.bottom, 32)
                }
            }
            .navigationBarHidden(true)
            .refreshable {
                await loadDashboard(force: true)
            }
            .task {
                if dashboard == nil {
                    await loadDashboard(force: false)
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .loewixNetworkRecovered)) { _ in
                Task { await loadDashboard(force: true) }
            }
        }
    }

    // MARK: - Editorial Header & Greeting

    private var brandTopBar: some View {
        HStack(alignment: .center) {
            HStack(spacing: 7) {
                LoewixWordmark(height: 22)
                Text("HR")
                    .font(.system(size: 9.5, weight: .heavy))
                    .tracking(1.1)
                    .foregroundStyle(DS.cerulean)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(
                        Capsule()
                            .fill(colorScheme == .light ? Color.white.opacity(0.82) : DS.ceruleanTint)
                    )
                    .overlay(Capsule().strokeBorder(DS.cerulean.opacity(0.18), lineWidth: 0.7))
            }

            Spacer()

            HStack(spacing: 8) {
                Button {
                    Haptics.light()
                    themeModeRaw = (colorScheme == .dark) ? AppThemeMode.light.rawValue : AppThemeMode.dark.rawValue
                } label: {
                    Image(systemName: colorScheme == .dark ? "sun.max.fill" : "moon.fill")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(DS.cerulean)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(DS.surface.opacity(colorScheme == .light ? 0.90 : 1.0)))
                        .overlay(Circle().strokeBorder(Color.white.opacity(colorScheme == .light ? 0.9 : 0.12), lineWidth: 0.9))
                        .shadow(color: Color(hex: 0x1864C8, opacity: colorScheme == .light ? 0.08 : 0.0), radius: 8, y: 3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Ganti Tema")

                NavigationLink {
                    AnnouncementsView()
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "bell.fill")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(DS.cerulean)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(DS.surface.opacity(colorScheme == .light ? 0.90 : 1.0)))
                            .overlay(Circle().strokeBorder(Color.white.opacity(colorScheme == .light ? 0.9 : 0.12), lineWidth: 0.9))
                            .shadow(color: Color(hex: 0x1864C8, opacity: colorScheme == .light ? 0.08 : 0.0), radius: 8, y: 3)

                        if dashboard?.latestAnnouncement != nil {
                            Circle()
                                .fill(DS.danger)
                                .frame(width: 9, height: 9)
                                .overlay(Circle().strokeBorder(DS.surface, lineWidth: 1.6))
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
                size: 50,
                liveRingColor: dashboard?.today.masuk != nil ? DS.emerald : DS.cerulean
            )

            VStack(alignment: .leading, spacing: 3) {
                Text("\(FormatHelper.greetingNow()), \(firstName)")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(DS.ink)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(dashboard?.serverDateLabel ?? "Memuat jadwal...")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(DS.inkSecondary)
                        .lineLimit(1)

                    if let role = employee?.jabatan, !role.isEmpty {
                        Text("·")
                            .foregroundStyle(DS.inkTertiary)
                        Text(role)
                            .font(.system(size: 12, weight: .semibold))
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

                Text("GAJI BERSIH")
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

                Text("Gaji Pokok \(showSalary ? payroll.gajiPokokFormatted : "••••••••")")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.88))
                    .lineLimit(1)
            }
            .padding(.top, 2)

            // Expandable Frosted Breakdown Drawer (respects default-hidden privacy toggle)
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
                    Text("TGL GAJIAN")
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

    // MARK: - Revolut / Apple-Style Sculpted Quick Action Orbs

    private var sculptedShortcutsDock: some View {
        HStack(spacing: 12) {
            actionOrb(
                title: "Slip Gaji",
                icon: "doc.text.fill",
                colors: [Color(hex: 0x2CE6AE), Color(hex: 0x09B382)],
                shadowHex: 0x0FB87E
            ) {
                PayslipView()
            }

            actionOrb(
                title: "Cuti",
                icon: "calendar.badge.plus",
                colors: [Color(hex: 0xFFB830), Color(hex: 0xF57C00)],
                shadowHex: 0xF59E0B
            ) {
                LeaveView()
            }

            actionOrb(
                title: "Cashbon",
                icon: "banknote.fill",
                colors: [Color(hex: 0x3CB4FF), Color(hex: 0x1277EB)],
                shadowHex: 0x1882F5
            ) {
                CashbonView()
            }

            actionOrb(
                title: "Kinerja",
                icon: "chart.bar.xaxis",
                colors: [Color(hex: 0x7C74FF), Color(hex: 0x4F46E5)],
                shadowHex: 0x5B54F0
            ) {
                PerformanceView()
            }
        }
        .padding(.vertical, 2)
    }

    private func actionOrb<Dest: View>(
        title: String,
        icon: String,
        colors: [Color],
        shadowHex: UInt32,
        @ViewBuilder destination: () -> Dest
    ) -> some View {
        NavigationLink(destination: destination) {
            VStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: colors,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 54, height: 54)
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.65), Color.white.opacity(0.08)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1.2
                                )
                        )
                        .shadow(
                            color: Color(hex: shadowHex, opacity: colorScheme == .light ? 0.30 : 0.16),
                            radius: 10, x: 0, y: 5
                        )

                    Image(systemName: icon)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.white)
                }

                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(DS.ink)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Bento Section Header (Clean Editorial Typography, Zero Bar Spam)

    private func editorialHeader(
        title: String,
        trailingBadge: String? = nil,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) -> some View {
        HStack(alignment: .center) {
            Text(title)
                .font(.system(size: 17.5, weight: .bold, design: .rounded))
                .foregroundStyle(DS.ink)

            Spacer()

            if let actionTitle, let action {
                Button(action: action) {
                    HStack(spacing: 3) {
                        Text(actionTitle)
                            .font(.system(size: 12.5, weight: .semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(DS.cerulean)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(DS.ceruleanTint))
                }
                .buttonStyle(.plain)
            } else if let trailingBadge {
                Text(trailingBadge)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(DS.inkSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4.5)
                    .background(Capsule().fill(DS.surfaceMuted))
            }
        }
    }

    // MARK: - Sculpted Bento Today Presence Hub

    private func bentoTodayPresenceSection(_ data: DashboardData) -> some View {
        let hasMasuk = data.today.masuk != nil
        let hasPulang = data.today.pulang != nil
        let bothDone = hasMasuk && hasPulang
        let pastCheckInLock = data.shift.isPastCheckInLock
        let beforeCheckOut = data.shift.isBeforeCheckOut
        let checkoutWindowWithoutIn = !hasMasuk && !hasPulang && pastCheckInLock && !beforeCheckOut

        let liveLabel: String = bothDone
            ? "Selesai Hari Ini"
            : (hasPulang ? "Pulang Tercatat" : (hasMasuk ? "Sedang Bekerja" : (checkoutWindowWithoutIn ? "Jam Absen Pulang" : "Siap Presensi")))
        let liveColor: Color = (bothDone || hasPulang || checkoutWindowWithoutIn) ? DS.emerald : (hasMasuk ? DS.cerulean : DS.warning)
        let liveBg: Color = (bothDone || hasPulang || checkoutWindowWithoutIn) ? DS.emeraldTint : (hasMasuk ? DS.ceruleanTint : DS.warningTint)

        return VStack(alignment: .leading, spacing: 11) {
            editorialHeader(
                title: "Presensi Hari Ini",
                actionTitle: "Buka Peta",
                action: {
                    Haptics.light()
                    onOpenAttendance()
                }
            )

            VStack(spacing: 14) {
                // Status + Shift Pill Bar
                HStack(alignment: .center, spacing: 8) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(liveColor)
                            .frame(width: 7, height: 7)
                            .overlay(Circle().stroke(liveColor.opacity(0.32), lineWidth: 3))
                        Text(liveLabel)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(liveColor)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(liveBg))

                    Spacer()

                    HStack(spacing: 5) {
                        Image(systemName: "clock")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(DS.inkTertiary)
                        Text("\(data.shift.name) · \(data.shift.schedule)")
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(DS.inkSecondary)
                            .monospacedDigit()
                            .lineLimit(1)
                    }
                }

                // Dual Sculpted Bento Punch Tiles (Masuk & Pulang)
                HStack(spacing: 10) {
                    bentoPunchTile(
                        title: "Absen Masuk",
                        icon: "arrow.down.left.circle.fill",
                        punch: data.today.masuk,
                        accent: DS.cerulean,
                        tintBg: colorScheme == .light ? Color(hex: 0xF0F7FF) : Color(hex: 0x15243A)
                    )

                    bentoPunchTile(
                        title: "Absen Pulang",
                        icon: "arrow.up.right.circle.fill",
                        punch: data.today.pulang,
                        accent: DS.emerald,
                        tintBg: colorScheme == .light ? Color(hex: 0xEDFCF5) : Color(hex: 0x122A23)
                    )
                }

                // Sleek Shift Progress Bar
                ShiftTimelineBar(
                    schedule: data.shift.schedule,
                    hasMasuk: hasMasuk,
                    hasPulang: hasPulang,
                    masukJam: data.today.masuk?.jam,
                    pulangJam: data.today.pulang?.jam
                )
                .padding(.top, 2)

                // Tactile Pill CTA Button with White Circular Arrow Orb
                if !hasPulang {
                    let isCheckIn = !hasMasuk && !pastCheckInLock
                    let gradColors: [Color] = isCheckIn
                        ? [Color(hex: 0x2FA8FF), Color(hex: 0x1275E8)]
                        : [Color(hex: 0x1ED898), Color(hex: 0x07A674)]
                    let glowColor = isCheckIn ? Color(hex: 0x1882F5) : Color(hex: 0x0FB87E)

                    Button {
                        Haptics.medium()
                        onOpenAttendance()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: isCheckIn ? "camera.viewfinder" : "rectangle.portrait.and.arrow.right")
                                .font(.system(size: 15, weight: .bold))
                            Text(isCheckIn ? "Absen Masuk Sekarang" : "Absen Pulang Sekarang")
                                .font(.system(size: 14.5, weight: .bold))
                            Spacer()
                            ZStack {
                                Circle()
                                    .fill(Color.white.opacity(0.24))
                                    .frame(width: 28, height: 28)
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 12, weight: .heavy))
                            }
                        }
                        .foregroundStyle(.white)
                        .padding(.leading, 16)
                        .padding(.trailing, 9)
                        .frame(height: 48)
                        .background(
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: gradColors,
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                        )
                        .shadow(
                            color: glowColor.opacity(colorScheme == .light ? 0.30 : 0.16),
                            radius: 12, x: 0, y: 6
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(DS.surface)
                    .shadow(
                        color: colorScheme == .light ? Color(hex: 0x0E3A78, opacity: 0.065) : .clear,
                        radius: 16, x: 0, y: 6
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(DS.border.opacity(0.85), lineWidth: 0.8)
            )
        }
    }

    private func bentoPunchTile(
        title: String,
        icon: String,
        punch: AttendancePunch?,
        accent: Color,
        tintBg: Color
    ) -> some View {
        let isRecorded = punch != nil
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(isRecorded ? accent : DS.inkTertiary)
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(DS.inkSecondary)
                    .lineLimit(1)
            }

            if let punch {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(FormatHelper.shortTime(punch.jam))
                        .font(.system(size: 23, weight: .bold, design: .rounded))
                        .foregroundStyle(DS.ink)
                        .monospacedDigit()
                    Text("WIB")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(DS.inkSecondary)
                }

                VerifBadge(status: punch.verif)
            } else {
                Text("--:--")
                    .font(.system(size: 23, weight: .bold, design: .rounded))
                    .foregroundStyle(DS.inkTertiary)
                    .monospacedDigit()

                Text("Belum absen")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(DS.inkTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(13)
        .background(
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .fill(isRecorded ? tintBg : DS.surfaceMuted.opacity(0.72))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .strokeBorder(
                    isRecorded ? accent.opacity(0.18) : DS.border.opacity(0.6),
                    lineWidth: 0.8
                )
        )
    }

    // MARK: - Apple Fitness / Huawei Health Bento Attendance Grid

    private func bentoAttendanceSummarySection(_ summary: AttendanceSummary) -> some View {
        let ratio = summary.totalHariKerja > 0
            ? Double(summary.jumlahHadir) / Double(summary.totalHariKerja)
            : 0.0
        let clamped = min(max(ratio, 0), 1)
        let pct = Int((clamped * 100).rounded())
        let ringColors: [Color] = pct >= 85
            ? [Color(hex: 0x2CE6AE), Color(hex: 0x09B382)]
            : (pct >= 60 ? [Color(hex: 0x35B2FF), Color(hex: 0x1674EB)] : [Color(hex: 0xFFB830), Color(hex: 0xF57C00)])

        return VStack(alignment: .leading, spacing: 11) {
            editorialHeader(
                title: "Ringkasan Kehadiran",
                trailingBadge: summary.periode
            )

            HStack(alignment: .center, spacing: 11) {
                // Left Hero Bento Tile: Thick Luminous Gradient Ring
                VStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .stroke(DS.surfaceMuted, lineWidth: 11)
                            .frame(width: 96, height: 96)

                        Circle()
                            .trim(from: 0, to: clamped)
                            .stroke(
                                AngularGradient(
                                    gradient: Gradient(colors: ringColors + [ringColors.first ?? DS.cerulean]),
                                    center: .center,
                                    startAngle: .degrees(-90),
                                    endAngle: .degrees(270)
                                ),
                                style: StrokeStyle(lineWidth: 11, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .frame(width: 96, height: 96)

                        VStack(spacing: 0) {
                            Text("\(pct)%")
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .foregroundStyle(DS.ink)
                                .monospacedDigit()
                            Text("Hadir")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(DS.inkSecondary)
                        }
                    }

                    Text("\(summary.jumlahHadir) dari \(summary.totalHariKerja) hari")
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(DS.inkSecondary)
                        .monospacedDigit()
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.vertical, 16)
                .padding(.horizontal, 12)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: colorScheme == .light
                                    ? [Color.white, Color(hex: 0xF4F9FF)]
                                    : [DS.surface, Color(hex: 0x132036)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .shadow(
                            color: colorScheme == .light ? Color(hex: 0x0E3A78, opacity: 0.06) : .clear,
                            radius: 14, x: 0, y: 5
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(DS.border.opacity(0.85), lineWidth: 0.8)
                )

                // Right Column: 2 Sculpted Micro Bento Tiles + 1 Wide Discipline Tile
                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        bentoStatChip(
                            icon: "checkmark.seal.fill",
                            label: "Hadir",
                            value: "\(summary.jumlahHadir)",
                            unit: "hr",
                            accent: DS.cerulean,
                            bg: colorScheme == .light ? Color(hex: 0xEEF6FF) : Color(hex: 0x15253D)
                        )

                        bentoStatChip(
                            icon: "calendar.badge.checkmark",
                            label: "Cuti/Izin",
                            value: "\(summary.jumlahIzinSakit)",
                            unit: "hr",
                            accent: DS.emerald,
                            bg: colorScheme == .light ? Color(hex: 0xEAFBF3) : Color(hex: 0x122B24)
                        )
                    }

                    // Bottom wide discipline / late telemetry tile
                    let isLate = summary.totalMenitTerlambat > 0
                    let lateAccent = isLate ? DS.warning : DS.emerald
                    let lateBg = isLate
                        ? (colorScheme == .light ? Color(hex: 0xFFF8EB) : Color(hex: 0x2C2211))
                        : (colorScheme == .light ? Color(hex: 0xEAFBF3) : Color(hex: 0x122B24))

                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(lateAccent.opacity(0.16))
                                .frame(width: 34, height: 34)
                            Image(systemName: isLate ? "clock.badge.exclamationmark.fill" : "sparkles")
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundStyle(lateAccent)
                        }

                        VStack(alignment: .leading, spacing: 1) {
                            Text(isLate ? "Terlambat" : "Kedisiplinan")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(DS.inkSecondary)
                            HStack(alignment: .firstTextBaseline, spacing: 3) {
                                Text(isLate ? "\(summary.totalMenitTerlambat)" : "Tepat Waktu")
                                    .font(.system(size: isLate ? 18 : 14, weight: .bold, design: .rounded))
                                    .foregroundStyle(isLate ? DS.warning : DS.emerald)
                                    .monospacedDigit()
                                if isLate {
                                    Text("menit")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(DS.inkSecondary)
                                }
                            }
                        }

                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 11)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(lateBg)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(lateAccent.opacity(0.20), lineWidth: 0.8)
                    )
                }
                .frame(maxWidth: .infinity)
                .frame(minWidth: 188)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func bentoStatChip(
        icon: String,
        label: String,
        value: String,
        unit: String,
        accent: Color,
        bg: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                Circle()
                    .fill(accent.opacity(0.15))
                    .frame(width: 28, height: 28)
                Image(systemName: icon)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(accent)
            }

            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 2.5) {
                    Text(value)
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                        .foregroundStyle(DS.ink)
                        .monospacedDigit()
                    Text(unit)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(DS.inkSecondary)
                }
                Text(label)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DS.inkSecondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(bg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(accent.opacity(0.18), lineWidth: 0.8)
        )
    }

    // MARK: - App Store / Apple News Editorial Spotlight Card

    private func editorialAnnouncementSection(_ item: AnnouncementItem) -> some View {
        let isUrgent = item.jenis.lowercased() == "urgent"
        let accent = isUrgent ? DS.danger : DS.cerulean
        let pillBg = isUrgent ? DS.dangerTint : DS.ceruleanTint

        return VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text("Pengumuman")
                    .font(.system(size: 17.5, weight: .bold, design: .rounded))
                    .foregroundStyle(DS.ink)
                Spacer()
                NavigationLink {
                    AnnouncementsView()
                } label: {
                    HStack(spacing: 3) {
                        Text("Lihat Semua")
                            .font(.system(size: 12.5, weight: .semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(DS.cerulean)
                }
                .buttonStyle(.plain)
            }

            NavigationLink {
                AnnouncementsView()
            } label: {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top, spacing: 14) {
                        VStack(alignment: .leading, spacing: 7) {
                            HStack(spacing: 6) {
                                HStack(spacing: 4) {
                                    Image(systemName: isUrgent ? "flame.fill" : "megaphone.fill")
                                        .font(.system(size: 9.5, weight: .bold))
                                    Text(item.jenisLabel.uppercased())
                                        .font(.system(size: 9.5, weight: .heavy))
                                        .tracking(0.8)
                                }
                                .foregroundStyle(accent)
                                .padding(.horizontal, 8.5)
                                .padding(.vertical, 3.5)
                                .background(Capsule().fill(pillBg))

                                Text(item.createdAtLabel)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(DS.inkTertiary)
                                    .lineLimit(1)
                            }

                            Text(item.judul)
                                .font(.system(size: 15.5, weight: .bold))
                                .foregroundStyle(DS.ink)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)

                            if !item.snippet.isEmpty {
                                Text(item.snippet)
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(DS.inkSecondary)
                                    .lineSpacing(2)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                        }

                        Spacer(minLength: 0)

                        if let img = item.gambarURL, !img.isEmpty {
                            FaceThumbnail(urlString: img, size: 78, cornerRadius: 16, fallbackIcon: "megaphone")
                                .shadow(color: Color.black.opacity(0.10), radius: 6, y: 3)
                        }
                    }

                    HStack(spacing: 5) {
                        Text("Baca selengkapnya")
                            .font(.system(size: 12, weight: .bold))
                        Image(systemName: "arrow.right")
                            .font(.system(size: 10.5, weight: .bold))
                    }
                    .foregroundStyle(accent)
                }
                .padding(16)
                .background(
                    ZStack {
                        DS.surface
                        RadialGradient(
                            colors: [accent.opacity(colorScheme == .light ? 0.065 : 0.12), Color.clear],
                            center: .topLeading,
                            startRadius: 4,
                            endRadius: 210
                        )
                    }
                )
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(DS.border.opacity(0.85), lineWidth: 0.8)
                )
                .shadow(
                    color: colorScheme == .light ? Color(hex: 0x0E3A78, opacity: 0.06) : .clear,
                    radius: 15, x: 0, y: 6
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var loadingSkeleton: some View {
        VStack(spacing: 16) {
            RoundedRectangle(cornerRadius: 24).fill(DS.surfaceMuted).frame(height: 190)
            HStack(spacing: 16) {
                ForEach(0..<4, id: \.self) { _ in
                    VStack(spacing: 8) {
                        Circle().fill(DS.surfaceMuted).frame(width: 54, height: 54)
                        RoundedRectangle(cornerRadius: 4).fill(DS.surfaceMuted).frame(width: 48, height: 10)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            RoundedRectangle(cornerRadius: 24).fill(DS.surfaceMuted).frame(height: 190)
            RoundedRectangle(cornerRadius: 22).fill(DS.surfaceMuted).frame(height: 150)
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
            networkMonitor.markConnectionHealthy()
        } catch {
            if error is CancellationError { return }
            authStore.handleUnauthorizedIfNeeded(error)
            if let apiErr = error as? APIError, case .network = apiErr {
                networkMonitor.reportUnstableConnection()
            }
            errorMessage = error.localizedDescription
        }
    }
}
