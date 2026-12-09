import SwiftUI

@main
struct AbsensiLoewixApp: App {
    @StateObject private var authStore = AuthStore()
    @AppStorage(AppThemeMode.storageKey) private var themeModeRaw: String = AppThemeMode.light.rawValue

    private var themeMode: AppThemeMode {
        AppThemeMode(rawValue: themeModeRaw) ?? .light
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if authStore.isCheckingSession {
                    SplashLoadingView()
                } else if authStore.isAuthenticated {
                    if authStore.isBiometricLocked {
                        BiometricLockView()
                    } else {
                        MainTabView()
                    }
                } else {
                    LoginView()
                }
            }
            .environmentObject(authStore)
            .tint(DS.accent)
            .preferredColorScheme(themeMode.colorScheme)
        }
    }
}

private struct SplashLoadingView: View {
    var body: some View {
        ZStack {
            DS.canvas.ignoresSafeArea()
            VStack(spacing: 14) {
                Text("Absensi Loewix")
                    .font(.system(size: 24, weight: .bold))
                    .tracking(-0.5)
                ProgressView()
            }
        }
    }
}

private struct BiometricLockView: View {
    @EnvironmentObject private var authStore: AuthStore
    @State private var unlockFailed = false

    var body: some View {
        ZStack {
            DS.canvas.ignoresSafeArea()
            VStack(spacing: 20) {
                Image(systemName: "faceid")
                    .font(.system(size: 46, weight: .light))
                    .foregroundStyle(.primary)

                VStack(spacing: 6) {
                    Text("Absensi Loewix Terkunci")
                        .font(.title3.weight(.bold))
                    Text("Autentikasi dengan Face ID untuk melanjutkan.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                if unlockFailed {
                    Text("Autentikasi dibatalkan. Ketuk tombol di bawah untuk mencoba lagi.")
                        .font(.caption)
                        .foregroundStyle(DS.warning)
                        .multilineTextAlignment(.center)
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
                .buttonStyle(SolidPrimaryButtonStyle())
                .padding(.top, 8)
            }
            .padding(.horizontal, 32)
        }
        .task {
            let ok = await authStore.unlockWithBiometrics()
            unlockFailed = !ok
        }
    }
}
