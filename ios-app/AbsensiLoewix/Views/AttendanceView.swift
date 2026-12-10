import CoreLocation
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

    private var isInRadius: Bool? {
        guard let d = locationManager.distanceToOfficeMeters else { return nil }
        return d <= radiusMeters
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    clockTelemetryCard
                    gpsStatusCard

                    if let noticeText {
                        InlineNotice(text: noticeText, tone: noticeTone)
                    }

                    primaryActionBlock
                    todayTimelineLogCard
                }
                .padding(.horizontal, DS.pagePadding)
                .padding(.top, 10)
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

    // MARK: - Signature Optical Clock Card

    private var clockTelemetryCard: some View {
        VStack(spacing: 14) {
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(DS.emerald)
                        .frame(width: 7, height: 7)
                    Text("WAKTU SERVER WIB")
                        .font(.system(size: 10.5, weight: .bold))
                        .tracking(1.0)
                        .foregroundStyle(DS.inkSecondary)
                }

                Spacer()

                if let shift = statusData?.shift {
                    Text(shift.name)
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(DS.cerulean)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(DS.ceruleanTint))
                }
            }

            VStack(spacing: 4) {
                Text(Self.clockFormatter.string(from: now))
                    .font(.system(size: 54, weight: .bold, design: .rounded))
                    .tracking(-1.5)
                    .monospacedDigit()
                    .foregroundStyle(DS.ink)

                Text(Self.dateFormatter.string(from: now))
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(DS.inkSecondary)
            }
            .padding(.vertical, 4)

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
        .padding(18)
        .background(
            ZStack {
                DS.surface
                OpticalRingsPattern(
                    color: DS.cerulean,
                    lineOpacity: 0.065,
                    centerOffset: UnitPoint(x: 0.92, y: 0.14)
                )
            }
        )
        .overlay(alignment: .top) {
            LinearGradient(
                colors: (hasMasuk && hasPulang)
                    ? [Color(hex: 0x16C17F), Color(hex: 0x079361)]
                    : [Color(hex: 0x35A7FF), Color(hex: 0x1882F5)],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(height: 4)
        }
        .clipShape(RoundedRectangle(cornerRadius: DS.radiusXL, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusXL, style: .continuous)
                .strokeBorder(DS.border, lineWidth: 0.75)
        )
    }

    // MARK: - Precision GPS Location Card

    private var gpsStatusCard: some View {
        let dotColor: Color = {
            if locationManager.errorMessage != nil { return DS.danger }
            if let inside = isInRadius { return inside ? DS.emerald : DS.warning }
            return DS.cerulean
        }()
        let tintBg: Color = {
            if locationManager.errorMessage != nil { return DS.dangerTint }
            if let inside = isInRadius { return inside ? DS.emeraldTint : DS.warningTint }
            return DS.ceruleanTint
        }()
        let title: String = {
            if locationManager.errorMessage != nil { return "Lokasi Tidak Terdeteksi" }
            if let inside = isInRadius { return inside ? "Dalam Radius Kantor" : "Di Luar Radius Kantor" }
            return "Mendeteksi Lokasi GPS..."
        }()

        return HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(tintBg)
                    .frame(width: 42, height: 42)
                Image(systemName: locationManager.errorMessage != nil ? "location.slash.fill" : "location.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(dotColor)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 7) {
                    Text(title)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(DS.ink)

                    if let dist = locationManager.distanceToOfficeMeters {
                        Text("\(Int(dist.rounded())) m")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(dotColor)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(tintBg))
                    }
                }

                Text(locationManager.errorMessage ?? locationManager.addressText)
                    .font(.system(size: 12.5))
                    .foregroundStyle(DS.inkSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 4)

            Button {
                Haptics.light()
                locationManager.refreshOnce()
            } label: {
                Group {
                    if locationManager.isLocating {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(DS.cerulean)
                    }
                }
                .frame(width: 34, height: 34)
                .background(Circle().fill(DS.surfaceMuted))
            }
            .buttonStyle(.plain)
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
        } else if !hasMasuk {
            let locked = statusData?.shift.isPastCheckInLock ?? false
            VStack(spacing: 8) {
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
                }
            }
        } else {
            let locked = statusData?.shift.isBeforeCheckOut ?? false
            VStack(spacing: 8) {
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
            // Timeline node & connector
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
                    if let dist = locationManager.distanceToOfficeMeters {
                        Divider().overlay(DS.border)
                        HStack {
                            Text("Status Radius")
                                .font(.system(size: 13))
                                .foregroundStyle(DS.inkSecondary)
                            Spacer()
                            Text(dist <= radiusMeters ? "Otomatis Terverifikasi (\(Int(dist.rounded())) m)" : "Perlu Verifikasi Admin (\(Int(dist.rounded())) m)")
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
