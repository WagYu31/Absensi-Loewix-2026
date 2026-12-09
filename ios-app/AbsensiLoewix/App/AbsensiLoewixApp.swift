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
            .tint(DS.cerulean)
            .preferredColorScheme(themeMode.colorScheme)
        }
    }
}

private struct SplashLoadingView: View {
    var body: some View {
        ZStack {
            DS.canvas.ignoresSafeArea()
            OpticalRingsPattern(color: DS.cerulean, lineOpacity: 0.08, centerOffset: UnitPoint(x: 0.5, y: 0.45))
                .ignoresSafeArea()
            VStack(spacing: 14) {
                LoewixWordmark(height: 36)
                Text("ATTENDANCE")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(4.5)
                    .foregroundStyle(DS.inkSecondary)
                ProgressView()
                    .tint(DS.cerulean)
                    .padding(.top, 10)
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
            VStack(spacing: 22) {
                LoewixWordmark(height: 30)

                ZStack {
                    Circle()
                        .fill(DS.ceruleanTint)
                        .frame(width: 76, height: 76)
                    Image(systemName: "faceid")
                        .font(.system(size: 34, weight: .regular))
                        .foregroundStyle(DS.cerulean)
                }
                .padding(.top, 8)

                VStack(spacing: 6) {
                    Text("Aplikasi Terkunci")
                        .font(.system(size: 20, weight: .bold))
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
