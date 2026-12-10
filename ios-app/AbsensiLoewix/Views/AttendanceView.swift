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
    @State private var showCamera = false
    @State private var showConfirmSheet = false
    @State private var noticeText: String?
    @State private var noticeTone: InlineNotice.Tone = .info
    @State private var mapFocusTarget: GeofenceMapFocus = .smart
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
            .onChange(of: capturedImage) { newImage in
                if newImage != nil { showConfirmSheet = true }
            }
            .sheet(isPresented: $showConfirmSheet, onDismiss: {
                if !isSubmitting { capturedImage = nil }
            }) {
                confirmSelfieSheet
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
            // Real Apple Maps view with Office Pin, Geofence Radius Circle & Live Blue User Dot
            AttendanceGeofenceMapView(
                officeCoordinate: officeCoordinate,
                userCoordinate: locationManager.coordinate,
                radiusMeters: radiusMeters,
                isInRadius: isInRadius ?? false,
                focusTarget: mapFocusTarget,
                focusTrigger: mapFocusTrigger
            )
            .frame(height: 248)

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

                    // Vertical Apple-Maps-style floating action controls
                    HStack(spacing: 6) {
                        mapControlButton(
                            icon: "building.2.fill",
                            tint: DS.cerulean,
                            accessibility: "Fokus Titik Kantor"
                        ) {
                            Haptics.light()
                            mapFocusTarget = .office
                            mapFocusTrigger += 1
                        }

                        mapControlButton(
                            icon: "location.fill",
                            tint: DS.emerald,
                            accessibility: "Fokus Posisi Saya"
                        ) {
                            Haptics.light()
                            if locationManager.coordinate != nil {
                                mapFocusTarget = .user
                                mapFocusTrigger += 1
                            } else {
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
        .frame(height: 248)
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
        accessibility: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 12.5, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.65), lineWidth: 0.8))
                .shadow(color: Color.black.opacity(0.10), radius: 5, y: 2)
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
        } else if !hasMasuk {
            let locked = statusData?.shift.isPastCheckInLock ?? false
            VStack(spacing: 7) {
                Button {
                    Haptics.medium()
                    startPunchFlow(type: "masuk")
                } label: {
                    Label(
                        locked ? "Batas Absen Masuk Terlewat" : "Absen Masuk (Check-In)",
                        systemImage: "camera.viewfinder"
                    )
                }
                .buttonStyle(LoewixPrimaryButtonStyle(tone: .cerulean))
                .disabled(locked || isSubmitting)

                if locked, let limit = statusData?.shift.checkInLimit {
                    Text("Batas absen masuk shift Anda adalah pukul \(limit) WIB.")
                        .font(.system(size: 12))
                        .foregroundStyle(DS.warning)
                } else if isInRadius == false {
                    Text("Di luar radius \(Int(radiusMeters)) m — presensi tetap bisa dikirim dan akan diverifikasi HR.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(DS.inkSecondary)
                        .multilineTextAlignment(.center)
                }
            }
        } else {
            let locked = statusData?.shift.isBeforeCheckOut ?? false
            VStack(spacing: 7) {
                Button {
                    Haptics.medium()
                    startPunchFlow(type: "pulang")
                } label: {
                    Label(
                        locked ? "Belum Jam Absen Pulang" : "Absen Pulang (Check-Out)",
                        systemImage: "rectangle.portrait.and.arrow.right"
                    )
                }
                .buttonStyle(LoewixPrimaryButtonStyle(tone: .emerald))
                .disabled(locked || isSubmitting)

                if locked, let minOut = statusData?.shift.minCheckOutTime {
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
        NavigationStack {
            VStack(spacing: 18) {
                if let image = capturedImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 310, alignment: .top)
                        .clipShape(RoundedRectangle(cornerRadius: DS.radiusXL, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: DS.radiusXL, style: .continuous)
                                .strokeBorder(DS.border, lineWidth: 0.75)
                        )
                }

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Jenis Presensi")
                            .font(.system(size: 13))
                            .foregroundStyle(DS.inkSecondary)
                        Spacer()
                        Text(pendingPunchType == "pulang" ? "Absen Pulang" : "Absen Masuk")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(pendingPunchType == "pulang" ? DS.emerald : DS.cerulean)
                    }
                    Divider().overlay(DS.border)
                    HStack(alignment: .top) {
                        Text("Lokasi")
                            .font(.system(size: 13))
                            .foregroundStyle(DS.inkSecondary)
                        Spacer(minLength: 16)
                        Text(locationManager.addressText)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(DS.ink)
                            .multilineTextAlignment(.trailing)
                            .lineLimit(2)
                    }
                    if let dist = locationManager.distanceToOfficeMeters, let formatted = formattedDistance {
                        Divider().overlay(DS.border)
                        HStack {
                            Text("Status Radius")
                                .font(.system(size: 13))
                                .foregroundStyle(DS.inkSecondary)
                            Spacer()
                            Text(dist <= radiusMeters ? "Otomatis Terverifikasi (\(formatted))" : "Perlu Verifikasi Admin (\(formatted))")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundStyle(dist <= radiusMeters ? DS.emerald : DS.warning)
                        }
                    }
                }
                .loewixCard(padding: 14)

                Spacer()

                Button {
                    Task { await submitPunch() }
                } label: {
                    if isSubmitting {
                        ProgressView().tint(.white)
                    } else {
                        Text("Kirim Presensi")
                    }
                }
                .buttonStyle(LoewixPrimaryButtonStyle(tone: pendingPunchType == "pulang" ? .emerald : .cerulean))
                .disabled(isSubmitting)
            }
            .padding(DS.pagePadding)
            .background(DS.canvas.ignoresSafeArea())
            .navigationTitle("Konfirmasi Selfie")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Ulang") {
                        showConfirmSheet = false
                        capturedImage = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            showCamera = true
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
        showCamera = true
    }

    private func loadStatus() async {
        guard let token = authStore.token else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let data = try await APIClient.shared.fetchTodayAttendance(token: token)
            statusData = data
            locationManager.updateOfficeGeofence(
                lat: data.geofence.officeLat,
                lon: data.geofence.officeLon
            )
            checkoutReminder.syncTodayAttendance(today: data.today, shift: data.shift)
        } catch {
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
              let jpeg = image.jpegData(compressionQuality: 0.78) else { return }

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
                deviceName: UIDevice.current.name
            )
            Haptics.success()
            showConfirmSheet = false
            capturedImage = nil
            noticeTone = res.data.verif.lowercased() == "diterima" ? .success : .warning
            noticeText = res.message.isEmpty ? "Presensi berhasil dicatat." : res.message
            await loadStatus()
        } catch {
            Haptics.error()
            authStore.handleUnauthorizedIfNeeded(error)
            if let apiErr = error as? APIError, case .network = apiErr {
                networkMonitor.reportUnstableConnection()
            }
            showConfirmSheet = false
            noticeTone = .error
            noticeText = error.localizedDescription
        }
    }
}

