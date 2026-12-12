import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var authStore: AuthStore
    @EnvironmentObject private var networkMonitor: NetworkMonitor
    @EnvironmentObject private var checkoutReminder: CheckoutReminderManager
    @AppStorage(AppThemeMode.storageKey) private var themeModeRaw: String = AppThemeMode.light.rawValue

    @State private var showEditSheet = false
    @State private var showLogoutConfirm = false
    @State private var noticeText: String?
    @State private var noticeTone: InlineNotice.Tone = .success
    @State private var faceStatus: FaceVerificationInfo?
    @State private var showFaceEnroll = false
    @State private var isEnrollingFace = false

    private var employee: Employee? { authStore.employee }

    private var themeMode: AppThemeMode {
        AppThemeMode(rawValue: themeModeRaw) ?? .light
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    if let noticeText {
                        InlineNotice(text: noticeText, tone: noticeTone)
                    }

                    if let emp = employee {
                        employeeIDCard(emp)
                        chikaAssistantCard
                        appearanceCard
                        securityCard
                        contactCard(emp)
                        bankCard(emp)
                    }

                    Button {
                        Haptics.warning()
                        showLogoutConfirm = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                            Text("Keluar dari Akun")
                        }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(DS.danger)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(
                            RoundedRectangle(cornerRadius: DS.radiusControl, style: .continuous)
                                .fill(DS.dangerTint)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: DS.radiusControl, style: .continuous)
                                .strokeBorder(DS.danger.opacity(0.24), lineWidth: 0.8)
                        )
                    }
                    .buttonStyle(.plain)

                    VStack(spacing: 6) {
                        LoewixWordmark(height: 18)
                        Text("Absensi Loewix · Gravitti Technology")
                            .font(.system(size: 11.5))
                            .foregroundStyle(DS.inkTertiary)
                    }
                    .padding(.top, 6)
                }
                .padding(.horizontal, DS.pagePadding)
                .padding(.top, 10)
                .padding(.bottom, 30)
            }
            .background(DS.canvas.ignoresSafeArea())
            .navigationTitle("Profil")
            .navigationBarTitleDisplayMode(.large)
            .confirmationDialog("Keluar dari Absensi Loewix?", isPresented: $showLogoutConfirm, titleVisibility: .visible) {
                Button("Keluar", role: .destructive) {
                    authStore.logout()
                }
                Button("Batal", role: .cancel) {}
            }
            .sheet(isPresented: $showEditSheet) {
                if let emp = employee {
                    EditContactSheet(employee: emp) { updated, message in
                        authStore.employee = updated
                        noticeTone = .success
                        noticeText = message
                    }
                    .environmentObject(authStore)
                }
            }
            .fullScreenCover(isPresented: $showFaceEnroll) {
                FaceScannerView(mode: .enroll) { photos in
                    Task { await uploadFaceFromProfile(photos) }
                }
            }
            .task {
                await refreshFaceStatus()
            }
        }
    }

    // MARK: - Signature Loewix Employee ID Card

    private func employeeIDCard(_ emp: Employee) -> some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                LinearGradient(
                    colors: [Color(hex: 0x2FA0FF), Color(hex: 0x1273EA)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                OpticalRingsPattern(color: .white, lineOpacity: 0.14, centerOffset: UnitPoint(x: 0.88, y: 0.28))

                HStack {
                    Text("KARTU KARYAWAN")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.2)
                        .foregroundStyle(Color.white.opacity(0.8))
                    Spacer()
                    Text(emp.statusKaryawan.isEmpty ? "Aktif" : emp.statusKaryawan)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3.5)
                        .background(Capsule().fill(Color.white.opacity(0.18)))
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
            }
            .frame(height: 76)

            VStack(spacing: 10) {
                EmployeeAvatar(photoURL: emp.photoURL, initials: emp.initials, size: 74, liveRingColor: DS.surface)
                    .shadow(color: Color.black.opacity(0.12), radius: 6, y: 3)
                    .offset(y: -37)
                    .padding(.bottom, -33)

                VStack(spacing: 3) {
                    Text(emp.nama)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(DS.ink)
                    Text(emp.jabatan)
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(DS.cerulean)
                }

                HStack(spacing: 8) {
                    idBadge(label: "NIK", value: emp.nik)
                    idBadge(label: "NIP", value: emp.nip)
                    if !emp.shifting.isEmpty {
                        idBadge(label: "Shift", value: emp.shifting)
                    }
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity)
            .background(DS.surface)
        }
        .clipShape(RoundedRectangle(cornerRadius: DS.radiusXL, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusXL, style: .continuous)
                .strokeBorder(DS.border, lineWidth: 0.75)
        )
    }

    private func idBadge(label: String, value: String) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(DS.inkTertiary)
            Text(value)
                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                .foregroundStyle(DS.ink)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Capsule().fill(DS.surfaceMuted))
    }

    // MARK: - Asisten Presensi (Chika Retno Sari)

    private var chikaAssistantCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            LoewixSectionHeader(title: "Asisten Presensi", dotColor: DS.warning)

            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Image("ChikaMascotReminder")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(DS.warningTint))
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(DS.warning.opacity(0.35), lineWidth: 1))

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Asisten Loewix")
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundStyle(DS.ink)
                        Text("Pengingat absen pulang otomatis & deteksi sinyal")
                            .font(.system(size: 12))
                            .foregroundStyle(DS.inkSecondary)
                            .lineLimit(2)
                    }
                    Spacer()
                }

                HStack(spacing: 8) {
                    Button {
                        Haptics.light()
                        networkMonitor.reportUnstableConnection()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "wifi.slash")
                                .font(.system(size: 12, weight: .semibold))
                            Text("Preview Sinyal")
                                .font(.system(size: 12.5, weight: .semibold))
                        }
                        .foregroundStyle(DS.danger)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(DS.dangerTint))
                    }
                    .buttonStyle(.plain)

                    Button {
                        Haptics.light()
                        checkoutReminder.showCheckoutMascot = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "alarm.fill")
                                .font(.system(size: 12, weight: .semibold))
                            Text("Preview Pulang")
                                .font(.system(size: 12.5, weight: .semibold))
                        }
                        .foregroundStyle(DS.cerulean)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(DS.ceruleanTint))
                    }
                    .buttonStyle(.plain)
                }
            }
            .loewixCard(padding: 14)
        }
    }

    // MARK: - Appearance & Security

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            LoewixSectionHeader(
                title: "Tampilan Aplikasi",
                dotColor: DS.cerulean,
                trailingText: "Preview Intro",
                trailingAction: {
                    Haptics.light()
                    NotificationCenter.default.post(name: .replayLoewixSplash, object: nil)
                }
            )

            HStack(spacing: 8) {
                ForEach(AppThemeMode.allCases) { mode in
                    let active = themeMode == mode
                    Button {
                        Haptics.light()
                        themeModeRaw = mode.rawValue
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: mode.icon)
                                .font(.system(size: 12.5, weight: .semibold))
                            Text(mode.title)
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .foregroundStyle(active ? .white : DS.inkSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(active ? DS.cerulean : DS.surfaceMuted)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .loewixCard(padding: 10)
        }
    }

    private var securityCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            LoewixSectionHeader(title: "Keamanan", dotColor: DS.emerald)

            VStack(spacing: 12) {
                Toggle(isOn: $authStore.biometricEnabled) {
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(DS.emeraldTint)
                                .frame(width: 36, height: 36)
                            Image(systemName: "faceid")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(DS.emerald)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Kunci dengan Face ID")
                                .font(.system(size: 14.5, weight: .semibold))
                                .foregroundStyle(DS.ink)
                            Text("Minta verifikasi saat membuka aplikasi")
                                .font(.system(size: 12))
                                .foregroundStyle(DS.inkSecondary)
                        }
                    }
                }
                .tint(DS.cerulean)

                if let fv = faceStatus, fv.isActive {
                    Divider().overlay(DS.border)

                    HStack(spacing: 12) {
                        let statusColor: Color = fv.isApproved ? DS.emerald : (fv.isPending ? DS.warning : (fv.isRejected ? DS.danger : DS.cerulean))
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(statusColor.opacity(0.14))
                                .frame(width: 36, height: 36)
                            Image(systemName: fv.isApproved ? "checkmark.shield.fill" : "person.crop.rectangle.badge.plus")
                                .font(.system(size: 15.5, weight: .semibold))
                                .foregroundStyle(statusColor)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 5) {
                                Text("Verifikasi Wajah Absen")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(DS.ink)
                                Text(fv.isStrict ? "WAJIB" : "UJI COBA")
                                    .font(.system(size: 9, weight: .heavy))
                                    .foregroundStyle(fv.isStrict ? DS.cerulean : DS.warning)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(fv.isStrict ? DS.ceruleanTint : DS.warningTint))
                            }
                            Text(
                                fv.isApproved ? "Terkunci & Aktif (Reset via Admin)"
                                    : (fv.isPending ? "Menunggu persetujuan HR/Admin"
                                       : (fv.isRejected ? "Ditolak — ketuk untuk daftar ulang" : "Belum mendaftarkan wajah"))
                            )
                            .font(.system(size: 12))
                            .foregroundStyle(DS.inkSecondary)
                        }

                        Spacer(minLength: 4)

                        if fv.mustEnroll {
                            Button {
                                Haptics.light()
                                showFaceEnroll = true
                            } label: {
                                if isEnrollingFace {
                                    ProgressView().controlSize(.small)
                                } else {
                                    Text("Daftar")
                                        .font(.system(size: 12.5, weight: .bold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6.5)
                                        .background(Capsule().fill(DS.cerulean))
                                }
                            }
                            .buttonStyle(.plain)
                            .disabled(isEnrollingFace)
                        }
                    }
                }
            }
            .loewixCard(padding: 14)
        }
    }

    private func refreshFaceStatus() async {
        guard let token = authStore.token else { return }
        if let info = try? await APIClient.shared.fetchFaceStatus(token: token) {
            faceStatus = info
        }
    }

    private func uploadFaceFromProfile(_ photos: FaceEnrollPhotos) async {
        guard let token = authStore.token,
              let frontData = photos.front.jpegData(compressionQuality: 0.82) else { return }
        isEnrollingFace = true
        defer { isEnrollingFace = false }
        do {
            let res = try await APIClient.shared.enrollFace(
                token: token,
                frontData: frontData,
                leftData: photos.left?.jpegData(compressionQuality: 0.80),
                rightData: photos.right?.jpegData(compressionQuality: 0.80)
            )
            Haptics.success()
            faceStatus = res.data
            noticeTone = .success
            noticeText = res.message.isEmpty ? "Wajah berhasil didaftarkan! Menunggu persetujuan HR." : res.message
        } catch {
            Haptics.error()
            noticeTone = .error
            noticeText = error.localizedDescription
        }
    }

    // MARK: - Contact & Bank Info

    private func contactCard(_ emp: Employee) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            LoewixSectionHeader(
                title: "Kontak & Alamat",
                dotColor: DS.cerulean,
                trailingText: "Ubah",
                trailingAction: {
                    Haptics.light()
                    showEditSheet = true
                }
            )

            VStack(spacing: 11) {
                infoRow(label: "Email", value: emp.email)
                Divider().overlay(DS.border)
                infoRow(label: "No. HP", value: emp.nomorHandphone)
                Divider().overlay(DS.border)
                infoRow(label: "Telepon", value: emp.nomorTelepon)
                Divider().overlay(DS.border)
                infoRow(label: "Alamat", value: emp.alamat)
            }
            .loewixCard(padding: 15)
        }
    }

    private func bankCard(_ emp: Employee) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            LoewixSectionHeader(title: "Rekening Gaji", dotColor: DS.emerald)

            VStack(spacing: 11) {
                infoRow(label: "Bank", value: emp.namaBank)
                Divider().overlay(DS.border)
                infoRow(label: "No. Rekening", value: emp.nomorRekening)
                Divider().overlay(DS.border)
                infoRow(label: "Atas Nama", value: emp.namaPemilikRekening)
                Divider().overlay(DS.border)
                infoRow(label: "Tanggal Masuk", value: emp.tanggalMasuk)
            }
            .loewixCard(padding: 15)
        }
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(label)
                .font(.system(size: 13))
                .foregroundStyle(DS.inkSecondary)
                .frame(width: 98, alignment: .leading)
            Text(value.isEmpty ? "-" : value)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(DS.ink)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .multilineTextAlignment(.trailing)
        }
    }
}

