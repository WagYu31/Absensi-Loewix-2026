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
            ScrollView {
                VStack(spacing: 16) {
                    liveClockAndShiftCard
                    gpsStatusCard
                    actionButtonsCard
                    if let today = statusData?.today {
                        todayLogsCard(today)
                    }
                    guidelinesCard
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Presensi")
            .refreshable {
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
            .alert(alertTitle, isPresented: $showAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
        }
    }

    private var liveClockAndShiftCard: some View {
        VStack(spacing: 10) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                VStack(spacing: 4) {
                    Text(Self.wibClockFormatter.string(from: context.date) + " WIB")
                        .font(.system(size: 36, weight: .heavy, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                    Text(Self.wibDateFormatter.string(from: context.date))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.8))
                }
            }

            if let shift = statusData?.shift {
                HStack(spacing: 8) {
                    Label("Shift \(shift.name)", systemImage: "clock.fill")
                    Text("•")
                    Text(shift.schedule)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.16), in: Capsule())
            } else if isLoading {
                ProgressView()
                    .tint(.white)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .padding(.horizontal, 16)
        .background(
            LinearGradient(
                colors: [Color(red: 0.059, green: 0.090, blue: 0.165), Color(red: 0.118, green: 0.251, blue: 0.686)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
    }

    private var gpsStatusCard: some View {
        let radius = statusData?.geofence.radiusMeters ?? 150
        let dist = locationManager.distanceToOfficeMeters
        let inRange = (dist ?? .greatestFiniteMagnitude) <= radius

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Lokasi GPS", systemImage: "location.fill")
                    .font(.subheadline.weight(.bold))
                Spacer()
                Button {
                    locationManager.refreshOnce()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.footnote.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }

            if let err = locationManager.errorMessage {
                Label(err, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.red)
            } else if let dist {
                HStack(spacing: 8) {
                    Image(systemName: inRange ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                        .foregroundStyle(inRange ? .green : .orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(inRange ? "Di dalam radius kantor" : "Di luar radius kantor (> \(Int(radius)) m)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(inRange ? .green : .orange)
                        Text("Jarak ke kantor: \(Int(dist.rounded())) meter")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Text(locationManager.addressText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                if !inRange {
                    Text("Presensi tetap dapat dikirim, namun berstatus Pending Verifikasi Admin.")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                        .padding(.top, 2)
                }
            } else {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Mendeteksi koordinat GPS...")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var actionButtonsCard: some View {
        let shift = statusData?.shift
        let hasCheckIn = statusData?.today.masuk != nil
        let hasCheckOut = statusData?.today.pulang != nil
        let isBypass = shift?.isBypass ?? false
        let checkInLocked = !isBypass && (hasCheckIn || (shift?.isPastCheckInLock ?? false))
        let checkOutLocked = !isBypass && (hasCheckOut || (shift?.isBeforeCheckOut ?? false))

        return VStack(spacing: 12) {
            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Button {
                pendingPunchType = "masuk"
                showCamera = true
            } label: {
                HStack {
                    Image(systemName: hasCheckIn ? "checkmark.circle.fill" : "camera.fill")
                    Text(checkInButtonTitle(hasCheckIn: hasCheckIn, shift: shift))
                        .font(.headline)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(hasCheckIn ? .green : .blue)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .disabled(checkInLocked || isSubmitting || statusData == nil)

            Button {
                pendingPunchType = "pulang"
                showCamera = true
            } label: {
                HStack {
                    Image(systemName: hasCheckOut ? "checkmark.circle.fill" : "door.left.hand.open")
                    Text(checkOutButtonTitle(hasCheckOut: hasCheckOut, shift: shift))
                        .font(.headline)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(hasCheckOut ? .green : .indigo)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .disabled(checkOutLocked || isSubmitting || statusData == nil)
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func checkInButtonTitle(hasCheckIn: Bool, shift: ShiftInfo?) -> String {
        if hasCheckIn && !(shift?.isBypass ?? false) {
            return "Masuk (Sudah Tercatat)"
        }
        if let shift, shift.isPastCheckInLock {
            return "Masuk Terkunci (> \(shift.checkInLimit) WIB)"
        }
        return "Absen Masuk (Check-In)"
    }

    private func checkOutButtonTitle(hasCheckOut: Bool, shift: ShiftInfo?) -> String {
        if hasCheckOut && !(shift?.isBypass ?? false) {
            return "Pulang (Sudah Tercatat)"
        }
        if let shift, shift.isBeforeCheckOut {
            return "Pulang Mulai \(shift.minCheckOutTime) WIB"
        }
        return "Absen Pulang (Check-Out)"
    }

    private func todayLogsCard(_ today: TodayAttendance) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Catatan Hari Ini")
                .font(.headline)

            punchDetailRow(title: "Absen Masuk", punch: today.masuk)
            Divider()
            punchDetailRow(title: "Absen Pulang", punch: today.pulang)
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func punchDetailRow(title: String, punch: AttendancePunch?) -> some View {
        HStack(spacing: 12) {
            if let photoStr = punch?.photoURL, let url = URL(string: photoStr), !photoStr.isEmpty {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    default:
                        Color(.tertiarySystemFill)
                    }
                }
                .frame(width: 48, height: 48)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(.tertiarySystemFill))
                    .frame(width: 48, height: 48)
                    .overlay {
                        Image(systemName: punch == nil ? "clock" : "checkmark.seal.fill")
                            .foregroundStyle(punch == nil ? Color.secondary : Color.green)
                    }
            }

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
                        .font(.subheadline.weight(.bold).monospacedDigit())
                    Text(punch.lokasiAbsen)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else {
                    Text("Belum ada presensi")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var guidelinesCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Ketentuan Presensi", systemImage: "info.circle.fill")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
            Text("• Pastikan layanan lokasi GPS iPhone aktif.\n• Radius verifikasi otomatis kantor adalah 150 meter.\n• Foto selfie wajib diambil jelas sebelum mengirim presensi.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var confirmSelfieSheet: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if let capturedImage {
                    Image(uiImage: capturedImage)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 360)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .padding(.horizontal, 16)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Label("Tipe: Absen \(pendingPunchType.capitalized)", systemImage: "person.badge.clock")
                        .font(.subheadline.weight(.semibold))
                    Label(locationManager.addressText, systemImage: "mappin.and.ellipse")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    if let dist = locationManager.distanceToOfficeMeters {
                        Label("Jarak ke kantor: \(Int(dist.rounded())) m", systemImage: "location.circle")
                            .font(.caption)
                            .foregroundStyle(dist <= (statusData?.geofence.radiusMeters ?? 150) ? .green : .orange)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.horizontal, 16)

                Spacer()

                HStack(spacing: 12) {
                    Button {
                        showConfirmSheet = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            showCamera = true
                        }
                    } label: {
                        Label("Foto Ulang", systemImage: "arrow.counterclockwise")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.bordered)
                    .disabled(isSubmitting)

                    Button {
                        Task { await submitCurrentSelfie() }
                    } label: {
                        HStack {
                            if isSubmitting {
                                ProgressView().tint(.white)
                            } else {
                                Label("Kirim Presensi", systemImage: "paperplane.fill")
                            }
                        }
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isSubmitting)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
            .padding(.top, 12)
            .navigationTitle("Konfirmasi Selfie")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") {
                        showConfirmSheet = false
                    }
                    .disabled(isSubmitting)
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
            showConfirmSheet = false
            capturedImage = nil
            alertTitle = result.data.verif == "Yes" ? "Presensi Berhasil" : "Tercatat (Pending Verifikasi)"
            alertMessage = result.message
            showAlert = true
            await loadStatus()
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
            showConfirmSheet = false
            alertTitle = "Presensi Gagal"
            alertMessage = error.localizedDescription
            showAlert = true
        }
    }
}
