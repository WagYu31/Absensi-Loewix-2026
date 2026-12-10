import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var authStore: AuthStore
    @Environment(\.colorScheme) private var colorScheme

    enum Field { case username, password }
    @FocusState private var focusedField: Field?

    @State private var username = ""
    @State private var password = ""
    @State private var isPasswordVisible = false
    @State private var isSubmitting = false
    @State private var errorMessage: String?
    @State private var showServerSheet = false
    @State private var serverInput = AppConfig.apiBaseURL

    var body: some View {
        ZStack(alignment: .top) {
            DS.canvasPure.ignoresSafeArea()

            // Crisp luminous sky-blue top wash fading cleanly into pure white
            LinearGradient(
                colors: [
                    colorScheme == .light ? Color(hex: 0xE6F3FF) : Color(hex: 0x132740),
                    DS.canvasPure
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 310)
            .overlay(
                OpticalRingsPattern(
                    color: DS.cerulean,
                    lineOpacity: colorScheme == .light ? 0.12 : 0.16,
                    centerOffset: UnitPoint(x: 0.5, y: 0.42)
                )
            )
            .ignoresSafeArea(edges: .top)

            GeometryReader { geo in
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 28) {
                        Spacer(minLength: 36)

                        // Single crisp Loewix Wordmark Hero
                        VStack(spacing: 12) {
                            LoewixWordmark(height: 44)

                            Text("ATTENDANCE & PAYROLL")
                                .font(.system(size: 11, weight: .heavy))
                                .tracking(2.8)
                                .foregroundStyle(DS.cerulean)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 5.5)
                                .background(Capsule().fill(DS.ceruleanTint))
                        }

                        if let errorMessage {
                            InlineNotice(text: errorMessage, tone: .error)
                        }

                        // Crisp Pure-White Form Card
                        VStack(alignment: .leading, spacing: 16) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Selamat Datang")
                                    .font(.system(size: 21, weight: .bold))
                                    .foregroundStyle(DS.ink)
                                Text("Masuk dengan akun karyawan Loewix Anda.")
                                    .font(.system(size: 13.5))
                                    .foregroundStyle(DS.inkSecondary)
                            }

                            VStack(alignment: .leading, spacing: 7) {
                                Text("NIP / Email / Nama")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(DS.ink)

                                HStack(spacing: 10) {
                                    Image(systemName: "person.fill")
                                        .font(.system(size: 14.5))
                                        .foregroundStyle(focusedField == .username ? DS.cerulean : DS.inkTertiary)
                                    TextField("Masukkan NIP atau email", text: $username)
                                        .focused($focusedField, equals: .username)
                                        .submitLabel(.next)
                                        .onSubmit { focusedField = .password }
                                        .textInputAutocapitalization(.never)
                                        .autocorrectionDisabled()
                                        .font(.system(size: 15.5))
                                        .foregroundStyle(DS.ink)
                                }
                                .padding(.horizontal, 14)
                                .frame(height: 52)
                                .background(
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .fill(focusedField == .username ? DS.surface : DS.surfaceMuted)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .strokeBorder(
                                            focusedField == .username ? DS.cerulean : DS.border,
                                            lineWidth: focusedField == .username ? 1.5 : 0.9
                                        )
                                )
                            }

                            VStack(alignment: .leading, spacing: 7) {
                                Text("Kata Sandi")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(DS.ink)

                                HStack(spacing: 10) {
                                    Image(systemName: "lock.fill")
                                        .font(.system(size: 14.5))
                                        .foregroundStyle(focusedField == .password ? DS.cerulean : DS.inkTertiary)

                                    Group {
                                        if isPasswordVisible {
                                            TextField("Masukkan kata sandi", text: $password)
                                        } else {
                                            SecureField("Masukkan kata sandi", text: $password)
                                        }
                                    }
                                    .focused($focusedField, equals: .password)
                                    .submitLabel(.go)
                                    .onSubmit { Task { await performLogin() } }
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .font(.system(size: 15.5))
                                    .foregroundStyle(DS.ink)

                                    Button {
                                        isPasswordVisible.toggle()
                                    } label: {
                                        Image(systemName: isPasswordVisible ? "eye.slash.fill" : "eye.fill")
                                            .font(.system(size: 14.5))
                                            .foregroundStyle(DS.inkTertiary)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 14)
                                .frame(height: 52)
                                .background(
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .fill(focusedField == .password ? DS.surface : DS.surfaceMuted)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .strokeBorder(
                                            focusedField == .password ? DS.cerulean : DS.border,
                                            lineWidth: focusedField == .password ? 1.5 : 0.9
                                        )
                                )
                            }

                            Button {
                                focusedField = nil
                                Task { await performLogin() }
                            } label: {
                                if isSubmitting {
                                    ProgressView().tint(.white)
                                } else {
                                    HStack(spacing: 8) {
                                        Text("Masuk")
                                        Image(systemName: "arrow.right")
                                            .font(.system(size: 14, weight: .bold))
                                    }
                                }
                            }
                            .buttonStyle(LoewixPrimaryButtonStyle(tone: .cerulean))
                            .disabled(isSubmitting)
                            .padding(.top, 4)
                        }
                        .loewixCard(padding: 20, radius: DS.radiusXL)

                        Spacer(minLength: 24)

                        VStack(spacing: 8) {
                            Text("Gravitti Technology · Loewix HR")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(DS.inkTertiary)

                            #if DEBUG
                            Button {
                                serverInput = AppConfig.apiBaseURL
                                showServerSheet = true
                            } label: {
                                Text("Pengaturan Server")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(DS.cerulean.opacity(0.85))
                            }
                            .buttonStyle(.plain)
                            #endif
                        }
                        .padding(.bottom, 18)
                    }
                    .padding(.horizontal, 20)
                    .frame(minHeight: geo.size.height)
                }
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
        let trimmedUser = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedUser.isEmpty, !password.isEmpty else {
            Haptics.warning()
            errorMessage = "Masukkan NIP/Email dan kata sandi terlebih dahulu."
            return
        }

        isSubmitting = true
        defer { isSubmitting = false }
        errorMessage = nil
        do {
            try await authStore.login(username: trimmedUser, password: password)
            Haptics.success()
        } catch {
            Haptics.error()
            errorMessage = error.localizedDescription
        }
    }
}
