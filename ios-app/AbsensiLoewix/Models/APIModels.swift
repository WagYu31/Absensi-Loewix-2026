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

struct FaceVerificationInfo: Decodable, Equatable {
    let mode: String           // off, trial, strict
    let profileState: String   // unregistered, pending, approved, rejected
    let rejectReason: String?
    let photoFront: String?
    let enrolledAt: String?
    let canPunchNow: Bool
    let mustEnroll: Bool
    let notice: String?

    enum CodingKeys: String, CodingKey {
        case mode, notice
        case profileState = "profile_state"
        case rejectReason = "reject_reason"
        case photoFront = "photo_front"
        case enrolledAt = "enrolled_at"
        case canPunchNow = "can_punch_now"
        case mustEnroll = "must_enroll"
    }

    var isActive: Bool { mode == "trial" || mode == "strict" }
    var isTrial: Bool { mode == "trial" }
    var isStrict: Bool { mode == "strict" }
    var isApproved: Bool { profileState == "approved" }
    var isPending: Bool { profileState == "pending" }
    var isRejected: Bool { profileState == "rejected" }
}

struct FaceVerifyResult: Decodable {
    let matched: Bool
    let mode: String
    let status: String
    let scorePct: Double

    enum CodingKeys: String, CodingKey {
        case matched, mode, status
        case scorePct = "score_pct"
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
    let latestAnnouncement: AnnouncementItem?
    let faceVerification: FaceVerificationInfo?

    enum CodingKeys: String, CodingKey {
        case employee, shift, geofence, today
        case serverTimeWIB = "server_time_wib"
        case serverDateLabel = "server_date_label"
        case attendanceSummary = "attendance_summary"
        case payrollEstimate = "payroll_estimate"
        case latestAnnouncement = "latest_announcement"
        case faceVerification = "face_verification"
    }
}

struct TodayStatusData: Decodable {
    let serverTimeWIB: String
    let shift: ShiftInfo
    let geofence: GeofenceConfig
    let today: TodayAttendance
    let faceVerification: FaceVerificationInfo?

    enum CodingKeys: String, CodingKey {
        case shift, geofence, today
        case serverTimeWIB = "server_time_wib"
        case faceVerification = "face_verification"
    }
}

struct SubmitAttendanceData: Decodable {
    let verif: String
    let distanceMeters: Double?
    let faceScore: Double?
    let faceStatus: String?
    let punch: AttendancePunch

    enum CodingKeys: String, CodingKey {
        case verif, punch
        case distanceMeters = "distance_meters"
        case faceScore = "face_score"
        case faceStatus = "face_status"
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

struct AttendancePenaltySummary: Decodable {
    let isNewRule: Bool
    let menitPerCuti: Int
    let rawTelatMenit: Int
    let carryInMenit: Int
    let totalMenitTerhitung: Int
    let potongCutiTelat: Int
    let carryOutMenit: Int
    let tidakAbsenMasuk: Int
    let tidakAbsenPulang: Int
    let lupaAbsenCount: Int
    let potongCutiLupa: Int?
    let potongCutiBulan: Int
    let ytdCutiTelat: Int
    let ytdCutiLupa: Int
    let ytdPotongCutiAbsensi: Int
    let free300Aktif: Bool?
    let free300Sisa: Int?

    enum CodingKeys: String, CodingKey {
        case isNewRule = "is_new_rule"
        case menitPerCuti = "menit_per_cuti"
        case rawTelatMenit = "raw_telat_menit"
        case carryInMenit = "carry_in_menit"
        case totalMenitTerhitung = "total_menit_terhitung"
        case potongCutiTelat = "potong_cuti_telat"
        case carryOutMenit = "carry_out_menit"
        case tidakAbsenMasuk = "tidak_absen_masuk"
        case tidakAbsenPulang = "tidak_absen_pulang"
        case lupaAbsenCount = "lupa_absen_count"
        case potongCutiLupa = "potong_cuti_lupa"
        case potongCutiBulan = "potong_cuti_bulan"
        case ytdCutiTelat = "ytd_cuti_telat"
        case ytdCutiLupa = "ytd_cuti_lupa"
        case ytdPotongCutiAbsensi = "ytd_potong_cuti_absensi"
        case free300Aktif = "free_300_aktif"
        case free300Sisa = "free_300_sisa"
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
    let skemaDenda: AttendancePenaltySummary?
    let items: [DailyHistoryItem]

