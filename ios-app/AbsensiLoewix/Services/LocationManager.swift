import CoreLocation
import Foundation

@MainActor
final class LocationManager: NSObject, ObservableObject {
    @Published var authorizationStatus: CLAuthorizationStatus
    @Published var coordinate: CLLocationCoordinate2D?
    @Published var horizontalAccuracy: CLLocationAccuracy?
    @Published var addressText: String = "Mencari lokasi GPS..."
    @Published var distanceToOfficeMeters: Double?
    @Published var isLocating = false
    @Published var errorMessage: String?

    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()
    private var officeLocation = CLLocation(latitude: -6.130189784035325, longitude: 106.75142085117402)
    private var lastGeocodedLocation: CLLocation?

    override init() {
        self.authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 5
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
        isLocating = false
    }

    private func reverseGeocodeIfNeeded(_ location: CLLocation) {
        if let last = lastGeocodedLocation, location.distance(from: last) < 25 {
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
            self.coordinate = latest.coordinate
            self.horizontalAccuracy = latest.horizontalAccuracy
            self.distanceToOfficeMeters = latest.distance(from: self.officeLocation)
            self.reverseGeocodeIfNeeded(latest)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            self.isLocating = false
            self.errorMessage = "Gagal mendeteksi GPS. Pastikan layanan lokasi aktif dan coba lagi."
        }
    }
}
