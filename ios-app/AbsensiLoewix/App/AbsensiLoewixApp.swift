import SwiftUI
import UIKit

extension Notification.Name {
    static let replayLoewixSplash = Notification.Name("LoewixReplaySplash")
}

@main
struct AbsensiLoewixApp: App {
    @StateObject private var authStore = AuthStore()
    @StateObject private var networkMonitor = NetworkMonitor()
    @StateObject private var checkoutReminder = CheckoutReminderManager()
    @AppStorage(AppThemeMode.storageKey) private var themeModeRaw: String = AppThemeMode.light.rawValue

    @State private var showSplashOverlay = true
    @State private var isExitingSplash = false
    @State private var splashRunID = UUID()

    private var themeMode: AppThemeMode {
        AppThemeMode(rawValue: themeModeRaw) ?? .light
    }

    private var contentRevealed: Bool {
        !showSplashOverlay || isExitingSplash
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                // Real destination view mounted cleanly underneath so exit transition is buttery & continuous
                if !authStore.isCheckingSession {
                    Group {
                        if authStore.isAuthenticated {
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
                    }
                    .scaleEffect(contentRevealed ? 1.0 : 0.965)
                    .offset(y: contentRevealed ? 0 : 14)
                    .opacity(contentRevealed ? 1.0 : 0.0)
                    .animation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.48), value: contentRevealed)
                } else {
                    Color(hex: 0x081036).ignoresSafeArea()
                }

                // Clean Full-Screen Cinematic Splash Overlay
                if showSplashOverlay {
                    SplashLoadingView(isExiting: isExitingSplash)
                        .id(splashRunID)
                        .allowsHitTesting(!isExitingSplash)
                        .zIndex(10)
                }

                // Global offline / unstable network mascot warning
                if !showSplashOverlay && networkMonitor.showOfflineMascot {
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
            .animation(.easeInOut(duration: 0.30), value: authStore.isAuthenticated)
            .animation(.easeInOut(duration: 0.25), value: networkMonitor.showOfflineMascot)
            .environmentObject(authStore)
            .environmentObject(networkMonitor)
            .environmentObject(checkoutReminder)
            .tint(DS.cerulean)
            .preferredColorScheme(showSplashOverlay && !isExitingSplash ? .dark : themeMode.colorScheme)
            .task(id: splashRunID) {
                await runSplashSequence()
            }
            .onReceive(NotificationCenter.default.publisher(for: .replayLoewixSplash)) { _ in
                isExitingSplash = false
                showSplashOverlay = true
                splashRunID = UUID()
            }
        }
    }

    @MainActor
    private func runSplashSequence() async {
        isExitingSplash = false
        showSplashOverlay = true

        // Play the logo reveal + metallic gleam + settle (~1.85s)
        try? await Task.sleep(nanoseconds: 1_850_000_000)

        while authStore.isCheckingSession {
            try? await Task.sleep(nanoseconds: 60_000_000)
        }

        // Smooth synchronized cross-zoom exit into live destination view
        withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.48)) {
            isExitingSplash = true
        }

        try? await Task.sleep(nanoseconds: 500_000_000)
        showSplashOverlay = false
    }
}

/// Pure, dead-center Royal-Navy Splash with smooth left-to-right liquid wordmark fill,
/// glyph-locked metallic light gleam (zero background boxes or AI-slop rings),
/// editorial tagline glide, and silky cross-zoom transition into the app.
private struct SplashLoadingView: View {
    let isExiting: Bool

    @State private var entered = false
    @State private var revealProgress: CGFloat = 0.0
    @State private var barProgress: CGFloat = 0.0
    @State private var shimmerProgress: CGFloat = -0.5
    @State private var logoPop = false
    @State private var taglineVisible = false

