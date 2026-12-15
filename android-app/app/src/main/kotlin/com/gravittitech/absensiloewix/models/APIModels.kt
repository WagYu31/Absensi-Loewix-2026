package com.gravittitech.absensiloewix.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

@Serializable
data class APIEnvelope<T>(
    val success: Boolean = false,
    val message: String? = null,
    val data: T? = null
)

@Serializable
data class Employee(
    val nip: String = "",
    val nik: String = "",
    val nama: String = "",
    val jabatan: String = "",
    val shifting: String = "",
    @SerialName("pin_absen") val pinAbsen: String = "",
    @SerialName("status_karyawan") val statusKaryawan: String = "",
    @SerialName("tanggal_masuk") val tanggalMasuk: String = "",
    @SerialName("tempat_lahir") val tempatLahir: String = "",
    @SerialName("tanggal_lahir") val tanggalLahir: String = "",
    val alamat: String = "",
    @SerialName("nomor_handphone") val nomorHandphone: String = "",
    @SerialName("nomor_telepon") val nomorTelepon: String = "",
    val email: String = "",
    @SerialName("photo_url") val photoUrl: String = "",
    @SerialName("nama_bank") val namaBank: String = "",
    @SerialName("nomor_rekening") val nomorRekening: String = "",
    @SerialName("nama_pemilik_rekening") val namaPemilikRekening: String = ""
) {
    val initials: String
        get() {
            val parts = nama.trim().split(Regex("\\s+")).filter { it.isNotEmpty() }
            val first = parts.firstOrNull()?.take(1) ?: "?"
            val second = if (parts.size > 1) parts[1].take(1) else ""
            return "$first$second".uppercase()
        }

    val firstName: String
        get() = nama.trim().split(Regex("\\s+")).firstOrNull()?.takeIf { it.isNotEmpty() } ?: "Karyawan"
}

@Serializable
data class LoginPayload(
    val token: String,
    @SerialName("expires_at") val expiresAt: String = "",
    val role: String = "",
    val employee: Employee
)

@Serializable
data class ShiftInfo(
    val code: String = "",
    val name: String = "",
    val schedule: String = "",
    @SerialName("check_in_limit") val checkInLimit: String = "",
    @SerialName("min_check_out_time") val minCheckOutTime: String = "",
    @SerialName("is_past_check_in_lock") val isPastCheckInLock: Boolean = false,
    @SerialName("is_before_check_out") val isBeforeCheckOut: Boolean = false,
    @SerialName("is_bypass") val isBypass: Boolean = false
)

@Serializable
data class GeofenceConfig(
    @SerialName("office_lat") val officeLat: Double = -6.130189784035325,
    @SerialName("office_lon") val officeLon: Double = 106.75142085117402,
    @SerialName("radius_meters") val radiusMeters: Double = 150.0
)

@Serializable
data class AttendancePunch(
    @SerialName("tipe_absen") val tipeAbsen: String = "",
    val jam: String = "",
    val verif: String = "",
    @SerialName("lokasi_absen") val lokasiAbsen: String = "",
    @SerialName("lokasi_koordinat") val lokasiKoordinat: String? = null,
    @SerialName("photo_url") val photoUrl: String? = null
)

@Serializable
data class TodayAttendance(
    val tanggal: String = "",
    val masuk: AttendancePunch? = null,
    val pulang: AttendancePunch? = null
)

@Serializable
data class AttendanceSummary(
    val periode: String = "",
    @SerialName("total_hari_kerja") val totalHariKerja: Int = 0,
    @SerialName("jumlah_hadir") val jumlahHadir: Int = 0,
    @SerialName("jumlah_izin_sakit") val jumlahIzinSakit: Int = 0,
    @SerialName("total_menit_terlambat") val totalMenitTerlambat: Int = 0
)

