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

    /// Controls visibility of the splash overlay (mounted on top of live content for a seamless transition).
    @State private var showSplashOverlay = true
    /// Triggers the exit choreography of the splash & reveal choreography of the underlying screen.
    @State private var isExitingSplash = false
    /// Unique replay token so replaying the splash cleanly restarts every animation beat.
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
                // Live app destination mounted right underneath once session check finishes,
                // enabling a synchronized Apple-style zoom-and-unblur reveal transition.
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
                    .scaleEffect(contentRevealed ? 1.0 : 0.945)
                    .blur(radius: contentRevealed ? 0 : 7)
                    .opacity(contentRevealed ? 1.0 : 0.0)
                    .animation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.56), value: contentRevealed)
                } else {
                    Color(hex: 0x071033).ignoresSafeArea()
                }

                // Cinematic Splash Overlay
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
            .animation(.easeInOut(duration: 0.32), value: authStore.isAuthenticated)
            .animation(.easeInOut(duration: 0.25), value: networkMonitor.showOfflineMascot)
            .environmentObject(authStore)
            .environmentObject(networkMonitor)
            .environmentObject(checkoutReminder)
            .tint(DS.cerulean)
            // Keep status bar crisp white during royal-navy splash, restore user theme smoothly on exit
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

        // Let the 3-beat logo choreography play cleanly (~1.95s)
        try? await Task.sleep(nanoseconds: 1_950_000_000)

        // Wait if session verification is still in flight
        while authStore.isCheckingSession {
            try? await Task.sleep(nanoseconds: 60_000_000)
        }

        // Beat 4: Synchronized cinematic portal/curtain exit + destination zoom-in reveal
        withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.56)) {
            isExitingSplash = true
        }

        try? await Task.sleep(nanoseconds: 580_000_000)
        showSplashOverlay = false
    }
}

/// Flagship Royal-Navy Cinematic Splash with slanted ink-sweep reveal,
/// hardware-style metallic light gleam strictly masked to the Loewix wordmark,
/// editorial baseline-masked tagline, and smooth zoom-through portal transition.
private struct SplashLoadingView: View {
    let isExiting: Bool

    @State private var entered = false
    @State private var revealProgress: CGFloat = 0.0
    @State private var shimmerOffset: CGFloat = -1.35
    @State private var ambientSweep: CGFloat = -0.35
    @State private var logoPop = false
    @State private var taglineRevealed = false
    @State private var barProgress: CGFloat = 0.0

