import SwiftUI
import UIKit

struct AttendanceView: View {
    @EnvironmentObject private var authStore: AuthStore
    @StateObject private var locationManager = LocationManager()

    @State private var statusData: TodayStatusData?
    @State private var isLoading = false
    @State private var isSubmitting = false
    @State private var errorMessage: String?

    @State private var pendingPunchType: String = "masuk"
    @State private var showCamera = false
    @State private var capturedImage: UIImage?
    @State private var showConfirmSheet = false
    @State private var previewPhotoURL: URL?

    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var showAlert = false

    private static let wibClockFormatter: DateFormatter = {
        let df = DateFormatter()
        df.timeZone = TimeZone(identifier: "Asia/Jakarta")
        df.dateFormat = "HH:mm:ss"
        return df
    }()

    private static let wibDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.timeZone = TimeZone(identifier: "Asia/Jakarta")
        df.locale = Locale(identifier: "id_ID")
        df.dateFormat = "EEEE, dd MMMM yyyy"
        return df
    }()

    var body: some View {
        NavigationStack {
            ZStack {
                AtmosphericBackground(tint: DS.cobalt)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        horologyClockCard
                        geofenceRadarCard
                        actionStudioCard
                        if let today = statusData?.today {
                            todayTimelineCard(today)
                        }
                        guidelinesCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("Presensi")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                Haptics.light()
                await loadStatus()
                locationManager.refreshOnce()
            }
            .task {
                locationManager.requestAndStart()
                await loadStatus()
            }
            .onDisappear {
                locationManager.stop()
            }
            .sheet(isPresented: $showCamera) {
                CameraPicker(selectedImage: $capturedImage)
                    .ignoresSafeArea()
            }
            .onChange(of: capturedImage) { newImage in
                if newImage != nil {
                    showConfirmSheet = true
                }
            }
            .sheet(isPresented: $showConfirmSheet, onDismiss: {
                if !isSubmitting {
                    capturedImage = nil
                }
            }) {
                confirmSelfieSheet
            }
            .sheet(isPresented: Binding(
                get: { previewPhotoURL != nil },
                set: { if !$0 { previewPhotoURL = nil } }
            )) {
                if let url = previewPhotoURL {
                    photoLightbox(url: url)
                }
            }
            .alert(alertTitle, isPresented: $showAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
        }
    }

    // MARK: - Precision Horology Hero Card

    private var horologyClockCard: some View {
        ZStack(alignment: .topTrailing) {
            Circle()
                .fill(DS.sky.opacity(0.24))
                .frame(width: 190, height: 190)
                .blur(radius: 44)
                .offset(x: 55, y: -55)

            VStack(spacing: 12) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(DS.emerald)
                        .frame(width: 7, height: 7)
                    Text("WAKTU SERVER WIB")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.1)
                        .foregroundStyle(.white.opacity(0.75))
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background(Color.white.opacity(0.10), in: Capsule())

                TimelineView(.periodic(from: .now, by: 1)) { context in
                    VStack(spacing: 4) {
                        Text(Self.wibClockFormatter.string(from: context.date))
                            .font(.system(size: 46, weight: .heavy, design: .rounded).monospacedDigit())
                            .tracking(-1.0)
                            .foregroundStyle(.white)
                        Text(Self.wibDateFormatter.string(from: context.date))
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.white.opacity(0.75))
                    }
                }

                if let shift = statusData?.shift {
                    HStack(spacing: 8) {
                        Image(systemName: "clock.fill")
                            .font(.caption2)
                            .foregroundStyle(DS.mintGlow)
                        Text("Shift \(shift.name)")
                            .fontWeight(.bold)
                        Text("·")
                            .foregroundStyle(.white.opacity(0.5))
                        Text(shift.schedule)
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Color.white.opacity(0.12), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.7))
                } else if isLoading {
                    ProgressView().tint(.white)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
            .padding(.horizontal, 18)
        }
        .background(
            RoundedRectangle(cornerRadius: DS.radiusHero, style: .continuous)
                .fill(DS.horologySapphireGradient)
        )
        .clipShape(RoundedRectangle(cornerRadius: DS.radiusHero, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusHero, style: .continuous)
                .strokeBorder(DS.specularRim, lineWidth: 1)
        )
        .shadow(color: DS.sapphire.opacity(0.32), radius: 22, y: 12)
    }

    // MARK: - Live Geofence Radar Card

    private var geofenceRadarCard: some View {
        let radius = statusData?.geofence.radiusMeters ?? 150
        let dist = locationManager.distanceToOfficeMeters
        let inRange = (dist ?? .greatestFiniteMagnitude) <= radius
        let radarColor: Color = locationManager.errorMessage != nil ? DS.coral : (dist == nil ? DS.cobalt : (inRange ? DS.emerald : DS.amber))

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(radarColor.opacity(0.12))
                        .frame(width: 48, height: 48)
                    Circle()
                        .strokeBorder(radarColor.opacity(0.28), lineWidth: 1)
                        .frame(width: 36, height: 36)
                    Image(systemName: locationManager.errorMessage != nil ? "location.slash.fill" : "location.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(radarColor)
                }

                VStack(alignment: .leading, spacing: 3) {
                    if let err = locationManager.errorMessage {
                        Text("GPS Tidak Aktif")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(DS.coral)
                        Text(err)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    } else if let dist {
                        HStack(spacing: 6) {
                            Text(inRange ? "Dalam Radius Kantor" : "Di Luar Radius Kantor")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(inRange ? DS.emerald : DS.amber)
                            Text("\(Int(dist.rounded())) m")
                                .font(.caption2.weight(.bold).monospacedDigit())
                                .foregroundStyle(radarColor)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(radarColor.opacity(0.14), in: Capsule())
                        }
                        Text(locationManager.addressText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    } else {
                        Text("Mendeteksi Lokasi GPS...")
                            .font(.subheadline.weight(.semibold))
                        Text("Mengunci koordinat akurasi tinggi")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 4)

                Button {
                    Haptics.light()
                    locationManager.refreshOnce()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(DS.cobalt)
                        .frame(width: 34, height: 34)
                        .background(DS.surfaceMuted, in: Circle())
                }
                .accessibilityLabel("Perbarui Lokasi GPS")
            }

            if let dist, dist > radius, locationManager.errorMessage == nil {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle.fill")
                        .font(.caption)
                        .foregroundStyle(DS.amber)
                    Text("Batas otomatis \(Int(radius)) m. Presensi tetap bisa dikirim dengan status Pending Verifikasi Admin.")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(DS.amber.opacity(0.10), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            }
        }
        .bentoCard(padding: 16)
    }

    // MARK: - Action Studio Card

    private var actionStudioCard: some View {
        let shift = statusData?.shift
        let hasCheckIn = statusData?.today.masuk != nil
        let hasCheckOut = statusData?.today.pulang != nil
        let isBypass = shift?.isBypass ?? false
        let checkInLocked = !isBypass && (hasCheckIn || (shift?.isPastCheckInLock ?? false))
        let checkOutLocked = !isBypass && (hasCheckOut || (shift?.isBeforeCheckOut ?? false))

        return VStack(spacing: 12) {
            if let errorMessage {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(DS.coral)
                    Text(errorMessage)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(DS.coral)
                    Spacer()
                }
                .padding(11)
                .background(DS.coral.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            Button {
                Haptics.medium()
                pendingPunchType = "masuk"
                showCamera = true
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: hasCheckIn ? "checkmark.circle.fill" : "camera.fill")
                    Text(checkInButtonTitle(hasCheckIn: hasCheckIn, shift: shift))
                }
            }
            .buttonStyle(
                PrimaryActionButtonStyle(
                    gradient: hasCheckIn
                        ? LinearGradient(colors: [DS.emerald, Color(hex: 0x059669)], startPoint: .leading, endPoint: .trailing)
                        : DS.cobaltButtonGradient,
                    disabled: checkInLocked || isSubmitting || statusData == nil
                )
            )
            .disabled(checkInLocked || isSubmitting || statusData == nil)

            Button {
                Haptics.medium()
                pendingPunchType = "pulang"
                showCamera = true
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: hasCheckOut ? "checkmark.circle.fill" : "door.left.hand.open")
                    Text(checkOutButtonTitle(hasCheckOut: hasCheckOut, shift: shift))
                }
            }
            .buttonStyle(
                PrimaryActionButtonStyle(
                    gradient: hasCheckOut
                        ? LinearGradient(colors: [DS.emerald, Color(hex: 0x059669)], startPoint: .leading, endPoint: .trailing)
                        : DS.indigoButtonGradient,
                    disabled: checkOutLocked || isSubmitting || statusData == nil
                )
            )
            .disabled(checkOutLocked || isSubmitting || statusData == nil)
        }
        .bentoCard(padding: 16)
    }

    private func checkInButtonTitle(hasCheckIn: Bool, shift: ShiftInfo?) -> String {
        if hasCheckIn && !(shift?.isBypass ?? false) {
            return "Absen Masuk Tercatat"
        }
        if let shift, shift.isPastCheckInLock {
            return "Masuk Terkunci (> \(shift.checkInLimit) WIB)"
        }
        return "Absen Masuk (Check-In)"
    }

    private func checkOutButtonTitle(hasCheckOut: Bool, shift: ShiftInfo?) -> String {
        if hasCheckOut && !(shift?.isBypass ?? false) {
            return "Absen Pulang Tercatat"
        }
        if let shift, shift.isBeforeCheckOut {
            return "Pulang Dibuka \(shift.minCheckOutTime) WIB"
        }
        return "Absen Pulang (Check-Out)"
    }

    // MARK: - Today Timeline Card

    private func todayTimelineCard(_ today: TodayAttendance) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionEyebrow(title: "Catatan Hari Ini")

            punchTimelineRow(title: "Absen Masuk", tint: DS.cobalt, punch: today.masuk)
            Divider().overlay(DS.hairline)
            punchTimelineRow(title: "Absen Pulang", tint: DS.violet, punch: today.pulang)
        }
        .bentoCard(padding: 16)
    }

    private func punchTimelineRow(title: String, tint: Color, punch: AttendancePunch?) -> some View {
        HStack(spacing: 13) {
            if let photoStr = punch?.photoURL, let url = URL(string: photoStr), !photoStr.isEmpty {
                Button {
                    Haptics.light()
                    previewPhotoURL = url
                } label: {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                                .frame(width: 54, height: 54, alignment: .top)
                                .clipped()
                        default:
                            DS.surfaceMuted
                        }
                    }
                    .frame(width: 54, height: 54)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .strokeBorder(DS.hairline, lineWidth: 0.8)
                    )
                }
                .buttonStyle(.plain)
            } else {
                IconSquircle(
                    systemName: punch == nil ? "clock" : "checkmark.seal.fill",
                    tint: punch == nil ? .secondary : DS.emerald,
                    size: 52
                )
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(title)
                        .font(.subheadline.weight(.bold))
                    Spacer()
                    if let punch {
                        VerifBadge(status: punch.verif)
                    }
                }
                if let punch {
                    Text("\(punch.jam) WIB")
                        .font(.system(.subheadline, design: .rounded).weight(.heavy).monospacedDigit())
                        .foregroundStyle(tint)
                    Text(punch.lokasiAbsen)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else {
                    Text("Belum melakukan presensi")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var guidelinesCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "shield.checkered")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(DS.cobalt)
                Text("KETENTUAN PRESENSI")
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
            }
            Text("• Aktifkan izin Lokasi Akurasi Tinggi pada iPhone Anda.\n• Verifikasi otomatis berlaku dalam radius 150 meter dari kantor.\n• Ambil foto selfie di tempat terang agar wajah terlihat jelas.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineSpacing(4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .insetCard(padding: 15, radius: 18)
    }

    // MARK: - Confirm Selfie Sheet

    private var confirmSelfieSheet: some View {
        NavigationStack {
            ZStack {
                AtmosphericBackground(tint: DS.cobalt)

                VStack(spacing: 16) {
                    if let capturedImage {
                        Image(uiImage: capturedImage)
                            .resizable()
                            .scaledToFill()
                            .frame(maxWidth: .infinity)
                            .frame(height: 370)
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 24, style: .continuous)
                                    .strokeBorder(DS.hairlineStrong, lineWidth: 1)
                            )
                            .padding(.horizontal, 16)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Absen \(pendingPunchType.capitalized)")
                                .font(.headline)
                            Spacer()
                            if let dist = locationManager.distanceToOfficeMeters {
                                let inRange = dist <= (statusData?.geofence.radiusMeters ?? 150)
                                Text("\(Int(dist.rounded())) m")
                                    .font(.caption.weight(.bold).monospacedDigit())
                                    .foregroundStyle(inRange ? DS.emerald : DS.amber)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background((inRange ? DS.emerald : DS.amber).opacity(0.14), in: Capsule())
                            }
                        }

                        Label(locationManager.addressText, systemImage: "mappin.and.ellipse")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    .bentoCard(padding: 15, radius: 18)
                    .padding(.horizontal, 16)

                    Spacer()

                    HStack(spacing: 12) {
                        Button {
                            Haptics.light()
                            showConfirmSheet = false
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                showCamera = true
                            }
                        } label: {
                            Label("Foto Ulang", systemImage: "arrow.counterclockwise")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 15)
                                .background(DS.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(DS.hairlineStrong, lineWidth: 0.9))
                        }
                        .buttonStyle(.plain)
                        .disabled(isSubmitting)

                        Button {
                            Haptics.medium()
                            Task { await submitCurrentSelfie() }
                        } label: {
                            HStack(spacing: 8) {
                                if isSubmitting {
                                    ProgressView().tint(.white)
                                } else {
                                    Image(systemName: "paperplane.fill")
                                    Text("Kirim")
                                }
                            }
                        }
                        .buttonStyle(PrimaryActionButtonStyle(disabled: isSubmitting))
                        .disabled(isSubmitting)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                }
                .padding(.top, 12)
            }
            .navigationTitle("Konfirmasi Selfie")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") { showConfirmSheet = false }
                        .disabled(isSubmitting)
                }
            }
        }
    }

    private func photoLightbox(url: URL) -> some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFit()
                    case .failure:
                        Label("Foto tidak tersedia", systemImage: "photo")
                            .foregroundStyle(.white)
                    default:
                        ProgressView().tint(.white)
                    }
                }
            }
            .navigationTitle("Foto Presensi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tutup") { previewPhotoURL = nil }
                }
            }
        }
    }

    private func loadStatus() async {
        guard let token = authStore.token else { return }
        isLoading = statusData == nil
        errorMessage = nil
        do {
            let res = try await APIClient.shared.fetchTodayAttendance(token: token)
            self.statusData = res
            locationManager.updateOfficeGeofence(lat: res.geofence.officeLat, lon: res.geofence.officeLon)
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    private func submitCurrentSelfie() async {
        guard let token = authStore.token,
              let image = capturedImage,
              let jpegData = image.jpegData(compressionQuality: 0.78) else {
            return
        }

        isSubmitting = true
        defer { isSubmitting = false }

        let deviceName = "\(UIDevice.current.model) (iOS \(UIDevice.current.systemVersion))"
        do {
            let result = try await APIClient.shared.submitAttendance(
                token: token,
                type: pendingPunchType,
                imageData: jpegData,
                latitude: locationManager.coordinate?.latitude,
                longitude: locationManager.coordinate?.longitude,
                locationAddress: locationManager.addressText,
                deviceName: deviceName
            )
            Haptics.success()
            showConfirmSheet = false
            capturedImage = nil
            alertTitle = result.data.verif == "Yes" ? "Presensi Berhasil" : "Tercatat (Pending Verifikasi)"
            alertMessage = result.message
            showAlert = true
            await loadStatus()
        } catch {
            Haptics.warning()
            authStore.handleUnauthorizedIfNeeded(error)
            showConfirmSheet = false
            alertTitle = "Presensi Gagal"
            alertMessage = error.localizedDescription
            showAlert = true
        }
    }
}
