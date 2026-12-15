import Foundation
import UIKit

enum APIError: LocalizedError {
    case invalidURL
    case unauthorized(String)
    case server(String)
    case network(String)
    case decoding(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "URL server tidak valid."
        case .unauthorized(let msg),
             .server(let msg),
             .network(let msg),
             .decoding(let msg):
            return msg
        }
    }
}

final class APIClient {
    static let shared = APIClient()

    private let session: URLSession
    private let decoder = JSONDecoder()

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 25
        config.timeoutIntervalForResource = 60
        self.session = URLSession(configuration: config)
    }

    private func makeURL(path: String, queryItems: [URLQueryItem] = []) throws -> URL {
        let base = AppConfig.apiBaseURL
        guard var components = URLComponents(string: base + path) else {
            throw APIError.invalidURL
        }
        if !queryItems.isEmpty {
            components.queryItems = queryItems
        }
        guard let url = components.url else {
            throw APIError.invalidURL
        }
        return url
    }

    private func perform<T: Decodable>(_ request: URLRequest) async throws -> (data: T, message: String) {
        let isGet = (request.httpMethod ?? "GET").uppercased() == "GET"
        let maxAttempts = isGet ? 2 : 1
        var rawData = Data()
        var response: URLResponse?

        for attempt in 1...maxAttempts {
            do {
                (rawData, response) = try await session.data(for: request)
                break
            } catch {
                if error is CancellationError {
                    throw CancellationError()
                }
                if let urlError = error as? URLError {
                    if urlError.code == .cancelled {
                        throw CancellationError()
                    }
                    let transientCodes: Set<URLError.Code> = [
                        .timedOut,
                        .networkConnectionLost,
                        .cannotConnectToHost,
                        .cannotFindHost,
                        .dnsLookupFailed,
                    ]
                    if isGet, attempt < maxAttempts, transientCodes.contains(urlError.code) {
                        try await Task.sleep(nanoseconds: 350_000_000)
                        continue
                    }
                    throw APIError.network("Koneksi ke server bermasalah (kode \(urlError.code.rawValue)). Silakan coba lagi.")
                }
                throw APIError.network("Tidak dapat terhubung ke server. Periksa koneksi internet Anda.")
            }
        }

        guard let response else {
            throw APIError.network("Tidak dapat terhubung ke server. Periksa koneksi internet Anda.")
        }

        guard let http = response as? HTTPURLResponse else {
            throw APIError.network("Respons server tidak valid.")
        }

        let envelope: APIEnvelope<T>
        do {
            envelope = try decoder.decode(APIEnvelope<T>.self, from: rawData)
        } catch {
            if http.statusCode == 401 {
                throw APIError.unauthorized("Sesi login berakhir. Silakan login kembali.")
            }
            if http.statusCode >= 500 {
                throw APIError.server("Server sedang bermasalah (HTTP \(http.statusCode)).")
            }
            throw APIError.decoding("Gagal membaca data dari server (HTTP \(http.statusCode)).")
        }

        if http.statusCode == 401 {
            throw APIError.unauthorized(envelope.message ?? "Sesi login berakhir. Silakan login kembali.")
        }

        guard envelope.success, let payload = envelope.data else {
            throw APIError.server(envelope.message ?? "Permintaan gagal diproses (HTTP \(http.statusCode)).")
        }

        return (payload, envelope.message ?? "")
    }

    func login(username: String, password: String) async throws -> LoginPayload {
        let url = try makeURL(path: "/auth/login")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body = ["username": username, "password": password]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (payload, _): (LoginPayload, String) = try await perform(req)
        return payload
    }

    func fetchMe(token: String) async throws -> Employee {
        let url = try makeURL(path: "/auth/me")
        var req = URLRequest(url: url)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (emp, _): (Employee, String) = try await perform(req)
        return emp
    }

    func fetchDashboard(token: String) async throws -> DashboardData {
        let url = try makeURL(path: "/dashboard")
        var req = URLRequest(url: url)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, _): (DashboardData, String) = try await perform(req)
        return data
    }

    func fetchTodayAttendance(token: String) async throws -> TodayStatusData {
        let url = try makeURL(path: "/attendance/today")
        var req = URLRequest(url: url)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, _): (TodayStatusData, String) = try await perform(req)
        return data
    }

    func fetchHistory(token: String, month: Int, year: Int) async throws -> MonthlyHistoryData {
        let url = try makeURL(
            path: "/attendance/history",
            queryItems: [
                URLQueryItem(name: "bulan", value: String(month)),
                URLQueryItem(name: "tahun", value: String(year))
            ]
        )
        var req = URLRequest(url: url)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, _): (MonthlyHistoryData, String) = try await perform(req)
        return data
    }

    func submitAttendance(
        token: String,
        type: String,
        imageData: Data,
        latitude: Double?,
        longitude: Double?,
        locationAddress: String,
        deviceName: String,
        livenessPassed: Bool? = nil
    ) async throws -> (data: SubmitAttendanceData, message: String) {
        let url = try makeURL(path: "/attendance/submit")
        let boundary = "Boundary-\(UUID().uuidString)"

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 35
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        func appendField(_ name: String, _ value: String) {
            body.append(Data("--\(boundary)\r\n".utf8))
            body.append(Data("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".utf8))
            body.append(Data("\(value)\r\n".utf8))
        }

        appendField("tipe_absen", type)
        appendField("lokasi_absen", locationAddress)
        appendField("device_name", deviceName)
        if let lat = latitude {
            appendField("latitude", String(format: "%.7f", lat))
        }
        if let lon = longitude {
            appendField("longitude", String(format: "%.7f", lon))
        }
        if let livenessPassed {
            appendField("liveness_passed", livenessPassed ? "1" : "0")
        }

        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data("Content-Disposition: form-data; name=\"photo\"; filename=\"selfie.jpg\"\r\n".utf8))
        body.append(Data("Content-Type: image/jpeg\r\n\r\n".utf8))
        body.append(imageData)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))

        req.httpBody = body
        return try await perform(req)
    }

    func updateProfile(token: String, payload: UpdateProfilePayload) async throws -> (data: Employee, message: String) {
        let url = try makeURL(path: "/profile")
        var req = URLRequest(url: url)
        req.httpMethod = "PUT"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONEncoder().encode(payload)
        return try await perform(req)
    }

    // MARK: - Fase 2 Endpoints

    func fetchPayslip(token: String, month: Int, year: Int) async throws -> PayslipData {
        let url = try makeURL(
            path: "/payroll/slip",
            queryItems: [
                URLQueryItem(name: "bulan", value: String(month)),
                URLQueryItem(name: "tahun", value: String(year))
            ]
        )
        var req = URLRequest(url: url)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, _): (PayslipData, String) = try await perform(req)
        return data
    }

    func fetchLeaves(token: String, year: Int) async throws -> LeavesData {
        let url = try makeURL(
            path: "/leaves",
            queryItems: [URLQueryItem(name: "tahun", value: String(year))]
        )
        var req = URLRequest(url: url)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, _): (LeavesData, String) = try await perform(req)
        return data
    }

    func createLeave(
        token: String,
        tglMulai: String,
        tglSelesai: String,
        jenis: String,
        keterangan: String,
        buktiImageData: Data?
    ) async throws -> String {
        let url = try makeURL(path: "/leaves")
        let boundary = "Boundary-\(UUID().uuidString)"
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        func appendField(_ name: String, _ value: String) {
            body.append(Data("--\(boundary)\r\n".utf8))
            body.append(Data("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".utf8))
            body.append(Data("\(value)\r\n".utf8))
        }

        appendField("tgl_mulai", tglMulai)
        appendField("tgl_selesai", tglSelesai)
        appendField("jenis", jenis)
        appendField("keterangan", keterangan)

        if let buktiImageData {
            body.append(Data("--\(boundary)\r\n".utf8))
            body.append(Data("Content-Disposition: form-data; name=\"bukti\"; filename=\"bukti_cuti.jpg\"\r\n".utf8))
            body.append(Data("Content-Type: image/jpeg\r\n\r\n".utf8))
            body.append(buktiImageData)
            body.append(Data("\r\n".utf8))
        }
        body.append(Data("--\(boundary)--\r\n".utf8))
        req.httpBody = body

        let (_, msg): (SimpleStatusData, String) = try await perform(req)
        return msg.isEmpty ? "Pengajuan cuti berhasil dikirim." : msg
    }

    func fetchCashbon(token: String) async throws -> CashbonData {
        let url = try makeURL(path: "/cashbon")
        var req = URLRequest(url: url)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, _): (CashbonData, String) = try await perform(req)
        return data
    }

    func createCashbon(token: String, jumlah: Int, cicil: Int, keterangan: String) async throws -> String {
        let url = try makeURL(path: "/cashbon")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload: [String: Any] = [
            "jumlah": jumlah,
            "cicil": cicil,
            "keterangan": keterangan
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)
        let (_, msg): (SimpleStatusData, String) = try await perform(req)
        return msg.isEmpty ? "Pengajuan cashbon berhasil dikirim." : msg
    }

    func fetchAnnouncements(token: String) async throws -> [AnnouncementItem] {
        let url = try makeURL(path: "/announcements")
        var req = URLRequest(url: url)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, _): (AnnouncementsData, String) = try await perform(req)
        return data.items
    }

    func fetchCalendar(token: String, month: Int, year: Int) async throws -> CalendarData {
        let url = try makeURL(
            path: "/calendar",
            queryItems: [
                URLQueryItem(name: "bulan", value: String(month)),
                URLQueryItem(name: "tahun", value: String(year))
            ]
        )
        var req = URLRequest(url: url)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, _): (CalendarData, String) = try await perform(req)
        return data
    }

    func fetchPerformance(token: String, type: String, month: Int, year: Int) async throws -> PerformanceData {
        let url = try makeURL(
            path: "/performance",
            queryItems: [
                URLQueryItem(name: "type", value: type),
                URLQueryItem(name: "bulan", value: String(month)),
                URLQueryItem(name: "tahun", value: String(year))
            ]
        )
        var req = URLRequest(url: url)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, _): (PerformanceData, String) = try await perform(req)
        return data
    }

    // MARK: - Verifikasi Wajah (Staged Rollout & Enrollment)

    func fetchFaceStatus(token: String) async throws -> FaceVerificationInfo {
        let url = try makeURL(path: "/face/status")
        var req = URLRequest(url: url)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, _): (FaceVerificationInfo, String) = try await perform(req)
        return data
    }

    func enrollFace(
        token: String,
        frontData: Data,
        leftData: Data?,
        rightData: Data?
    ) async throws -> (data: FaceVerificationInfo, message: String) {
        let url = try makeURL(path: "/face/enroll")
        let boundary = "Boundary-\(UUID().uuidString)"

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        func appendFile(field: String, filename: String, data: Data) {
            body.append(Data("--\(boundary)\r\n".utf8))
            body.append(Data("Content-Disposition: form-data; name=\"\(field)\"; filename=\"\(filename)\"\r\n".utf8))
            body.append(Data("Content-Type: image/jpeg\r\n\r\n".utf8))
            body.append(data)
            body.append(Data("\r\n".utf8))
        }

        appendFile(field: "photo_front", filename: "face_front.jpg", data: frontData)
        if let leftData {
            appendFile(field: "photo_left", filename: "face_left.jpg", data: leftData)
        }
        if let rightData {
            appendFile(field: "photo_right", filename: "face_right.jpg", data: rightData)
        }
        body.append(Data("--\(boundary)--\r\n".utf8))
        req.httpBody = body

        return try await perform(req)
    }

    func verifyFace(
        token: String,
        imageData: Data,
        livenessPassed: Bool
    ) async throws -> (data: FaceVerifyResult, message: String) {
        let url = try makeURL(path: "/face/verify")
        let boundary = "Boundary-\(UUID().uuidString)"

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 35
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data("Content-Disposition: form-data; name=\"liveness_passed\"\r\n\r\n".utf8))
        body.append(Data("\(livenessPassed ? "1" : "0")\r\n".utf8))

        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data("Content-Disposition: form-data; name=\"photo\"; filename=\"face_verify.jpg\"\r\n".utf8))
        body.append(Data("Content-Type: image/jpeg\r\n\r\n".utf8))
        body.append(imageData)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        req.httpBody = body

        return try await perform(req)
    }
}
