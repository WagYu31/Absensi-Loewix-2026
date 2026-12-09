import Foundation

struct APIEnvelope<T: Decodable>: Decodable {
    let success: Bool
    let message: String?
    let data: T?
}

struct Employee: Codable, Equatable {
    let nip: String
    let nik: String
    let nama: String
    let jabatan: String
    let shifting: String
    let pinAbsen: String
    let statusKaryawan: String
    let tanggalMasuk: String
    let tempatLahir: String
    let tanggalLahir: String
    let alamat: String
    let nomorHandphone: String
    let nomorTelepon: String
    let email: String
    let photoURL: String
    let namaBank: String
    let nomorRekening: String
    let namaPemilikRekening: String

    enum CodingKeys: String, CodingKey {
        case nip, nik, nama, jabatan, shifting, alamat, email
        case pinAbsen = "pin_absen"
        case statusKaryawan = "status_karyawan"
        case tanggalMasuk = "tanggal_masuk"
        case tempatLahir = "tempat_lahir"
        case tanggalLahir = "tanggal_lahir"
        case nomorHandphone = "nomor_handphone"
        case nomorTelepon = "nomor_telepon"
        case photoURL = "photo_url"
        case namaBank = "nama_bank"
        case nomorRekening = "nomor_rekening"
        case namaPemilikRekening = "nama_pemilik_rekening"
    }

    var initials: String {
        let parts = nama.split(separator: " ").map(String.init)
        let first = parts.first?.prefix(1) ?? "?"
        let second = parts.count > 1 ? parts[1].prefix(1) : ""
        return "\(first)\(second)".uppercased()
    }
}

struct LoginPayload: Decodable {
    let token: String
    let expiresAt: String
    let role: String
    let employee: Employee

    enum CodingKeys: String, CodingKey {
        case token, role, employee
        case expiresAt = "expires_at"
    }
}

struct ShiftInfo: Decodable {
    let code: String
    let name: String
    let schedule: String
    let checkInLimit: String
    let minCheckOutTime: String
    let isPastCheckInLock: Bool
    let isBeforeCheckOut: Bool
    let isBypass: Bool

    enum CodingKeys: String, CodingKey {
        case code, name, schedule
        case checkInLimit = "check_in_limit"
        case minCheckOutTime = "min_check_out_time"
        case isPastCheckInLock = "is_past_check_in_lock"
        case isBeforeCheckOut = "is_before_check_out"
        case isBypass = "is_bypass"
    }
}

struct GeofenceConfig: Decodable {
    let officeLat: Double
    let officeLon: Double
    let radiusMeters: Double

    enum CodingKeys: String, CodingKey {
        case officeLat = "office_lat"
        case officeLon = "office_lon"
        case radiusMeters = "radius_meters"
    }
}

struct AttendancePunch: Decodable, Identifiable {
    var id: String { "\(tipeAbsen)-\(jam)-\(verif)" }
    let tipeAbsen: String
    let jam: String
    let verif: String
    let lokasiAbsen: String
    let lokasiKoordinat: String?
    let photoURL: String?

    enum CodingKeys: String, CodingKey {
        case jam, verif
        case tipeAbsen = "tipe_absen"
        case lokasiAbsen = "lokasi_absen"
        case lokasiKoordinat = "lokasi_koordinat"
        case photoURL = "photo_url"
    }
}

struct TodayAttendance: Decodable {
    let tanggal: String
    let masuk: AttendancePunch?
    let pulang: AttendancePunch?
}

struct AttendanceSummary: Decodable {
    let periode: String
    let totalHariKerja: Int
    let jumlahHadir: Int
    let jumlahIzinSakit: Int
    let totalMenitTerlambat: Int

    enum CodingKeys: String, CodingKey {
        case periode
        case totalHariKerja = "total_hari_kerja"
        case jumlahHadir = "jumlah_hadir"
        case jumlahIzinSakit = "jumlah_izin_sakit"
        case totalMenitTerlambat = "total_menit_terlambat"
    }
}

struct PayrollEstimate: Decodable {
    let periode: String
    let gajiBersih: Double
    let gajiBersihFormatted: String
    let gajiPokok: Double
    let gajiPokokFormatted: String
    let tunjanganJabatan: Double
    let tunjanganMasaKerja: Double
    let tunjanganLainnya: Double
    let totalDenda: Double
    let dendaCuti: Double
    let totalCashbon: Double
    let tanggalBayar: String

    enum CodingKeys: String, CodingKey {
        case periode
        case gajiBersih = "gaji_bersih"
        case gajiBersihFormatted = "gaji_bersih_formatted"
        case gajiPokok = "gaji_pokok"
        case gajiPokokFormatted = "gaji_pokok_formatted"
        case tunjanganJabatan = "tunjangan_jabatan"
        case tunjanganMasaKerja = "tunjangan_masa_kerja"
        case tunjanganLainnya = "tunjangan_lainnya"
        case totalDenda = "total_denda"
        case dendaCuti = "denda_cuti"
        case totalCashbon = "total_cashbon"
        case tanggalBayar = "tanggal_bayar"
    }
}

struct DashboardData: Decodable {
    let serverTimeWIB: String
    let serverDateLabel: String
    let employee: Employee
    let shift: ShiftInfo
    let geofence: GeofenceConfig
    let today: TodayAttendance
    let attendanceSummary: AttendanceSummary
    let payrollEstimate: PayrollEstimate

    enum CodingKeys: String, CodingKey {
        case employee, shift, geofence, today
        case serverTimeWIB = "server_time_wib"
        case serverDateLabel = "server_date_label"
        case attendanceSummary = "attendance_summary"
        case payrollEstimate = "payroll_estimate"
    }
}

struct TodayStatusData: Decodable {
    let serverTimeWIB: String
    let shift: ShiftInfo
    let geofence: GeofenceConfig
    let today: TodayAttendance

    enum CodingKeys: String, CodingKey {
        case shift, geofence, today
        case serverTimeWIB = "server_time_wib"
    }
}

struct SubmitAttendanceData: Decodable {
    let verif: String
    let distanceMeters: Double?
    let punch: AttendancePunch

    enum CodingKeys: String, CodingKey {
        case verif, punch
        case distanceMeters = "distance_meters"
    }
}

struct DailyHistoryItem: Decodable, Identifiable {
    var id: String { tanggal }
    let tanggal: String
    let hari: String
    let tanggalID: String
    let masuk: AttendancePunch?
    let pulang: AttendancePunch?
    let durasiKerja: String

    enum CodingKeys: String, CodingKey {
        case tanggal, hari, masuk, pulang
        case tanggalID = "tanggal_id"
        case durasiKerja = "durasi_kerja"
    }
}

struct MonthlyHistoryData: Decodable {
    let bulan: Int
    let tahun: Int
    let periodeLabel: String
    let totalHadir: Int
    let totalTerlambat: Int
    let totalJamKerja: String
    let totalMenitKerja: Int
    let items: [DailyHistoryItem]

    enum CodingKeys: String, CodingKey {
        case bulan, tahun, items
        case periodeLabel = "periode_label"
        case totalHadir = "total_hadir"
        case totalTerlambat = "total_terlambat"
        case totalJamKerja = "total_jam_kerja"
        case totalMenitKerja = "total_menit_kerja"
    }
}

struct UpdateProfilePayload: Encodable {
    let email: String
    let nomorHandphone: String
    let nomorTelepon: String
    let alamat: String

    enum CodingKeys: String, CodingKey {
        case email, alamat
        case nomorHandphone = "nomor_handphone"
        case nomorTelepon = "nomor_telepon"
    }
}
