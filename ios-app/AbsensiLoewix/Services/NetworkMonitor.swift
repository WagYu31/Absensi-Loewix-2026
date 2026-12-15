import Combine
import Foundation
import Network

@MainActor
final class NetworkMonitor: ObservableObject {
    @Published private(set) var isConnected: Bool = true
    @Published private(set) var isUnstable: Bool = false
    @Published var showOfflineMascot: Bool = false

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.gravittitech.absensiloewix.netmonitor")
    private var offlineDebounceTask: Task<Void, Never>?
    private var dismissedForCurrentOutage = false

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let connected = path.status == .satisfied
            let constrained = path.isConstrained
            Task { @MainActor [weak self] in
                self?.handlePathChange(connected: connected, constrained: constrained)
            }
        }
        monitor.start(queue: queue)
    }

    deinit {
        monitor.cancel()
    }

    private func handlePathChange(connected: Bool, constrained: Bool) {
        self.isConnected = connected
        self.isUnstable = !connected || constrained

        if !connected {
            offlineDebounceTask?.cancel()
            offlineDebounceTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 1_100_000_000)
                guard !Task.isCancelled, let self, !self.isConnected, !self.dismissedForCurrentOutage else { return }
                Haptics.warning()
                self.showOfflineMascot = true
            }
        } else {
            offlineDebounceTask?.cancel()
            dismissedForCurrentOutage = false
            if showOfflineMascot {
                Haptics.success()
                showOfflineMascot = false
            }
        }
    }

    /// Manually show Chika warning when an API call detects a timeout/unstable network.
    func reportUnstableConnection() {
        isUnstable = true
        Haptics.warning()
        showOfflineMascot = true
    }

    func markConnectionHealthy() {
        isUnstable = false
        dismissedForCurrentOutage = false
        if showOfflineMascot {
            showOfflineMascot = false
        }
    }

    func dismissOfflineMascot() {
        dismissedForCurrentOutage = true
        showOfflineMascot = false
    }

    func recheckConnection() -> Bool {
        if isConnected {
            dismissedForCurrentOutage = false
            isUnstable = false
            Haptics.success()
            showOfflineMascot = false
            NotificationCenter.default.post(name: .loewixNetworkRecovered, object: nil)
            return true
        } else {
            Haptics.error()
            return false
        }
    }
}

extension Notification.Name {
    static let loewixNetworkRecovered = Notification.Name("loewixNetworkRecovered")
}