private struct EditContactSheet: View {
    @EnvironmentObject private var authStore: AuthStore
    @Environment(\.dismiss) private var dismiss

    let employee: Employee
    var onSaved: (Employee, String) -> Void

    @State private var email: String
    @State private var nomorHP: String
    @State private var nomorTelepon: String
    @State private var alamat: String
    @State private var isSaving = false
    @State private var errorMessage: String?

    init(employee: Employee, onSaved: @escaping (Employee, String) -> Void) {
        self.employee = employee
        self.onSaved = onSaved
        _email = State(initialValue: employee.email)
        _nomorHP = State(initialValue: employee.nomorHandphone)
        _nomorTelepon = State(initialValue: employee.nomorTelepon)
        _alamat = State(initialValue: employee.alamat)
    }

    var body: some View {
        NavigationStack {
            Form {
                if let errorMessage {
                    Section {
                        InlineNotice(text: errorMessage, tone: .error)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                }

                Section("Informasi Kontak") {
                    TextField("Email", text: $email)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Nomor Handphone", text: $nomorHP)
                        .keyboardType(.phonePad)
                    TextField("Nomor Telepon", text: $nomorTelepon)
                        .keyboardType(.phonePad)
                    TextField("Alamat Lengkap", text: $alamat, axis: .vertical)
                        .lineLimit(2...5)
                }
            }
            .navigationTitle("Ubah Kontak")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task { await save() }
                    } label: {
                        if isSaving { ProgressView() } else { Text("Simpan").bold() }
                    }
                    .disabled(isSaving)
                }
            }
        }
    }

    private func save() async {
        guard let token = authStore.token else { return }
        isSaving = true
        defer { isSaving = false }
        errorMessage = nil
        do {
            let payload = UpdateProfilePayload(
                email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                nomorHandphone: nomorHP.trimmingCharacters(in: .whitespacesAndNewlines),
                nomorTelepon: nomorTelepon.trimmingCharacters(in: .whitespacesAndNewlines),
                alamat: alamat.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            let res = try await APIClient.shared.updateProfile(token: token, payload: payload)
            Haptics.success()
            onSaved(res.data, res.message.isEmpty ? "Profil berhasil diperbarui." : res.message)
            dismiss()
        } catch {
            Haptics.error()
            authStore.handleUnauthorizedIfNeeded(error)
            errorMessage = error.localizedDescription
        }
    }
}
