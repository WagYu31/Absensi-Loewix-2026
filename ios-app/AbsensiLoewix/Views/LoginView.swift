import SwiftUI
import UIKit

struct LoginView: View {
    @EnvironmentObject private var authStore: AuthStore
    @Environment(\.colorScheme) private var colorScheme

    enum Field { case username, password }
    @FocusState private var focusedField: Field?

    @AppStorage("loewix_remember_username") private var rememberedUsername: String = ""
    @AppStorage("loewix_remember_enabled") private var rememberMe: Bool = true

    @State private var username = ""
    @State private var password = ""
    @State private var isPasswordVisible = false
    @State private var isSubmitting = false
    @State private var errorMessage: String?
    @State private var showForgotSheet = false
    @State private var showServerSheet = false
    @State private var serverInput = AppConfig.apiBaseURL

    private let royalBlueStart = Color(hex: 0x162F8A)
    private let royalBlueEnd = Color(hex: 0x2563EB)

    var body: some View {
        GeometryReader { geo in
            let heroHeight = max(290, min(geo.size.height * 0.41, 370))

            ZStack(alignment: .top) {
                // Base pure white surface below sheet
                DS.canvasPure.ignoresSafeArea()

                // Full-bleed daylight sky illustration at top (edge-to-edge under Dynamic Island)
                Image("LoginHeroIllustration")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: geo.size.width, height: heroHeight + geo.safeAreaInsets.top + 36)
                    .clipped()
                    .ignoresSafeArea(edges: .top)

                // Scrollable white bottom sheet overlapping the lower edge of the illustration
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        Color.clear
                            .frame(height: heroHeight - 28)

                        VStack(spacing: 18) {
                            // Centered editorial greeting
                            VStack(spacing: 6) {
                                Text("Selamat Datang")
                                    .font(.system(size: 25, weight: .bold))
                                    .foregroundStyle(DS.ink)

                                Text("Kelola presensi, jadwal kerja, dan slip gaji Anda")
                                    .font(.system(size: 13.5, weight: .regular))
                                    .foregroundStyle(DS.inkSecondary)
                                    .multilineTextAlignment(.center)
                            }
                            .padding(.top, 26)
                            .padding(.bottom, 4)

                            if let errorMessage {
                                InlineNotice(text: errorMessage, tone: .error)
                            }

                            // Pill Inputs (clean, airy, zero stacked clutter)
                            VStack(spacing: 13) {
                                pillTextField(
                                    icon: "person",
                                    placeholder: "NIP, username, atau email",
                                    text: $username,
                                    field: .username
                                )

                                pillPasswordField
                            }

                            // Remember me & Forgot password row
                            HStack(alignment: .center) {
                                Button {
                                    Haptics.light()
                                    rememberMe.toggle()
                                } label: {
                                    HStack(spacing: 8) {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                                .fill(rememberMe ? royalBlueEnd : DS.surfaceMuted)
                                                .frame(width: 20, height: 20)
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                                        .strokeBorder(rememberMe ? royalBlueEnd : DS.border, lineWidth: 1)
                                                )
                                            if rememberMe {
                                                Image(systemName: "checkmark")
                                                    .font(.system(size: 11, weight: .bold))
                                                    .foregroundStyle(.white)
                                            }
                                        }
                                        Text("Ingat Akun")
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundStyle(DS.inkSecondary)
                                    }
                                }
                                .buttonStyle(.plain)

                                Spacer()

                                Button {
                                    Haptics.light()
                                    showForgotSheet = true
                                } label: {
                                    Text("Lupa Kata Sandi?")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(royalBlueEnd)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 4)
                            .padding(.top, -2)

                            // Full-width Royal-Blue Pill Login CTA
                            Button {
                                focusedField = nil
                                Task { await performLogin() }
                            } label: {
                                Group {
                                    if isSubmitting {
                                        ProgressView().tint(.white)
                                    } else {
                                        Text("Masuk")
                                            .font(.system(size: 16.5, weight: .bold))
                                            .foregroundStyle(.white)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 54)
                                .background(
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [royalBlueStart, royalBlueEnd],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                )
                                .shadow(
                                    color: colorScheme == .light ? Color(hex: 0x1D4ED8, opacity: 0.28) : .clear,
                                    radius: 12, x: 0, y: 6
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(isSubmitting)
                            .padding(.top, 4)

                            // Subtle brand divider + official Loewix signature footer
                            HStack(spacing: 12) {
                                Rectangle().fill(DS.border).frame(height: 0.8)
                                Text("PORTAL KARYAWAN RESMI")
                                    .font(.system(size: 10, weight: .bold))
                                    .tracking(1.4)
                                    .foregroundStyle(DS.inkTertiary)
                                    .fixedSize()
                                Rectangle().fill(DS.border).frame(height: 0.8)
                            }
                            .padding(.top, 8)

                            VStack(spacing: 8) {
                                LoewixWordmark(height: 22)

                                Text("© 2026 Gravitti Technology")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(DS.inkTertiary)

                                #if DEBUG
                                Button {
                                    serverInput = AppConfig.apiBaseURL
                                    showServerSheet = true
                                } label: {
                                    Text("Pengaturan Server")
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(royalBlueEnd)
                                }
                                .buttonStyle(.plain)
                                .padding(.top, 2)
                                #endif
                            }
                            .padding(.top, 4)

                            Spacer(minLength: 26)
                        }
                        .padding(.horizontal, 24)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: max(420, geo.size.height - heroHeight + 28))
                        .background(
                            TopRoundedShape(radius: 32)
                                .fill(DS.canvasPure)
                                .shadow(
                                    color: Color(hex: 0x0E1B3A, opacity: 0.08),
                                    radius: 18, x: 0, y: -6
                                )
                        )
                    }
                }
            }
        }
        .onAppear {
            if rememberMe && !rememberedUsername.isEmpty && username.isEmpty {
                username = rememberedUsername
            }
        }
        .sheet(isPresented: $showForgotSheet) {
            NavigationStack {
                VStack(alignment: .leading, spacing: 18) {
                    ZStack {
                        Circle()
                            .fill(DS.ceruleanTint)
                            .frame(width: 58, height: 58)
                        Image(systemName: "key.fill")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(DS.cerulean)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Pemulihan Akses Akun")
                            .font(.system(size: 21, weight: .bold))
                            .foregroundStyle(DS.ink)
                        Text("Demi keamanan data kepegawaian dan penggajian, pengaturan ulang kata sandi dilakukan langsung oleh tim HR atau Administrator Loewix.")
                            .font(.system(size: 14.5))
                            .foregroundStyle(DS.inkSecondary)
                            .lineSpacing(4)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Label("Hubungi tim HR atau Administrator sistem", systemImage: "person.badge.shield.checkmark.fill")
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundStyle(DS.ink)
                        Label("Sertakan nama lengkap serta NIP atau NIK Anda", systemImage: "number.circle.fill")
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundStyle(DS.ink)
                    }
                    .loewixCard(padding: 15)

                    Spacer()

                    Button("Tutup") {
                        showForgotSheet = false
                    }
                    .buttonStyle(LoewixPrimaryButtonStyle(tone: .cerulean))
                }
                .padding(22)
                .background(DS.canvasPure.ignoresSafeArea())
                .navigationTitle("Bantuan Akses")
                .navigationBarTitleDisplayMode(.inline)
            }
            .presentationDetents([.medium])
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

    private func pillTextField(icon: String, placeholder: String, text: Binding<String>, field: Field) -> some View {
        let isFocused = focusedField == field
        return HStack(spacing: 11) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(isFocused ? royalBlueEnd : DS.inkTertiary)
                .frame(width: 20)

            TextField(placeholder, text: text)
                .focused($focusedField, equals: field)
                .submitLabel(.next)
                .onSubmit { focusedField = .password }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.system(size: 15))
                .foregroundStyle(DS.ink)
        }
        .padding(.horizontal, 18)
        .frame(height: 52)
        .background(
            Capsule()
                .fill(isFocused ? DS.canvasPure : DS.surfaceMuted)
        )
        .overlay(
            Capsule()
                .strokeBorder(isFocused ? royalBlueEnd : DS.border, lineWidth: isFocused ? 1.5 : 0.8)
        )
    }

    private var pillPasswordField: some View {
        let isFocused = focusedField == .password
        return HStack(spacing: 11) {
            Image(systemName: "lock")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(isFocused ? royalBlueEnd : DS.inkTertiary)
                .frame(width: 20)

            Group {
                if isPasswordVisible {
                    TextField("Kata Sandi", text: $password)
                } else {
                    SecureField("Kata Sandi", text: $password)
                }
            }
            .focused($focusedField, equals: .password)
            .submitLabel(.go)
            .onSubmit { Task { await performLogin() } }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .font(.system(size: 15))
            .foregroundStyle(DS.ink)

            Button {
                isPasswordVisible.toggle()
            } label: {
                Image(systemName: isPasswordVisible ? "eye.slash" : "eye")
                    .font(.system(size: 15))
                    .foregroundStyle(DS.inkTertiary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .frame(height: 52)
        .background(
            Capsule()
                .fill(isFocused ? DS.canvasPure : DS.surfaceMuted)
        )
        .overlay(
            Capsule()
                .strokeBorder(isFocused ? royalBlueEnd : DS.border, lineWidth: isFocused ? 1.5 : 0.8)
        )
    }

    private func performLogin() async {
        let trimmedUser = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedUser.isEmpty, !password.isEmpty else {
            Haptics.warning()
            errorMessage = "Mohon masukkan NIP/Email dan kata sandi Anda."
            return
        }

        if rememberMe {
            rememberedUsername = trimmedUser
        } else {
            rememberedUsername = ""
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

private struct TopRoundedShape: Shape {
    var radius: CGFloat = 32

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: [.topLeft, .topRight],
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}
