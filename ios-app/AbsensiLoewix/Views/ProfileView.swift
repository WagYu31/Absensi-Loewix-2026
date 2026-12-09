import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var authStore: AuthStore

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
            List {
                if let emp = authStore.employee {
                    Section {
                        HStack(spacing: 14) {
                            EmployeeAvatar(photoURL: emp.photoURL, initials: emp.initials, size: 64)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(emp.nama)
                                    .font(.headline)
                                Text(emp.jabatan)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                HStack(spacing: 6) {
                                    Text("NIK: \(emp.nik)")
                                    Text("•")
                                    Text(emp.statusKaryawan.isEmpty ? "Aktif" : emp.statusKaryawan)
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 6)
                    }

                    Section("Informasi Kepegawaian") {
                        infoRow("NIP", emp.nip)
                        infoRow("Shift Default", emp.shifting.isEmpty ? "-" : emp.shifting)
                        infoRow("Tanggal Masuk", emp.tanggalMasuk.isEmpty ? "-" : emp.tanggalMasuk)
                    }

                    Section {
                        infoRow("Email", emp.email.isEmpty ? "-" : emp.email)
                        infoRow("No. Handphone", emp.nomorHandphone.isEmpty ? "-" : emp.nomorHandphone)
                        infoRow("No. Telepon", emp.nomorTelepon.isEmpty ? "-" : emp.nomorTelepon)
                        infoRow("Alamat", emp.alamat.isEmpty ? "-" : emp.alamat)
                    } header: {
                        HStack {
                            Text("Kontak & Alamat")
                            Spacer()
                            Button("Edit") {
                                editEmail = emp.email
                                editHP = emp.nomorHandphone
                                editTelp = emp.nomorTelepon
                                editAlamat = emp.alamat
                                saveError = nil
                                showEditSheet = true
                            }
                            .font(.caption.weight(.semibold))
                        }
                    }

                    Section("Rekening Penggajian") {
                        infoRow("Bank", emp.namaBank.isEmpty ? "-" : emp.namaBank)
                        infoRow("No. Rekening", emp.nomorRekening.isEmpty ? "-" : emp.nomorRekening)
                        infoRow("Atas Nama", emp.namaPemilikRekening.isEmpty ? "-" : emp.namaPemilikRekening)
                    }

                    Section("Keamanan Aplikasi") {
                        Toggle(isOn: $authStore.biometricEnabled) {
                            Label("Kunci Aplikasi dengan Face ID", systemImage: "faceid")
                        }
                    }

                    Section {
                        Button(role: .destructive) {
                            showLogoutConfirm = true
                        } label: {
                            HStack {
                                Spacer()
                                Label("Keluar dari Akun", systemImage: "rectangle.portrait.and.arrow.right")
                                    .fontWeight(.semibold)
                                Spacer()
                            }
                        }
                    }
                }
            }
            .navigationTitle("Profil")
            .refreshable {
                await refreshProfile()
            }
            .confirmationDialog("Keluar dari Absensi Loewix?", isPresented: $showLogoutConfirm, titleVisibility: .visible) {
                Button("Keluar", role: .destructive) {
                    authStore.logout()
                }
                Button("Batal", role: .cancel) {}
            }
            .sheet(isPresented: $showEditSheet) {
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
                                .frame(minHeight: 80)
                        }
                        if let saveError {
                            Section {
                                Text(saveError)
                                    .font(.footnote)
                                    .foregroundStyle(.red)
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
        }
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline)
        }
        .padding(.vertical, 2)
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
            authStore.employee = res.data
            showEditSheet = false
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
            saveError = error.localizedDescription
        }
    }
}
