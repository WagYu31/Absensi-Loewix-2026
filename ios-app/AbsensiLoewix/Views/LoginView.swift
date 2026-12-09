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
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 28) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Gravitti Technology")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .textCase(.uppercase)
                            .tracking(0.8)

                        Text("Masuk ke\nAbsensi Loewix")
                            .font(.system(size: 34, weight: .bold))
                            .tracking(-0.8)

                        Text("Gunakan akun karyawan portal Anda.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 44)

                    VStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Username")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            TextField("Masukkan username", text: $username)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .textContentType(.username)
                                .submitLabel(.next)
                                .focused($focusedField, equals: .username)
                                .onSubmit { focusedField = .password }
                                .padding(.horizontal, 14)
                                .frame(height: 50)
                                .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.radiusControl, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: DS.radiusControl, style: .continuous)
                                        .strokeBorder(focusedField == .username ? DS.ink : DS.hairlineStrong, lineWidth: focusedField == .username ? 1.2 : 0.7)
                                )
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Password")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            HStack(spacing: 10) {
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
                                    Image(systemName: showPassword ? "eye.slash" : "eye")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 50)
                            .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.radiusControl, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: DS.radiusControl, style: .continuous)
                                    .strokeBorder(focusedField == .password ? DS.ink : DS.hairlineStrong, lineWidth: focusedField == .password ? 1.2 : 0.7)
                            )
                        }

                        if let errorMessage {
                            Text(errorMessage)
                                .font(.footnote)
                                .foregroundStyle(DS.danger)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 2)
                        }
                    }

                    Button(action: performLogin) {
                        if isLoading {
                            ProgressView().tint(DS.inkInverse)
                        } else {
                            Text("Masuk")
                        }
                    }
                    .buttonStyle(SolidPrimaryButtonStyle(disabled: !canSubmit))
                    .disabled(!canSubmit)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
            .background(DS.canvas.ignoresSafeArea())
            .toolbar {
                #if DEBUG
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        serverURLInput = AppConfig.apiBaseURL
                        showServerSheet = true
                    } label: {
                        Image(systemName: "server.rack")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                #endif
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
                            Text("Produksi: \(AppConfig.defaultAPIBaseURL)")
                        }
                        Section {
                            Button("Reset ke Produksi") {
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
