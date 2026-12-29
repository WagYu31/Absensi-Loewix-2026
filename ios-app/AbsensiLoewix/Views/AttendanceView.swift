import CoreLocation
import MapKit
import SwiftUI
import UIKit

struct AttendanceView: View {
    @EnvironmentObject private var authStore: AuthStore
    @EnvironmentObject private var networkMonitor: NetworkMonitor
    @EnvironmentObject private var checkoutReminder: CheckoutReminderManager
    @StateObject private var locationManager = LocationManager()

    @State private var statusData: TodayStatusData?
    @State private var now = Date()
    @State private var isLoading = false
    @State private var isSubmitting = false
    @State private var pendingPunchType: String?
    @State private var capturedImage: UIImage?
    @State private var capturedLivenessPassed = false
    @State private var showCamera = false
    @State private var showFaceVerify = false
    @State private var showFaceEnroll = false
    @State private var isEnrollingFace = false
    @State private var showConfirmSheet = false
    @State private var confirmErrorText: String?
    @State private var noticeText: String?
    @State private var noticeTone: InlineNotice.Tone = .info
    @State private var isFollowingUser: Bool = true
    @State private var mapFocusTarget: GeofenceMapFocus = .followUser
    @State private var mapFocusTrigger: Int = 0

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private static let clockFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        f.timeZone = TimeZone(identifier: "Asia/Jakarta")
        return f
    }()

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "id_ID")
        f.dateFormat = "EEEE, dd MMMM yyyy"
        f.timeZone = TimeZone(identifier: "Asia/Jakarta")
        return f
    }()

    private var hasMasuk: Bool { statusData?.today.masuk != nil }
    private var hasPulang: Bool { statusData?.today.pulang != nil }
    private var radiusMeters: Double { statusData?.geofence.radiusMeters ?? 150 }
    private var faceVerif: FaceVerificationInfo? { statusData?.faceVerification }

    private var officeCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(
            latitude: statusData?.geofence.officeLat ?? -6.130189784035325,
            longitude: statusData?.geofence.officeLon ?? 106.75142085117402
        )
    }

    private var isInRadius: Bool? {
        guard let d = locationManager.distanceToOfficeMeters else { return nil }
        return d <= radiusMeters
    }

    private var formattedDistance: String? {
        guard let dist = locationManager.distanceToOfficeMeters else { return nil }
        if dist >= 1000 {
            let km = dist / 1000.0
            if km >= 100 {
                let nf = NumberFormatter()
                nf.numberStyle = .decimal
                nf.groupingSeparator = "."
                nf.maximumFractionDigits = 0
                let str = nf.string(from: NSNumber(value: km.rounded())) ?? "\(Int(km.rounded()))"
                return "\(str) km"
            }
            return String(format: "%.1f km", km).replacingOccurrences(of: ".", with: ",")
        }
        return "\(Int(dist.rounded())) m"
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 15) {
                    geofenceMapHeroCard
                    compactClockShiftCard

                    if let noticeText {
                        InlineNotice(text: noticeText, tone: noticeTone)
                    }

                    if let fv = faceVerif, fv.isActive {
                        faceVerificationBannerCard(fv)
                    }

                    primaryActionBlock
                    todayTimelineLogCard
                }
                .padding(.horizontal, DS.pagePadding)
                .padding(.top, 6)
                .padding(.bottom, 28)
            }
            .background(DS.canvas.ignoresSafeArea())
            .navigationTitle("Presensi")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                locationManager.refreshOnce()
                await loadStatus()
            }
            .onReceive(ticker) { now = $0 }
            .task {
                locationManager.requestAndStart()
                await loadStatus()
            }
            .onDisappear { locationManager.stop() }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPicker(selectedImage: $capturedImage)
                    .ignoresSafeArea()
            }
            .fullScreenCover(isPresented: $showFaceVerify) {
                FaceScannerView(
                    mode: .verify(punchLabel: pendingPunchType == "pulang" ? "Absen Pulang" : "Absen Masuk"),
                    authToken: authStore.token,
                    onVerifyComplete: { image, livenessOK in
                        capturedLivenessPassed = livenessOK
                        capturedImage = image
                    }
                )
            }
            .fullScreenCover(isPresented: $showFaceEnroll) {
                FaceScannerView(
                    mode: .enroll,
                    onEnrollComplete: { photos in
                        Task { await uploadFaceEnrollment(photos) }
                    }
                )
            }
            .onChange(of: capturedImage) { newImage in
                if newImage != nil {
                    confirmErrorText = nil
                    showConfirmSheet = true
                }
            }
            .sheet(isPresented: $showConfirmSheet, onDismiss: {
                if !isSubmitting {
                    capturedImage = nil
                    capturedLivenessPassed = false
                    confirmErrorText = nil
                }
            }) {
                confirmSelfieSheet
            }
            .onReceive(NotificationCenter.default.publisher(for: .loewixNetworkRecovered)) { _ in
                Task { await loadStatus() }
            }
        }
    }

    // MARK: - Live Interactive Geofence Map Hero

    private var geofenceMapHeroCard: some View {
        let statusColor: Color = {
            if locationManager.errorMessage != nil { return DS.danger }
            if let inside = isInRadius { return inside ? DS.emerald : DS.warning }
            return DS.cerulean
        }()
        let statusLabel: String = {
            if locationManager.errorMessage != nil { return "GPS Nonaktif" }
            if let inside = isInRadius { return inside ? "Dalam Radius" : "Di Luar Radius" }
            return "Mencari GPS..."
        }()

        return ZStack {
            // Real Apple Maps view with Animated Walking Person Pin, Compass Beam, Office Pin,
            // Geofence Radius Circle & Google-Maps-style Live Auto-Follow Camera
            AttendanceGeofenceMapView(
                officeCoordinate: officeCoordinate,
                userCoordinate: locationManager.coordinate,
                userHeading: locationManager.headingDegrees,
                isUserMoving: locationManager.isMoving,
                radiusMeters: radiusMeters,
                isInRadius: isInRadius ?? false,
                isFollowingUser: $isFollowingUser,
                focusTarget: mapFocusTarget,
                focusTrigger: mapFocusTrigger
            )
            .frame(height: 262)

            // Subtle top & bottom gradient scrims for crisp floating HUD legibility
            VStack {
                LinearGradient(
                    colors: [Color.black.opacity(0.20), Color.clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 54)
                Spacer()
                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.28)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 68)
            }
            .allowsHitTesting(false)

            // Floating HUD Overlay (Apple Maps / Uber Frosted Glass Style)
            VStack {
                // Top Floating Row: Geofence Status Pill + Radius Badge
                HStack(alignment: .center, spacing: 8) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 8, height: 8)
                            .overlay(
                                Circle()
                                    .stroke(statusColor.opacity(0.35), lineWidth: 3)
                            )

                        Text(statusLabel)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(DS.ink)

                        if let dist = formattedDistance {
                            Text("·")
                                .foregroundStyle(DS.inkTertiary)
                            Text(dist)
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(statusColor)
                        }
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6.5)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.65), lineWidth: 0.8))
                    .shadow(color: Color.black.opacity(0.10), radius: 6, y: 2)

                    Spacer(minLength: 4)

                    HStack(spacing: 4) {
                        Image(systemName: "circle.dashed")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(DS.cerulean)
                        Text("\(Int(radiusMeters)) m")
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(DS.ink)
                    }
                    .padding(.horizontal, 9.5)
                    .padding(.vertical, 6.5)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.65), lineWidth: 0.8))
                    .shadow(color: Color.black.opacity(0.10), radius: 6, y: 2)
                }

                Spacer()

                // Bottom Floating Row: Live Address Capsule + Map Focus Controls
                HStack(alignment: .bottom, spacing: 10) {
                    HStack(spacing: 7) {
                        Image(systemName: locationManager.errorMessage != nil ? "location.slash.fill" : "mappin.and.ellipse")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(statusColor)

                        Text(locationManager.errorMessage ?? locationManager.addressText)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(DS.ink)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.65), lineWidth: 0.8)
                    )
                    .shadow(color: Color.black.opacity(0.10), radius: 6, y: 2)

                    // Floating Apple-Maps / Google-Maps style controls
                    HStack(spacing: 6) {
                        mapControlButton(
                            icon: "building.2.fill",
                            tint: !isFollowingUser && mapFocusTarget == .office ? .white : DS.cerulean,
                            isActive: !isFollowingUser && mapFocusTarget == .office,
                            activeColor: DS.cerulean,
                            accessibility: "Fokus Titik Kantor & Radius"
                        ) {
                            Haptics.light()
                            isFollowingUser = false
                            mapFocusTarget = .office
                            mapFocusTrigger += 1
                        }

                        mapControlButton(
                            icon: isFollowingUser ? "location.fill" : "location",
                            tint: isFollowingUser ? .white : DS.emerald,
                            isActive: isFollowingUser,
                            activeColor: DS.emerald,
                            accessibility: "Ikuti Posisi Saya (Live)"
                        ) {
                            Haptics.light()
                            isFollowingUser = true
                            mapFocusTarget = .followUser
                            mapFocusTrigger += 1
                            if locationManager.coordinate == nil {
                                locationManager.refreshOnce()
                            }
                        }

                        Button {
                            Haptics.light()
                            locationManager.refreshOnce()
                        } label: {
                            Group {
                                if locationManager.isLocating {
                                    ProgressView().controlSize(.mini)
                                } else {
                                    Image(systemName: "arrow.clockwise")
                                        .font(.system(size: 12.5, weight: .bold))
                                        .foregroundStyle(DS.ink)
                                }
                            }
                            .frame(width: 34, height: 34)
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.65), lineWidth: 0.8))
                            .shadow(color: Color.black.opacity(0.10), radius: 5, y: 2)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Perbarui Lokasi")
                    }
                }
            }
            .padding(12)
        }
        .frame(height: 262)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(DS.border, lineWidth: 0.9)
        )
        .shadow(color: Color(hex: 0x0B2B5C, opacity: 0.08), radius: 14, y: 6)
    }

    private func mapControlButton(
        icon: String,
        tint: Color,
        isActive: Bool = false,
        activeColor: Color = DS.cerulean,
        accessibility: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 12.5, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background {
                    if isActive {
                        Circle().fill(activeColor)
                    } else {
                        Circle().fill(.ultraThinMaterial)
                    }
                }
                .overlay(Circle().strokeBorder(Color.white.opacity(isActive ? 0.85 : 0.65), lineWidth: 0.8))
                .shadow(color: (isActive ? activeColor : Color.black).opacity(isActive ? 0.30 : 0.10), radius: 6, y: 2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibility)
    }

    // MARK: - Compact Precision Clock & Shift Progress Card

    private var compactClockShiftCard: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(DS.emerald)
                            .frame(width: 6.5, height: 6.5)
                        Text("WAKTU SERVER WIB")
                            .font(.system(size: 10, weight: .heavy))
                            .tracking(0.9)
                            .foregroundStyle(DS.inkSecondary)
                    }

                    Text(Self.clockFormatter.string(from: now))
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .tracking(-1.0)
                        .monospacedDigit()
                        .foregroundStyle(DS.ink)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 5) {
                    if let shift = statusData?.shift {
                        Text(shift.name)
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(DS.cerulean)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(DS.ceruleanTint))
                    }

                    Text(Self.dateFormatter.string(from: now))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(DS.inkSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }

            if let shift = statusData?.shift {
                ShiftTimelineBar(
                    schedule: shift.schedule,
                    hasMasuk: hasMasuk,
                    hasPulang: hasPulang,
                    masukJam: statusData?.today.masuk?.jam,
                    pulangJam: statusData?.today.pulang?.jam
                )
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 15)
        .background(DS.surface)
        .overlay(alignment: .top) {
            LinearGradient(
                colors: (hasMasuk && hasPulang)
                    ? [Color(hex: 0x16D296), Color(hex: 0x08B281)]
                    : [Color(hex: 0x35A7FF), Color(hex: 0x1882F5)],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(height: 3.5)
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(DS.border, lineWidth: 0.75)
        )
        .shadow(color: Color(hex: 0x1864C8, opacity: 0.05), radius: 10, y: 4)
    }

    // MARK: - Face Verification Status Card (Visible Only When Enabled for User)

    private func faceVerificationBannerCard(_ fv: FaceVerificationInfo) -> some View {
        let modeBadgeText = fv.isStrict ? "WAJIB" : "UJI COBA"
        let modeBadgeColor: Color = fv.isStrict ? DS.cerulean : DS.warning
        let modeBadgeBg: Color = fv.isStrict ? DS.ceruleanTint : DS.warningTint

        let statusColor: Color = {
            if fv.isApproved { return DS.emerald }
            if fv.isPending { return DS.warning }
            if fv.isRejected { return DS.danger }
            return DS.cerulean
        }()

        let statusTitle: String = {
            if fv.isApproved { return "Wajah Terverifikasi" }
            if fv.isPending { return "Menunggu Persetujuan HR" }
            if fv.isRejected { return "Pendaftaran Wajah Ditolak" }
            return "Daftarkan Wajah Anda"
        }()

        return VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(statusColor.opacity(0.14))
                        .frame(width: 40, height: 40)
                    Image(systemName: fv.isApproved ? "checkmark.shield.fill" : (fv.isPending ? "hourglass.circle.fill" : "faceid"))
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(statusColor)
                }

                VStack(alignment: .leading, spacing: 2.5) {
                    HStack(spacing: 6) {
                        Text(statusTitle)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(DS.ink)

                        Text(modeBadgeText)
                            .font(.system(size: 9.5, weight: .heavy))
                            .tracking(0.6)
                            .foregroundStyle(modeBadgeColor)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(modeBadgeBg))
                    }

                    if let notice = fv.notice, !notice.isEmpty {
                        Text(notice)
                            .font(.system(size: 11.5))
                            .foregroundStyle(DS.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: 0)
            }

            if fv.mustEnroll {
                Button {
                    Haptics.medium()
                    showFaceEnroll = true
                } label: {
                    HStack(spacing: 7) {
                        if isEnrollingFace {
                            ProgressView().tint(.white).controlSize(.small)
                            Text("Mengunggah Wajah...")
                        } else {
                            Image(systemName: "faceid")
                            Text(fv.isRejected ? "Daftar Ulang Wajah (3 Pose)" : "Daftarkan Wajah Sekarang")
                        }
                    }
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: 0x2FA0FF), Color(hex: 0x1277EB)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    )
                }
                .buttonStyle(.plain)
                .disabled(isEnrollingFace)
            } else if fv.isPending {
                HStack(spacing: 8) {
                    if let frontURL = fv.photoFront, !frontURL.isEmpty {
                        FaceThumbnail(urlString: frontURL, size: 34, cornerRadius: 8)
                    }
                    Text("Profil wajah akan otomatis aktif & terkunci setelah HR klik Approve.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(DS.inkSecondary)
                    Spacer(minLength: 4)
                    Button {
                        Haptics.light()
                        Task { await loadStatus() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(DS.cerulean)
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(DS.ceruleanTint))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(DS.surfaceMuted)
                )
            }
        }
        .loewixCard(padding: 14)
    }

    // MARK: - Single Focused Action CTA

    @ViewBuilder
    private var primaryActionBlock: some View {
        if hasMasuk && hasPulang {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(DS.emerald)
                        .frame(width: 34, height: 34)
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Presensi Hari Ini Lengkap")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(DS.ink)
                    Text("Absen masuk dan pulang sudah tercatat di sistem.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(DS.inkSecondary)
                }
                Spacer()
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: DS.radiusCard, style: .continuous)
                    .fill(DS.emeraldTint)
            )
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusCard, style: .continuous)
                    .strokeBorder(DS.emerald.opacity(0.28), lineWidth: 0.9)
            )
        } else if hasPulang {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(DS.emerald)
                        .frame(width: 34, height: 34)
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Absen Pulang Tercatat")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(DS.ink)
                    Text("Presensi pulang hari ini sudah tersimpan (tanpa catatan absen masuk).")
                        .font(.system(size: 12.5))
                        .foregroundStyle(DS.inkSecondary)
                }
                Spacer()
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: DS.radiusCard, style: .continuous)
                    .fill(DS.emeraldTint)
            )
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusCard, style: .continuous)
                    .strokeBorder(DS.emerald.opacity(0.28), lineWidth: 0.9)
            )
        } else if !hasMasuk && !(statusData?.shift.isPastCheckInLock ?? false) {
            let faceBlocked = (faceVerif?.isStrict == true && faceVerif?.canPunchNow == false)
            let useFaceScanner = (faceVerif?.isActive == true && faceVerif?.isApproved == true)
            VStack(spacing: 7) {
                Button {
                    Haptics.medium()
                    startPunchFlow(type: "masuk")
                } label: {
                    Label(
                        faceBlocked ? "Selesaikan Verifikasi Wajah Dulu" : (useFaceScanner ? "Scan Wajah & Absen Masuk" : "Absen Masuk (Check-In)"),
                        systemImage: useFaceScanner ? "faceid" : "camera.viewfinder"
                    )
                }
                .buttonStyle(LoewixPrimaryButtonStyle(tone: .cerulean))
                .disabled(faceBlocked || isSubmitting || isEnrollingFace)

                if isInRadius == false {
                    Text("Di luar radius \(Int(radiusMeters)) m — presensi tetap bisa dikirim dan akan diverifikasi HR.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(DS.inkSecondary)
                        .multilineTextAlignment(.center)
                }
            }
        } else {
            let missedMorningIn = !hasMasuk && (statusData?.shift.isPastCheckInLock ?? false)
            let shiftLocked = statusData?.shift.isBeforeCheckOut ?? false
            let faceBlocked = (faceVerif?.isStrict == true && faceVerif?.canPunchNow == false)
            let locked = shiftLocked || faceBlocked
            let useFaceScanner = (faceVerif?.isActive == true && faceVerif?.isApproved == true)
            VStack(spacing: 8) {
                if missedMorningIn {
                    let lim = statusData?.shift.checkInLimit ?? "10:00"
                    let minOut = statusData?.shift.minCheckOutTime ?? "15:00"
                    InlineNotice(
                        text: shiftLocked
                            ? "Batas absen masuk (\(lim) WIB) telah terlewat. Anda tetap dapat melakukan Absen Pulang mulai pukul \(minOut) WIB."
                            : "Absen masuk pagi (\(lim) WIB) terlewat — silakan tetap lakukan Absen Pulang agar kehadiran hari ini tercatat.",
                        tone: .warning
                    )
                }
                Button {
                    Haptics.medium()
                    startPunchFlow(type: "pulang")
                } label: {
                    Label(
                        shiftLocked
                            ? "Belum Jam Absen Pulang"
                            : (faceBlocked ? "Selesaikan Verifikasi Wajah Dulu" : (useFaceScanner ? "Scan Wajah & Absen Pulang" : "Absen Pulang (Check-Out)")),
                        systemImage: useFaceScanner ? "faceid" : "rectangle.portrait.and.arrow.right"
                    )
                }
                .buttonStyle(LoewixPrimaryButtonStyle(tone: .emerald))
                .disabled(locked || isSubmitting || isEnrollingFace)

                if shiftLocked, let minOut = statusData?.shift.minCheckOutTime {
                    Text("Absen pulang dibuka mulai pukul \(minOut) WIB.")
                        .font(.system(size: 12))
                        .foregroundStyle(DS.inkSecondary)
                } else if isInRadius == false {
                    Text("Di luar radius \(Int(radiusMeters)) m — presensi tetap bisa dikirim dan akan diverifikasi HR.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(DS.inkSecondary)
                        .multilineTextAlignment(.center)
                }
            }
        }
    }

    // MARK: - Vertical Connected Timeline Log

    private var todayTimelineLogCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            LoewixSectionHeader(title: "Catatan Hari Ini", dotColor: DS.cerulean)

            VStack(spacing: 0) {
                timelineRow(
                    title: "Absen Masuk",
                    punch: statusData?.today.masuk,
                    accent: DS.cerulean,
                    showBottomLine: true
                )
                timelineRow(
                    title: "Absen Pulang",
                    punch: statusData?.today.pulang,
                    accent: DS.emerald,
                    showBottomLine: false
                )
            }
            .loewixCard(padding: 16)
        }
    }

    private func timelineRow(
        title: String,
        punch: AttendancePunch?,
        accent: Color,
        showBottomLine: Bool
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Circle()
                    .fill(punch != nil ? accent : DS.surfaceMuted)
                    .frame(width: 11, height: 11)
                    .overlay(
                        Circle()
                            .strokeBorder(punch != nil ? accent.opacity(0.28) : DS.border, lineWidth: 3)
                            .frame(width: 17, height: 17)
                    )
                    .padding(.top, 18)

                if showBottomLine {
                    Rectangle()
                        .fill(DS.border)
                        .frame(width: 1.5)
                        .frame(minHeight: 46)
                        .padding(.top, 6)
                }
            }
            .frame(width: 18)

            FaceThumbnail(
                urlString: punch?.photoURL,
                size: 50,
                cornerRadius: 12,
                fallbackIcon: punch == nil ? "clock" : "person.crop.square"
            )

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .center) {
                    Text(title)
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundStyle(DS.ink)
                    Spacer()
                    if let punch {
                        VerifBadge(status: punch.verif)
                    }
                }

                if let punch {
                    Text("\(punch.jam) WIB")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(accent)
                        .monospacedDigit()
                    Text(punch.lokasiAbsen.isEmpty ? "Lokasi tidak tercatat" : punch.lokasiAbsen)
                        .font(.system(size: 12))
                        .foregroundStyle(DS.inkSecondary)
                        .lineLimit(2)
                } else {
                    Text("Belum melakukan presensi")
                        .font(.system(size: 13))
                        .foregroundStyle(DS.inkTertiary)
                }
            }
            .padding(.bottom, showBottomLine ? 16 : 2)
        }
    }

    // MARK: - Confirm Selfie Sheet

    private var confirmSelfieSheet: some View {
        let isCheckout = pendingPunchType == "pulang"
        let toneColor = isCheckout ? DS.emerald : DS.cerulean
        return NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if let image = capturedImage {
                        ZStack(alignment: .bottom) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 214, height: 274, alignment: .center)
                                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                                        .strokeBorder(
                                            capturedLivenessPassed ? DS.emerald.opacity(0.65) : DS.border,
                                            lineWidth: capturedLivenessPassed ? 2 : 1
                                        )
                                )
                                .shadow(
                                    color: (capturedLivenessPassed ? DS.emerald : .black).opacity(0.16),
                                    radius: 16,
                                    y: 8
                                )

                            if capturedLivenessPassed {
                                HStack(spacing: 5) {
                                    Image(systemName: "checkmark.seal.fill")
                                        .font(.system(size: 11.5, weight: .bold))
                                    Text("Liveness Terverifikasi")
                                        .font(.system(size: 11.5, weight: .bold))
                                }
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(DS.emerald))
                                .shadow(color: DS.emerald.opacity(0.35), radius: 8, y: 3)
                                .offset(y: 12)
                            }
                        }
                        .padding(.top, 6)
                        .padding(.bottom, capturedLivenessPassed ? 10 : 2)
                    }

                    VStack(spacing: 0) {
                        HStack(spacing: 12) {
                            Image(systemName: isCheckout ? "rectangle.portrait.and.arrow.right.fill" : "camera.viewfinder")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(toneColor)
                                .frame(width: 34, height: 34)
                                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(toneColor.opacity(0.12)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Jenis Presensi")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(DS.inkSecondary)
                                Text(isCheckout ? "Absen Pulang" : "Absen Masuk")
                                    .font(.system(size: 14.5, weight: .bold))
                                    .foregroundStyle(toneColor)
                            }
                            Spacer()
                        }
                        .padding(14)

                        Divider().overlay(DS.border).padding(.leading, 60)

                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "mappin.and.ellipse")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(DS.cerulean)
                                .frame(width: 34, height: 34)
                                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(DS.cerulean.opacity(0.12)))
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Lokasi Presensi")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(DS.inkSecondary)
                                Text(locationManager.addressText)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(DS.ink)
                                    .lineLimit(2)
                                if let dist = locationManager.distanceToOfficeMeters, let formatted = formattedDistance {
                                    let inRadius = dist <= radiusMeters
                                    Text(inRadius ? "Otomatis Terverifikasi (\(formatted))" : "Perlu Verifikasi Admin (\(formatted))")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(inRadius ? DS.emerald : DS.warning)
                                }
                            }
                            Spacer()
                        }
                        .padding(14)

                        if capturedLivenessPassed {
                            Divider().overlay(DS.border).padding(.leading, 60)

                            HStack(spacing: 12) {
                                Image(systemName: "faceid")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(DS.emerald)
                                    .frame(width: 34, height: 34)
                                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(DS.emerald.opacity(0.12)))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Verifikasi Wajah")
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundStyle(DS.inkSecondary)
                                    Text("Wajah & Liveness Siap Dikirim")
                                        .font(.system(size: 13.5, weight: .bold))
                                        .foregroundStyle(DS.emerald)
                                }
                                Spacer()
                            }
                            .padding(14)
                        }
                    }
                    .loewixCard(padding: 0)

                    if let confirmErrorText {
                        InlineNotice(text: confirmErrorText, tone: .error)
                    }

                    Button {
                        Task { await submitPunch() }
                    } label: {
                        if isSubmitting {
                            ProgressView().tint(.white)
                        } else {
                            HStack(spacing: 8) {
                                Image(systemName: "paperplane.fill")
                                    .font(.system(size: 14, weight: .bold))
                                Text("Kirim Presensi Sekarang")
                            }
                        }
                    }
                    .buttonStyle(LoewixPrimaryButtonStyle(tone: isCheckout ? .emerald : .cerulean))
                    .disabled(isSubmitting)
                    .padding(.top, 4)
                }
                .padding(DS.pagePadding)
            }
            .background(DS.canvas.ignoresSafeArea())
            .navigationTitle("Konfirmasi Presensi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Ulang") {
                        showConfirmSheet = false
                        confirmErrorText = nil
                        let usedLiveness = capturedLivenessPassed
                        capturedImage = nil
                        capturedLivenessPassed = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            if usedLiveness {
                                showFaceVerify = true
                            } else {
                                showCamera = true
                            }
                        }
                    }
                    .disabled(isSubmitting)
                }
            }
        }
    }

    // MARK: - Actions

    private func startPunchFlow(type: String) {
        noticeText = nil
        pendingPunchType = type
        capturedImage = nil
        capturedLivenessPassed = false

        if let fv = faceVerif, fv.isActive {
            if fv.isApproved {
                showFaceVerify = true
                return
            }
            if fv.isStrict {
                if fv.mustEnroll {
                    showFaceEnroll = true
                } else {
                    noticeTone = .warning
                    noticeText = fv.notice ?? "Menunggu persetujuan wajah dari HR/Admin."
                }
                return
            }
        }
        showCamera = true
    }

    private func uploadFaceEnrollment(_ photos: FaceEnrollPhotos) async {
        guard let token = authStore.token,
              let frontData = photos.front.jpegData(compressionQuality: 0.82) else { return }

        isEnrollingFace = true
        defer { isEnrollingFace = false }

        let leftData = photos.left?.jpegData(compressionQuality: 0.80)
        let rightData = photos.right?.jpegData(compressionQuality: 0.80)

        do {
            let res = try await APIClient.shared.enrollFace(
                token: token,
                frontData: frontData,
                leftData: leftData,
                rightData: rightData
            )
            Haptics.success()
            noticeTone = .success
            noticeText = res.message.isEmpty ? "Wajah berhasil didaftarkan! Menunggu persetujuan HR." : res.message
            await loadStatus()
        } catch {
            Haptics.error()
            authStore.handleUnauthorizedIfNeeded(error)
            noticeTone = .error
            noticeText = error.localizedDescription
        }
    }

    private func loadStatus() async {
        guard let token = authStore.token else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let data = try await APIClient.shared.fetchTodayAttendance(token: token)
            statusData = data
            if noticeTone == .error {
                noticeText = nil
            }
            networkMonitor.markConnectionHealthy()
            locationManager.updateOfficeGeofence(
                lat: data.geofence.officeLat,
                lon: data.geofence.officeLon
            )
            checkoutReminder.syncTodayAttendance(today: data.today, shift: data.shift)
        } catch {
            if error is CancellationError { return }
            authStore.handleUnauthorizedIfNeeded(error)
            if let apiErr = error as? APIError, case .network = apiErr {
                networkMonitor.reportUnstableConnection()
            }
            noticeTone = .error
            noticeText = error.localizedDescription
        }
    }

    private func submitPunch() async {
        guard let token = authStore.token,
              let type = pendingPunchType,
              let image = capturedImage,
              let jpeg = image.jpegData(compressionQuality: 0.85) else { return }

        confirmErrorText = nil
        isSubmitting = true
        defer { isSubmitting = false }

        do {
            let res = try await APIClient.shared.submitAttendance(
                token: token,
                type: type,
                imageData: jpeg,
                latitude: locationManager.coordinate?.latitude,
                longitude: locationManager.coordinate?.longitude,
                locationAddress: locationManager.addressText,
                deviceName: UIDevice.current.name,
                livenessPassed: capturedLivenessPassed ? true : nil
            )
            Haptics.success()
            networkMonitor.markConnectionHealthy()
            confirmErrorText = nil
            showConfirmSheet = false
            capturedImage = nil
            capturedLivenessPassed = false
            let verifLower = res.data.verif.lowercased()
            noticeTone = (verifLower == "yes" || verifLower == "diterima") ? .success : .warning
            noticeText = res.message.isEmpty ? "Presensi berhasil dicatat." : res.message
            await loadStatus()
        } catch {
            if error is CancellationError { return }
            Haptics.error()
            authStore.handleUnauthorizedIfNeeded(error)
            if let apiErr = error as? APIError, case .network = apiErr {
                networkMonitor.reportUnstableConnection()
            }
            // Pertahankan foto di sheet konfirmasi agar user bisa tekan Kirim Ulang tanpa scan wajah dari nol.
            confirmErrorText = error.localizedDescription
        }
    }
}