    var body: some View {
        GeometryReader { screen in
            ZStack {
                // Architectural royal-navy studio backdrop with subtle moving satin light ribbon
                ZStack {
                    LinearGradient(
                        colors: [
                            Color(hex: 0x060D2B),
                            Color(hex: 0x0E1E5C),
                            Color(hex: 0x18348E)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )

                    // Subtle diagonal silk-sheen light plane drifting smoothly across the navy canvas
                    LinearGradient(
                        colors: [
                            Color.clear,
                            Color(hex: 0x4EA7FF, opacity: 0.09),
                            Color(hex: 0x7DD3FC, opacity: 0.13),
                            Color(hex: 0x4EA7FF, opacity: 0.06),
                            Color.clear
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .frame(width: screen.size.width * 1.6, height: screen.size.height * 0.55)
                    .rotationEffect(.degrees(-24))
                    .offset(x: ambientSweep * screen.size.width * 0.75, y: -screen.size.height * 0.08)
                    .blendMode(.screen)
                }
                .ignoresSafeArea()

                // Center Hero Choreography
                VStack(spacing: 22) {
                    // Wordmark Stage: slanted ink-sweep reveal + glyph-masked metallic gleam
                    ZStack {
                        // Subtle recessed blueprint silhouette of the wordmark
                        LoewixWordmark(height: 60)
                            .environment(\.colorScheme, .dark)
                            .opacity(entered ? 0.14 : 0.0)

                        // Full-color Loewix wordmark revealed along an italic -18° stroke sweep
                        LoewixWordmark(height: 60)
                            .environment(\.colorScheme, .dark)
                            .mask(
                                SlantedLogoRevealMask(progress: revealProgress)
                            )

                        // Crisp metallic specular shimmer beam masked STRICTLY to the wordmark glyphs
                        GeometryReader { geo in
                            LinearGradient(
                                colors: [
                                    Color.clear,
                                    Color(hex: 0x7DD3FC, opacity: 0.35),
                                    Color.white.opacity(0.92),
                                    Color(hex: 0x7DD3FC, opacity: 0.35),
                                    Color.clear
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                            .frame(width: geo.size.width * 0.42)
                            .rotationEffect(.degrees(18))
                            .offset(x: shimmerOffset * geo.size.width)
                        }
                        .frame(width: 230, height: 64)
                        .mask(
                            LoewixWordmark(height: 60)
                                .environment(\.colorScheme, .dark)
                        )
                        .allowsHitTesting(false)
                    }
                    .scaleEffect(isExiting ? 1.24 : (logoPop ? 1.045 : (entered ? 1.0 : 0.88)))
                    .rotation3DEffect(
                        .degrees(entered ? 0 : 16),
                        axis: (x: 1, y: 0, z: 0),
                        perspective: 0.48
                    )
                    .blur(radius: isExiting ? 9 : (entered ? 0 : 5))
                    .offset(y: isExiting ? -24 : (entered ? 0 : 12))
                    .opacity(isExiting ? 0.0 : 1.0)

                    // Fluid luminous hairline progress ribbon
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.13))
                            .frame(width: 148, height: 3)

                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(hex: 0x35A7FF),
                                        Color(hex: 0x7DD3FC),
                                        Color.white
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(0, 148 * barProgress), height: 3)
                            .shadow(color: Color(hex: 0x57A6F2, opacity: 0.75), radius: 6, x: 0, y: 0)
                    }
                    .opacity(isExiting ? 0.0 : (entered ? 1.0 : 0.0))
                    .offset(y: isExiting ? 8 : 0)

                    // Editorial baseline-clipped tagline reveal (slides cleanly out of an invisible baseline)
                    Text("Sistem Presensi & Manajemen Karyawan")
                        .font(.system(size: 13.5, weight: .medium))
                        .tracking(0.35)
                        .foregroundStyle(Color.white.opacity(0.82))
                        .offset(y: (taglineRevealed && !isExiting) ? 0 : 20)
                        .opacity((taglineRevealed && !isExiting) ? 1.0 : 0.0)
                        .clipped()
                }

                // Bottom publisher mark
                VStack {
                    Spacer()
                    Text("GRAVITTI TECHNOLOGY")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(3.4)
                        .foregroundStyle(Color.white.opacity(0.42))
                        .offset(y: (taglineRevealed && !isExiting) ? 0 : 10)
                        .opacity((taglineRevealed && !isExiting) ? 1.0 : 0.0)
                        .padding(.bottom, 36)
                }
            }
            // Velvet curtain lift & dissolve for the whole splash layer on exit
            .clipShape(
                RoundedRectangle(cornerRadius: isExiting ? 34 : 0, style: .continuous)
            )
            .offset(y: isExiting ? -screen.size.height * 0.08 : 0)
            .opacity(isExiting ? 0.0 : 1.0)
        }
        .ignoresSafeArea()
        .onAppear {
            startChoreography()
        }
    }

    private func startChoreography() {
        // Beat 1 (0.04s): 3D unblur entrance + ambient silk light drift
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
            withAnimation(.spring(response: 0.56, dampingFraction: 0.82)) {
                entered = true
            }
            withAnimation(.easeInOut(duration: 2.0)) {
                ambientSweep = 0.45
            }
        }

        // Beat 2 (0.14s): Italic -18° ink-sweep reveal across L -> o -> e -> w -> i -> x + hairline ribbon
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            withAnimation(.timingCurve(0.22, 0.88, 0.32, 1.0, duration: 1.02)) {
                revealProgress = 1.0
                barProgress = 1.0
            }
        }

        // Beat 3 (0.98s): Specular metallic shimmer gleam gliding strictly across the Loewix letters
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.98) {
            withAnimation(.timingCurve(0.28, 0.0, 0.22, 1.0, duration: 0.72)) {
                shimmerOffset = 1.45
            }
        }

        // Beat 3b (1.12s): Crisp micro haptic settle pop + editorial baseline tagline slide-up
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.12) {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.65)
            withAnimation(.spring(response: 0.30, dampingFraction: 0.62)) {
                logoPop = true
            }
            withAnimation(.timingCurve(0.16, 1.0, 0.3, 1.0, duration: 0.46)) {
                taglineRevealed = true
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.38) {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                logoPop = false
            }
        }
    }
}

/// Animatable italic-slanted reveal mask (-18°) so the Loewix wordmark reveals
/// organically along the natural calligraphy slant of the cursive "L" swoosh.
private struct SlantedLogoRevealMask: View, Animatable {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        GeometryReader { geo in
            let p = min(max(progress, 0), 1)
            let extraSlant = geo.size.height * 0.45
            let totalWidth = geo.size.width + extraSlant * 2
            let revealW = totalWidth * p

            ZStack(alignment: .leading) {
                HStack(spacing: 0) {
                    Rectangle()
                        .fill(Color.white)
                        .frame(width: revealW)
                    if p > 0.01 && p < 0.995 {
                        LinearGradient(
                            colors: [Color.white, Color.clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: 24)
                    }
                    Spacer(minLength: 0)
                }
                .frame(width: totalWidth, height: geo.size.height * 1.8)
                .rotationEffect(.degrees(-16), anchor: .center)
                .offset(x: -extraSlant, y: -geo.size.height * 0.4)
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