@Serializable
data class PayrollEstimate(
    val periode: String = "",
    @SerialName("gaji_bersih") val gajiBersih: Double = 0.0,
    @SerialName("gaji_bersih_formatted") val gajiBersihFormatted: String = "Rp 0",
    @SerialName("gaji_pokok") val gajiPokok: Double = 0.0,
    @SerialName("gaji_pokok_formatted") val gajiPokokFormatted: String = "Rp 0",
    @SerialName("tunjangan_jabatan") val tunjanganJabatan: Double = 0.0,
    @SerialName("tunjangan_masa_kerja") val tunjanganMasaKerja: Double = 0.0,
    @SerialName("tunjangan_lainnya") val tunjanganLainnya: Double = 0.0,
    @SerialName("total_denda") val totalDenda: Double = 0.0,
    @SerialName("denda_cuti") val dendaCuti: Double = 0.0,
    @SerialName("total_cashbon") val totalCashbon: Double = 0.0,
    @SerialName("tanggal_bayar") val tanggalBayar: String = ""
)

@Serializable
data class FaceVerificationInfo(
    val mode: String = "off",
    @SerialName("profile_state") val profileState: String = "unregistered",
    @SerialName("reject_reason") val rejectReason: String? = null,
    @SerialName("photo_front") val photoFront: String? = null,
    @SerialName("enrolled_at") val enrolledAt: String? = null,
    @SerialName("can_punch_now") val canPunchNow: Boolean = true,
    @SerialName("must_enroll") val mustEnroll: Boolean = false,
    val notice: String? = null
) {
    val isActive: Boolean get() = mode == "trial" || mode == "strict"
    val isTrial: Boolean get() = mode == "trial"
    val isStrict: Boolean get() = mode == "strict"
    val isApproved: Boolean get() = profileState == "approved"
    val isPending: Boolean get() = profileState == "pending"
    val isRejected: Boolean get() = profileState == "rejected"
}

@Serializable
data class FaceVerifyResult(
    val matched: Boolean = true,
    val mode: String = "off",
    val status: String = "",
    @SerialName("score_pct") val scorePct: Double = 0.0
)

@Serializable
data class DashboardData(
    @SerialName("server_time_wib") val serverTimeWib: String = "",
    @SerialName("server_date_label") val serverDateLabel: String = "",
    val employee: Employee,
    val shift: ShiftInfo,
    val geofence: GeofenceConfig,
    val today: TodayAttendance,
    @SerialName("attendance_summary") val attendanceSummary: AttendanceSummary,
    @SerialName("payroll_estimate") val payrollEstimate: PayrollEstimate,
    @SerialName("latest_announcement") val latestAnnouncement: AnnouncementItem? = null,
    @SerialName("face_verification") val faceVerification: FaceVerificationInfo? = null
)

@Serializable
data class TodayStatusData(
    @SerialName("server_time_wib") val serverTimeWib: String = "",
    val shift: ShiftInfo,
    val geofence: GeofenceConfig,
    val today: TodayAttendance,
    @SerialName("face_verification") val faceVerification: FaceVerificationInfo? = null
)

@Serializable
data class SubmitAttendanceData(
    val verif: String = "",
    @SerialName("distance_meters") val distanceMeters: Double? = null,
    @SerialName("face_score") val faceScore: Double? = null,
    @SerialName("face_status") val faceStatus: String? = null,
    val punch: AttendancePunch
)

@Serializable
data class DailyHistoryItem(
    val tanggal: String = "",
    val hari: String = "",
    @SerialName("tanggal_id") val tanggalId: String = "",
    val masuk: AttendancePunch? = null,
    val pulang: AttendancePunch? = null,
    @SerialName("durasi_kerja") val durasiKerja: String = ""
)

@Serializable
data class AttendancePenaltySummary(
    @SerialName("is_new_rule") val isNewRule: Boolean = false,
    @SerialName("menit_per_cuti") val menitPerCuti: Int = 480,
    @SerialName("raw_telat_menit") val rawTelatMenit: Int = 0,
    @SerialName("carry_in_menit") val carryInMenit: Int = 0,
    @SerialName("total_menit_terhitung") val totalMenitTerhitung: Int = 0,
    @SerialName("potong_cuti_telat") val potongCutiTelat: Int = 0,
    @SerialName("carry_out_menit") val carryOutMenit: Int = 0,
    @SerialName("tidak_absen_masuk") val tidakAbsenMasuk: Int = 0,
    @SerialName("tidak_absen_pulang") val tidakAbsenPulang: Int = 0,
    @SerialName("lupa_absen_count") val lupaAbsenCount: Int = 0,
    @SerialName("potong_cuti_lupa") val potongCutiLupa: Int? = null,
    @SerialName("potong_cuti_bulan") val potongCutiBulan: Int = 0,
    @SerialName("ytd_cuti_telat") val ytdCutiTelat: Int = 0,
    @SerialName("ytd_cuti_lupa") val ytdCutiLupa: Int = 0,
    @SerialName("ytd_potong_cuti_absensi") val ytdPotongCutiAbsensi: Int = 0,
    @SerialName("free_300_aktif") val free300Aktif: Boolean = false,
    @SerialName("free_300_sisa") val free300Sisa: Int = 0,
    @SerialName("batas_cuti_bulanan") val batasBulanan: Int = 0,
    @SerialName("terpakai_cuti_bulanan") val terpakaiBulanan: Int = 0,
    @SerialName("sisa_hak_cuti_bulan") val sisaHakBulan: Int = 0,
    @SerialName("ytd_prorate_cuti") val prorateYtd: Int = 0
)