// MARK: - Live Google-Maps-Style Geofence Map (Animated Walking Person + Office Radius + Auto-Follow)

private enum GeofenceMapFocus: Equatable {
    case followUser
    case office
}

private final class OfficePinAnnotation: NSObject, MKAnnotation {
    @objc dynamic var coordinate: CLLocationCoordinate2D
    var title: String? = "Kantor Loewix"
    var subtitle: String?

    init(coordinate: CLLocationCoordinate2D, radiusMeters: Double) {
        self.coordinate = coordinate
        self.subtitle = "Zona presensi · Radius \(Int(radiusMeters)) m"
        super.init()
    }
}

private final class UserWalkerAnnotation: NSObject, MKAnnotation {
    @objc dynamic var coordinate: CLLocationCoordinate2D
    var title: String? = "Posisi Anda"
    var subtitle: String? = "GPS aktif"

    init(coordinate: CLLocationCoordinate2D) {
        self.coordinate = coordinate
        super.init()
    }
}

private struct AttendanceGeofenceMapView: UIViewRepresentable {
    let officeCoordinate: CLLocationCoordinate2D
    let userCoordinate: CLLocationCoordinate2D?
    let userHeading: Double?
    let isUserMoving: Bool
    let radiusMeters: Double
    let isInRadius: Bool
    @Binding var isFollowingUser: Bool
    let focusTarget: GeofenceMapFocus
    let focusTrigger: Int