    var body: some View {
        ZStack {
            // Pure full-bleed royal-navy gradient — zero boxes, zero rings, zero artifacts
            LinearGradient(
                colors: [
                    Color(hex: 0x071033),
                    Color(hex: 0x0F2063),
                    Color(hex: 0x18348E)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 20) {
                // Dead-center Loewix wordmark with liquid reveal + glyph-locked metallic sheen
                ZStack {
                    // Subtle ghost wordmark track
                    LoewixWordmark(height: 58)
                        .environment(\.colorScheme, .dark)
                        .opacity(entered ? 0.16 : 0.0)

                    // Crisp full-color Loewix filling cleanly left -> right
                    LoewixWordmark(height: 58)
                        .environment(\.colorScheme, .dark)
                        .mask(
                            SmoothLogoFillMask(progress: revealProgress)
                        )
                        .overlay {
                            // Metallic light gleam clipped STRICTLY to the Loewix letters
                            GeometryReader { geo in
                                let beamW = geo.size.width * 0.38
                                let travel = geo.size.width + beamW * 2
                                LinearGradient(
                                    colors: [
                                        Color.clear,
                                        Color(hex: 0x7DD3FC, opacity: 0.32),
                                        Color.white.opacity(0.92),
                                        Color(hex: 0x7DD3FC, opacity: 0.32),
                                        Color.clear
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                                .frame(width: beamW, height: geo.size.height * 1.4)
                                .rotationEffect(.degrees(18))
                                .offset(x: -beamW + shimmerProgress * travel, y: -geo.size.height * 0.2)
                            }
                            .mask(
                                LoewixWordmark(height: 58)
                                    .environment(\.colorScheme, .dark)
                            )
                            .allowsHitTesting(false)
                        }
                }
                .scaleEffect(isExiting ? 1.14 : (logoPop ? 1.04 : (entered ? 1.0 : 0.90)))
                .blur(radius: isExiting ? 6 : (entered ? 0 : 5))
                .offset(y: isExiting ? -12 : (entered ? 0 : 8))
                .opacity(isExiting ? 0.0 : (entered ? 1.0 : 0.0))

                // Razor-clean centered loading bar synced with the logo fill
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.14))
                        .frame(width: 140, height: 2.8)

                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: 0x45A8FF), Color.white],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(0, 140 * barProgress), height: 2.8)
                        .shadow(color: Color(hex: 0x57A6F2, opacity: 0.65), radius: 5)
                }
                .opacity(isExiting ? 0.0 : (entered ? 1.0 : 0.0))

                // Editorial tagline sliding cleanly into focus
                Text("Sistem Presensi & Manajemen Karyawan")
                    .font(.system(size: 13.5, weight: .medium))
                    .tracking(0.3)
                    .foregroundStyle(Color.white.opacity(0.80))
                    .offset(y: (taglineVisible && !isExiting) ? 0 : 8)
                    .opacity((taglineVisible && !isExiting) ? 1.0 : 0.0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)

            // Bottom subtle footer mark
            VStack {
                Spacer()
                Text("GRAVITTI TECHNOLOGY")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(3.2)
                    .foregroundStyle(Color.white.opacity(0.40))
                    .opacity((taglineVisible && !isExiting) ? 1.0 : 0.0)
                    .padding(.bottom, 34)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .opacity(isExiting ? 0.0 : 1.0)
        .onAppear {
            startChoreography()
        }
    }

    private func startChoreography() {
        // Beat 1 (0.03s): Crisp unblur + subtle scale-in
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) {
            withAnimation(.spring(response: 0.46, dampingFraction: 0.84)) {
                entered = true
            }
        }

        // Beat 2 (0.12s): Smooth left-to-right fill across L -> o -> e -> w -> i -> x + progress bar
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            withAnimation(.timingCurve(0.22, 0.86, 0.32, 1.0, duration: 0.98)) {
                revealProgress = 1.0
                barProgress = 1.0
            }
        }

        // Beat 3 (0.95s): Specular metallic gleam gliding strictly inside the Loewix wordmark
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.95) {
            withAnimation(.timingCurve(0.25, 0.0, 0.25, 1.0, duration: 0.68)) {
                shimmerProgress = 1.35
            }
        }

        // Beat 3b (1.08s): Subtle tactile settle pop + tagline glide-in
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.08) {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.6)
            withAnimation(.spring(response: 0.28, dampingFraction: 0.65)) {
                logoPop = true
            }
            withAnimation(.easeOut(duration: 0.36)) {
                taglineVisible = true
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.34) {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                logoPop = false
            }
        }
    }
}

/// Clean horizontal soft-edged reveal mask strictly bounded to the wordmark frame (never shifts layout).
private struct SmoothLogoFillMask: View, Animatable {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        GeometryReader { geo in
            let p = min(max(progress, 0), 1)
            let revealWidth = geo.size.width * p
            HStack(spacing: 0) {
                Rectangle()
                    .fill(Color.white)
                    .frame(width: revealWidth)
                if p > 0.01 && p < 0.995 {
                    LinearGradient(
                        colors: [Color.white, Color.clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 22)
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
