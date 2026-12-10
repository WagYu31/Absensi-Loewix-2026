import SwiftUI

@main
struct AbsensiLoewixApp: App {
    @StateObject private var authStore = AuthStore()
    @StateObject private var networkMonitor = NetworkMonitor()
    @StateObject private var checkoutReminder = CheckoutReminderManager()
    @AppStorage(AppThemeMode.storageKey) private var themeModeRaw: String = AppThemeMode.light.rawValue
    @State private var splashMinElapsed = false

    private var themeMode: AppThemeMode {
        AppThemeMode(rawValue: themeModeRaw) ?? .light
    }

    private var isShowingSplash: Bool {
        authStore.isCheckingSession || !splashMinElapsed
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                if isShowingSplash {
                    SplashLoadingView()
                        .transition(.asymmetric(
                            insertion: .opacity,
                            removal: .opacity.combined(with: .scale(scale: 1.03))
                        ))
                        .zIndex(2)
                } else if authStore.isAuthenticated {
                    if authStore.isBiometricLocked {
                        BiometricLockView()
                            .transition(.opacity)
                    } else {
                        MainTabView()
                            .transition(.opacity)
                    }
                } else {
                    LoginView()
                        .transition(.opacity)
                }

                // Global Chika Retno Sari offline / unstable network mascot warning
                if !isShowingSplash && networkMonitor.showOfflineMascot {
                    ChikaMascotOverlay(
                        mode: .offline,
                        shouldExitOnPrimary: networkMonitor.isConnected,
                        onPrimaryAction: {
                            _ = networkMonitor.recheckConnection()
                        },
                        onDismiss: {
                            networkMonitor.dismissOfflineMascot()
                        }
                    )
                    .transition(.opacity)
                    .zIndex(50)
                }
            }
            .animation(.easeInOut(duration: 0.38), value: isShowingSplash)
            .animation(.easeInOut(duration: 0.32), value: authStore.isAuthenticated)
            .animation(.easeInOut(duration: 0.25), value: networkMonitor.showOfflineMascot)
            .environmentObject(authStore)
            .environmentObject(networkMonitor)
            .environmentObject(checkoutReminder)
            .tint(DS.cerulean)
            // Keep status bar crisp white on deep navy splash, restore user theme right after
            .preferredColorScheme(isShowingSplash ? .dark : themeMode.colorScheme)
            .task {
                try? await Task.sleep(nanoseconds: 2_100_000_000)
                splashMinElapsed = true
            }
        }
    }
}

/// Pure minimal Royal-Navy Splash where the Loewix wordmark itself acts as the loading animation
/// (filling cleanly from left to right, synced with a razor-thin progress line).
private struct SplashLoadingView: View {
    @State private var fillProgress: CGFloat = 0.0
    @State private var settled = false
    @State private var taglineVisible = false

    var body: some View {
        ZStack {
            // Pure smooth royal-navy gradient — zero rings, zero glow blobs
            LinearGradient(
                colors: [
                    Color(hex: 0x081036),
                    Color(hex: 0x102063),
                    Color(hex: 0x19348E)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 20) {
                // Logo Loading Fill: ghost silhouette fills left-to-right into crisp full-color Loewix
                ZStack {
                    LoewixWordmark(height: 56)
                        .environment(\.colorScheme, .dark)
                        .opacity(0.18)

                    LoewixWordmark(height: 56)
                        .environment(\.colorScheme, .dark)
                        .mask(
                            LogoRevealMask(progress: fillProgress)
                        )
                }
                .scaleEffect(settled ? 1.03 : 1.0)

                // Razor-thin synced loading bar beneath the wordmark
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.14))
                        .frame(width: 132, height: 2.5)

                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: 0x57A6F2), Color.white],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(0, 132 * fillProgress), height: 2.5)
                }

                Text("Sistem Presensi & Manajemen Karyawan")
                    .font(.system(size: 13.5, weight: .medium))
                    .tracking(0.3)
                    .foregroundStyle(Color.white.opacity(0.78))
                    .offset(y: taglineVisible ? 0 : 6)
                    .opacity(taglineVisible ? 1.0 : 0.0)
            }

            VStack {
                Spacer()
                Text("GRAVITTI TECHNOLOGY")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(3.0)
                    .foregroundStyle(Color.white.opacity(0.40))
                    .opacity(taglineVisible ? 1.0 : 0.0)
                    .padding(.bottom, 34)
            }
        }
        .onAppear {
            startLogoLoading()
        }
    }

    private func startLogoLoading() {
        // Smooth organic loading fill across the wordmark (L -> o -> e -> w -> i -> x)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            withAnimation(.timingCurve(0.25, 0.85, 0.35, 1.0, duration: 1.25)) {
                fillProgress = 1.0
            }
        }

        // Subtle settle pulse & tagline reveal once logo finishes loading
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.32) {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.65)) {
                settled = true
            }
            withAnimation(.easeOut(duration: 0.42)) {
                taglineVisible = true
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.58) {
            withAnimation(.easeOut(duration: 0.25)) {
                settled = false
            }
        }
    }
}

/// Animatable left-to-right soft-edged reveal mask for smooth 120Hz logo fill.
private struct LogoRevealMask: View, Animatable {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        GeometryReader { geo in
            let revealWidth = geo.size.width * min(max(progress, 0), 1)
            HStack(spacing: 0) {
                Rectangle()
                    .fill(Color.white)
                    .frame(width: revealWidth)
                if progress > 0 && progress < 1 {
                    LinearGradient(
                        colors: [Color.white, Color.clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 14)
                }
                Spacer(minLength: 0)
            }
        }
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
                    Text("Akses Dilindungi")
                        .font(.system(size: 21, weight: .bold))
                        .foregroundStyle(DS.ink)
                    Text("Verifikasi identitas dengan Face ID untuk melanjutkan.")
                        .font(.system(size: 14))
                        .foregroundStyle(DS.inkSecondary)
                        .multilineTextAlignment(.center)
                }

                if unlockFailed {
                    InlineNotice(text: "Autentikasi dibatalkan. Ketuk tombol di bawah untuk mencoba kembali.", tone: .warning)
                }

                Button {
                    Haptics.light()
                    Task {
                        let ok = await authStore.unlockWithBiometrics()
                        unlockFailed = !ok
                    }
                } label: {
                    Label("Verifikasi dengan Face ID", systemImage: "faceid")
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