@Serializable
data class MonthlyHistoryData(
    val bulan: Int = 0,
    val tahun: Int = 0,
    @SerialName("periode_label") val periodeLabel: String = "",
    @SerialName("total_hadir") val totalHadir: Int = 0,
    @SerialName("total_terlambat") val totalTerlambat: Int = 0,
    @SerialName("total_jam_kerja") val totalJamKerja: String = "0j 0m",
    @SerialName("total_menit_kerja") val totalMenitKerja: Int = 0,
    @SerialName("skema_denda") val skemaDenda: AttendancePenaltySummary? = null,
    val items: List<DailyHistoryItem> = emptyList()
)

@Serializable
data class UpdateProfilePayload(
    val email: String,
    @SerialName("nomor_handphone") val nomorHandphone: String,
    @SerialName("nomor_telepon") val nomorTelepon: String,
    val alamat: String
)

@Serializable
data class PayslipLineItem(
    val deskripsi: String = "",
    val jumlah: Double = 0.0,
    @SerialName("jumlah_formatted") val jumlahFormatted: String = "Rp 0"
)

@Serializable
data class PayslipLeaveMeta(
    val jatah: Int = 0,
    @SerialName("terpakai_ytd") val terpakaiYtd: Int = 0,
    @SerialName("terpakai_bulan_lalu") val terpakaiBulanLalu: Int = 0,
    @SerialName("hari_kena_denda") val hariKenaDenda: Int = 0,
    @SerialName("is_new_rule") val isNewRule: Boolean = false,
    @SerialName("potong_absensi_bulan_lalu") val potongAbsensiBulanLalu: Int = 0,
    @SerialName("sisa_menit_carry") val sisaMenitCarry: Int = 0,
    @SerialName("free_300_aktif") val free300Aktif: Boolean = false,
    @SerialName("free_300_sisa") val free300Sisa: Int = 0,
    @SerialName("batas_cuti_bulanan") val batasBulanan: Int = 0,
    @SerialName("terpakai_cuti_bulanan") val terpakaiBulanan: Int = 0,
    @SerialName("sisa_hak_cuti_bulan") val sisaHakBulan: Int = 0,
    @SerialName("ytd_prorate_cuti") val prorateYtd: Int = 0
)

@Serializable
data class PayslipData(
    val bulan: Int = 0,
    val tahun: Int = 0,
    @SerialName("periode_label") val periodeLabel: String = "",
    @SerialName("tanggal_bayar") val tanggalBayar: String = "",
    val nama: String = "",
    val nik: String = "",
    val nip: String = "",
    val jabatan: String = "",
    @SerialName("nama_bank") val namaBank: String = "",
    @SerialName("nomor_rekening") val nomorRekening: String = "",
    val pendapatan: List<PayslipLineItem> = emptyList(),
    val potongan: List<PayslipLineItem> = emptyList(),
    @SerialName("subtotal_pendapatan") val subtotalPendapatan: Double = 0.0,
    @SerialName("subtotal_pendapatan_formatted") val subtotalPendapatanFormatted: String = "Rp 0",
    @SerialName("subtotal_potongan") val subtotalPotongan: Double = 0.0,
    @SerialName("subtotal_potongan_formatted") val subtotalPotonganFormatted: String = "Rp 0",
    @SerialName("gaji_bersih") val gajiBersih: Double = 0.0,
    @SerialName("gaji_bersih_formatted") val gajiBersihFormatted: String = "Rp 0",
    @SerialName("info_cuti") val infoCuti: PayslipLeaveMeta = PayslipLeaveMeta()
)

