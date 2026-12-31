package repository

import (
	"context"
	"database/sql"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"sync"
	"time"

	"absensi-api/internal/domain"
)

var ErrNotFound = errors.New("data tidak ditemukan")

type MySQLRepo struct {
	db                   *sql.DB
	fieldDB              *sql.DB
	fieldSnapMu          sync.RWMutex
	fieldSnap            *FieldAccountSnapshot
	fieldBlockActiveFrom string
	fieldBlockLoc        *time.Location
	publicBaseURL        string
	uploadAttendanceDir  string
	uploadRootDir        string
}

func NewMySQLRepo(db *sql.DB, publicBaseURL, uploadAttendanceDir, uploadRootDir string) *MySQLRepo {
	return &MySQLRepo{
		db:                   db,
		fieldBlockActiveFrom: DefaultFieldBlockActiveFrom,
		publicBaseURL:        strings.TrimRight(publicBaseURL, "/"),
		uploadAttendanceDir:  uploadAttendanceDir,
		uploadRootDir:        uploadRootDir,
	}
}

func (r *MySQLRepo) Ping(ctx context.Context) error {
	return r.db.PingContext(ctx)
}

type UserAccount struct {
	NIP          string
	Role         string
	PasswordHash string
}

type Employee struct {
	NIP                 string  `json:"nip"`
	NIK                 string  `json:"nik"`
	Nama                string  `json:"nama"`
	Jabatan             string  `json:"jabatan"`
	Shifting            string  `json:"shifting"`
	PinAbsen            string  `json:"pin_absen"`
	StatusKaryawan      string  `json:"status_karyawan"`
	TanggalMasuk        string  `json:"tanggal_masuk"`
	TempatLahir         string  `json:"tempat_lahir"`
	TanggalLahir        string  `json:"tanggal_lahir"`
	Alamat              string  `json:"alamat"`
	NomorHandphone      string  `json:"nomor_handphone"`
	NomorTelepon        string  `json:"nomor_telepon"`
	Email               string  `json:"email"`
	PasPhoto            string  `json:"-"`
	PhotoURL            string  `json:"photo_url"`
	NamaBank            string  `json:"nama_bank"`
	NomorRekening       string  `json:"nomor_rekening"`
	NamaPemilikRekening string  `json:"nama_pemilik_rekening"`
	GajiPokok           float64 `json:"-"`
	Gaji1               float64 `json:"-"`
	JenisGaji           string  `json:"-"`
	Tunjangan           float64 `json:"-"`
}

