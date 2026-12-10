import Foundation
import LocalAuthentication

@MainActor
final class AuthStore: ObservableObject {
    @Published var token: String?
    @Published var employee: Employee?
    @Published var isCheckingSession = true
    @Published var isBiometricLocked = false
    @Published var biometricEnabled: Bool {
        didSet {
            UserDefaults.standard.set(biometricEnabled, forKey: Self.biometricKey)
        }
    }

    private static let biometricKey = "loewix_biometric_lock_enabled"

    var isAuthenticated: Bool {
        token != nil && employee != nil
    }

    init() {
        self.biometricEnabled = UserDefaults.standard.bool(forKey: Self.biometricKey)
        Task {
            await restoreSession()
        }
    }

    func restoreSession() async {
        isCheckingSession = true
        defer { isCheckingSession = false }

        guard let savedToken = KeychainStore.loadToken(), !savedToken.isEmpty else {
            token = nil
            employee = nil
            return
        }

        do {
            let emp = try await APIClient.shared.fetchMe(token: savedToken)
            self.token = savedToken
            self.employee = emp
            if biometricEnabled {
                self.isBiometricLocked = true
            }
        } catch let err as APIError {
            if case .unauthorized = err {
                logout()
            } else {
                // Tetap simpan token jika hanya gangguan jaringan sementara
                self.token = savedToken
            }
        } catch {
            self.token = savedToken
        }
    }

    func authenticate(username: String, password: String) async throws -> LoginPayload {
        try await APIClient.shared.login(username: username, password: password)
    }

    func completeLogin(_ payload: LoginPayload) {
        KeychainStore.saveToken(payload.token)
        self.token = payload.token
        self.employee = payload.employee
        self.isBiometricLocked = false
    }

    func login(username: String, password: String) async throws {
        let res = try await authenticate(username: username, password: password)
        completeLogin(res)
    }

    func logout() {
        KeychainStore.deleteToken()
        token = nil
        employee = nil
        isBiometricLocked = false
    }

    func handleUnauthorizedIfNeeded(_ error: Error) {
        if let apiErr = error as? APIError, case .unauthorized = apiErr {
            logout()
        }
    }

    func unlockWithBiometrics() async -> Bool {
        let context = LAContext()
        var authError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &authError) else {
            isBiometricLocked = false
            return true
        }
        do {
            let ok = try await context.evaluatePolicy(
                .deviceOwnerAuthentication,
                localizedReason: "Buka kunci aplikasi Absensi Loewix"
            )
            if ok {
                isBiometricLocked = false
            }
            return ok
        } catch {
            return false
        }
    }
}
