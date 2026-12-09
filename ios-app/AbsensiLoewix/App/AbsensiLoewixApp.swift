import SwiftUI

@main
struct AbsensiLoewixApp: App {
    @StateObject private var authStore = AuthStore()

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
        }
    }
}

private struct SplashLoadingView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.059, green: 0.090, blue: 0.165), Color(red: 0.118, green: 0.251, blue: 0.686)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 16) {
                Image(systemName: "person.badge.clock.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(.white)
                Text("Absensi Loewix")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)
                ProgressView()
                    .tint(.white)
                    .padding(.top, 4)
            }
        }
    }
}

private struct BiometricLockView: View {
    @EnvironmentObject private var authStore: AuthStore
    @State private var unlockFailed = false

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground).ignoresSafeArea()
            VStack(spacing: 20) {
                Image(systemName: "faceid")
                    .font(.system(size: 56))
                    .foregroundStyle(Color.accentColor)
                Text("Absensi Loewix Terkunci")
                    .font(.title3.weight(.bold))
                Text("Gunakan Face ID atau kode sandi iPhone untuk melanjutkan.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)

                if unlockFailed {
                    Text("Autentikasi dibatalkan. Ketuk tombol di bawah untuk mencoba lagi.")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }

                Button {
                    Task {
                        let ok = await authStore.unlockWithBiometrics()
                        unlockFailed = !ok
                    }
                } label: {
                    Label("Buka dengan Face ID", systemImage: "faceid")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .padding(.horizontal, 32)
            }
        }
        .task {
            let ok = await authStore.unlockWithBiometrics()
            unlockFailed = !ok
        }
    }
}
