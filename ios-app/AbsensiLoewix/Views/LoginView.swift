import SwiftUI
import UIKit

private enum LoginLoadingStage: Equatable {
    case idle
    case loading(phaseText: String)
    case success(firstName: String)
}

struct LoginView: View {
    @EnvironmentObject private var authStore: AuthStore
    @EnvironmentObject private var networkMonitor: NetworkMonitor
    @Environment(\.colorScheme) private var colorScheme

    enum Field { case username, password }
    @FocusState private var focusedField: Field?

    @AppStorage("loewix_remember_username") private var rememberedUsername: String = ""
    @AppStorage("loewix_remember_enabled") private var rememberMe: Bool = true

    @State private var username = ""
    @State private var password = ""
    @State private var isPasswordVisible = false
    @State private var loadingStage: LoginLoadingStage = .idle
    @State private var errorMessage: String?
    @State private var showForgotSheet = false
    @State private var showServerSheet = false
    @State private var serverInput = AppConfig.apiBaseURL

    private let royalBlueStart = Color(hex: 0x162F8A)
    private let royalBlueEnd = Color(hex: 0x2563EB)

    private var isSubmitting: Bool {
        loadingStage != .idle
    }

    var body: some View {
        ZStack {
            GeometryReader { geo in
                let heroHeight = max(290, min(geo.size.height * 0.41, 370))

                ZStack(alignment: .top) {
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

                                VStack(spacing: 13) {
                                    pillTextField(
                                        icon: "person",
                                        placeholder: "NIP, username, atau email",
                                        text: $username,
                                        field: .username
                                    )

                                    pillPasswordField
                                }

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
                                    Text("Masuk")
                                        .font(.system(size: 16.5, weight: .bold))
                                        .foregroundStyle(.white)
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
            .blur(radius: isSubmitting ? 3.5 : 0)
            .animation(.easeOut(duration: 0.28), value: isSubmitting)

            // Frameless Translucent Rp Golden Coin -> Emerald Payroll Wallet Loading Overlay
            if loadingStage != .idle {
                PayrollCoinLoadingOverlay(stage: loadingStage)
                    .transition(.opacity)
                    .zIndex(10)
            }
        }
        .animation(.spring(response: 0.34, dampingFraction: 0.84), value: loadingStage)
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

        Haptics.light()
        errorMessage = nil
        let start = Date()
        loadingStage = .loading(phaseText: "Memverifikasi akun...")

        // Subtle second status beat while coin drops into payroll wallet
        let phaseTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            if case .loading = loadingStage {
                loadingStage = .loading(phaseText: "Menyiapkan presensi & gaji...")
            }
        }

        do {
            let payload = try await authStore.authenticate(username: trimmedUser, password: password)
            phaseTask.cancel()

            // Ensure at least ~1.25s so the golden Rp coin-into-wallet animation plays smoothly without flicker
            let elapsed = Date().timeIntervalSince(start)
            let minLoad: TimeInterval = 1.25
            if elapsed < minLoad {
                try? await Task.sleep(nanoseconds: UInt64((minLoad - elapsed) * 1_000_000_000))
            }

            let firstName = payload.employee.nama.split(separator: " ").first.map(String.init) ?? "Karyawan"
            Haptics.success()
            loadingStage = .success(firstName: firstName)

            try? await Task.sleep(nanoseconds: 1_150_000_000)
            authStore.completeLogin(payload)
        } catch {
            phaseTask.cancel()
            Haptics.error()
            loadingStage = .idle
            if let apiErr = error as? APIError, case .network = apiErr {
                networkMonitor.reportUnstableConnection()
            } else {
                errorMessage = error.localizedDescription
            }
        }
    }
}

// MARK: - Frameless Translucent Rp Coin Into Wallet Loading Overlay

private struct PayrollCoinLoadingOverlay: View {
    let stage: LoginLoadingStage
    @State private var startDate = Date()
    @State private var checkProgress: CGFloat = 0
    @State private var sparklePop = false
    @State private var greetingLine1 = false
    @State private var greetingLine2 = false
    @State private var greetingLine3 = false