    enum CodingKeys: String, CodingKey {
        case bulan, tahun, items
        case periodeLabel = "periode_label"
        case totalHadir = "total_hadir"
        case totalTerlambat = "total_terlambat"
        case totalJamKerja = "total_jam_kerja"
        case totalMenitKerja = "total_menit_kerja"
        case skemaDenda = "skema_denda"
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

// MARK: - Fase 2 Models (Slip Gaji, Cuti, Cashbon, Pengumuman)

struct PayslipLineItem: Decodable, Identifiable {
    var id: String { "\(deskripsi)-\(jumlah)" }
    let deskripsi: String
    let jumlah: Double
    let jumlahFormatted: String

    enum CodingKeys: String, CodingKey {
        case deskripsi, jumlah
        case jumlahFormatted = "jumlah_formatted"
    }
}

struct PayslipLeaveMeta: Decodable {
    let jatah: Int
    let terpakaiYTD: Int
    let terpakaiBulanLalu: Int
    let hariKenaDenda: Int
    let isNewRule: Bool?
    let potongAbsensiBulanLalu: Int?
    let sisaMenitCarry: Int?
    let free300Aktif: Bool?
    let free300Sisa: Int?

    enum CodingKeys: String, CodingKey {
        case jatah
        case terpakaiYTD = "terpakai_ytd"
        case terpakaiBulanLalu = "terpakai_bulan_lalu"
        case hariKenaDenda = "hari_kena_denda"
        case isNewRule = "is_new_rule"
        case potongAbsensiBulanLalu = "potong_absensi_bulan_lalu"
        case sisaMenitCarry = "sisa_menit_carry"
        case free300Aktif = "free_300_aktif"
        case free300Sisa = "free_300_sisa"
    }
}

struct PayslipData: Decodable {
    let bulan: Int
    let tahun: Int
    let periodeLabel: String
    let tanggalBayar: String
    let nama: String
    let nik: String
    let nip: String
    let jabatan: String
    let namaBank: String
    let nomorRekening: String
    let pendapatan: [PayslipLineItem]
    let potongan: [PayslipLineItem]
    let subtotalPendapatan: Double
    let subtotalPendapatanFormatted: String
    let subtotalPotongan: Double
    let subtotalPotonganFormatted: String
    let gajiBersih: Double
    let gajiBersihFormatted: String
    let infoCuti: PayslipLeaveMeta

    enum CodingKeys: String, CodingKey {
        case bulan, tahun, nama, nik, nip, jabatan, pendapatan, potongan
        case periodeLabel = "periode_label"
        case tanggalBayar = "tanggal_bayar"
        case namaBank = "nama_bank"
        case nomorRekening = "nomor_rekening"
        case subtotalPendapatan = "subtotal_pendapatan"
        case subtotalPendapatanFormatted = "subtotal_pendapatan_formatted"
        case subtotalPotongan = "subtotal_potongan"
        case subtotalPotonganFormatted = "subtotal_potongan_formatted"
        case gajiBersih = "gaji_bersih"
        case gajiBersihFormatted = "gaji_bersih_formatted"
        case infoCuti = "info_cuti"
    }
}

struct LeaveStats: Decodable {
    let tahun: Int
    let jatah: Int
    let terpakaiPotong: Int
    let tidakPotong: Int
    let sisa: Int
    let cutiHak: Int
    let cutiKhusus: Int
    let cutiLainnya: Int
    let isNewRule: Bool?
    let potongAbsensi: Int?
    let potongTelat: Int?
    let potongLupa: Int?
    let sisaMenitCarry: Int?
    let free300Aktif: Bool?
    let free300Sisa: Int?
    let batasBulanan: Int?
    let terpakaiBulanan: Int?
    let sisaHakBulan: Int?
    let prorateYTD: Int?

