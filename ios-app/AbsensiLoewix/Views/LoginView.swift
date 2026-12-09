import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var authStore: AuthStore

    @State private var username = ""
    @State private var password = ""
    @State private var showPassword = false
    @State private var isLoading = false
    @State private var errorMessage: String?

    @State private var showServerSheet = false
    @State private var serverURLInput = AppConfig.apiBaseURL

    @FocusState private var focusedField: Field?
    private enum Field { case username, password }

    private var canSubmit: Bool {
        !isLoading && !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !password.isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AtmosphericBackground(tint: DS.cobalt)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 28) {
                        // Brand Signature Emblem
                        VStack(spacing: 14) {
                            ZStack {
                                Circle()
                                    .fill(DS.cobalt.opacity(0.22))
                                    .frame(width: 112, height: 112)
                                    .blur(radius: 22)

                                RoundedRectangle(cornerRadius: 26, style: .continuous)
                                    .fill(DS.horologySapphireGradient)
                                    .frame(width: 82, height: 82)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                                            .strokeBorder(DS.specularRim, lineWidth: 1)
                                    )
                                    .shadow(color: DS.cobalt.opacity(0.32), radius: 20, y: 10)

                                Image(systemName: "person.badge.clock.fill")
                                    .font(.system(size: 36, weight: .semibold))
                                    .foregroundStyle(.white)
                            }

                            VStack(spacing: 5) {
                                Text("Absensi Loewix")
                                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                                    .tracking(-0.5)
                                Text("Gravitti Technology • Employee Portal")
                                    .font(.footnote.weight(.medium))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.top, 38)

                        // Sculpted Login Card
                        VStack(alignment: .leading, spacing: 18) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Masuk ke Akun")
                                    .font(.system(.title3, design: .rounded).weight(.bold))
                                Text("Gunakan username dan password portal karyawan Anda.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            VStack(spacing: 14) {
                                inputField(
                                    label: "USERNAME",
                                    icon: "person.fill",
                                    isFocused: focusedField == .username
                                ) {
                                    TextField("Masukkan username", text: $username)
                                        .textInputAutocapitalization(.never)
                                        .autocorrectionDisabled()
                                        .textContentType(.username)
                                        .submitLabel(.next)
                                        .focused($focusedField, equals: .username)
                                        .onSubmit { focusedField = .password }
                                }

                                inputField(
                                    label: "PASSWORD",
                                    icon: "lock.fill",
                                    isFocused: focusedField == .password
                                ) {
                                    Group {
                                        if showPassword {
                                            TextField("Masukkan password", text: $password)
                                        } else {
                                            SecureField("Masukkan password", text: $password)
                                        }
                                    }
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .textContentType(.password)
                                    .submitLabel(.go)
                                    .focused($focusedField, equals: .password)
                                    .onSubmit { performLogin() }

                                    Button {
                                        Haptics.light()
                                        showPassword.toggle()
                                    } label: {
                                        Image(systemName: showPassword ? "eye.slash.fill" : "eye.fill")
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            if let errorMessage {
                                HStack(alignment: .top, spacing: 10) {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .foregroundStyle(DS.coral)
                                        .font(.subheadline)
                                    Text(errorMessage)
                                        .font(.footnote.weight(.medium))
                                        .foregroundStyle(DS.coral)
                                    Spacer(minLength: 0)
                                }
                                .padding(12)
                                .background(DS.coral.opacity(0.10), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .strokeBorder(DS.coral.opacity(0.24), lineWidth: 0.7)
                                )
                            }

                            Button(action: performLogin) {
                                HStack(spacing: 8) {
                                    if isLoading {
                                        ProgressView()
                                            .tint(.white)
                                    } else {
                                        Text("Masuk")
                                        Image(systemName: "arrow.right")
                                            .font(.subheadline.weight(.bold))
                                    }
                                }
                            }
                            .buttonStyle(PrimaryActionButtonStyle(disabled: !canSubmit))
                            .disabled(!canSubmit)
                            .padding(.top, 4)
                        }
                        .bentoCard(padding: 22, radius: DS.radiusHero)

                        // Security Footnote
                        HStack(spacing: 6) {
                            Image(systemName: "lock.shield.fill")
                                .font(.caption2)
                                .foregroundStyle(DS.emerald)
                            Text("Sesi terenkripsi & tersimpan aman di iOS Keychain")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.top, 2)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 32)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Haptics.light()
                        serverURLInput = AppConfig.apiBaseURL
                        showServerSheet = true
                    } label: {
                        Image(systemName: "server.rack")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 34, height: 34)
                            .background(DS.surface.opacity(0.85), in: Circle())
                            .overlay(Circle().strokeBorder(DS.hairline, lineWidth: 0.7))
                    }
                    .accessibilityLabel("Pengaturan Server API")
                }
            }
            .sheet(isPresented: $showServerSheet) {
                NavigationStack {
                    Form {
                        Section {
                            TextField("https://ssll.id-giti.com/api/v1", text: $serverURLInput)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .keyboardType(.URL)
                        } header: {
                            Text("Base URL API Go")
                        } footer: {
                            Text("Produksi: \(AppConfig.defaultAPIBaseURL)\nLokal Simulator: http://127.0.0.1:8080/api/v1")
                        }

                        Section {
                            Button("Reset ke Server Produksi") {
                                serverURLInput = AppConfig.defaultAPIBaseURL
                                AppConfig.apiBaseURL = AppConfig.defaultAPIBaseURL
                                showServerSheet = false
                            }
                        }
                    }
                    .navigationTitle("Server API")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Batal") { showServerSheet = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Simpan") {
                                AppConfig.apiBaseURL = serverURLInput
                                showServerSheet = false
                            }
                            .fontWeight(.semibold)
                        }
                    }
                }
                .presentationDetents([.medium])
            }
        }
    }

    private func inputField<Content: View>(
        label: String,
        icon: String,
        isFocused: Bool,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(label)
                .font(.system(size: 10.5, weight: .bold))
                .tracking(0.9)
                .foregroundStyle(isFocused ? DS.cobalt : .secondary)

            HStack(spacing: 11) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(isFocused ? DS.cobalt : .secondary)
                    .frame(width: 20)
                content()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .background(DS.surfaceMuted, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(isFocused ? DS.cobalt.opacity(0.75) : DS.hairline, lineWidth: isFocused ? 1.4 : 0.7)
            )
            .animation(.easeOut(duration: 0.16), value: isFocused)
        }
    }

    private func performLogin() {
        let user = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !user.isEmpty, !password.isEmpty, !isLoading else { return }
        Haptics.medium()
        focusedField = nil
        errorMessage = nil
        isLoading = true

        Task {
            do {
                try await authStore.login(username: user, password: password)
                Haptics.success()
            } catch {
                Haptics.warning()
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
    }
}