    var body: some View {
        ZStack {
            // Subtle translucent navy veil so the Login page remains clearly visible behind
            Color(hex: 0x0A1533, opacity: 0.44)
                .ignoresSafeArea()

            // Frameless floating emblem & kinetic text — zero white box
            VStack(spacing: 18) {
                ZStack {
                    switch stage {
                    case .idle, .loading:
                        TimelineView(.animation) { context in
                            let elapsed = max(0, context.date.timeIntervalSince(startDate))
                            coinIntoWalletStage(elapsed: elapsed)
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.88)))

                    case .success:
                        verifiedSuccessEmblem
                            .transition(.opacity.combined(with: .scale(scale: 0.80)))
                    }
                }
                .frame(width: 148, height: 116)

                Group {
                    switch stage {
                    case .loading(let phaseText):
                        VStack(spacing: 5) {
                            Text("Masuk ke Loewix HR")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(.white)
                                .shadow(color: Color.black.opacity(0.28), radius: 6, y: 2)

                            Text(phaseText)
                                .font(.system(size: 13.5, weight: .medium))
                                .foregroundStyle(Color.white.opacity(0.88))
                                .shadow(color: Color.black.opacity(0.25), radius: 5, y: 1)
                                .id(phaseText)
                                .transition(.opacity.combined(with: .offset(y: 6)))
                        }

                    case .success(let firstName):
                        // Cinematic Video-Style Masked Slide-Up + Blur-to-Focus Kinetic Reveal
                        VStack(spacing: 4) {
                            kineticText(
                                "Selamat Datang,",
                                font: .system(size: 15.5, weight: .semibold),
                                color: Color.white.opacity(0.88),
                                revealed: greetingLine1
                            )

                            kineticText(
                                "\(firstName)!",
                                font: .system(size: 30, weight: .bold, design: .rounded),
                                color: .white,
                                revealed: greetingLine2
                            )

                            kineticText(
                                "Berhasil masuk ke Loewix HR",
                                font: .system(size: 13.5, weight: .semibold),
                                color: Color(hex: 0x86EFAC),
                                revealed: greetingLine3
                            )
                            .padding(.top, 4)
                        }
                        .shadow(color: Color.black.opacity(0.32), radius: 8, y: 2)

                    case .idle:
                        EmptyView()
                    }
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
            }
        }
        .onChange(of: stage) { newStage in
            if case .success = newStage {
                checkProgress = 0
                sparklePop = false
                greetingLine1 = false
                greetingLine2 = false
                greetingLine3 = false

                withAnimation(.easeOut(duration: 0.40)) {
                    checkProgress = 1.0
                }
                withAnimation(.spring(response: 0.45, dampingFraction: 0.62).delay(0.10)) {
                    sparklePop = true
                }
                withAnimation(.spring(response: 0.52, dampingFraction: 0.82).delay(0.06)) {
                    greetingLine1 = true
                }
                withAnimation(.spring(response: 0.56, dampingFraction: 0.80).delay(0.18)) {
                    greetingLine2 = true
                }
                withAnimation(.easeOut(duration: 0.42).delay(0.34)) {
                    greetingLine3 = true
                }
            }
        }
    }

    /// Masked kinetic slide-up + blur-to-sharp text entrance (like video motion graphics).
    private func kineticText(_ text: String, font: Font, color: Color, revealed: Bool) -> some View {
        Text(text)
            .font(font)
            .foregroundStyle(color)
            .padding(.vertical, 3)
            .offset(y: revealed ? 0 : 28)
            .scaleEffect(revealed ? 1.0 : 0.92)
            .blur(radius: revealed ? 0 : 7)
            .opacity(revealed ? 1.0 : 0.0)
            .clipped()
    }