    func makeCoordinator() -> Coordinator {
        Coordinator(isInRadius: isInRadius, isFollowingUser: $isFollowingUser)
    }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.showsUserLocation = false // Replaced with our animated UserWalkerAnnotationView!
        map.showsCompass = false
        map.showsScale = false
        map.isRotateEnabled = false
        map.isPitchEnabled = false
        map.pointOfInterestFilter = .excludingAll

        // Detect manual finger pan to pause auto-follow cleanly (just like Google Maps!)
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleUserPan(_:)))
        pan.delegate = context.coordinator
        map.addGestureRecognizer(pan)

        let initialCenter = userCoordinate ?? officeCoordinate
        let spanMeters = max(radiusMeters * 3.6, 380)
        map.setRegion(
            MKCoordinateRegion(center: initialCenter, latitudinalMeters: spanMeters, longitudinalMeters: spanMeters),
            animated: false
        )

        syncOfficeAndRadius(on: map, coordinator: context.coordinator)
        if let userCoord = userCoordinate {
            syncWalkerAndGuideLine(on: map, userCoord: userCoord, coordinator: context.coordinator)
        }
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let coord = context.coordinator
        let radiusChanged = abs(coord.lastRadius - radiusMeters) > 0.5
        let officeChanged = abs(coord.lastOffice.latitude - officeCoordinate.latitude) > 0.00001
            || abs(coord.lastOffice.longitude - officeCoordinate.longitude) > 0.00001
        let statusChanged = coord.isInRadius != isInRadius

        coord.isInRadius = isInRadius
        coord.isUserMoving = isUserMoving
        coord.userHeading = userHeading

        if radiusChanged || officeChanged || statusChanged || coord.lastRadius == 0 {
            syncOfficeAndRadius(on: map, coordinator: coord)
        }

        // Update animated walking person pin smoothly on every GPS tick!
        var userMovedSignificantly = false
        if let userCoord = userCoordinate {
            if let prev = coord.lastUserCoord {
                let d = CLLocation(latitude: prev.latitude, longitude: prev.longitude)
                    .distance(from: CLLocation(latitude: userCoord.latitude, longitude: userCoord.longitude))
                userMovedSignificantly = d > 0.8
            } else {
                userMovedSignificantly = true
            }
            syncWalkerAndGuideLine(on: map, userCoord: userCoord, coordinator: coord)
        }

        // Update walker pin live animation state (walking vs standing, compass heading cone, inside/outside color)
        if let walkerAnn = coord.walkerAnnotation,
           let walkerView = map.view(for: walkerAnn) as? UserWalkerAnnotationView {
            walkerView.configure(
                isMoving: isUserMoving,
                isInRadius: isInRadius,
                headingDegrees: userHeading
            )
        }

        // Camera control: explicit button press OR live Google-Maps auto-follow on GPS movement!
        let explicitTrigger = coord.lastFocusTrigger != focusTrigger
        if explicitTrigger {
            coord.lastFocusTrigger = focusTrigger
            switch focusTarget {
            case .office:
                focusOnOffice(map: map, animated: true)
                return
            case .followUser:
                if let userCoord = userCoordinate {
                    focusOnWalker(map: map, userCoord: userCoord, initialFit: true, animated: true)
                } else {
                    focusOnOffice(map: map, animated: true)
                }
                return
            }
        }

        if isFollowingUser, let userCoord = userCoordinate {
            if !coord.didInitialUserFocus {
                coord.didInitialUserFocus = true
                focusOnWalker(map: map, userCoord: userCoord, initialFit: true, animated: true)
            } else if userMovedSignificantly {
                // Smooth Google-Maps live camera tracking keeping user's current zoom level!
                focusOnWalker(map: map, userCoord: userCoord, initialFit: false, animated: true)
            }
        }
    }

    private func focusOnOffice(map: MKMapView, animated: Bool) {
        let spanMeters = max(radiusMeters * 3.8, 420)
        let region = MKCoordinateRegion(
            center: officeCoordinate,
            latitudinalMeters: spanMeters,
            longitudinalMeters: spanMeters
        )
        map.setRegion(region, animated: animated)
    }

    private func focusOnWalker(map: MKMapView, userCoord: CLLocationCoordinate2D, initialFit: Bool, animated: Bool) {
        let officeLoc = CLLocation(latitude: officeCoordinate.latitude, longitude: officeCoordinate.longitude)
        let userLoc = CLLocation(latitude: userCoord.latitude, longitude: userCoord.longitude)
        let dist = officeLoc.distance(from: userLoc)

        if initialFit {
            if dist <= 650 {
                // Close to the ruko! Frame BOTH the animated walking person and the full 150m ruko radius circle!
                let midLat = (officeCoordinate.latitude + userCoord.latitude) * 0.5
                let midLon = (officeCoordinate.longitude + userCoord.longitude) * 0.5
                let span = max(dist * 2.4 + radiusMeters * 2.0, radiusMeters * 3.6)
                map.setRegion(
                    MKCoordinateRegion(
                        center: CLLocationCoordinate2D(latitude: midLat, longitude: midLon),
                        latitudinalMeters: span,
                        longitudinalMeters: span
                    ),
                    animated: animated
                )
            } else {
                // Street-level Google Maps zoom right on the animated walking person!
                map.setRegion(
                    MKCoordinateRegion(center: userCoord, latitudinalMeters: 340, longitudinalMeters: 340),
                    animated: animated
                )
            }
        } else {
            // Preserve user's zoom level while smoothly gliding camera with each step!
            map.setCenter(userCoord, animated: animated)
        }
    }

    private func syncOfficeAndRadius(on map: MKMapView, coordinator: Coordinator) {
        coordinator.lastOffice = officeCoordinate
        coordinator.lastRadius = radiusMeters

        if let existingCircle = coordinator.geofenceCircle {
            map.removeOverlay(existingCircle)
        }
        let circle = MKCircle(center: officeCoordinate, radius: radiusMeters)
        coordinator.geofenceCircle = circle
        map.addOverlay(circle)

        let existingPins = map.annotations.compactMap { $0 as? OfficePinAnnotation }
        map.removeAnnotations(existingPins)
        let pin = OfficePinAnnotation(coordinate: officeCoordinate, radiusMeters: radiusMeters)
        map.addAnnotation(pin)
    }

    private func syncWalkerAndGuideLine(on map: MKMapView, userCoord: CLLocationCoordinate2D, coordinator: Coordinator) {
        coordinator.lastUserCoord = userCoord

        if let existingWalker = coordinator.walkerAnnotation {
            // Smoothly glide the walking person across the street (zero jarring teleport!)
            UIView.animate(withDuration: 0.65, delay: 0, options: [.curveEaseInOut, .allowUserInteraction]) {
                existingWalker.coordinate = userCoord
            }
        } else {
            let walker = UserWalkerAnnotation(coordinate: userCoord)
            coordinator.walkerAnnotation = walker
            map.addAnnotation(walker)
        }

        // Update dotted guide line from walker -> ruko when within 25 km
        if let existingLine = coordinator.guidePolyline {
            map.removeOverlay(existingLine)
            coordinator.guidePolyline = nil
        }
        let officeLoc = CLLocation(latitude: officeCoordinate.latitude, longitude: officeCoordinate.longitude)
        let userLoc = CLLocation(latitude: userCoord.latitude, longitude: userCoord.longitude)
        let dist = officeLoc.distance(from: userLoc)
        if dist > radiusMeters && dist <= 25_000 {
            var coords = [userCoord, officeCoordinate]
            let line = MKPolyline(coordinates: &coords, count: 2)
            coordinator.guidePolyline = line
            map.addOverlay(line)
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate, UIGestureRecognizerDelegate {
        var isInRadius: Bool
        var isUserMoving: Bool = false
        var userHeading: Double?
        @Binding var isFollowingUser: Bool

        var lastOffice = CLLocationCoordinate2D(latitude: 0, longitude: 0)
        var lastRadius: Double = 0
        var lastUserCoord: CLLocationCoordinate2D?
        var lastFocusTrigger: Int = 0
        var didInitialUserFocus = false

        var geofenceCircle: MKCircle?
        var guidePolyline: MKPolyline?
        var walkerAnnotation: UserWalkerAnnotation?

        init(isInRadius: Bool, isFollowingUser: Binding<Bool>) {
            self.isInRadius = isInRadius
            self._isFollowingUser = isFollowingUser
        }

        @objc func handleUserPan(_ gesture: UIPanGestureRecognizer) {
            if gesture.state == .began && isFollowingUser {
                DispatchQueue.main.async {
                    self.isFollowingUser = false
                }
            }
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let circle = overlay as? MKCircle {
                let renderer = MKCircleRenderer(circle: circle)
                let accent = isInRadius
                    ? UIColor(red: 0.06, green: 0.72, blue: 0.49, alpha: 1.0)
                    : UIColor(red: 0.09, green: 0.51, blue: 0.96, alpha: 1.0)
                renderer.fillColor = accent.withAlphaComponent(0.18)
                renderer.strokeColor = accent.withAlphaComponent(0.88)
                renderer.lineWidth = 2.2
                renderer.lineDashPattern = [6, 4]
                return renderer
            }
            if let line = overlay as? MKPolyline {
                let renderer = MKPolylineRenderer(polyline: line)
                renderer.strokeColor = UIColor(red: 0.09, green: 0.51, blue: 0.96, alpha: 0.75)
                renderer.lineWidth = 2.4
                renderer.lineDashPattern = [5, 5]
                renderer.lineCap = .round
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if annotation is OfficePinAnnotation {
                let id = "LoewixOfficePin"
                let view = mapView.dequeueReusableAnnotationView(withIdentifier: id)
                    ?? MKAnnotationView(annotation: annotation, reuseIdentifier: id)
                view.annotation = annotation
                view.canShowCallout = true
                view.image = Self.makeOfficePinImage(isInRadius: isInRadius)
                view.centerOffset = CGPoint(x: 0, y: -16)
                view.displayPriority = .required
                return view
            }

            if annotation is UserWalkerAnnotation {
                let id = "LoewixUserWalkerPin"
                let view = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? UserWalkerAnnotationView)
                    ?? UserWalkerAnnotationView(annotation: annotation, reuseIdentifier: id)
                view.annotation = annotation
                view.displayPriority = .required
                view.zPriority = .max
                view.configure(
                    isMoving: isUserMoving,
                    isInRadius: isInRadius,
                    headingDegrees: userHeading
                )
                return view
            }

            return nil
        }

        private static func makeOfficePinImage(isInRadius: Bool) -> UIImage {
            let size = CGSize(width: 40, height: 46)
            let renderer = UIGraphicsImageRenderer(size: size)
            let accent = isInRadius
                ? UIColor(red: 0.06, green: 0.72, blue: 0.49, alpha: 1.0)
                : UIColor(red: 0.09, green: 0.51, blue: 0.96, alpha: 1.0)

            return renderer.image { ctx in
                let cg = ctx.cgContext
                cg.setFillColor(UIColor.black.withAlphaComponent(0.22).cgColor)
                cg.fillEllipse(in: CGRect(x: 13, y: 39, width: 14, height: 5))

                let tail = UIBezierPath()
                tail.move(to: CGPoint(x: 14, y: 30))
                tail.addLine(to: CGPoint(x: 26, y: 30))
                tail.addLine(to: CGPoint(x: 20, y: 41))
                tail.close()
                accent.setFill()
                tail.fill()

                let badgeRect = CGRect(x: 4, y: 2, width: 32, height: 32)
                UIColor.white.setFill()
                UIBezierPath(ovalIn: badgeRect).fill()

                let innerRect = badgeRect.insetBy(dx: 2.5, dy: 2.5)
                accent.setFill()
                UIBezierPath(ovalIn: innerRect).fill()

                let cfg = UIImage.SymbolConfiguration(pointSize: 13, weight: .bold)
                if let sym = UIImage(systemName: "building.2.fill", withConfiguration: cfg)?
                    .withTintColor(.white, renderingMode: .alwaysOriginal) {
                    let symSize = sym.size
                    sym.draw(in: CGRect(
                        x: innerRect.midX - symSize.width / 2,
                        y: innerRect.midY - symSize.height / 2,
                        width: symSize.width,
                        height: symSize.height
                    ))
                }
            }
        }
    }
}

// MARK: - Animated Walking Person Pin View (Radar Pulse + Compass Heading Beam + Walk Bob)

private final class UserWalkerAnnotationView: MKAnnotationView {
    private let pulseLayer = CAShapeLayer()
    private let headingContainer = UIView()
    private let headingConeLayer = CAGradientLayer()
    private let badgeView = UIView()
    private let personIconView = UIImageView()
    private let tagLabel = UILabel()

    private var currentIsMoving: Bool?
    private var currentIsInRadius: Bool?

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        setupView()
    }

    required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
        setupView()
    }

    private func setupView() {
        frame = CGRect(x: 0, y: 0, width: 88, height: 88)
        backgroundColor = .clear
        canShowCallout = true
        centerOffset = CGPoint(x: 0, y: 0)

        let centerPt = CGPoint(x: bounds.midX, y: bounds.midY)

        // 1. Directional Google-Maps-style compass heading cone
        headingContainer.frame = bounds
        headingContainer.backgroundColor = .clear
        headingContainer.isUserInteractionEnabled = false
        addSubview(headingContainer)

        headingConeLayer.frame = bounds
        headingConeLayer.type = .radial
        headingConeLayer.startPoint = CGPoint(x: 0.5, y: 0.5)
        headingConeLayer.endPoint = CGPoint(x: 0.5, y: 0.0)
        let coneMask = CAShapeLayer()
        let conePath = UIBezierPath()
        conePath.move(to: centerPt)
        conePath.addArc(
            withCenter: centerPt,
            radius: 42,
            startAngle: -.pi / 2 - (.pi / 5.5),
            endAngle: -.pi / 2 + (.pi / 5.5),
            clockwise: true
        )
        conePath.close()
        coneMask.path = conePath.cgPath
        headingConeLayer.mask = coneMask
        headingContainer.layer.addSublayer(headingConeLayer)
        headingContainer.alpha = 0

        // 2. Expanding GPS sonar radar pulse ring
        let ringRect = CGRect(x: centerPt.x - 19, y: centerPt.y - 19, width: 38, height: 38)
        pulseLayer.path = UIBezierPath(ovalIn: ringRect).cgPath
        pulseLayer.frame = bounds
        pulseLayer.fillColor = UIColor.systemBlue.withAlphaComponent(0.32).cgColor
        pulseLayer.strokeColor = UIColor.systemBlue.withAlphaComponent(0.65).cgColor
        pulseLayer.lineWidth = 1.5
        layer.addSublayer(pulseLayer)
        startRadarPulseAnimation()

        // 3. Glossy circular walking-person badge
        badgeView.frame = CGRect(x: centerPt.x - 18, y: centerPt.y - 18, width: 36, height: 36)
        badgeView.layer.cornerRadius = 18
        badgeView.layer.borderWidth = 3.0
        badgeView.layer.borderColor = UIColor.white.cgColor
        badgeView.layer.shadowColor = UIColor.black.cgColor
        badgeView.layer.shadowOpacity = 0.28
        badgeView.layer.shadowRadius = 6
        badgeView.layer.shadowOffset = CGSize(width: 0, height: 3)
        addSubview(badgeView)

        personIconView.frame = CGRect(x: 7, y: 7, width: 22, height: 22)
        personIconView.contentMode = .scaleAspectFit
        personIconView.tintColor = .white
        badgeView.addSubview(personIconView)

        // 4. Crisp mini "Anda" pill right below the animated person badge
        tagLabel.text = "Anda"
        tagLabel.font = .systemFont(ofSize: 9.5, weight: .bold)
        tagLabel.textColor = .white
        tagLabel.textAlignment = .center
        tagLabel.backgroundColor = UIColor(red: 0.05, green: 0.11, blue: 0.22, alpha: 0.86)
        tagLabel.layer.cornerRadius = 7.5
        tagLabel.layer.masksToBounds = true
        tagLabel.layer.borderWidth = 0.8
        tagLabel.layer.borderColor = UIColor.white.withAlphaComponent(0.75).cgColor
        tagLabel.frame = CGRect(x: centerPt.x - 19, y: centerPt.y + 21, width: 38, height: 15)
        addSubview(tagLabel)

        configure(isMoving: false, isInRadius: false, headingDegrees: nil)
    }

    func configure(isMoving: Bool, isInRadius: Bool, headingDegrees: Double?) {
        let accent = isInRadius
            ? UIColor(red: 0.06, green: 0.76, blue: 0.52, alpha: 1.0) // Vivid Emerald
            : UIColor(red: 0.09, green: 0.51, blue: 0.96, alpha: 1.0) // Bright Google-Maps Azure

        if currentIsInRadius != isInRadius {
            currentIsInRadius = isInRadius
            badgeView.backgroundColor = accent
            pulseLayer.fillColor = accent.withAlphaComponent(0.28).cgColor
            pulseLayer.strokeColor = accent.withAlphaComponent(0.60).cgColor
            headingConeLayer.colors = [
                accent.withAlphaComponent(0.50).cgColor,
                accent.withAlphaComponent(0.0).cgColor
            ]
        }

        if currentIsMoving != isMoving {
            currentIsMoving = isMoving
            let symName = isMoving ? "figure.walk" : "figure.stand"
            let cfg = UIImage.SymbolConfiguration(pointSize: 16, weight: .bold)
            personIconView.image = UIImage(systemName: symName, withConfiguration: cfg)
            updatePersonAnimation(isMoving: isMoving)
        }

        if let deg = headingDegrees {
            let rad = CGFloat(deg * .pi / 180.0)
            UIView.animate(withDuration: 0.25, delay: 0, options: [.curveEaseInOut, .allowUserInteraction]) {
                self.headingContainer.alpha = 1.0
                self.headingContainer.transform = CGAffineTransform(rotationAngle: rad)
            }
        } else {
            headingContainer.alpha = 0.0
        }
    }

    private func startRadarPulseAnimation() {
        pulseLayer.removeAnimation(forKey: "radarPulse")
        let scale = CABasicAnimation(keyPath: "transform.scale")
        scale.fromValue = 0.78
        scale.toValue = 2.05

        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0.65
        fade.toValue = 0.0

        let group = CAAnimationGroup()
        group.animations = [scale, fade]
        group.duration = 1.85
        group.repeatCount = .infinity
        group.timingFunction = CAMediaTimingFunction(name: .easeOut)
        group.isRemovedOnCompletion = false
        pulseLayer.add(group, forKey: "radarPulse")
    }

    private func updatePersonAnimation(isMoving: Bool) {
        personIconView.layer.removeAnimation(forKey: "walkStride")
        badgeView.layer.removeAnimation(forKey: "walkBob")

        if isMoving {
            // Energetic smooth walking bounce + side-to-side stride sway when moving!
            let bob = CAKeyframeAnimation(keyPath: "transform.translation.y")
            bob.values = [0, -3.5, 0, -3.5, 0]
            bob.duration = 0.68
            bob.repeatCount = .infinity
            bob.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            bob.isRemovedOnCompletion = false
            badgeView.layer.add(bob, forKey: "walkBob")

            let tilt = CAKeyframeAnimation(keyPath: "transform.rotation.z")
            tilt.values = [-0.16, 0.16, -0.16]
            tilt.duration = 0.68
            tilt.repeatCount = .infinity
            tilt.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            tilt.isRemovedOnCompletion = false
            personIconView.layer.add(tilt, forKey: "walkStride")
        } else {
            // Gentle alive idle step-bob even while standing so user clearly sees the animated person marker!
            let idleBob = CAKeyframeAnimation(keyPath: "transform.translation.y")
            idleBob.values = [0, -1.8, 0]
            idleBob.duration = 1.6
            idleBob.repeatCount = .infinity
            idleBob.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            idleBob.isRemovedOnCompletion = false
            badgeView.layer.add(idleBob, forKey: "walkBob")

            let idleTilt = CAKeyframeAnimation(keyPath: "transform.rotation.z")
            idleTilt.values = [-0.06, 0.06, -0.06]
            idleTilt.duration = 1.6
            idleTilt.repeatCount = .infinity
            idleTilt.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            idleTilt.isRemovedOnCompletion = false
            personIconView.layer.add(idleTilt, forKey: "walkStride")
        }
    }
}
