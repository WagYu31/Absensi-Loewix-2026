import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var authStore: AuthStore
    @AppStorage(AppThemeMode.storageKey) private var themeModeRaw: String = AppThemeMode.light.rawValue

    @State private var showEditSheet = false
    @State private var showLogoutConfirm = false
    @State private var editEmail = ""
    @State private var editHP = ""
    @State private var editTelp = ""
    @State private var editAlamat = ""
    @State private var isSaving = false
    @State private var saveError: String?

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                if let emp = authStore.employee {
                    VStack(spacing: 22) {
                        // Clean Identity Header Card
                        HStack(spacing: 14) {
                            EmployeeAvatar(photoURL: emp.photoURL, initials: emp.initials, size: 60)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(emp.nama)
                                    .font(.title3.weight(.bold))
                                Text(emp.jabatan)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                Text("NIK \(emp.nik) · Shift \(emp.shifting.isEmpty ? "-" : emp.shifting)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                        .cleanCard(padding: 16)

                        // Kepegawaian
                        VStack(alignment: .leading, spacing: 8) {
                            CleanSectionHeader(title: "Kepegawaian")
                            VStack(spacing: 0) {
                                kvRow("NIP", emp.nip)
                                Divider().overlay(DS.hairline).padding(.leading, 15)
                                kvRow("Status", emp.statusKaryawan.isEmpty ? "Aktif" : emp.statusKaryawan)
                                Divider().overlay(DS.hairline).padding(.leading, 15)
                                kvRow("Tanggal Masuk", emp.tanggalMasuk.isEmpty ? "-" : emp.tanggalMasuk)
                            }
                            .cleanCard(padding: 0)
                        }

                        // Kontak & Alamat
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("KONTAK & ALAMAT")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                    .tracking(0.5)
                                Spacer()
                                Button("Edit") {
                                    Haptics.light()
                                    editEmail = emp.email
                                    editHP = emp.nomorHandphone
                                    editTelp = emp.nomorTelepon
                                    editAlamat = emp.alamat
                                    saveError = nil
                                    showEditSheet = true
                                }
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(DS.accent)
                            }
                            .padding(.horizontal, 4)

                            VStack(spacing: 0) {
                                kvRow("Email", emp.email.isEmpty ? "-" : emp.email)
                                Divider().overlay(DS.hairline).padding(.leading, 15)
                                kvRow("Handphone", emp.nomorHandphone.isEmpty ? "-" : emp.nomorHandphone)
                                Divider().overlay(DS.hairline).padding(.leading, 15)
                                kvRow("Telepon", emp.nomorTelepon.isEmpty ? "-" : emp.nomorTelepon)
                                Divider().overlay(DS.hairline).padding(.leading, 15)
                                kvRow("Alamat", emp.alamat.isEmpty ? "-" : emp.alamat)
                            }
                            .cleanCard(padding: 0)
                        }

                        // Rekening
                        VStack(alignment: .leading, spacing: 8) {
                            CleanSectionHeader(title: "Rekening Penggajian")
                            VStack(spacing: 0) {
                                kvRow("Bank", emp.namaBank.isEmpty ? "-" : emp.namaBank)
                                Divider().overlay(DS.hairline).padding(.leading, 15)
                                kvRow("No. Rekening", emp.nomorRekening.isEmpty ? "-" : emp.nomorRekening)
                                Divider().overlay(DS.hairline).padding(.leading, 15)
                                kvRow("Atas Nama", emp.namaPemilikRekening.isEmpty ? "-" : emp.namaPemilikRekening)
                            }
                            .cleanCard(padding: 0)
                        }

                        // Preferensi & Keamanan
                        VStack(alignment: .leading, spacing: 8) {
                            CleanSectionHeader(title: "Preferensi")
                            VStack(spacing: 0) {
                                VStack(alignment: .leading, spacing: 10) {
                                    Text("Tampilan")
                                        .font(.subheadline.weight(.medium))
                                    Picker("Tema", selection: $themeModeRaw) {
                                        ForEach(AppThemeMode.allCases) { mode in
                                            Text(mode.shortLabel).tag(mode.rawValue)
                                        }
                                    }
                                    .pickerStyle(.segmented)
                                    .onChange(of: themeModeRaw) { _ in Haptics.light() }
                                }
                                .padding(15)

                                Divider().overlay(DS.hairline).padding(.leading, 15)

                                Toggle("Kunci dengan Face ID", isOn: $authStore.biometricEnabled)
                                    .font(.subheadline.weight(.medium))
                                    .tint(DS.ink)
                                    .padding(.horizontal, 15)
                                    .padding(.vertical, 12)
                            }
                            .cleanCard(padding: 0)
                        }

                        // Logout
                        Button {
                            Haptics.light()
                            showLogoutConfirm = true
                        } label: {
                            Text("Keluar dari Akun")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(DS.danger)
                                .frame(maxWidth: .infinity)
                                .frame(height: 50)
                                .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.radiusControl, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: DS.radiusControl, style: .continuous).strokeBorder(DS.hairline, lineWidth: 0.6))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                }
            }
            .background(DS.canvas.ignoresSafeArea())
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

    private func kvRow(_ key: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(key)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Text(value)
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 13)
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
                        Text(saveError).font(.footnote).foregroundStyle(DS.danger)
                    }
                }
            }
            .navigationTitle("Edit Profil")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") { showEditSheet = false }.disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Haptics.medium()
                        Task { await saveProfile() }
                    } label: {
                        if isSaving { ProgressView() } else { Text("Simpan").fontWeight(.semibold) }
                    }
                    .disabled(isSaving)
                }
            }
        }
    }

    private func refreshProfile() async {
        guard let token = authStore.token else { return }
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