    private func coinIntoWalletStage(elapsed: TimeInterval) -> some View {
        let cycle: Double = 1.08
        let t = elapsed.truncatingRemainder(dividingBy: cycle) / cycle

        // Primary crisp dollar bill fluttering & sliding smoothly into the YSL wallet slot
        let billY: CGFloat
        let billX: CGFloat
        let billTilt: Double
        let billPitch: Double
        let billOpacity: Double
        let billScale: CGFloat

        if t < 0.16 {
            let p = CGFloat(t / 0.16)
            billY = -48 + 8 * p
            billX = -8 + 4 * p
            billTilt = -16 + Double(p) * 6
            billPitch = 22 - Double(p) * 10
            billOpacity = Double(p)
            billScale = 0.82 + 0.18 * p
        } else if t < 0.68 {
            let p = CGFloat((t - 0.16) / 0.52)
            // Graceful fluttering slide down into the quilted leather wallet pocket
            billY = -40 + 66 * p * p
            billX = -4 + sin(p * .pi * 1.5) * 6 * (1 - p)
            billTilt = -10 + Double(sin(p * .pi)) * 14
            billPitch = 12 - Double(p) * 26
            billOpacity = p > 0.86 ? Double(1 - (p - 0.86) / 0.14) : 1.0
            billScale = 1.0 - 0.08 * p
        } else {
            billY = 26
            billX = 0
            billTilt = 0
            billPitch = -14
            billOpacity = 0
            billScale = 0.92
        }

        // Tactile leather catch rebound when the dollar bill slips inside
        let walletScaleX: CGFloat
        let walletScaleY: CGFloat
        let walletOffsetY: CGFloat
        let catchSparkOpacity: Double

        if t >= 0.60 && t < 0.88 {
            let q = CGFloat((t - 0.60) / 0.28)
            let wave = sin(q * .pi)
            walletScaleX = 1.0 + 0.065 * wave
            walletScaleY = 1.0 - 0.065 * wave
            walletOffsetY = 2.2 * wave
            catchSparkOpacity = Double(wave)
        } else {
            walletScaleX = 1.0
            walletScaleY = 1.0
            walletOffsetY = 0
            catchSparkOpacity = 0
        }

        return ZStack {
            // Subtle dark shadow beneath luxury wallet
            Ellipse()
                .fill(Color.black.opacity(0.32))
                .frame(width: 86 * walletScaleX, height: 11)
                .blur(radius: 2)
                .offset(y: 47)

            // Layer 1: Back leather sleeve + crisp dollar corner peeking neatly out
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color(hex: 0x0B0C10))
                    .frame(width: 94, height: 58)
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(Color(hex: 0xD4AF37, opacity: 0.28), lineWidth: 0.7)
                    )