    enum CodingKeys: String, CodingKey {
        case tahun, jatah, sisa
        case terpakaiPotong = "terpakai_potong"
        case tidakPotong = "tidak_potong"
        case cutiHak = "cuti_hak"
        case cutiKhusus = "cuti_khusus"
        case cutiLainnya = "cuti_lainnya"
        case isNewRule = "is_new_rule"
        case potongAbsensi = "potong_absensi"
        case potongTelat = "potong_telat"
        case potongLupa = "potong_lupa"
        case sisaMenitCarry = "sisa_menit_carry"
        case free300Aktif = "free_300_aktif"
        case free300Sisa = "free_300_sisa"
        case batasBulanan = "batas_cuti_bulanan"
        case terpakaiBulanan = "terpakai_cuti_bulanan"
        case sisaHakBulan = "sisa_hak_cuti_bulan"
        case prorateYTD = "ytd_prorate_cuti"
    }
}

struct LeaveItem: Decodable, Identifiable {
    let id: Int
    let tglMulai: String
    let tglSelesai: String
    let tglMulaiID: String
    let tglSelesaiID: String
    let durasiHari: Int
    let jenis: String
    let jenisLabel: String
    let keterangan: String
    let verif: String
    let potongGaji: Bool
    let buktiURL: String?
    let createdAtLabel: String

    enum CodingKeys: String, CodingKey {
        case id, jenis, keterangan, verif
        case tglMulai = "tgl_mulai"
        case tglSelesai = "tgl_selesai"
        case tglMulaiID = "tgl_mulai_id"
        case tglSelesaiID = "tgl_selesai_id"
        case durasiHari = "durasi_hari"
        case jenisLabel = "jenis_label"
        case potongGaji = "potong_gaji"
        case buktiURL = "bukti_url"
        case createdAtLabel = "created_at_label"
    }
}

struct LeavesData: Decodable {
    let stats: LeaveStats
    let items: [LeaveItem]
}

struct CashbonItem: Decodable, Identifiable {
    let id: Int
    let tanggal: String
    let tanggalID: String
    let jumlah: Double
    let jumlahFormatted: String
    let cicil: Int
    let cicilanPerBulanFormatted: String
    let keterangan: String
    let status: String

    enum CodingKeys: String, CodingKey {
        case id, tanggal, jumlah, cicil, keterangan, status
        case tanggalID = "tanggal_id"
        case jumlahFormatted = "jumlah_formatted"
        case cicilanPerBulanFormatted = "cicilan_per_bulan_formatted"
    }
}

struct CashbonData: Decodable {
    let hasActiveRequest: Bool
    let eligibleTenure: Bool
    let maxLimit: Double
    let maxLimitFormatted: String
    let items: [CashbonItem]

    enum CodingKeys: String, CodingKey {
        case items
        case hasActiveRequest = "has_active_request"
        case eligibleTenure = "eligible_tenure"
        case maxLimit = "max_limit"
        case maxLimitFormatted = "max_limit_formatted"
    }
}

struct AnnouncementLink: Decodable, Identifiable {
    var id: String { url }
    let title: String
    let subtitle: String
    let url: String
    let kind: String
}

struct AnnouncementItem: Decodable, Identifiable {
    let id: Int
    let judul: String
    let isiPlain: String
    let snippet: String
    let jenis: String
    let jenisLabel: String
    let createdAt: String
    let createdAtLabel: String
    let gambarURL: String?
    let links: [AnnouncementLink]

