import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var authStore: AuthStore

    @State private var username = ""
    @State private var password = ""
    @State private var isPasswordVisible = false
    @State private var isSubmitting = false
    @State private var errorMessage: String?
    @State private var showServerSheet = false
    @State private var serverInput = AppConfig.apiBaseURL

    var body: some View {
        ZStack(alignment: .top) {
            DS.canvas.ignoresSafeArea()

            OpticalRingsPattern(
                color: DS.cerulean,
                lineOpacity: 0.08,
                centerOffset: UnitPoint(x: 0.85, y: 0.12)
            )
            .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 26) {
                    HStack {
                        Spacer()
                        #if DEBUG
                        Button {
                            serverInput = AppConfig.apiBaseURL
                            showServerSheet = true
                        } label: {
                            Image(systemName: "gearshape")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(DS.inkSecondary)
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(DS.surface))
                                .overlay(Circle().strokeBorder(DS.border, lineWidth: 0.75))
                        }
                        .buttonStyle(.plain)
                        #endif
                    }
                    .padding(.top, 12)

                    VStack(alignment: .leading, spacing: 10) {
                        LoewixWordmark(height: 40)

                        Text("ATTENDANCE & PAYROLL")
                            .font(.system(size: 11, weight: .bold))
                            .tracking(3.0)
                            .foregroundStyle(DS.cerulean)

                        Text("Masuk dengan akun karyawan Loewix Anda untuk presensi, slip gaji, dan pengajuan.")
                            .font(.system(size: 14.5))
                            .foregroundStyle(DS.inkSecondary)
                            .padding(.top, 4)
                    }

                    if let errorMessage {
                        InlineNotice(text: errorMessage, tone: .error)
                    }

                    VStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("NIP / Email / Nama")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(DS.inkSecondary)

                            HStack(spacing: 10) {
                                Image(systemName: "person.fill")
                                    .font(.system(size: 14))
                                    .foregroundStyle(DS.cerulean)
                                TextField("Masukkan NIP atau email", text: $username)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .font(.system(size: 15.5))
                                    .foregroundStyle(DS.ink)
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 50)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(DS.canvas))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(DS.border, lineWidth: 0.9))
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Kata Sandi")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(DS.inkSecondary)

                            HStack(spacing: 10) {
                                Image(systemName: "lock.fill")
                                    .font(.system(size: 14))
                                    .foregroundStyle(DS.cerulean)

                                Group {
                                    if isPasswordVisible {
                                        TextField("Masukkan kata sandi", text: $password)
                                    } else {
                                        SecureField("Masukkan kata sandi", text: $password)
                                    }
                                }
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .font(.system(size: 15.5))
                                .foregroundStyle(DS.ink)

                                Button {
                                    isPasswordVisible.toggle()
                                } label: {
                                    Image(systemName: isPasswordVisible ? "eye.slash" : "eye")
                                        .font(.system(size: 14))
                                        .foregroundStyle(DS.inkSecondary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 50)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(DS.canvas))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(DS.border, lineWidth: 0.9))
                        }

                        Button {
                            Task { await performLogin() }
                        } label: {
                            if isSubmitting {
                                ProgressView().tint(.white)
                            } else {
                                Text("Masuk")
                            }
                        }
                        .buttonStyle(LoewixPrimaryButtonStyle(tone: .cerulean))
                        .disabled(isSubmitting || username.trimmingCharacters(in: .whitespaces).isEmpty || password.isEmpty)
                        .padding(.top, 4)
                    }
                    .loewixCard(padding: 18, radius: DS.radiusXL)

                    HStack {
                        Spacer()
                        Text("Gravitti Technology · Loewix HR")
                            .font(.system(size: 12))
                            .foregroundStyle(DS.inkTertiary)
                        Spacer()
                    }
                    .padding(.top, 12)
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 30)
            }
        }
        .sheet(isPresented: $showServerSheet) {
            NavigationStack {
                Form {
                    Section("Endpoint API") {
                        TextField("https://ssll.id-giti.com/api/v1", text: $serverInput)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                    }
                    Section {
                        Button("Reset ke Server Produksi") {
                            serverInput = AppConfig.defaultAPIBaseURL
                            AppConfig.apiBaseURL = ""
                            showServerSheet = false
                        }
                    }
                }
                .navigationTitle("Pengaturan Server")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Batal") { showServerSheet = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Simpan") {
                            AppConfig.apiBaseURL = serverInput
                            showServerSheet = false
                        }
                        .bold()
                    }
                }
            }
        }
    }

    private func performLogin() async {
        isSubmitting = true
        defer { isSubmitting = false }
        errorMessage = nil
        do {
            try await authStore.login(
                username: username.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password
            )
            Haptics.success()
        } catch {
            Haptics.error()
            errorMessage = error.localizedDescription
        }
    }
}