                // Subtle stacked dollar bill peeking from inside the wallet
                dollarBillView
                    .scaleEffect(0.84)
                    .rotationEffect(.degrees(-7))
                    .offset(x: -5, y: -9)
            }
            .scaleEffect(x: walletScaleX, y: walletScaleY)
            .offset(y: 16 + walletOffsetY)

            // Layer 2: Fluttering Dollar Bill clipped above wallet bottom so it slips cleanly INSIDE
            ZStack {
                dollarBillView
                    .scaleEffect(billScale)
                    .rotationEffect(.degrees(billTilt))
                    .rotation3DEffect(.degrees(billPitch), axis: (x: 1, y: 0.35, z: 0), perspective: 0.5)
                    .opacity(billOpacity)
                    .offset(x: billX, y: billY)
            }
            .frame(width: 130, height: 110)
            .mask(
                Rectangle()
                    .frame(width: 130, height: 74)
                    .offset(y: -18)
            )

            // Layer 3: Front Luxury YSL-Style Chevron Quilted Black Leather Wallet with Gold Emblem
            yslLuxuryWalletFront
                .scaleEffect(x: walletScaleX, y: walletScaleY)
                .offset(y: 18 + walletOffsetY)

            // Delicate metallic gold shimmer ticks on catch
            if catchSparkOpacity > 0.05 {
                HStack(spacing: 42) {
                    Capsule()
                        .fill(Color(hex: 0xFDE68A))
                        .frame(width: 2.5, height: 9)
                        .rotationEffect(.degrees(-26))
                    Capsule()
                        .fill(Color(hex: 0xFDE68A))
                        .frame(width: 2.5, height: 9)
                        .rotationEffect(.degrees(26))
                }
                .offset(y: -16 - CGFloat(catchSparkOpacity) * 6)
                .opacity(catchSparkOpacity)
            }
        }
    }

    private var dollarBillView: some View {
        ZStack {
            // Crisp green US Dollar banknote paper
            RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0xD1FAE5), Color(hex: 0x86EFAC), Color(hex: 0x4ADE80)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 58, height: 30)
                .overlay(
                    RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                        .strokeBorder(Color(hex: 0x15803D), lineWidth: 1.1)
                )
                .shadow(color: Color.black.opacity(0.24), radius: 5, y: 3)

            // Inner ornamental currency border
            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                .strokeBorder(Color(hex: 0x166534, opacity: 0.55), lineWidth: 0.8)
                .frame(width: 50, height: 22)

            // Corner $ micro-marks
            HStack {
                VStack {
                    Text("$")
                        .font(.system(size: 6.5, weight: .bold))
                        .foregroundStyle(Color(hex: 0x14532D))
                    Spacer()
                }
                Spacer()
                VStack {
                    Spacer()
                    Text("$")
                        .font(.system(size: 6.5, weight: .bold))
                        .foregroundStyle(Color(hex: 0x14532D))
                }
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 5)
            .frame(width: 58, height: 30)

            // Center seal medallion with crisp Dollar sign
            Circle()
                .fill(Color(hex: 0xBBF7D0))
                .frame(width: 17, height: 17)
                .overlay(
                    Circle().strokeBorder(Color(hex: 0x166534, opacity: 0.7), lineWidth: 0.9)
                )

            Text("$")
                .font(.system(size: 11.5, weight: .heavy, design: .serif))
                .foregroundStyle(Color(hex: 0x064E3B))
        }
    }

    private var yslLuxuryWalletFront: some View {
        let goldGradient = LinearGradient(
            colors: [Color(hex: 0xFEF3C7), Color(hex: 0xE5B94C), Color(hex: 0xB8861B)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )

        return ZStack(alignment: .top) {
            // Matte black leather body with chevron V-quilting
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x22242B), Color(hex: 0x111216), Color(hex: 0x090A0D)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 94, height: 54)
                .overlay(
                    ChevronQuiltPattern()
                        .stroke(Color.white.opacity(0.09), lineWidth: 0.85)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.9)
                )
                .shadow(color: Color.black.opacity(0.35), radius: 8, y: 4)

            // Iconic V-shaped Matelassé envelope flap
            EnvelopeFlapShape()
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x2A2D36), Color(hex: 0x14161B)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 94, height: 30)
                .overlay(
                    EnvelopeFlapShape()
                        .stroke(Color.white.opacity(0.15), lineWidth: 0.8)
                )
                .shadow(color: Color.black.opacity(0.45), radius: 3, y: 2)

            // Signature vertical metallic gold YSL monogram plaque centered on the flap tip
            VStack(spacing: -4.5) {
                Text("Y")
                    .font(.system(size: 11, weight: .bold, design: .serif))
                Text("S")
                    .font(.system(size: 10.5, weight: .bold, design: .serif))
                Text("L")
                    .font(.system(size: 10.5, weight: .bold, design: .serif))
            }
            .foregroundStyle(goldGradient)
            .shadow(color: Color.black.opacity(0.65), radius: 1.5, y: 1)
            .offset(y: 12)
        }
    }

    private var verifiedSuccessEmblem: some View {
        ZStack {
            // Subtle celebratory golden ticks radiating cleanly outward
            ForEach(0..<6, id: \.self) { idx in
                let angle = Double(idx) * 60.0
                Capsule()
                    .fill(idx.isMultiple(of: 2) ? Color(hex: 0xF59E0B) : DS.emerald)
                    .frame(width: 3, height: 9)
                    .offset(y: sparklePop ? -46 : -30)
                    .opacity(sparklePop ? 0.9 : 0)
                    .rotationEffect(.degrees(angle))
            }

            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x16C17F), Color(hex: 0x078F5F)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 68, height: 68)
                .shadow(color: Color(hex: 0x0FA968, opacity: 0.28), radius: 12, y: 5)

            CheckmarkStrokeShape()
                .trim(from: 0, to: checkProgress)
                .stroke(Color.white, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                .frame(width: 28, height: 22)
        }
    }
}

private struct CheckmarkStrokeShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY + rect.height * 0.05))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.36, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        return path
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

/// Iconic Matelassé V-chevron leather quilt stitching lines.
private struct ChevronQuiltPattern: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let midX = rect.midX
        let spacing: CGFloat = 10
        var y: CGFloat = -rect.height
        while y < rect.height * 1.6 {
            path.move(to: CGPoint(x: rect.minX, y: y))
            path.addLine(to: CGPoint(x: midX, y: y + 19))
            path.addLine(to: CGPoint(x: rect.maxX, y: y))
            y += spacing
        }
        return path
    }
}

/// Pointed luxury envelope flap for the quilted black leather wallet.
private struct EnvelopeFlapShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let r: CGFloat = 11
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + r))
        path.addQuadCurve(to: CGPoint(x: rect.minX + r, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + r), control: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + 12))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + 12))
        path.closeSubpath()
        return path
    }
}