@Serializable
data class LeaveStats(
    val tahun: Int = 0,
    val jatah: Int = 0,
    @SerialName("terpakai_potong") val terpakaiPotong: Int = 0,
    @SerialName("tidak_potong") val tidakPotong: Int = 0,
    val sisa: Int = 0,
    @SerialName("cuti_hak") val cutiHak: Int = 0,
    @SerialName("cuti_khusus") val cutiKhusus: Int = 0,
    @SerialName("cuti_lainnya") val cutiLainnya: Int = 0,
    @SerialName("is_new_rule") val isNewRule: Boolean = false,
    @SerialName("potong_absensi") val potongAbsensi: Int = 0,
    @SerialName("potong_telat") val potongTelat: Int = 0,
    @SerialName("potong_lupa") val potongLupa: Int = 0,
    @SerialName("sisa_menit_carry") val sisaMenitCarry: Int = 0,
    @SerialName("free_300_aktif") val free300Aktif: Boolean = false,
    @SerialName("free_300_sisa") val free300Sisa: Int = 0,
    @SerialName("batas_cuti_bulanan") val batasBulanan: Int = 0,
    @SerialName("terpakai_cuti_bulanan") val terpakaiBulanan: Int = 0,
    @SerialName("sisa_hak_cuti_bulan") val sisaHakBulan: Int = 0,
    @SerialName("ytd_prorate_cuti") val prorateYtd: Int = 0
)

@Serializable
data class LeaveItem(
    val id: Int = 0,
    @SerialName("tgl_mulai") val tglMulai: String = "",
    @SerialName("tgl_selesai") val tglSelesai: String = "",
    @SerialName("tgl_mulai_id") val tglMulaiId: String = "",
    @SerialName("tgl_selesai_id") val tglSelesaiId: String = "",
    @SerialName("durasi_hari") val durasiHari: Int = 0,
    val jenis: String = "",
    @SerialName("jenis_label") val jenisLabel: String = "",
    val keterangan: String = "",
    val verif: String = "",
    @SerialName("potong_gaji") val potongGaji: Boolean = false,
    @SerialName("bukti_url") val buktiUrl: String? = null,
    @SerialName("created_at_label") val createdAtLabel: String = ""
)

@Serializable
data class LeavesData(
    val stats: LeaveStats = LeaveStats(),
    val items: List<LeaveItem> = emptyList()
)

@Serializable
data class CashbonItem(
    val id: Int = 0,
    val tanggal: String = "",
    @SerialName("tanggal_id") val tanggalId: String = "",
    val jumlah: Double = 0.0,
    @SerialName("jumlah_formatted") val jumlahFormatted: String = "Rp 0",
    val cicil: Int = 1,
    @SerialName("cicilan_per_bulan_formatted") val cicilanPerBulanFormatted: String = "Rp 0",
    val keterangan: String = "",
    val status: String = ""
)

@Serializable
data class CashbonData(
    @SerialName("has_active_request") val hasActiveRequest: Boolean = false,
    @SerialName("eligible_tenure") val eligibleTenure: Boolean = false,
    @SerialName("max_limit") val maxLimit: Double = 0.0,
    @SerialName("max_limit_formatted") val maxLimitFormatted: String = "Rp 0",
    val items: List<CashbonItem> = emptyList()
)

@Serializable
data class AnnouncementLink(
    val title: String = "",
    val subtitle: String = "",
    val url: String = "",
    val kind: String = ""
)

@Serializable
data class AnnouncementItem(
    val id: Int = 0,
    val judul: String = "",
    @SerialName("isi_plain") val isiPlain: String = "",
    val snippet: String = "",
    val jenis: String = "",
    @SerialName("jenis_label") val jenisLabel: String = "",
    @SerialName("created_at") val createdAt: String = "",
    @SerialName("created_at_label") val createdAtLabel: String = "",
    @SerialName("gambar_url") val gambarUrl: String? = null,
    val links: List<AnnouncementLink> = emptyList()
)