// MARK: - Interactive Apple Maps Geofence View (Office Pin + Radius Circle + Live User Dot)

private enum GeofenceMapFocus: Equatable {
    case smart
    case office
    case user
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

private struct AttendanceGeofenceMapView: UIViewRepresentable {
    let officeCoordinate: CLLocationCoordinate2D
    let userCoordinate: CLLocationCoordinate2D?
    let radiusMeters: Double
    let isInRadius: Bool
    let focusTarget: GeofenceMapFocus
    let focusTrigger: Int

    func makeCoordinator() -> Coordinator {
        Coordinator(isInRadius: isInRadius)
    }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.showsUserLocation = true
        map.showsCompass = false
        map.showsScale = false
        map.isRotateEnabled = false
        map.isPitchEnabled = false
        map.pointOfInterestFilter = .excludingAll

        // Initial camera tightly framing the office pin & glowing geofence radius circle
        let spanMeters = max(radiusMeters * 3.8, 420)
        let region = MKCoordinateRegion(
            center: officeCoordinate,
            latitudinalMeters: spanMeters,
            longitudinalMeters: spanMeters
        )
        map.setRegion(region, animated: false)
        syncOverlaysAndPin(on: map, coordinator: context.coordinator)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let coord = context.coordinator
        let radiusChanged = abs(coord.lastRadius - radiusMeters) > 0.5
        let officeChanged = abs(coord.lastOffice.latitude - officeCoordinate.latitude) > 0.00001
            || abs(coord.lastOffice.longitude - officeCoordinate.longitude) > 0.00001
        let statusChanged = coord.isInRadius != isInRadius

        coord.isInRadius = isInRadius

        if radiusChanged || officeChanged || statusChanged || coord.lastRadius == 0 {
            syncOverlaysAndPin(on: map, coordinator: coord)
        }

        // Apply smart initial framing once user location arrives (if nearby) OR explicit focus button taps
        let shouldRefocus = (coord.lastFocusTrigger != focusTrigger) || (!coord.didAutoFitUser && userCoordinate != nil)
        guard shouldRefocus else { return }

        coord.lastFocusTrigger = focusTrigger
        if userCoordinate != nil {
            coord.didAutoFitUser = true
        }

