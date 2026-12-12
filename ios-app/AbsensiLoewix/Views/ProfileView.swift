import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var authStore: AuthStore
    @EnvironmentObject private var networkMonitor: NetworkMonitor
    @EnvironmentObject private var checkoutReminder: CheckoutReminderManager
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(AppThemeMode.storageKey) private var themeModeRaw: String = AppThemeMode.light.rawValue

    @State private var showEditSheet = false
    @State private var showLogoutConfirm = false
    @State private var noticeText: String?
    @State private var noticeTone: InlineNotice.Tone = .success
    @State private var faceStatus: FaceVerificationInfo?
    @State private var showFaceEnroll = false
    @State private var isEnrollingFace = false
    @State private var copiedField: String?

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

    // MARK: - Clean Apple-Style Employee Identity Card

    private func employeeIDCard(_ emp: Employee) -> some View {
        let rawStatus = emp.statusKaryawan.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayStatus = rawStatus.isEmpty ? "Aktif" : rawStatus.capitalized
        let isActiveStatus = rawStatus.isEmpty || rawStatus.lowercased() == "aktif"
        let joinLabel = formattedJoinDate(emp.tanggalMasuk)

        return VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 16) {
                // Header strip: authentic Loewix badge mark + crisp capitalized status pill
                HStack(alignment: .center) {
                    LoewixWordmark(height: 17)

                    Spacer()

                    HStack(spacing: 5.5) {
                        Circle()
                            .fill(isActiveStatus ? DS.emerald : DS.inkTertiary)
                            .frame(width: 6, height: 6)
                        Text(displayStatus)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(isActiveStatus ? DS.emerald : DS.inkSecondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4.5)
                    .background(
                        Capsule().fill(isActiveStatus ? DS.emeraldTint : DS.surfaceMuted)
                    )
                }

                // Identity row: clean left-aligned portrait + clear typographic hierarchy
                HStack(alignment: .center, spacing: 14) {
                    ZStack(alignment: .bottomTrailing) {
                        EmployeeAvatar(
                            photoURL: emp.photoURL,
                            initials: emp.initials,
                            size: 64,
                            liveRingColor: DS.border
                        )
                        .shadow(color: Color.black.opacity(colorScheme == .light ? 0.06 : 0), radius: 5, y: 2)

                        if faceStatus?.isApproved == true {
                            ZStack {
                                Circle()
                                    .fill(DS.emerald)
                                    .frame(width: 20, height: 20)
                                Image(systemName: "checkmark")
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundStyle(.white)
                            }
                            .overlay(
                                Circle().strokeBorder(DS.surface, lineWidth: 2)
                            )
                            .offset(x: 2, y: 2)
                        }
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(emp.nama)
                            .font(.system(size: 19.5, weight: .bold))
                            .tracking(-0.3)
                            .foregroundStyle(DS.ink)
                            .lineLimit(2)

                        Text(emp.jabatan.isEmpty ? "Karyawan" : emp.jabatan)
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundStyle(DS.inkSecondary)
                            .lineLimit(1)

                        if !joinLabel.isEmpty {
                            Text("Bergabung \(joinLabel)")
                                .font(.system(size: 12, weight: .regular))
                                .foregroundStyle(DS.inkTertiary)
                                .padding(.top, 1)
                        }
                    }

                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 16)
            .padding(.bottom, 18)

            Rectangle()
                .fill(DS.border.opacity(0.85))
                .frame(height: 0.75)

            // Structured 3-column metadata footer with tap-to-copy on NIK & NIP
            HStack(spacing: 0) {
                copyableMetricColumn(key: "NIK", label: "NIK", value: emp.nik)

                Rectangle()
                    .fill(DS.border.opacity(0.85))
                    .frame(width: 0.75, height: 26)

                copyableMetricColumn(key: "NIP", label: "NIP", value: emp.nip)

                Rectangle()
                    .fill(DS.border.opacity(0.85))
                    .frame(width: 0.75, height: 26)

                metricColumn(label: "SHIFT", value: shiftDisplayName(emp.shifting))
            }
            .padding(.vertical, 13)
            .background(DS.surfaceMuted.opacity(colorScheme == .light ? 0.55 : 0.35))
        }
        .background(DS.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(DS.border, lineWidth: 0.8)
        )
        .shadow(
            color: colorScheme == .light ? Color(hex: 0x0B1B33, opacity: 0.055) : .clear,
            radius: 16,
            x: 0,
            y: 6
        )
    }

    private func copyableMetricColumn(key: String, label: String, value: String) -> some View {
        let isCopied = copiedField == key
        return Button {
            guard !value.isEmpty else { return }
            UIPasteboard.general.string = value
            Haptics.light()
            withAnimation(.easeInOut(duration: 0.18)) {
                copiedField = key
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                if copiedField == key {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        copiedField = nil
                    }
                }
            }
        } label: {
            VStack(spacing: 3) {
                Text(isCopied ? "TERSALIN" : label)
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(isCopied ? DS.emerald : DS.inkTertiary)
                Text(value.isEmpty ? "-" : value)
                    .font(.system(size: 15, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(DS.ink)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func metricColumn(label: String, value: String) -> some View {
        VStack(spacing: 3) {
            Text(label)
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.8)
                .foregroundStyle(DS.inkTertiary)
            Text(value.isEmpty ? "-" : value)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(DS.ink)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }

    private func shiftDisplayName(_ raw: String) -> String {
        let code = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        switch code {
        case "P": return "Pagi"
        case "P8": return "Pagi 08"
        case "M": return "Tengah"
        case "N", "S": return "Siang"
        case "T": return "Harco"
        case "TEST": return "Testing"
        case "": return "Reguler"
        default: return code
        }
    }

    private func formattedJoinDate(_ raw: String) -> String {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, cleaned != "0000-00-00" else { return "" }
        let parts = cleaned.prefix(10).split(separator: "-")
        if parts.count == 3, let year = Int(parts[0]), let month = Int(parts[1]), (1...12).contains(month) {
            let shortMonths = ["Jan", "Feb", "Mar", "Apr", "Mei", "Jun", "Jul", "Agu", "Sep", "Okt", "Nov", "Des"]
            return "\(shortMonths[month - 1]) \(year)"
        }
        return cleaned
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