@Serializable
data class AnnouncementsData(
    val items: List<AnnouncementItem> = emptyList()
)

@Serializable
data class SimpleStatusData(
    val status: String = ""
)

@Serializable
data class CalendarEvent(
    val id: String = "",
    val date: String = "",
    @SerialName("date_id") val dateId: String = "",
    @SerialName("day_name") val dayName: String = "",
    @SerialName("day_number") val dayNumber: Int = 0,
    val title: String = "",
    val category: String = "",
    val label: String = ""
)

@Serializable
data class BirthdayPerson(
    val nip: String = "",
    val nama: String = "",
    val jabatan: String = "",
    @SerialName("photo_url") val photoUrl: String = "",
    val umur: Int = 0
) {
    val initials: String
        get() {
            val parts = nama.trim().split(Regex("\\s+")).filter { it.isNotEmpty() }
            val first = parts.firstOrNull()?.take(1) ?: "?"
            val second = if (parts.size > 1) parts[1].take(1) else ""
            return "$first$second".uppercase()
        }
}

@Serializable
data class CalendarData(
    val bulan: Int = 0,
    val tahun: Int = 0,
    @SerialName("periode_label") val periodeLabel: String = "",
    @SerialName("today_ymd") val todayYmd: String = "",
    @SerialName("total_libur") val totalLibur: Int = 0,
    @SerialName("total_acara") val totalAcara: Int = 0,
    @SerialName("total_ultah") val totalUltah: Int = 0,
    @SerialName("today_birthdays") val todayBirthdays: List<BirthdayPerson> = emptyList(),
    val events: List<CalendarEvent> = emptyList()
)

@Serializable
data class EmployeePerformance(
    val rank: Int = 0,
    val nip: String = "",
    val nik: String = "",
    val nama: String = "",
    val jabatan: String = "",
    @SerialName("photo_url") val photoUrl: String = "",
    @SerialName("is_me") val isMe: Boolean = false,
    @SerialName("hadir_count") val hadirCount: Int = 0,
    @SerialName("total_jam_kerja") val totalJamKerja: Int = 0,
    @SerialName("total_overtime") val totalOvertime: Int = 0,
    @SerialName("total_telat_menit") val totalTelatMenit: Int = 0,
    @SerialName("total_tidak_absen") val totalTidakAbsen: Int = 0,
    @SerialName("total_cuti_days") val totalCutiDays: Int = 0,
    @SerialName("performance_score") val performanceScore: Double = 0.0
) {
    val initials: String
        get() {
            val parts = nama.trim().split(Regex("\\s+")).filter { it.isNotEmpty() }
            val first = parts.firstOrNull()?.take(1) ?: "?"
            val second = if (parts.size > 1) parts[1].take(1) else ""
            return "$first$second".uppercase()
        }
}

@Serializable
data class PerformanceData(
    @SerialName("filter_type") val filterType: String = "monthly",
    val bulan: Int = 0,
    val tahun: Int = 0,
    @SerialName("periode_label") val periodeLabel: String = "",
    @SerialName("total_employees") val totalEmployees: Int = 0,
    @SerialName("team_avg_score") val teamAvgScore: Double = 0.0,
    @SerialName("my_performance") val myPerformance: EmployeePerformance? = null,
    @SerialName("top_performance") val topPerformance: List<EmployeePerformance> = emptyList(),
    @SerialName("top_telat") val topTelat: List<EmployeePerformance> = emptyList(),
    @SerialName("top_cuti") val topCuti: List<EmployeePerformance> = emptyList(),
    @SerialName("full_leaderboard") val fullLeaderboard: List<EmployeePerformance> = emptyList()
)

@Serializable
data class AndroidUpdateInfo(
    val success: Boolean = false,
    @SerialName("version_code") val versionCode: Int = 1,
    @SerialName("version_name") val versionName: String = "1.0.0",
    @SerialName("min_required_code") val minRequiredCode: Int = 1,
    @SerialName("apk_file") val apkFile: String = "",
    @SerialName("apk_url") val apkUrl: String = "",
    @SerialName("landing_url") val landingUrl: String = "",
    @SerialName("file_available") val fileAvailable: Boolean = false,
    val changelog: String = "",
    @SerialName("released_at") val releasedAt: String = ""
)
