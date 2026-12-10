import CoreLocation
import Foundation

@MainActor
final class LocationManager: NSObject, ObservableObject {
    @Published var authorizationStatus: CLAuthorizationStatus
    @Published var coordinate: CLLocationCoordinate2D?
    @Published var horizontalAccuracy: CLLocationAccuracy?
    @Published var headingDegrees: Double?
    @Published var speedMps: Double = 0
    @Published var isMoving: Bool = false
    @Published var addressText: String = "Mencari lokasi GPS..."
    @Published var distanceToOfficeMeters: Double?
    @Published var isLocating = false
    @Published var errorMessage: String?

    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()
    private var officeLocation = CLLocation(latitude: -6.130189784035325, longitude: 106.75142085117402)
    private var lastGeocodedLocation: CLLocation?
    private var lastLocation: CLLocation?
    private var movingResetWorkItem: DispatchWorkItem?

    override init() {
        self.authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.activityType = .fitness
        manager.distanceFilter = 1 // Smooth 1-meter live walking updates like Google Maps
        manager.headingFilter = 4
    }

    func updateOfficeGeofence(lat: Double, lon: Double) {
        officeLocation = CLLocation(latitude: lat, longitude: lon)
        if let coord = coordinate {
            let current = CLLocation(latitude: coord.latitude, longitude: coord.longitude)
            distanceToOfficeMeters = current.distance(from: officeLocation)
        }
    }

    func requestAndStart() {
        errorMessage = nil
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            isLocating = true
            manager.startUpdatingLocation()
            if CLLocationManager.headingAvailable() {
                manager.startUpdatingHeading()
            }
        case .denied, .restricted:
            isLocating = false
            errorMessage = "Izin lokasi ditolak. Aktifkan izin Lokasi untuk Absensi Loewix di Pengaturan iPhone."
        @unknown default:
            break
        }
    }

    func refreshOnce() {
        errorMessage = nil
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
            return
        }
        if manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted {
            errorMessage = "Izin lokasi belum diaktifkan di Pengaturan iPhone."
            return
        }
        isLocating = true
        manager.requestLocation()
    }

    func stop() {
        manager.stopUpdatingLocation()
        if CLLocationManager.headingAvailable() {
            manager.stopUpdatingHeading()
        }
        movingResetWorkItem?.cancel()
        isLocating = false
    }

    private func reverseGeocodeIfNeeded(_ location: CLLocation) {
        if let last = lastGeocodedLocation, location.distance(from: last) < 20 {
            return
        }
        lastGeocodedLocation = location
        geocoder.cancelGeocode()
        geocoder.reverseGeocodeLocation(location) { [weak self] placemarks, _ in
            Task { @MainActor in
                guard let self else { return }
                if let pm = placemarks?.first {
                    let parts = [
                        pm.thoroughfare,
                        pm.subThoroughfare,
                        pm.subLocality,
                        pm.locality,
                        pm.administrativeArea
                    ].compactMap { $0 }.filter { !$0.isEmpty }
                    self.addressText = parts.isEmpty
                        ? String(format: "%.5f, %.5f", location.coordinate.latitude, location.coordinate.longitude)
                        : parts.joined(separator: ", ")
                } else {
                    self.addressText = String(format: "%.5f, %.5f", location.coordinate.latitude, location.coordinate.longitude)
                }
            }
        }
    }
}

extension LocationManager: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.authorizationStatus = status
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.errorMessage = nil
                self.isLocating = true
                manager.startUpdatingLocation()
                if CLLocationManager.headingAvailable() {
                    manager.startUpdatingHeading()
                }
            } else if status == .denied || status == .restricted {
                self.isLocating = false
                self.errorMessage = "Izin lokasi ditolak. Aktifkan di Pengaturan > Privasi > Layanan Lokasi."
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        Task { @MainActor in
            self.isLocating = false
            self.errorMessage = nil

            // Compute smooth movement & course heading even on Simulator or indoor GPS where speed == -1
            let movedDistance = self.lastLocation.map { latest.distance(from: $0) } ?? 0
            let effectiveSpeed = max(0, latest.speed)
            self.speedMps = effectiveSpeed

            if latest.course >= 0 && (effectiveSpeed > 0.35 || movedDistance > 1.2) {
                self.headingDegrees = latest.course
            } else if let prev = self.lastLocation, movedDistance > 1.2 {
                // Compute bearing from previous coordinate to latest coordinate
                let lat1 = prev.coordinate.latitude * .pi / 180
                let lon1 = prev.coordinate.longitude * .pi / 180
                let lat2 = latest.coordinate.latitude * .pi / 180
                let lon2 = latest.coordinate.longitude * .pi / 180
                let dLon = lon2 - lon1
                let y = sin(dLon) * cos(lat2)
                let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
                var deg = atan2(y, x) * 180 / .pi
                if deg < 0 { deg += 360 }
                self.headingDegrees = deg
            }

            if effectiveSpeed > 0.35 || movedDistance > 1.0 {
                self.isMoving = true
                self.movingResetWorkItem?.cancel()
                let work = DispatchWorkItem { [weak self] in
                    self?.isMoving = false
                }
                self.movingResetWorkItem = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.4, execute: work)
            }

            self.lastLocation = latest
            self.coordinate = latest.coordinate
            self.horizontalAccuracy = latest.horizontalAccuracy
            self.distanceToOfficeMeters = latest.distance(from: self.officeLocation)
            self.reverseGeocodeIfNeeded(latest)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let deg = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        guard deg >= 0 else { return }
        Task { @MainActor in
            self.headingDegrees = deg
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            self.isLocating = false
            self.errorMessage = "Gagal mendeteksi GPS. Pastikan layanan lokasi aktif dan coba lagi."
        }
    }
}
