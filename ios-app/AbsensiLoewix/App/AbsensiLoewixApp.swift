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

    @State private var showSplash = true
    @State private var splashExiting = false
    @State private var contentRevealed = false
    @State private var splashRunID = UUID()

    private var themeMode: AppThemeMode {
        AppThemeMode(rawValue: themeModeRaw) ?? .light
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                DS.canvas.ignoresSafeArea()

                // Live Root Content (emerges smoothly from subtle depth as splash dissolves)
                if !authStore.isCheckingSession {
                    Group {
                        if authStore.isAuthenticated {
                            if authStore.isBiometricLocked {
                                BiometricLockView()
                                    .transition(.opacity)
                            } else {
                                MainTabView()
                                    .transition(
                                        .asymmetric(
                                            insertion: .scale(scale: 0.975).combined(with: .opacity),
                                            removal: .opacity
                                        )
                                    )
                            }
                        } else {
                            LoginView()
                                .transition(
                                    .asymmetric(
                                        insertion: .opacity,
                                        removal: .scale(scale: 1.03).combined(with: .opacity)
                                    )
                                )
                        }
                    }
                    .scaleEffect(contentRevealed ? 1.0 : 0.975)
                    .opacity(contentRevealed ? 1.0 : 0.0)
                    .allowsHitTesting(!showSplash)
                    .zIndex(1)
                }

                // Minimalist Pure-White Apple-Style Launch Splash
                if showSplash {
                    MinimalSplashView(isExiting: splashExiting)
                        .id(splashRunID)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                        .zIndex(2)
                }

                // Global offline / unstable network mascot warning
                if !showSplash && networkMonitor.showOfflineMascot {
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
            .animation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.42), value: authStore.isAuthenticated)
            .animation(.easeInOut(duration: 0.25), value: networkMonitor.showOfflineMascot)
            .environmentObject(authStore)
            .environmentObject(networkMonitor)
            .environmentObject(checkoutReminder)
            .tint(DS.cerulean)
            .preferredColorScheme(showSplash ? .light : themeMode.colorScheme)
            .task(id: splashRunID) {
                await runSplashSequence()
            }
            .onReceive(NotificationCenter.default.publisher(for: .replayLoewixSplash)) { _ in
                splashExiting = false
                contentRevealed = false
                showSplash = true
                splashRunID = UUID()
            }
        }
    }

    @MainActor
    private func runSplashSequence() async {
        splashExiting = false
        contentRevealed = false
        showSplash = true

        // Clean, confident brand presence (~0.90s)
        try? await Task.sleep(nanoseconds: 900_000_000)
        guard !Task.isCancelled else { return }

        while authStore.isCheckingSession {
            try? await Task.sleep(nanoseconds: 40_000_000)
            guard !Task.isCancelled else { return }
        }

        // Coordinated depth-through-logo dissolve into the live app
        withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.44)) {
            splashExiting = true
            contentRevealed = true
        }

        try? await Task.sleep(nanoseconds: 460_000_000)
        guard !Task.isCancelled else { return }
        showSplash = false
    }
}

// MARK: - Pure Minimalist Launch Splash (Single Wordmark, Zero Clutter)

private struct MinimalSplashView: View {
    let isExiting: Bool

    @State private var appeared = false

    var body: some View {
        ZStack {
            Color.white
                .ignoresSafeArea()

            Image("LoewixWordmark")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(height: 48)
                .scaleEffect(isExiting ? 1.14 : (appeared ? 1.0 : 0.95))
                .opacity(isExiting ? 0.0 : 1.0)
        }
        .opacity(isExiting ? 0.0 : 1.0)
        .onAppear {
            withAnimation(.spring(response: 0.46, dampingFraction: 0.88)) {
                appeared = true
            }
        }
    }
}

// MARK: - Biometric Lock View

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
