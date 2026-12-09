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
            .tint(DS.cobalt)
            .preferredColorScheme(themeMode.colorScheme)
        }
    }
}

private struct SplashLoadingView: View {
    var body: some View {
        ZStack {
            AtmosphericBackground(tint: DS.cobalt)

            VStack(spacing: 18) {
                ZStack {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(DS.horologySapphireGradient)
                        .frame(width: 84, height: 84)
                        .overlay(
                            RoundedRectangle(cornerRadius: 26, style: .continuous)
                                .strokeBorder(DS.specularRim, lineWidth: 1)
                        )
                        .shadow(color: DS.cobalt.opacity(0.35), radius: 22, y: 10)

                    Image(systemName: "person.badge.clock.fill")
                        .font(.system(size: 38, weight: .semibold))
                        .foregroundStyle(.white)
                }

                VStack(spacing: 4) {
                    Text("Absensi Loewix")
                        .font(.system(.title2, design: .rounded).weight(.bold))
                    Text("Gravitti Technology")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .tracking(0.8)
                }

                ProgressView()
                    .tint(DS.cobalt)
                    .padding(.top, 8)
            }
        }
    }
}

private struct BiometricLockView: View {
    @EnvironmentObject private var authStore: AuthStore
    @State private var unlockFailed = false

    var body: some View {
        ZStack {
            AtmosphericBackground(tint: DS.cobalt)

            VStack(spacing: 24) {
                ZStack {
                    Circle()
                        .fill(DS.cobalt.opacity(0.14))
                        .frame(width: 96, height: 96)
                    Image(systemName: "faceid")
                        .font(.system(size: 46, weight: .medium))
                        .foregroundStyle(DS.cobalt)
                }

                VStack(spacing: 8) {
                    Text("Absensi Loewix Terkunci")
                        .font(.system(.title3, design: .rounded).weight(.bold))
                    Text("Autentikasi dengan Face ID atau kode sandi perangkat untuk melanjutkan.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 28)

                if unlockFailed {
                    Text("Autentikasi dibatalkan. Ketuk tombol di bawah untuk mencoba lagi.")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(DS.amber)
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
                .buttonStyle(PrimaryActionButtonStyle())
                .padding(.horizontal, 28)
            }
            .padding(28)
            .bentoCard(padding: 24, radius: DS.radiusHero)
            .padding(.horizontal, 22)
        }
        .task {
            let ok = await authStore.unlockWithBiometrics()
            unlockFailed = !ok
        }
    }
}
