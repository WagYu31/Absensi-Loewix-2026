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

    private static let hourMinFormatter: DateFormatter = {
        let df = DateFormatter()
        df.timeZone = TimeZone(identifier: "Asia/Jakarta")
        df.dateFormat = "HH:mm"
        return df
    }()

    private static let secFormatter: DateFormatter = {
        let df = DateFormatter()
        df.timeZone = TimeZone(identifier: "Asia/Jakarta")
        df.dateFormat = ":ss"
        return df
    }()

    private static let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.timeZone = TimeZone(identifier: "Asia/Jakarta")
        df.locale = Locale(identifier: "id_ID")
        df.dateFormat = "EEEE, d MMMM yyyy"
        return df
    }()

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    // 1. Minimalist Location Status Strip (directly on canvas)
                    locationStatusHeader

                    // 2. Swiss / Apple Editorial Clock (directly on canvas — zero navy hero box)
                    editorialClockSection

                    // 3. Single Focused Tactile Primary CTA (zero card wrapper, zero dead duplicate button)
                    primaryActionArea

                    // 4. Today's Clean Ledger Card
                    if let today = statusData?.today {
                        todayLedgerCard(today)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .background(DS.canvas.ignoresSafeArea())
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

    // MARK: - Location Strip

    private var locationStatusHeader: some View {
        let radius = statusData?.geofence.radiusMeters ?? 150
        let dist = locationManager.distanceToOfficeMeters
        let inRange = (dist ?? .greatestFiniteMagnitude) <= radius
        let dotColor: Color = locationManager.errorMessage != nil ? DS.danger : (dist == nil ? .secondary : (inRange ? DS.positive : DS.warning))

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 8, height: 8)

                if locationManager.errorMessage != nil {
                    Text("GPS tidak aktif")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(DS.danger)
                } else if let dist {
                    Text(inRange ? "Dalam radius kantor" : "Di luar radius kantor")
                        .font(.subheadline.weight(.semibold))
                    Text("· \(Int(dist.rounded())) m")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                } else {
                    Text("Mencari lokasi GPS...")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    Haptics.light()
                    locationManager.refreshOnce()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                .accessibilityLabel("Perbarui Lokasi")
            }

            if let err = locationManager.errorMessage {
                Text(err)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text(locationManager.addressText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            if let dist, dist > radius, locationManager.errorMessage == nil {
                Text("Presensi di luar \(Int(radius)) m akan masuk sebagai Pending Verifikasi Admin.")
                    .font(.caption)
                    .foregroundStyle(DS.warning)
                    .padding(.top, 2)
            }
        }
        .cleanCard(padding: 15)
    }

    // MARK: - Editorial Swiss Clock (Directly on Canvas)

    private var editorialClockSection: some View {
        VStack(spacing: 8) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                VStack(spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 1) {
                        Text(Self.hourMinFormatter.string(from: context.date))
                            .font(.system(size: 62, weight: .bold, design: .default).monospacedDigit())
                            .tracking(-2.0)
                        Text(Self.secFormatter.string(from: context.date))
                            .font(.system(size: 26, weight: .medium, design: .default).monospacedDigit())
                            .foregroundStyle(.tertiary)
                    }

                    Text(Self.dateFormatter.string(from: context.date))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            if let shift = statusData?.shift {
                Text("Shift \(shift.name) · \(shift.schedule) WIB")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(DS.surface, in: Capsule())
                    .overlay(Capsule().strokeBorder(DS.hairline, lineWidth: 0.6))
                    .padding(.top, 2)
            } else if isLoading {
                ProgressView().padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
    }

    // MARK: - Single Focused Primary Action

    private var primaryActionArea: some View {
        let shift = statusData?.shift
        let hasCheckIn = statusData?.today.masuk != nil
        let hasCheckOut = statusData?.today.pulang != nil
        let isBypass = shift?.isBypass ?? false

        return VStack(spacing: 10) {
            if let errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(DS.danger)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if isBypass {
                // Mode Testing: tampilkan kedua tombol bersih tanpa wrapper card
                HStack(spacing: 10) {
                    Button {
                        Haptics.medium()
                        pendingPunchType = "masuk"
                        showCamera = true
                    } label: {
                        Label("Masuk", systemImage: "camera")
                    }
                    .buttonStyle(SolidPrimaryButtonStyle(disabled: isSubmitting))

                    Button {
                        Haptics.medium()
                        pendingPunchType = "pulang"
                        showCamera = true
                    } label: {
                        Label("Pulang", systemImage: "arrow.up.right")
                    }
                    .buttonStyle(SecondaryOutlineButtonStyle())
                }
                .disabled(isSubmitting || statusData == nil)
            } else if !hasCheckIn {
                let locked = shift?.isPastCheckInLock ?? false
                Button {
                    Haptics.medium()
                    pendingPunchType = "masuk"
                    showCamera = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: locked ? "lock" : "camera")
                        Text(locked ? "Presensi Masuk Terkunci (> \(shift?.checkInLimit ?? "") WIB)" : "Absen Masuk")
                    }
                }
                .buttonStyle(SolidPrimaryButtonStyle(disabled: locked || isSubmitting || statusData == nil))
                .disabled(locked || isSubmitting || statusData == nil)
            } else if !hasCheckOut {
                let locked = shift?.isBeforeCheckOut ?? false
                Button {
                    Haptics.medium()
                    pendingPunchType = "pulang"
                    showCamera = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: locked ? "clock" : "camera")
                        Text(locked ? "Absen Pulang Dibuka \(shift?.minCheckOutTime ?? "15:00") WIB" : "Absen Pulang")
                    }
                }
                .buttonStyle(SolidPrimaryButtonStyle(disabled: locked || isSubmitting || statusData == nil))
                .disabled(locked || isSubmitting || statusData == nil)
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(DS.positive)
                    Text("Presensi hari ini telah lengkap")
                        .font(.subheadline.weight(.semibold))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.radiusControl, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: DS.radiusControl, style: .continuous).strokeBorder(DS.hairline, lineWidth: 0.7))
            }
        }
    }

    // MARK: - Today Ledger Card

    private func todayLedgerCard(_ today: TodayAttendance) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            CleanSectionHeader(title: "Catatan Hari Ini")

            VStack(spacing: 0) {
                ledgerRow(title: "Masuk", punch: today.masuk)
                Divider()
                    .overlay(DS.hairline)
                    .padding(.leading, 62)
                ledgerRow(title: "Pulang", punch: today.pulang)
            }
            .cleanCard(padding: 0)
        }
    }

    private func ledgerRow(title: String, punch: AttendancePunch?) -> some View {
        HStack(spacing: 13) {
            FaceThumbnail(
                urlString: punch?.photoURL,
                size: 46,
                cornerRadius: 11,
                fallbackIcon: punch == nil ? "clock" : "checkmark",
                onTap: { previewPhotoURL = $0 }
            )

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    if let punch {
                        VerifBadge(status: punch.verif)
                    }
                }
                if let punch {
                    Text("\(punch.jam) WIB")
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                    Text(punch.lokasiAbsen)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else {
                    Text("Belum tercatat")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 13)
    }

    // MARK: - Confirm Selfie Sheet

    private var confirmSelfieSheet: some View {
        NavigationStack {
            VStack(spacing: 18) {
                if let capturedImage {
                    Image(uiImage: capturedImage)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 380)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .padding(.horizontal, 16)
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Absen \(pendingPunchType.capitalized)")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        if let dist = locationManager.distanceToOfficeMeters {
                            let inRange = dist <= (statusData?.geofence.radiusMeters ?? 150)
                            Text("\(Int(dist.rounded())) m")
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(inRange ? DS.positive : DS.warning)
                        }
                    }
                    Text(locationManager.addressText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                .cleanCard(padding: 14)
                .padding(.horizontal, 16)

                Spacer()

                HStack(spacing: 10) {
                    Button("Foto Ulang") {
                        Haptics.light()
                        showConfirmSheet = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            showCamera = true
                        }
                    }
                    .buttonStyle(SecondaryOutlineButtonStyle())
                    .disabled(isSubmitting)

                    Button {
                        Haptics.medium()
                        Task { await submitCurrentSelfie() }
                    } label: {
                        if isSubmitting {
                            ProgressView().tint(DS.inkInverse)
                        } else {
                            Text("Kirim Presensi")
                        }
                    }
                    .buttonStyle(SolidPrimaryButtonStyle(disabled: isSubmitting))
                    .disabled(isSubmitting)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
            .padding(.top, 12)
            .background(DS.canvas.ignoresSafeArea())
            .navigationTitle("Konfirmasi Foto")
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
            alertTitle = result.data.verif == "Yes" ? "Presensi Berhasil" : "Tercatat (Pending)"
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