func (r *MySQLRepo) FindUserByUsername(ctx context.Context, username string) (*UserAccount, error) {
	var u UserAccount
	err := r.db.QueryRowContext(
		ctx,
		`SELECT COALESCE(nip, ''), COALESCE(role, ''), COALESCE(password, '') FROM users WHERE username = ? LIMIT 1`,
		username,
	).Scan(&u.NIP, &u.Role, &u.PasswordHash)
	if errors.Is(err, sql.ErrNoRows) {
		return nil, ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	return &u, nil
}

func (r *MySQLRepo) FindEmployeeByNIP(ctx context.Context, nip string) (*Employee, error) {
	var e Employee
	err := r.db.QueryRowContext(
		ctx,
		`SELECT
			COALESCE(nip, ''),
			COALESCE(nik, ''),
			COALESCE(nama, ''),
			COALESCE(jabatan, ''),
			COALESCE(shifting, ''),
			COALESCE(pin_absen, ''),
			COALESCE(status_karyawan, ''),
			COALESCE(CAST(tanggal_masuk AS CHAR), ''),
			COALESCE(tempat_lahir, ''),
			COALESCE(CAST(tanggal_lahir AS CHAR), ''),
			COALESCE(alamat, ''),
			COALESCE(nomor_handphone, ''),
			COALESCE(nomor_telepon, ''),
			COALESCE(email, ''),
			COALESCE(pas_photo, ''),
			COALESCE(nama_bank, ''),
			COALESCE(nomor_rekening, ''),
			COALESCE(nama_pemilik_rekening, ''),
			COALESCE(gaji_pokok, 0),
			COALESCE(gaji_1, 0),
			COALESCE(jenis_gaji, ''),
			COALESCE(tunjangan, 0)
		FROM karyawan
		WHERE nip = ?
		LIMIT 1`,
		nip,
	).Scan(
		&e.NIP, &e.NIK, &e.Nama, &e.Jabatan, &e.Shifting, &e.PinAbsen,
		&e.StatusKaryawan, &e.TanggalMasuk, &e.TempatLahir, &e.TanggalLahir,
		&e.Alamat, &e.NomorHandphone, &e.NomorTelepon, &e.Email, &e.PasPhoto,
		&e.NamaBank, &e.NomorRekening, &e.NamaPemilikRekening,
		&e.GajiPokok, &e.Gaji1, &e.JenisGaji, &e.Tunjangan,
	)
	if errors.Is(err, sql.ErrNoRows) {
		return nil, ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	if e.PasPhoto != "" {
		e.PhotoURL = r.publicBaseURL + "/uploads/" + e.PasPhoto
	}
	return &e, nil
}

type UpdateProfileInput struct {
	Email          string `json:"email"`
	NomorHandphone string `json:"nomor_handphone"`
	NomorTelepon   string `json:"nomor_telepon"`
	Alamat         string `json:"alamat"`
}

func (r *MySQLRepo) UpdateEmployeeProfile(ctx context.Context, nip string, in UpdateProfileInput) error {
	res, err := r.db.ExecContext(
		ctx,
		`UPDATE karyawan SET email = ?, nomor_handphone = ?, nomor_telepon = ?, alamat = ? WHERE nip = ?`,
		strings.TrimSpace(in.Email),
		strings.TrimSpace(in.NomorHandphone),
		strings.TrimSpace(in.NomorTelepon),
		strings.TrimSpace(in.Alamat),
		nip,
	)
	if err != nil {
		return err
	}
	affected, _ := res.RowsAffected()
	if affected == 0 {
		// Pastikan row memang ada (MySQL mengembalikan 0 jika nilai tidak berubah).
		var exists int
		if err := r.db.QueryRowContext(ctx, `SELECT 1 FROM karyawan WHERE nip = ? LIMIT 1`, nip).Scan(&exists); errors.Is(err, sql.ErrNoRows) {
			return ErrNotFound
		}
	}
	return nil
}

func (r *MySQLRepo) GetEffectiveShift(ctx context.Context, emp *Employee, dateYMD string) string {
	shift := emp.Shifting
	var reqShift string
	err := r.db.QueryRowContext(
		ctx,
		`SELECT COALESCE(shifting, '') FROM shift_req
		 WHERE (nip = ? OR nip = ? OR nip = ?)
		   AND ? BETWEEN tgl_mulai AND tgl_selesai
		 LIMIT 1`,
		emp.NIP, emp.PinAbsen, emp.NIK, dateYMD,
	).Scan(&reqShift)
	if err == nil && reqShift != "" {
		return reqShift
	}
	return shift
}

type AttendancePunch struct {
	TipeAbsen       string `json:"tipe_absen"`
	Jam             string `json:"jam"`
	Verif           string `json:"verif"`
	LokasiAbsen     string `json:"lokasi_absen"`
	LokasiKoordinat string `json:"lokasi_koordinat,omitempty"`
	PhotoURL        string `json:"photo_url,omitempty"`
}

type TodayAttendance struct {
	Tanggal string           `json:"tanggal"`
	Masuk   *AttendancePunch `json:"masuk"`
	Pulang  *AttendancePunch `json:"pulang"`
}

func (r *MySQLRepo) buildAttendancePhotoURL(filename string) string {
	filename = strings.TrimSpace(filename)
	if filename == "" {
		return ""
	}
	if r.uploadAttendanceDir != "" {
		if _, err := os.Stat(filepath.Join(r.uploadAttendanceDir, filename)); err == nil {
			return r.publicBaseURL + "/uploads/attendance/" + filename
		}
	}
	if r.uploadRootDir != "" {
		if _, err := os.Stat(filepath.Join(r.uploadRootDir, filename)); err == nil {
			return r.publicBaseURL + "/uploads/" + filename
		}
	}
	return r.publicBaseURL + "/uploads/attendance/" + filename
}

func (r *MySQLRepo) GetTodayAttendance(ctx context.Context, emp *Employee, todayYMD string) (*TodayAttendance, error) {
	result := &TodayAttendance{Tanggal: todayYMD}

	rows, err := r.db.QueryContext(
		ctx,
		`SELECT
			LOWER(COALESCE(tipe_absen, '')),
			COALESCE(TIME_FORMAT(tgl_absen, '%H:%i:%s'), ''),
			COALESCE(verif, 'Pending'),
			COALESCE(image, ''),
			COALESCE(lokasi_absen, ''),
			COALESCE(lokasi_koordinat, '')
		FROM absen_manual
		WHERE (nip = ? OR nip = ? OR nip = ? OR pin = ? OR pin = ?)
		  AND DATE(tgl_absen) = ?
		ORDER BY tgl_absen ASC`,
		emp.NIP, emp.NIK, emp.PinAbsen, emp.PinAbsen, emp.NIK, todayYMD,
	)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	for rows.Next() {
		var tipe, jam, verif, img, lokasi, koord string
		if err := rows.Scan(&tipe, &jam, &verif, &img, &lokasi, &koord); err != nil {
			return nil, err
		}
		if lokasi == "" {
			lokasi = "Di Kantor"
		}
		punch := &AttendancePunch{
			TipeAbsen:       tipe,
			Jam:             jam,
			Verif:           verif,
			LokasiAbsen:     lokasi,
			LokasiKoordinat: koord,
			PhotoURL:        r.buildAttendancePhotoURL(img),
		}
		if tipe == "masuk" {
			result.Masuk = punch
		} else if tipe == "pulang" {
			result.Pulang = punch
		}
	}

	// Fallback dari tabel absen (mesin/sistem) jika absen masuk belum ada di absen_manual.
	// Hanya berlaku untuk scan pagi (< 12:00) agar scan Absen Pulang sore tanpa Absen Masuk tidak salah terbaca sebagai Masuk.
	if result.Masuk == nil {
		var jamStr sql.NullString
		err := r.db.QueryRowContext(
			ctx,
			`SELECT TIME_FORMAT(MIN(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')), '%H:%i:%s')
			 FROM absen
			 WHERE (nip = ? OR nip = ? OR nip = ? OR pin = ?)
			   AND (DATE(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) = ? OR tanggal = ?)`,
			emp.NIP, emp.NIK, emp.PinAbsen, emp.PinAbsen, todayYMD, todayYMD,
		).Scan(&jamStr)
		if err == nil && jamStr.Valid && isValidMachineCheckInFallback(jamStr.String, result.Pulang) {
			result.Masuk = &AttendancePunch{
				TipeAbsen:   "masuk",
				Jam:         jamStr.String,
				Verif:       "Yes",
				LokasiAbsen: "Presensi Mesin / Sistem",
			}
		}
	}

	return result, nil
}

func isValidMachineCheckInFallback(jam string, pulang *AttendancePunch) bool {
	jam = strings.TrimSpace(jam)
	if jam == "" || jam >= "12:00:00" {
		return false
	}
	if pulang != nil && pulang.Jam == jam {
		return false
	}
	return true
}

type InsertAttendanceParams struct {
	Now             time.Time
	TipeAbsen       string
	ImageFilename   string
	Pin             string
	NIP             string
	NIK             string
	Nama            string
	LokasiAbsen     string
	LokasiKoordinat string
	IPAddress       string
	DeviceName      string
	VerifStatus     string
	FaceScore       *float64
	FaceCosine      *float64
	FaceStatus      string
	LivenessPassed  *bool
}

func truncateRunes(s string, maxRunes int) string {
	s = strings.TrimSpace(s)
	if maxRunes <= 0 {
		return ""
	}
	runes := []rune(s)
	if len(runes) <= maxRunes {
		return s
	}
	return string(runes[:maxRunes])
}

func (r *MySQLRepo) InsertAttendance(ctx context.Context, p InsertAttendanceParams) error {
	tx, err := r.db.BeginTx(ctx, nil)
	if err != nil {
		return err
	}
	defer tx.Rollback()

	tglAbsenStr := p.Now.Format("2006-01-02 15:04:05")
	var faceScoreVal, faceCosVal, faceStatusVal, livenessVal any
	if p.FaceScore != nil {
		faceScoreVal = *p.FaceScore
	}
	if p.FaceCosine != nil {
		faceCosVal = *p.FaceCosine
	}
	if fs := truncateRunes(p.FaceStatus, 32); fs != "" {
		faceStatusVal = fs
	}
	if p.LivenessPassed != nil {
		if *p.LivenessPassed {
			livenessVal = 1
		} else {
			livenessVal = 0
		}
	}

	_, err = tx.ExecContext(
		ctx,
		`INSERT INTO absen_manual (
			tgl_absen, tipe_absen, image, pin, nip, nama, lokasi_absen, lokasi_koordinat, ip, device_name, verif,
			face_score, face_cosine, face_status, liveness_passed
		) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
		tglAbsenStr,
		truncateRunes(p.TipeAbsen, 50),
		truncateRunes(p.ImageFilename, 255),
		truncateRunes(p.Pin, 50),
		truncateRunes(p.NIP, 50),
		truncateRunes(p.Nama, 255),
		truncateRunes(p.LokasiAbsen, 500),
		truncateRunes(p.LokasiKoordinat, 255),
		truncateRunes(p.IPAddress, 64),
		truncateRunes(p.DeviceName, 255),
		truncateRunes(p.VerifStatus, 35),
		faceScoreVal,
		faceCosVal,
		faceStatusVal,
		livenessVal,
	)
	if err != nil {
		return fmt.Errorf("insert absen_manual: %w", err)
	}

	// Sinkron otomatis ke tabel absen bila terverifikasi (sama persis dengan process_attendance.php)
	if p.VerifStatus == "Yes" {
		tglScan := p.Now.Format("02-01-2006 15:04:05")
		tanggal := p.Now.Format("2006-01-02")
		jam := p.Now.Format("15:04:05")
		_, err = tx.ExecContext(
			ctx,
			`INSERT INTO absen (tgl_scan, tanggal, jam, pin, nip, nama) VALUES (?, ?, ?, ?, ?, ?)`,
			tglScan, tanggal, jam,
			truncateRunes(p.Pin, 50),
			truncateRunes(p.NIK, 50),
			truncateRunes(p.Nama, 100),
		)
		if err != nil {
			return fmt.Errorf("insert absen: %w", err)
		}
	}

	return tx.Commit()
}

type DailyHistoryItem struct {
	Tanggal     string           `json:"tanggal"`
	Hari        string           `json:"hari"`
	TanggalID   string           `json:"tanggal_id"`
	Masuk       *AttendancePunch `json:"masuk"`
	Pulang      *AttendancePunch `json:"pulang"`
	DurasiKerja string           `json:"durasi_kerja"`
}

type MonthlyHistoryResponse struct {
	Bulan           int                       `json:"bulan"`
	Tahun           int                       `json:"tahun"`
	PeriodeLabel    string                    `json:"periode_label"`
	TotalHadir      int                       `json:"total_hadir"`
	TotalTerlambat  int                       `json:"total_terlambat"`
	TotalJamKerja   string                    `json:"total_jam_kerja"`
	TotalMenitKerja int                       `json:"total_menit_kerja"`
	SkemaDenda      *AttendancePenaltySummary `json:"skema_denda,omitempty"`
	Items           []DailyHistoryItem        `json:"items"`
}

type historyRawRec struct {
	punch  *AttendancePunch
	hasImg bool
}

type historyDayGroup struct {
	masuk  *historyRawRec
	pulang *historyRawRec
}

func mergeHistoryDayRecord(grp *historyDayGroup, rec *historyRawRec) {
	switch rec.punch.TipeAbsen {
	case "masuk":
		if grp.masuk == nil {
			grp.masuk = rec
		} else if rec.hasImg && !grp.masuk.hasImg {
			grp.masuk = rec
		} else if rec.hasImg == grp.masuk.hasImg && rec.punch.Jam < grp.masuk.punch.Jam {
			grp.masuk = rec
		}
	case "pulang":
		if grp.pulang == nil {
			grp.pulang = rec
		} else if rec.hasImg && !grp.pulang.hasImg {
			grp.pulang = rec
		} else if rec.hasImg == grp.pulang.hasImg && rec.punch.Jam > grp.pulang.punch.Jam {
			grp.pulang = rec
		}
	case "mesin":
		if (grp.masuk != nil && grp.masuk.punch.Jam == rec.punch.Jam) ||
			(grp.pulang != nil && grp.pulang.punch.Jam == rec.punch.Jam) {
			return
		}
		if rec.punch.Jam < "12:00:00" {
			rec.punch.TipeAbsen = "masuk"
			if grp.masuk == nil || (!grp.masuk.hasImg && rec.punch.Jam < grp.masuk.punch.Jam) {
				grp.masuk = rec
			}
		} else {
			rec.punch.TipeAbsen = "pulang"
			if grp.pulang == nil || (!grp.pulang.hasImg && rec.punch.Jam > grp.pulang.punch.Jam) {
				grp.pulang = rec
			}
		}
	default:
		if grp.masuk == nil && rec.punch.Jam < "12:00:00" {
			grp.masuk = rec
		} else if grp.pulang == nil || !grp.pulang.hasImg {
			grp.pulang = rec
		}
	}
}

func (r *MySQLRepo) GetMonthlyAttendanceHistory(ctx context.Context, emp *Employee, year, month int, loc *time.Location) (*MonthlyHistoryResponse, error) {
	nik := emp.NIK
	if nik == "" {
		nik = emp.NIP
	}
	pin := emp.PinAbsen
	if pin == "" {
		pin = emp.NIP
	}

	cycleStart, cycleEnd := domain.PayrollCycleWindow(year, month, loc)
	startDT := cycleStart.Format("2006-01-02") + " 00:00:00"
	endDT := cycleEnd.Format("2006-01-02") + " 23:59:59"

	query := `
		SELECT
			LOWER(COALESCE(tipe_absen, '')) AS tipe_absen,
			DATE_FORMAT(tgl_absen, '%Y-%m-%d') AS tgl_date,
			TIME_FORMAT(tgl_absen, '%H:%i:%s') AS jam,
			COALESCE(verif, 'Pending') AS verif,
			COALESCE(image, '') AS image,
			COALESCE(lokasi_absen, '') AS lokasi_absen,
			COALESCE(lokasi_koordinat, '') AS lokasi_koordinat,
			tgl_absen AS full_datetime
		FROM absen_manual
		WHERE (nip = ? OR nip = ? OR nip = ? OR pin = ? OR pin = ?)
		  AND tgl_absen BETWEEN ? AND ?

		UNION ALL

		SELECT
			'mesin' AS tipe_absen,
			DATE_FORMAT(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s'), '%Y-%m-%d') AS tgl_date,
			TIME_FORMAT(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s'), '%H:%i:%s') AS jam,
			'Yes' AS verif,
			'' AS image,
			'Presensi Mesin / Sistem' AS lokasi_absen,
			'' AS lokasi_koordinat,
			STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s') AS full_datetime
		FROM absen
		WHERE (nip = ? OR nip = ? OR pin = ? OR pin = ?)
		  AND STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s') BETWEEN ? AND ?

		ORDER BY full_datetime ASC
	`

	rows, err := r.db.QueryContext(
		ctx, query,
		emp.NIP, nik, pin, pin, nik, startDT, endDT,
		nik, emp.NIP, pin, nik, startDT, endDT,
	)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	grouped := make(map[string]*historyDayGroup)

	for rows.Next() {
		var tipe, tglDate, jam, verif, img, lokasi, koord sql.NullString
		var fullDT sql.NullTime
		if err := rows.Scan(&tipe, &tglDate, &jam, &verif, &img, &lokasi, &koord, &fullDT); err != nil {
			return nil, err
		}
		if !tglDate.Valid || tglDate.String == "" {
			continue
		}
		dKey := tglDate.String
		grp, ok := grouped[dKey]
		if !ok {
			grp = &historyDayGroup{}
			grouped[dKey] = grp
		}

		locStr := strings.TrimSpace(lokasi.String)
		if locStr == "" {
			locStr = "Di Kantor"
		}
		rec := &historyRawRec{
			hasImg: strings.TrimSpace(img.String) != "",
			punch: &AttendancePunch{
				TipeAbsen:       tipe.String,
				Jam:             jam.String,
				Verif:           verif.String,
				LokasiAbsen:     locStr,
				LokasiKoordinat: koord.String,
				PhotoURL:        r.buildAttendancePhotoURL(img.String),
			},
		}

		mergeHistoryDayRecord(grp, rec)
	}

	dates := make([]string, 0, len(grouped))
	for k := range grouped {
		dates = append(dates, k)
	}
	sort.Sort(sort.Reverse(sort.StringSlice(dates)))

	items := make([]DailyHistoryItem, 0, len(dates))
	totalTerlambat := 0
	totalSeconds := 0

	for _, dKey := range dates {
		grp := grouped[dKey]
		dt, _ := time.ParseInLocation("2006-01-02", dKey, loc)

		item := DailyHistoryItem{
			Tanggal:     dKey,
			Hari:        domain.IndonesianDays[dt.Weekday()],
			TanggalID:   domain.FormatDateID(dt),
			DurasiKerja: "-",
		}
		if grp.masuk != nil {
			item.Masuk = grp.masuk.punch
			if grp.masuk.punch.Jam > "09:05:00" {
				totalTerlambat++
			}
		}
		if grp.pulang != nil {
			item.Pulang = grp.pulang.punch
		}
		if grp.masuk != nil && grp.pulang != nil {
			tm, err1 := time.ParseInLocation("2006-01-02 15:04:05", dKey+" "+grp.masuk.punch.Jam, loc)
			tp, err2 := time.ParseInLocation("2006-01-02 15:04:05", dKey+" "+grp.pulang.punch.Jam, loc)
			if err1 == nil && err2 == nil && tp.After(tm) {
				sec := int(tp.Sub(tm).Seconds())
				totalSeconds += sec
				item.DurasiKerja = fmt.Sprintf("%dj %dm", sec/3600, (sec%3600)/60)
			}
		}
		items = append(items, item)
	}

	totalJam := totalSeconds / 3600
	totalMenit := (totalSeconds % 3600) / 60

	skemaDenda, _ := r.ComputeAttendancePenaltySummary(ctx, emp, year, month, time.Now().In(loc))

	return &MonthlyHistoryResponse{
		Bulan:           month,
		Tahun:           year,
		PeriodeLabel:    fmt.Sprintf("%s %d", domain.IndonesianMonths[month], year),
		TotalHadir:      len(items),
		TotalTerlambat:  totalTerlambat,
		TotalJamKerja:   fmt.Sprintf("%dj %dm", totalJam, totalMenit),
		TotalMenitKerja: totalSeconds / 60,
		SkemaDenda:      skemaDenda,
		Items:           items,
	}, nil
}

type AttendanceSummary struct {
	Periode             string `json:"periode"`
	TotalHariKerja      int    `json:"total_hari_kerja"`
	JumlahHadir         int    `json:"jumlah_hadir"`
	JumlahIzinSakit     int    `json:"jumlah_izin_sakit"`
	TotalMenitTerlambat int    `json:"total_menit_terlambat"`
}

type PayrollEstimate struct {
	Periode             string  `json:"periode"`
	GajiBersih          float64 `json:"gaji_bersih"`
	GajiBersihFormatted string  `json:"gaji_bersih_formatted"`
	GajiPokok           float64 `json:"gaji_pokok"`
	GajiPokokFormatted  string  `json:"gaji_pokok_formatted"`
	TunjanganJabatan    float64 `json:"tunjangan_jabatan"`
	TunjanganMasaKerja  float64 `json:"tunjangan_masa_kerja"`
	TunjanganLainnya    float64 `json:"tunjangan_lainnya"`
	TotalDenda          float64 `json:"total_denda"`
	DendaCuti           float64 `json:"denda_cuti"`
	TotalCashbon        float64 `json:"total_cashbon"`
	TanggalBayar        string  `json:"tanggal_bayar"`
}

func (r *MySQLRepo) GetDashboardMetrics(ctx context.Context, emp *Employee, now time.Time) (*AttendanceSummary, *PayrollEstimate, error) {
	loc := now.Location()
	currYear, currMonth, _ := now.Date()
	firstOfCurrent := time.Date(currYear, currMonth, 1, 0, 0, 0, 0, loc)
	lastMonthStart := firstOfCurrent.AddDate(0, -1, 0)
	lastMonthEnd := firstOfCurrent.AddDate(0, 0, -1)
	lmYear, lmMonth, _ := lastMonthStart.Date()

	// 1. Tanggal merah untuk bulan lalu & tahun berjalan/lalu
	holidaysLastMonth := make(map[string]bool)
	holidaysForLeave := make(map[string]bool)
	rowsHol, err := r.db.QueryContext(
		ctx,
		`SELECT DATE_FORMAT(tanggal_merah, '%Y-%m-%d')
		 FROM kalender_kerja
		 WHERE LOWER(COALESCE(libur, '')) = 'yes'
		   AND (YEAR(tanggal_merah) = ? OR YEAR(tanggal_merah) = ?)
		   AND deleted_at IS NULL`,
		currYear, lmYear,
	)
	if err == nil {
		defer rowsHol.Close()
		for rowsHol.Next() {
			var dt string
			if rowsHol.Scan(&dt) == nil && dt != "" {
				holidaysForLeave[dt] = true
				if strings.HasPrefix(dt, lastMonthStart.Format("2006-01-")) {
					holidaysLastMonth[dt] = true
				}
			}
		}
	}

	totalHariKerja := domain.CountWorkdays(lastMonthStart, lastMonthEnd, holidaysLastMonth)

	// 2. Kehadiran & keterlambatan bulan lalu (tabel absen, sama persis dengan karyawan/data.php)
	jumlahHadir := 0
	totalMenitTerlambat := 0
	rowsAbs, err := r.db.QueryContext(
		ctx,
		`SELECT
			DATE_FORMAT(STR_TO_DATE(a.tgl_scan, '%d-%m-%Y %H:%i:%s'), '%Y-%m-%d') AS tgl,
			DATE_FORMAT(MIN(STR_TO_DATE(a.tgl_scan, '%d-%m-%Y %H:%i:%s')), '%Y-%m-%d %H:%i:%s') AS jam_masuk,
			COALESCE(k.shifting, '')
		FROM absen a
		JOIN karyawan k ON a.nip = k.nik
		WHERE k.nik = ?
		  AND MONTH(STR_TO_DATE(a.tgl_scan, '%d-%m-%Y %H:%i:%s')) = ?
		  AND YEAR(STR_TO_DATE(a.tgl_scan, '%d-%m-%Y %H:%i:%s')) = ?
		GROUP BY tgl, k.shifting
		ORDER BY tgl ASC`,
		emp.NIK, int(lmMonth), lmYear,
	)
	if err == nil {
		defer rowsAbs.Close()
		seenDates := make(map[string]bool)
		for rowsAbs.Next() {
			var tgl, jamMasukStr, baseShift string
			if rowsAbs.Scan(&tgl, &jamMasukStr, &baseShift) != nil || tgl == "" || jamMasukStr == "" {
				continue
			}
			scanDT, parseErr := time.ParseInLocation("2006-01-02 15:04:05", jamMasukStr, loc)
			if parseErr != nil {
				continue
			}
			if !seenDates[tgl] {
				jumlahHadir++
				seenDates[tgl] = true
			}
			effShift := r.GetEffectiveShift(ctx, emp, tgl)
			if effShift == "" {
				effShift = baseShift
			}
			totalMenitTerlambat += domain.LateMinutesForScan(effShift, scanDT)
		}
	}

	// 3. Cuti disetujui bulan lalu
	jumlahIzinSakit := 0
	rowsCutiLM, err := r.db.QueryContext(
		ctx,
		`SELECT DATE_FORMAT(tgl_mulai, '%Y-%m-%d'), DATE_FORMAT(tgl_selesai, '%Y-%m-%d')
		 FROM cuti
		 WHERE nip = ? AND verif = 'Disetujui'
		   AND YEAR(tgl_mulai) = ? AND MONTH(tgl_mulai) = ?
		   AND deleted_at IS NULL`,
		emp.NIP, lmYear, int(lmMonth),
	)
	if err == nil {
		defer rowsCutiLM.Close()
		for rowsCutiLM.Next() {
			var sStr, eStr string
			if rowsCutiLM.Scan(&sStr, &eStr) != nil {
				continue
			}
			sDT, err1 := time.ParseInLocation("2006-01-02", sStr, loc)
			eDT, err2 := time.ParseInLocation("2006-01-02", eStr, loc)
			if err1 != nil || err2 != nil {
				continue
			}
			if eDT.After(lastMonthEnd) {
				eDT = lastMonthEnd
			}
			jumlahIzinSakit += domain.CountWorkdays(sDT, eDT, holidaysLastMonth)
		}
	}

	// 4. Estimasi Take Home Pay bulan ini (sama persis dengan karyawan/data.php)
	var totalGanti, totalBonus, totalDenda, totalCashbon float64
	_ = r.db.QueryRowContext(
		ctx,
		`SELECT
			COALESCE((SELECT SUM(jumlah) FROM tunjangan_lainnya WHERE nip = ? AND MONTH(tanggal) = ? AND YEAR(tanggal) = ? AND ket1 = 'ganti'), 0),
			COALESCE((SELECT SUM(jumlah) FROM tunjangan_lainnya WHERE nip = ? AND MONTH(tanggal) = ? AND YEAR(tanggal) = ? AND ket1 = 'bonus'), 0),
			COALESCE((SELECT SUM(jumlah) FROM denda WHERE nip = ? AND MONTH(tanggal) = ? AND YEAR(tanggal) = ?), 0),
			COALESCE((SELECT SUM(bayar) FROM bayar_cashbon WHERE nip = ? AND MONTH(tanggal) = ? AND YEAR(tanggal) = ?), 0)`,
		emp.NIP, int(currMonth), currYear,
		emp.NIP, int(currMonth), currYear,
		emp.NIP, int(currMonth), currYear,
		emp.NIP, int(currMonth), currYear,
	).Scan(&totalGanti, &totalBonus, &totalDenda, &totalCashbon)

	var rincianGaji, rincianTunJabatan float64
	_ = r.db.QueryRowContext(
		ctx,
		`SELECT COALESCE(gaji, 0), COALESCE(tunjangan_jabatan, 0)
		 FROM rincian_gaji
		 WHERE nip = ? AND MONTH(tanggal) = ? AND YEAR(tanggal) = ?
		 LIMIT 1`,
		emp.NIP, int(currMonth), currYear,
	).Scan(&rincianGaji, &rincianTunJabatan)

	gajiPokok := emp.GajiPokok
	if rincianGaji != 0 {
		gajiPokok = rincianGaji
	}
	tunJabatan := rincianTunJabatan
	gaji1 := 0.0
	if emp.JenisGaji == "mingguan" {
		gaji1 = emp.Gaji1
	}

	var tglMasukDT time.Time
	if emp.TanggalMasuk != "" && emp.TanggalMasuk != "0000-00-00" {
		tglMasukDT, _ = time.ParseInLocation("2006-01-02", emp.TanggalMasuk[:min(10, len(emp.TanggalMasuk))], loc)
	}
	tmk := domain.TunjanganMasaKerja(tglMasukDT, now)

	// Potongan cuti/pro-rate untuk periode gajian berjalan (sama persis dengan GetPayslip & penggajian.php)
	var dendaCuti float64
	if !domain.IsAttendanceLeaveRuleActive(currYear) {
		_, _, _, _, dendaCuti = r.computeLegacyMonthLeavePenalty(ctx, emp, lmYear, int(lmMonth), gajiPokok, tunJabatan, tmk, loc)
	} else {
		if currYear == domain.AttendanceLeaveCutoffYear && int(currMonth) == 1 {
			_, _, _, _, dendaLeg := r.computeLegacyMonthLeavePenalty(ctx, emp, domain.AttendanceLeaveCutoffYear-1, 12, gajiPokok, tunJabatan, tmk, loc)
			dendaCuti += dendaLeg
		}
		if absPen, penErr := r.ComputeAttendancePenaltySummary(ctx, emp, currYear, int(currMonth), now); penErr == nil && absPen != nil {
			if absPen.OverflowDaysMonth > 0 {
				dendaCuti += gajiPokok / 25.0 * float64(absPen.OverflowDaysMonth)
			}
		}
	}
	_ = holidaysForLeave
	totalTunjLain := totalGanti + totalBonus
	gajiBersih := gajiPokok + tunJabatan + tmk + totalTunjLain - totalDenda - dendaCuti - totalCashbon - gaji1

	payday := domain.LastSaturdayOfMonth(currYear, currMonth, loc)

	summary := &AttendanceSummary{
		Periode:             fmt.Sprintf("%s %d", domain.IndonesianMonths[int(lmMonth)], lmYear),
		TotalHariKerja:      totalHariKerja,
		JumlahHadir:         jumlahHadir,
		JumlahIzinSakit:     jumlahIzinSakit,
		TotalMenitTerlambat: totalMenitTerlambat,
	}

	payroll := &PayrollEstimate{
		Periode:             fmt.Sprintf("%s %d", domain.IndonesianMonths[int(currMonth)], currYear),
		GajiBersih:          gajiBersih,
		GajiBersihFormatted: domain.FormatRupiah(gajiBersih),
		GajiPokok:           gajiPokok,
		GajiPokokFormatted:  domain.FormatRupiah(gajiPokok),
		TunjanganJabatan:    tunJabatan,
		TunjanganMasaKerja:  tmk,
		TunjanganLainnya:    totalTunjLain,
		TotalDenda:          totalDenda,
		DendaCuti:           dendaCuti,
		TotalCashbon:        totalCashbon,
		TanggalBayar:        domain.FormatDateID(payday),
	}

	return summary, payroll, nil
}
