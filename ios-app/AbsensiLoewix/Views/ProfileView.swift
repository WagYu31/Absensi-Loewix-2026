import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var authStore: AuthStore
    @AppStorage(AppThemeMode.storageKey) private var themeModeRaw: String = AppThemeMode.light.rawValue

    @State private var showEditSheet = false
    @State private var showLogoutConfirm = false
    @State private var isRefreshing = false

    @State private var editEmail = ""
    @State private var editHP = ""
    @State private var editTelp = ""
    @State private var editAlamat = ""
    @State private var isSaving = false
    @State private var saveError: String?

    var body: some View {
        NavigationStack {
            ZStack {
                AtmosphericBackground(tint: DS.cobalt)

                ScrollView(showsIndicators: false) {
                    if let emp = authStore.employee {
                        VStack(spacing: 16) {
                            heroIdentityCard(emp)
                            employmentCard(emp)
                            contactCard(emp)
                            bankCard(emp)
                            appearanceCard
                            securityCard
                            logoutButton
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 32)
                    }
                }
            }
            .navigationTitle("Profil")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                Haptics.light()
                await refreshProfile()
            }
            .confirmationDialog("Keluar dari Absensi Loewix?", isPresented: $showLogoutConfirm, titleVisibility: .visible) {
                Button("Keluar", role: .destructive) {
                    Haptics.warning()
                    authStore.logout()
                }
                Button("Batal", role: .cancel) {}
            }
            .sheet(isPresented: $showEditSheet) {
                editProfileSheet
            }
        }
    }

    private func heroIdentityCard(_ emp: Employee) -> some View {
        VStack(spacing: 14) {
            EmployeeAvatar(
                photoURL: emp.photoURL,
                initials: emp.initials,
                size: 86,
                showHalo: true
            )

            VStack(spacing: 5) {
                Text(emp.nama)
                    .font(.system(.title2, design: .rounded).weight(.heavy))
                    .multilineTextAlignment(.center)
                Text(emp.jabatan)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                identityChip(icon: "number", text: "NIK \(emp.nik)", tint: DS.cobalt)
                identityChip(icon: "checkmark.circle.fill", text: emp.statusKaryawan.isEmpty ? "Aktif" : emp.statusKaryawan, tint: DS.emerald)
                if !emp.shifting.isEmpty {
                    identityChip(icon: "clock.fill", text: "Shift \(emp.shifting)", tint: DS.violet)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .bentoCard(padding: 22, radius: DS.radiusHero)
    }

    private func identityChip(icon: String, text: String, tint: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .bold))
            Text(text)
                .font(.caption2.weight(.bold))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(tint.opacity(0.13), in: Capsule())
    }

    private func employmentCard(_ emp: Employee) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionEyebrow(title: "Kepegawaian")
            infoLine(icon: "person.text.rectangle", tint: DS.cobalt, label: "NIP", value: emp.nip)
            Divider().overlay(DS.hairline)
            infoLine(icon: "calendar.badge.clock", tint: DS.emerald, label: "Tanggal Masuk", value: emp.tanggalMasuk.isEmpty ? "-" : emp.tanggalMasuk)
        }
        .bentoCard(padding: 18)
    }

    private func contactCard(_ emp: Employee) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Kontak & Alamat")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                Spacer()
                Button {
                    Haptics.light()
                    editEmail = emp.email
                    editHP = emp.nomorHandphone
                    editTelp = emp.nomorTelepon
                    editAlamat = emp.alamat
                    saveError = nil
                    showEditSheet = true
                } label: {
                    Label("Edit", systemImage: "pencil")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(DS.cobalt)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(DS.cobalt.opacity(0.12), in: Capsule())
                }
            }

            infoLine(icon: "envelope.fill", tint: DS.cobalt, label: "Email", value: emp.email.isEmpty ? "-" : emp.email)
            Divider().overlay(DS.hairline)
            infoLine(icon: "iphone", tint: DS.emerald, label: "Handphone", value: emp.nomorHandphone.isEmpty ? "-" : emp.nomorHandphone)
            Divider().overlay(DS.hairline)
            infoLine(icon: "phone.fill", tint: DS.sky, label: "Telepon", value: emp.nomorTelepon.isEmpty ? "-" : emp.nomorTelepon)
            Divider().overlay(DS.hairline)
            infoLine(icon: "house.fill", tint: DS.amber, label: "Alamat", value: emp.alamat.isEmpty ? "-" : emp.alamat)
        }
        .bentoCard(padding: 18)
    }

    private func bankCard(_ emp: Employee) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionEyebrow(title: "Rekening Penggajian")
            infoLine(icon: "building.columns.fill", tint: DS.emerald, label: "Bank", value: emp.namaBank.isEmpty ? "-" : emp.namaBank)
            Divider().overlay(DS.hairline)
            infoLine(icon: "creditcard.fill", tint: DS.cobalt, label: "Nomor Rekening", value: emp.nomorRekening.isEmpty ? "-" : emp.nomorRekening)
            Divider().overlay(DS.hairline)
            infoLine(icon: "person.fill", tint: DS.violet, label: "Atas Nama", value: emp.namaPemilikRekening.isEmpty ? "-" : emp.namaPemilikRekening)
        }
        .bentoCard(padding: 18)
    }

    private var appearanceCard: some View {
        let selectedMode = AppThemeMode(rawValue: themeModeRaw) ?? .light
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                IconSquircle(systemName: selectedMode.iconName, tint: selectedMode == .light ? DS.amber : DS.cobalt, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tampilan Aplikasi")
                        .font(.subheadline.weight(.bold))
                    Text("Pilih mode terang, gelap, atau ikuti pengaturan iPhone")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }

            Picker("Tema", selection: $themeModeRaw) {
                ForEach(AppThemeMode.allCases) { mode in
                    Text(mode.shortLabel).tag(mode.rawValue)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: themeModeRaw) { _ in
                Haptics.light()
            }
        }
        .bentoCard(padding: 16)
    }

    private var securityCard: some View {
        HStack(spacing: 12) {
            IconSquircle(systemName: "faceid", tint: DS.cobalt, size: 40)
            Toggle(isOn: $authStore.biometricEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Kunci dengan Face ID")
                        .font(.subheadline.weight(.bold))
                    Text("Minta autentikasi saat membuka aplikasi")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .tint(DS.cobalt)
        }
        .bentoCard(padding: 16)
    }

    private var logoutButton: some View {
        Button {
            Haptics.light()
            showLogoutConfirm = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "rectangle.portrait.and.arrow.right")
                Text("Keluar dari Akun")
            }
            .font(.subheadline.weight(.bold))
            .foregroundStyle(DS.coral)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(DS.coral.opacity(0.11), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(DS.coral.opacity(0.24), lineWidth: 0.8))
        }
        .buttonStyle(.plain)
    }

    private func infoLine(icon: String, tint: Color, label: String, value: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            IconSquircle(systemName: icon, tint: tint, size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
            }
            Spacer(minLength: 0)
        }
    }

    private var editProfileSheet: some View {
        NavigationStack {
            Form {
                Section("Kontak") {
                    TextField("Email", text: $editEmail)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Nomor Handphone", text: $editHP)
                        .keyboardType(.phonePad)
                    TextField("Nomor Telepon", text: $editTelp)
                        .keyboardType(.phonePad)
                }
                Section("Alamat") {
                    TextEditor(text: $editAlamat)
                        .frame(minHeight: 84)
                }
                if let saveError {
                    Section {
                        Text(saveError)
                            .font(.footnote)
                            .foregroundStyle(DS.coral)
                    }
                }
            }
            .navigationTitle("Edit Profil")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") { showEditSheet = false }
                        .disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Haptics.medium()
                        Task { await saveProfile() }
                    } label: {
                        if isSaving {
                            ProgressView()
                        } else {
                            Text("Simpan").fontWeight(.semibold)
                        }
                    }
                    .disabled(isSaving)
                }
            }
        }
    }

    private func refreshProfile() async {
        guard let token = authStore.token else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let fresh = try await APIClient.shared.fetchMe(token: token)
            authStore.employee = fresh
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
        }
    }

    private func saveProfile() async {
        guard let token = authStore.token else { return }
        isSaving = true
        saveError = nil
        defer { isSaving = false }
        do {
            let payload = UpdateProfilePayload(
                email: editEmail,
                nomorHandphone: editHP,
                nomorTelepon: editTelp,
                alamat: editAlamat
            )
            let res = try await APIClient.shared.updateProfile(token: token, payload: payload)
            Haptics.success()
            authStore.employee = res.data
            showEditSheet = false
        } catch {
            Haptics.warning()
            authStore.handleUnauthorizedIfNeeded(error)
            saveError = error.localizedDescription
        }
    }
}
