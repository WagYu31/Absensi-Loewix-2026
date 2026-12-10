import SwiftUI

@main
struct AbsensiLoewixApp: App {
    @StateObject private var authStore = AuthStore()
    @AppStorage(AppThemeMode.storageKey) private var themeModeRaw: String = AppThemeMode.light.rawValue
    @State private var splashMinElapsed = false

    private var themeMode: AppThemeMode {
        AppThemeMode(rawValue: themeModeRaw) ?? .light
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if authStore.isCheckingSession || !splashMinElapsed {
                    SplashLoadingView()
                        .transition(.opacity)
                } else if authStore.isAuthenticated {
                    if authStore.isBiometricLocked {
                        BiometricLockView()
                    } else {
                        MainTabView()
                    }
                } else {
                    LoginView()
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.35), value: authStore.isCheckingSession || !splashMinElapsed)
            .environmentObject(authStore)
            .tint(DS.cerulean)
            .preferredColorScheme(themeMode.colorScheme)
            .task {
                try? await Task.sleep(nanoseconds: 950_000_000)
                splashMinElapsed = true
            }
        }
    }
}

/// Deep Royal Navy Splash Screen with luminous crescent arc over the Loewix wordmark.
private struct SplashLoadingView: View {
    @State private var appeared = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(hex: 0x070E36),
                    Color(hex: 0x101E5E),
                    Color(hex: 0x1B368F)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 14) {
                ZStack(alignment: .top) {
                    // Luminous sweeping sky arc + star glint above wordmark
                    SplashArcGlow()
                        .frame(width: 210, height: 64)
                        .offset(y: -20)
                        .opacity(appeared ? 1 : 0)
                        .scaleEffect(appeared ? 1 : 0.92)

                    LoewixWordmark(height: 44)
                        .environment(\.colorScheme, .dark)
                        .padding(.top, 16)
                }

                Text("Presensi cepat, kerja lebih terukur")
                    .font(.system(size: 13.5, weight: .medium))
                    .tracking(0.3)
                    .foregroundStyle(Color.white.opacity(0.76))
                    .opacity(appeared ? 1 : 0)
            }
            .animation(.easeOut(duration: 0.65), value: appeared)
        }
        .preferredColorScheme(.dark)
        .onAppear {
            appeared = true
        }
    }
}

private struct SplashArcGlow: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let start = CGPoint(x: w * 0.14, y: h * 0.82)
            let end = CGPoint(x: w * 0.88, y: h * 0.56)
            let ctrl = CGPoint(x: w * 0.52, y: h * 0.02)

            ZStack {
                // Soft sky-blue outer halo along the arc
                Path { p in
                    p.move(to: start)
                    p.addQuadCurve(to: end, control: ctrl)
                }
                .stroke(
                    LinearGradient(
                        colors: [Color(hex: 0x38BDF8, opacity: 0.0), Color(hex: 0x60A5FA, opacity: 0.85), Color.white],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 7, lineCap: .round)
                )
                .blur(radius: 5)

                // Crisp bright core arc
                Path { p in
                    p.move(to: start)
                    p.addQuadCurve(to: end, control: ctrl)
                }
                .stroke(
                    LinearGradient(
                        colors: [Color(hex: 0x38BDF8, opacity: 0.0), Color(hex: 0x93C5FD), Color.white],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 2.2, lineCap: .round)
                )

                // Crisp star sparkle at arc tip
                Circle()
                    .fill(Color.white)
                    .frame(width: 6, height: 6)
                    .shadow(color: Color(hex: 0x93C5FD), radius: 6)
                    .position(end)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct BiometricLockView: View {
    @EnvironmentObject private var authStore: AuthStore
    @State private var unlockFailed = false

    var body: some View {
        ZStack {
            DS.canvasPure.ignoresSafeArea()
            VStack(spacing: 22) {
                LoewixWordmark(height: 34)

                ZStack {
                    Circle()
                        .fill(DS.ceruleanTint)
                        .frame(width: 82, height: 82)
                    Image(systemName: "faceid")
                        .font(.system(size: 36, weight: .regular))
                        .foregroundStyle(DS.cerulean)
                }
                .padding(.top, 8)

                VStack(spacing: 6) {
                    Text("Aplikasi Terkunci")
                        .font(.system(size: 21, weight: .bold))
                        .foregroundStyle(DS.ink)
                    Text("Gunakan Face ID untuk membuka Absensi Loewix.")
                        .font(.system(size: 14))
                        .foregroundStyle(DS.inkSecondary)
                        .multilineTextAlignment(.center)
                }

                if unlockFailed {
                    InlineNotice(text: "Autentikasi dibatalkan. Ketuk tombol di bawah untuk mencoba lagi.", tone: .warning)
                }

                Button {
                    Haptics.light()
                    Task {
                        let ok = await authStore.unlockWithBiometrics()
                        unlockFailed = !ok
                    }
                } label: {
                    Label("Buka dengan Face ID", systemImage: "faceid")
                }
                .buttonStyle(LoewixPrimaryButtonStyle(tone: .cerulean))
                .padding(.top, 6)
            }
            .padding(.horizontal, 32)
        }
        .task {
            let ok = await authStore.unlockWithBiometrics()
            unlockFailed = !ok
        }
    }
}