    enum CodingKeys: String, CodingKey {
        case id, judul, snippet, jenis, links
        case isiPlain = "isi_plain"
        case jenisLabel = "jenis_label"
        case createdAt = "created_at"
        case createdAtLabel = "created_at_label"
        case gambarURL = "gambar_url"
    }
}

struct AnnouncementsData: Decodable {
    let items: [AnnouncementItem]
}

struct SimpleStatusData: Decodable {
    let status: String
}

// MARK: - Kalender Kerja & Kinerja Models

struct CalendarEvent: Decodable, Identifiable {
    let id: String
    let date: String
    let dateID: String
    let dayName: String
    let dayNumber: Int
    let title: String
    let category: String // libur, acara, ultah
    let label: String

    enum CodingKeys: String, CodingKey {
        case id, date, title, category, label
        case dateID = "date_id"
        case dayName = "day_name"
        case dayNumber = "day_number"
    }
}

struct BirthdayPerson: Decodable, Identifiable {
    var id: String { nip }
    let nip: String
    let nama: String
    let jabatan: String
    let photoURL: String
    let umur: Int

    enum CodingKeys: String, CodingKey {
        case nip, nama, jabatan, umur
        case photoURL = "photo_url"
    }

    var initials: String {
        let parts = nama.split(separator: " ").map(String.init)
        let first = parts.first?.prefix(1) ?? "?"
        let second = parts.count > 1 ? parts[1].prefix(1) : ""
        return "\(first)\(second)".uppercased()
    }
}

struct CalendarData: Decodable {
    let bulan: Int
    let tahun: Int
    let periodeLabel: String
    let todayYMD: String
    let totalLibur: Int
    let totalAcara: Int
    let totalUltah: Int
    let todayBirthdays: [BirthdayPerson]
    let events: [CalendarEvent]

    enum CodingKeys: String, CodingKey {
        case bulan, tahun, events
        case periodeLabel = "periode_label"
        case todayYMD = "today_ymd"
        case totalLibur = "total_libur"
        case totalAcara = "total_acara"
        case totalUltah = "total_ultah"
        case todayBirthdays = "today_birthdays"
    }
}

struct EmployeePerformance: Decodable, Identifiable {
    var id: String { "\(rank)-\(nip)" }
    let rank: Int
    let nip: String
    let nik: String
    let nama: String
    let jabatan: String
    let photoURL: String
    let isMe: Bool
    let hadirCount: Int
    let totalJamKerja: Int
    let totalOvertime: Int
    let totalTelatMenit: Int
    let totalTidakAbsen: Int
    let totalCutiDays: Int
    let performanceScore: Double

    enum CodingKeys: String, CodingKey {
        case rank, nip, nik, nama, jabatan
        case photoURL = "photo_url"
        case isMe = "is_me"
        case hadirCount = "hadir_count"
        case totalJamKerja = "total_jam_kerja"
        case totalOvertime = "total_overtime"
        case totalTelatMenit = "total_telat_menit"
        case totalTidakAbsen = "total_tidak_absen"
        case totalCutiDays = "total_cuti_days"
        case performanceScore = "performance_score"
    }

    var initials: String {
        let parts = nama.split(separator: " ").map(String.init)
        let first = parts.first?.prefix(1) ?? "?"
        let second = parts.count > 1 ? parts[1].prefix(1) : ""
        return "\(first)\(second)".uppercased()
    }

    var firstName: String {
        nama.split(separator: " ").first.map(String.init) ?? nama
    }
}

struct PerformanceData: Decodable {
    let filterType: String
    let bulan: Int
    let tahun: Int
    let periodeLabel: String
    let totalEmployees: Int
    let teamAvgScore: Double
    let myPerformance: EmployeePerformance?
    let topPerformance: [EmployeePerformance]
    let topTelat: [EmployeePerformance]
    let topCuti: [EmployeePerformance]
    let fullLeaderboard: [EmployeePerformance]

    enum CodingKeys: String, CodingKey {
        case bulan, tahun
        case filterType = "filter_type"
        case periodeLabel = "periode_label"
        case totalEmployees = "total_employees"
        case teamAvgScore = "team_avg_score"
        case myPerformance = "my_performance"
        case topPerformance = "top_performance"
        case topTelat = "top_telat"
        case topCuti = "top_cuti"
        case fullLeaderboard = "full_leaderboard"
    }
}