        switch focusTarget {
        case .office:
            focusOnOffice(map: map, animated: true)
        case .user:
            if let userCoord = userCoordinate {
                let region = MKCoordinateRegion(
                    center: userCoord,
                    latitudinalMeters: 420,
                    longitudinalMeters: 420
                )
                map.setRegion(region, animated: true)
            } else {
                focusOnOffice(map: map, animated: true)
            }
        case .smart:
            if let userCoord = userCoordinate {
                let officeLoc = CLLocation(latitude: officeCoordinate.latitude, longitude: officeCoordinate.longitude)
                let userLoc = CLLocation(latitude: userCoord.latitude, longitude: userCoord.longitude)
                let dist = officeLoc.distance(from: userLoc)
                // If user is within 1.5 km, frame BOTH the user dot and the full office radius circle!
                if dist <= 1500 {
                    let midLat = (officeCoordinate.latitude + userCoord.latitude) * 0.5
                    let midLon = (officeCoordinate.longitude + userCoord.longitude) * 0.5
                    let span = max(dist * 2.5 + radiusMeters * 2.2, radiusMeters * 3.8)
                    let region = MKCoordinateRegion(
                        center: CLLocationCoordinate2D(latitude: midLat, longitude: midLon),
                        latitudinalMeters: span,
                        longitudinalMeters: span
                    )
                    map.setRegion(region, animated: true)
                } else {
                    // When far away (e.g. remote / Simulator), keep the crisp office radius circle prominently framed!
                    focusOnOffice(map: map, animated: true)
                }
            } else {
                focusOnOffice(map: map, animated: false)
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

    private func syncOverlaysAndPin(on map: MKMapView, coordinator: Coordinator) {
        coordinator.lastOffice = officeCoordinate
        coordinator.lastRadius = radiusMeters

        map.removeOverlays(map.overlays)
        let circle = MKCircle(center: officeCoordinate, radius: radiusMeters)
        map.addOverlay(circle)

        let existingPins = map.annotations.compactMap { $0 as? OfficePinAnnotation }
        map.removeAnnotations(existingPins)
        let pin = OfficePinAnnotation(coordinate: officeCoordinate, radiusMeters: radiusMeters)
        map.addAnnotation(pin)
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var isInRadius: Bool
        var lastOffice = CLLocationCoordinate2D(latitude: 0, longitude: 0)
        var lastRadius: Double = 0
        var lastFocusTrigger: Int = 0
        var didAutoFitUser = false

        init(isInRadius: Bool) {
            self.isInRadius = isInRadius
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            guard let circle = overlay as? MKCircle else {
                return MKOverlayRenderer(overlay: overlay)
            }
            let renderer = MKCircleRenderer(circle: circle)
            let accent = isInRadius
                ? UIColor(red: 0.06, green: 0.72, blue: 0.49, alpha: 1.0) // Vivid Emerald
                : UIColor(red: 0.09, green: 0.51, blue: 0.96, alpha: 1.0) // Bright Loewix Azure
            renderer.fillColor = accent.withAlphaComponent(0.18)
            renderer.strokeColor = accent.withAlphaComponent(0.88)
            renderer.lineWidth = 2.2
            renderer.lineDashPattern = [6, 4]
            return renderer
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard annotation is OfficePinAnnotation else { return nil }
            let id = "LoewixOfficePin"
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: id)
                ?? MKAnnotationView(annotation: annotation, reuseIdentifier: id)
            view.annotation = annotation
            view.canShowCallout = true
            view.image = Self.makeOfficePinImage(isInRadius: isInRadius)
            view.centerOffset = CGPoint(x: 0, y: -16)
            return view
        }

        private static func makeOfficePinImage(isInRadius: Bool) -> UIImage {
            let size = CGSize(width: 40, height: 46)
            let renderer = UIGraphicsImageRenderer(size: size)
            let accent = isInRadius
                ? UIColor(red: 0.06, green: 0.72, blue: 0.49, alpha: 1.0)
                : UIColor(red: 0.09, green: 0.51, blue: 0.96, alpha: 1.0)

            return renderer.image { ctx in
                let cg = ctx.cgContext
                // Soft ground shadow dot
                cg.setFillColor(UIColor.black.withAlphaComponent(0.22).cgColor)
                cg.fillEllipse(in: CGRect(x: 13, y: 39, width: 14, height: 5))

                // Crisp teardrop pointer tail
                let tail = UIBezierPath()
                tail.move(to: CGPoint(x: 14, y: 30))
                tail.addLine(to: CGPoint(x: 26, y: 30))
                tail.addLine(to: CGPoint(x: 20, y: 41))
                tail.close()
                accent.setFill()
                tail.fill()

                // Main circular badge with crisp white rim
                let badgeRect = CGRect(x: 4, y: 2, width: 32, height: 32)
                let badgePath = UIBezierPath(ovalIn: badgeRect)
                UIColor.white.setFill()
                badgePath.fill()

                let innerRect = badgeRect.insetBy(dx: 2.5, dy: 2.5)
                accent.setFill()
                UIBezierPath(ovalIn: innerRect).fill()

                // Crisp white SF Symbol building icon inside badge
                let cfg = UIImage.SymbolConfiguration(pointSize: 13, weight: .bold)
                if let sym = UIImage(systemName: "building.2.fill", withConfiguration: cfg)?
                    .withTintColor(.white, renderingMode: .alwaysOriginal) {
                    let symSize = sym.size
                    let symRect = CGRect(
                        x: innerRect.midX - symSize.width / 2,
                        y: innerRect.midY - symSize.height / 2,
                        width: symSize.width,
                        height: symSize.height
                    )
                    sym.draw(in: symRect)
                }
            }
        }
    }
}
