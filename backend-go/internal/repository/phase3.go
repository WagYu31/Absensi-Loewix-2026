package repository

import (
	"context"
	"database/sql"
	"fmt"
	"math"
	"sort"
	"strings"
	"time"

	"absensi-api/internal/domain"
)

// ==================== KALENDER KERJA ====================

type CalendarEvent struct {
	ID        string `json:"id"`
	Date      string `json:"date"`    // YYYY-MM-DD
	DateID    string `json:"date_id"` // 25 Desember 2026
	DayName   string `json:"day_name"`
	DayNumber int    `json:"day_number"`
	Title     string `json:"title"`
	Category  string `json:"category"` // libur, acara, ultah
	Label     string `json:"label"`
}

type BirthdayPerson struct {
	NIP      string `json:"nip"`
	Nama     string `json:"nama"`
	Jabatan  string `json:"jabatan"`
	PhotoURL string `json:"photo_url"`
	Umur     int    `json:"umur"`
}

type CalendarResponse struct {
	Bulan          int              `json:"bulan"`
	Tahun          int              `json:"tahun"`
	PeriodeLabel   string           `json:"periode_label"`
	TodayYMD       string           `json:"today_ymd"`
	TotalLibur     int              `json:"total_libur"`
	TotalAcara     int              `json:"total_acara"`
	TotalUltah     int              `json:"total_ultah"`
	TodayBirthdays []BirthdayPerson `json:"today_birthdays"`
	Events         []CalendarEvent  `json:"events"`
}

func (r *MySQLRepo) GetWorkCalendar(ctx context.Context, year, month int, now time.Time) (*CalendarResponse, error) {
	loc := now.Location()
	events := make([]CalendarEvent, 0)
	totalLibur := 0
	totalAcara := 0
	totalUltah := 0

	// 1. Hari Libur & Acara Kantor dari kalender_kerja
	rows, err := r.db.QueryContext(
		ctx,
		`SELECT id,
		        DATE_FORMAT(tanggal_merah, '%Y-%m-%d'),
		        COALESCE(keterangan, ''),
		        LOWER(COALESCE(libur, 'no'))
		 FROM kalender_kerja
		 WHERE deleted_at IS NULL
		   AND YEAR(tanggal_merah) = ?
		   AND MONTH(tanggal_merah) = ?
		 ORDER BY tanggal_merah ASC, id ASC`,
		year, month,
	)
	if err == nil {
		defer rows.Close()
		for rows.Next() {
			var id int
			var dtStr, ket, libur string
			if rows.Scan(&id, &dtStr, &ket, &libur) != nil || dtStr == "" {
				continue
			}
			dt, parseErr := time.ParseInLocation("2006-01-02", dtStr, loc)
			if parseErr != nil {
				continue
			}
			cat := "acara"
			lbl := "Acara Kantor"
			if libur == "yes" {
				cat = "libur"
				lbl = "Hari Libur"
				totalLibur++
			} else {
				totalAcara++
			}
			events = append(events, CalendarEvent{
				ID:        fmt.Sprintf("ev-%d", id),
				Date:      dtStr,
				DateID:    domain.FormatDateID(dt),
				DayName:   domain.IndonesianDays[dt.Weekday()],
				DayNumber: dt.Day(),
				Title:     strings.TrimSpace(ket),
				Category:  cat,
				Label:     lbl,
			})
		}
	}

	// 2. Ulang Tahun Karyawan Aktif pada bulan ini + yang berulang tahun hari ini
	todayMD := now.Format("01-02")
	todayBirthdays := make([]BirthdayPerson, 0)

	rowsBday, err := r.db.QueryContext(
		ctx,
		`SELECT COALESCE(nip, ''),
		        COALESCE(nama, ''),
		        COALESCE(jabatan, ''),
		        COALESCE(pas_photo, ''),
		        DATE_FORMAT(tanggal_lahir, '%Y-%m-%d'),
		        COALESCE(TIMESTAMPDIFF(YEAR, tanggal_lahir, CURDATE()), 0)
		 FROM karyawan
		 WHERE LOWER(COALESCE(status_karyawan, '')) = 'aktif'
		   AND deleted_at IS NULL
		   AND tanggal_lahir IS NOT NULL
		   AND tanggal_lahir <> '0000-00-00'`,
	)
	if err == nil {
		defer rowsBday.Close()
		for rowsBday.Next() {
			var nip, nama, jabatan, photo, dobStr string
			var umur int
			if rowsBday.Scan(&nip, &nama, &jabatan, &photo, &dobStr, &umur) != nil || len(dobStr) < 10 {
				continue
			}
			dob, parseErr := time.ParseInLocation("2006-01-02", dobStr[:10], loc)
			if parseErr != nil {
				continue
			}
			if dob.Format("01-02") == todayMD {
				photoURL := ""
				if strings.TrimSpace(photo) != "" {
					photoURL = r.publicBaseURL + "/uploads/" + strings.TrimSpace(photo)
				}
				todayBirthdays = append(todayBirthdays, BirthdayPerson{
					NIP:      nip,
					Nama:     nama,
					Jabatan:  jabatan,
					PhotoURL: photoURL,
					Umur:     umur,
				})
			}

			if int(dob.Month()) == month {
				// Tangani 29 Feb pada tahun non-kabisat
				day := dob.Day()
				lastDay := time.Date(year, time.Month(month)+1, 0, 0, 0, 0, 0, loc).Day()
				if day > lastDay {
					day = lastDay
				}
				bDate := time.Date(year, time.Month(month), day, 0, 0, 0, 0, loc)
				totalUltah++
				events = append(events, CalendarEvent{
					ID:        fmt.Sprintf("bday-%s-%d-%d", nip, year, month),
					Date:      bDate.Format("2006-01-02"),
					DateID:    domain.FormatDateID(bDate),
					DayName:   domain.IndonesianDays[bDate.Weekday()],
					DayNumber: bDate.Day(),
					Title:     "Ulang Tahun: " + nama,
					Category:  "ultah",
					Label:     "Ulang Tahun",
				})
			}
		}
	}

	sort.Slice(events, func(i, j int) bool {
		if events[i].Date != events[j].Date {
			return events[i].Date < events[j].Date
		}
		order := map[string]int{"libur": 0, "acara": 1, "ultah": 2}
		if order[events[i].Category] != order[events[j].Category] {
			return order[events[i].Category] < order[events[j].Category]
		}
		return events[i].Title < events[j].Title
	})

	return &CalendarResponse{
		Bulan:          month,
		Tahun:          year,
		PeriodeLabel:   fmt.Sprintf("%s %d", domain.IndonesianMonths[month], year),
		TodayYMD:       now.Format("2006-01-02"),
		TotalLibur:     totalLibur,
		TotalAcara:     totalAcara,
		TotalUltah:     totalUltah,
		TodayBirthdays: todayBirthdays,
		Events:         events,
	}, nil
}

// ==================== KINERJA SAYA & PERINGKAT ====================

type EmployeePerformance struct {
	Rank             int     `json:"rank"`
	NIP              string  `json:"nip"`
	NIK              string  `json:"nik"`
	Nama             string  `json:"nama"`
	Jabatan          string  `json:"jabatan"`
	PhotoURL         string  `json:"photo_url"`
	IsMe             bool    `json:"is_me"`
	HadirCount       int     `json:"hadir_count"`
	TotalJamKerja    int     `json:"total_jam_kerja"`
	TotalOvertime    int     `json:"total_overtime"`
	TotalTelatMenit  int     `json:"total_telat_menit"`
	TotalTidakAbsen  int     `json:"total_tidak_absen"`
	TotalCutiDays    int     `json:"total_cuti_days"`
	PerformanceScore float64 `json:"performance_score"`
}

type PerformanceResponse struct {
	FilterType      string                `json:"filter_type"` // monthly, yearly
	Bulan           int                   `json:"bulan"`
	Tahun           int                   `json:"tahun"`
	PeriodeLabel    string                `json:"periode_label"`
	TotalEmployees  int                   `json:"total_employees"`
	TeamAvgScore    float64               `json:"team_avg_score"`
	MyPerformance   *EmployeePerformance  `json:"my_performance"`
	TopPerformance  []EmployeePerformance `json:"top_performance"`
	TopTelat        []EmployeePerformance `json:"top_telat"`
	TopCuti         []EmployeePerformance `json:"top_cuti"`
	FullLeaderboard []EmployeePerformance `json:"full_leaderboard"`
}

func (r *MySQLRepo) GetPerformance(ctx context.Context, myNIP, filterType string, year, month int, now time.Time) (*PerformanceResponse, error) {
	loc := now.Location()
	if year < 2026 {
		year = 2026
	}

	var startDT, endDT time.Time
	var periodeLabel string
	if filterType == "yearly" {
		startDT = time.Date(year, time.January, 1, 0, 0, 0, 0, loc)
		endDT = time.Date(year, time.December, 31, 0, 0, 0, 0, loc)
		periodeLabel = fmt.Sprintf("Tahun %d", year)
	} else {
		filterType = "monthly"
		startDT = time.Date(year, time.Month(month), 1, 0, 0, 0, 0, loc)
		endDT = startDT.AddDate(0, 1, -1)
		periodeLabel = fmt.Sprintf("%s %d", domain.IndonesianMonths[month], year)
	}

	todayStr := now.Format("2006-01-02")
	startStr := startDT.Format("2006-01-02")
	endStr := endDT.Format("2006-01-02")

	// 1. Load semua karyawan aktif (sama dengan grafik-kinerja.php / peringkat-kinerja.php)
	type empWork struct {
		perf         EmployeePerformance
		pin          string
		defaultShift string
	}
	byNIP := make(map[string]*empWork)
	byNIK := make(map[string]*empWork)
	byPin := make(map[string]*empWork)

	rowsKar, err := r.db.QueryContext(
		ctx,
		`SELECT COALESCE(nip, ''),
		        COALESCE(nik, ''),
		        COALESCE(nama, ''),
		        COALESCE(jabatan, ''),
		        COALESCE(pas_photo, ''),
		        COALESCE(shifting, ''),
		        COALESCE(pin_absen, '')
		 FROM karyawan
		 WHERE LOWER(COALESCE(status_karyawan, '')) = 'aktif'
		   AND deleted_at IS NULL
		   AND (nip = ? OR nip NOT IN ('001', '70326', 'TEST001', 'TEST002', 'TEST003'))
		 ORDER BY nama ASC`,
		myNIP,
	)
	if err != nil {
		return nil, err
	}
	defer rowsKar.Close()

	for rowsKar.Next() {
		var nip, nik, nama, jabatan, photo, shift, pin string
		if rowsKar.Scan(&nip, &nik, &nama, &jabatan, &photo, &shift, &pin) != nil || nip == "" {
			continue
		}
		if pin == "" {
			pin = nip
		}
		photoURL := ""
		if strings.TrimSpace(photo) != "" {
			photoURL = r.publicBaseURL + "/uploads/" + strings.TrimSpace(photo)
		}
		ew := &empWork{
			perf: EmployeePerformance{
				NIP:      nip,
				NIK:      nik,
				Nama:     nama,
				Jabatan:  jabatan,
				PhotoURL: photoURL,
				IsMe:     nip == myNIP,
			},
			pin:          pin,
			defaultShift: shift,
		}
		byNIP[nip] = ew
		if nik != "" {
			byNIK[nik] = ew
		}
		byPin[pin] = ew
	}

	// 2. Load hari libur tahun tersebut
	holidays := r.loadHolidays(ctx, year, year)

	// 3. Batch load shift_req tahun tersebut
	reqShifts := make(map[string]map[string]string) // key: nip/pin -> date -> shift
	rowsReq, err := r.db.QueryContext(
		ctx,
		`SELECT COALESCE(nip, ''), DATE_FORMAT(tgl_mulai, '%Y-%m-%d'), DATE_FORMAT(tgl_selesai, '%Y-%m-%d'), COALESCE(shifting, '')
		 FROM shift_req
		 WHERE YEAR(tgl_mulai) = ?`,
		year,
	)
	if err == nil {
		defer rowsReq.Close()
		for rowsReq.Next() {
			var sNip, sStart, sEnd, sCode string
			if rowsReq.Scan(&sNip, &sStart, &sEnd, &sCode) != nil || sNip == "" || sCode == "" {
				continue
			}
			d1, e1 := time.ParseInLocation("2006-01-02", sStart, loc)
			d2, e2 := time.ParseInLocation("2006-01-02", sEnd, loc)
			if e1 != nil || e2 != nil {
				continue
			}
			if _, ok := reqShifts[sNip]; !ok {
				reqShifts[sNip] = make(map[string]string)
			}
			for d := d1; !d.After(d2); d = d.AddDate(0, 0, 1) {
				reqShifts[sNip][d.Format("2006-01-02")] = sCode
			}
		}
	}

	// 4. Batch load cuti disetujui pada rentang periode
	rowsCuti, err := r.db.QueryContext(
		ctx,
		`SELECT COALESCE(nip, ''), DATE_FORMAT(tgl_mulai, '%Y-%m-%d'), DATE_FORMAT(tgl_selesai, '%Y-%m-%d')
		 FROM cuti
		 WHERE verif LIKE 'Disetujui%'
		   AND deleted_at IS NULL
		   AND tgl_mulai <= ? AND tgl_selesai >= ?`,
		endStr, startStr,
	)
	if err == nil {
		defer rowsCuti.Close()
		for rowsCuti.Next() {
			var cNip, cStart, cEnd string
			if rowsCuti.Scan(&cNip, &cStart, &cEnd) != nil {
				continue
			}
			ew, ok := byNIP[cNip]
			if !ok {
				continue
			}
			d1, e1 := time.ParseInLocation("2006-01-02", cStart, loc)
			d2, e2 := time.ParseInLocation("2006-01-02", cEnd, loc)
			if e1 != nil || e2 != nil {
				continue
			}
			for d := d1; !d.After(d2); d = d.AddDate(0, 0, 1) {
				tStr := d.Format("2006-01-02")
				if tStr < startStr || tStr > endStr || tStr >= todayStr {
					continue
				}
				if d.Weekday() == time.Sunday || holidays[tStr] {
					continue
				}
				ew.perf.TotalCutiDays++
			}
		}
	}

	// 5. Batch load absen harian untuk semua karyawan dalam 1 query!
	var rowsAbs *sql.Rows
	if filterType == "yearly" {
		rowsAbs, err = r.db.QueryContext(
			ctx,
			`SELECT COALESCE(nip, ''),
			        DATE_FORMAT(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s'), '%Y-%m-%d') AS tgl,
			        DATE_FORMAT(MIN(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')), '%Y-%m-%d %H:%i:%s') AS jam_masuk,
			        DATE_FORMAT(MAX(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')), '%Y-%m-%d %H:%i:%s') AS jam_pulang
			 FROM absen
			 WHERE YEAR(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) = ?
			 GROUP BY nip, tgl`,
			year,
		)
	} else {
		rowsAbs, err = r.db.QueryContext(
			ctx,
			`SELECT COALESCE(nip, ''),
			        DATE_FORMAT(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s'), '%Y-%m-%d') AS tgl,
			        DATE_FORMAT(MIN(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')), '%Y-%m-%d %H:%i:%s') AS jam_masuk,
			        DATE_FORMAT(MAX(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')), '%Y-%m-%d %H:%i:%s') AS jam_pulang
			 FROM absen
			 WHERE MONTH(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) = ?
			   AND YEAR(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) = ?
			 GROUP BY nip, tgl`,
			month, year,
		)
	}
	if err == nil {
		defer rowsAbs.Close()
		for rowsAbs.Next() {
			var aKey, tgl, masukStr, pulangStr sql.NullString
			if rowsAbs.Scan(&aKey, &tgl, &masukStr, &pulangStr) != nil {
				continue
			}
			if !tgl.Valid || tgl.String == "" || tgl.String >= todayStr || tgl.String < startStr || tgl.String > endStr {
				continue
			}
			ew, ok := byNIK[aKey.String]
			if !ok {
				ew, ok = byNIP[aKey.String]
				if !ok {
					continue
				}
			}
			masukDT, e1 := time.ParseInLocation("2006-01-02 15:04:05", masukStr.String, loc)
			pulangDT, e2 := time.ParseInLocation("2006-01-02 15:04:05", pulangStr.String, loc)
			if e1 != nil || e2 != nil {
				continue
			}

			ew.perf.HadirCount++
			jamMasukHM := masukDT.Format("15:04")
			samePunch := masukDT.Equal(pulangDT)
			jamPulangHM := "-"
			if !samePunch {
				jamPulangHM = pulangDT.Format("15:04")
			}

			isErrorAbsen := false
			if samePunch {
				if jamMasukHM >= "12:00" {
					ew.perf.TotalTidakAbsen++
					isErrorAbsen = true
				} else {
					ew.perf.TotalTidakAbsen++
				}
			} else {
				if jamMasukHM > "13:00" && pulangDT.Sub(masukDT) < time.Hour {
					ew.perf.TotalTidakAbsen++
					isErrorAbsen = true
				}
				if jamPulangHM < "11:00" {
					ew.perf.TotalTidakAbsen++
				}
			}

			if !isErrorAbsen {
				dayDT, _ := time.ParseInLocation("2006-01-02", tgl.String, loc)
				isSun := dayDT.Weekday() == time.Sunday
				isSat := dayDT.Weekday() == time.Saturday
				isHol := holidays[tgl.String]

				effShift := ew.defaultShift
				if sMap, ok := reqShifts[ew.pin]; ok {
					if ov, ok2 := sMap[tgl.String]; ok2 && ov != "" {
						effShift = ov
					}
				}
				if isSat {
					if effShift == "T" {
						effShift = "TW"
					} else if effShift == "P8" {
						effShift = "P8"
					} else {
						effShift = "W"
					}
				}

				stdHours := 9.0
				if isSun || isHol {
					stdHours = 0
				} else if isSat {
					stdHours = 4.5
				}

				durHours := pulangDT.Sub(masukDT).Seconds() / 3600.0
				if durHours > 0 {
					ew.perf.TotalJamKerja += int(math.Floor(durHours))
					if durHours > stdHours {
						ew.perf.TotalOvertime += int(math.Floor(durHours - stdHours))
					}
				}

				var targetH, targetM int
				switch effShift {
				case "P":
					targetH, targetM = 7, 0
				case "P8":
					targetH, targetM = 8, 0
				case "M", "W":
					targetH, targetM = 8, 30
				case "S":
					targetH, targetM = 9, 30
				case "T", "TW":
					targetH, targetM = 9, 10
				default:
					targetH, targetM = 9, 0
				}
				targetDT := time.Date(dayDT.Year(), dayDT.Month(), dayDT.Day(), targetH, targetM, 0, 0, loc)
				if masukDT.After(targetDT) {
					ew.perf.TotalTelatMenit += int(math.Floor(masukDT.Sub(targetDT).Seconds() / 60.0))
				}
			}
		}
	}

	// 6. Hitung skor & peringkat
	all := make([]EmployeePerformance, 0, len(byNIP))
	sumScore := 0.0
	for _, ew := range byNIP {
		ew.perf.PerformanceScore = math.Round((float64(ew.perf.TotalJamKerja)+float64(ew.perf.TotalOvertime)*0.5)*10) / 10
		sumScore += ew.perf.PerformanceScore
		all = append(all, ew.perf)
	}

	sort.Slice(all, func(i, j int) bool {
		if all[i].PerformanceScore != all[j].PerformanceScore {
			return all[i].PerformanceScore > all[j].PerformanceScore
		}
		return all[i].Nama < all[j].Nama
	})

	var myPerf *EmployeePerformance
	for i := range all {
		all[i].Rank = i + 1
		if all[i].IsMe {
			copyVal := all[i]
			myPerf = &copyVal
		}
	}

	topPerf := make([]EmployeePerformance, min(5, len(all)))
	copy(topPerf, all[:min(5, len(all))])

	byTelat := make([]EmployeePerformance, len(all))
	copy(byTelat, all)
	sort.Slice(byTelat, func(i, j int) bool {
		if byTelat[i].TotalTelatMenit != byTelat[j].TotalTelatMenit {
			return byTelat[i].TotalTelatMenit > byTelat[j].TotalTelatMenit
		}
		return byTelat[i].Nama < byTelat[j].Nama
	})
	for i := range byTelat {
		byTelat[i].Rank = i + 1
	}
	topTelat := byTelat[:min(5, len(byTelat))]

	byCuti := make([]EmployeePerformance, len(all))
	copy(byCuti, all)
	sort.Slice(byCuti, func(i, j int) bool {
		if byCuti[i].TotalCutiDays != byCuti[j].TotalCutiDays {
			return byCuti[i].TotalCutiDays > byCuti[j].TotalCutiDays
		}
		return byCuti[i].Nama < byCuti[j].Nama
	})
	for i := range byCuti {
		byCuti[i].Rank = i + 1
	}
	topCuti := byCuti[:min(5, len(byCuti))]

	avgScore := 0.0
	if len(all) > 0 {
		avgScore = math.Round((sumScore/float64(len(all)))*10) / 10
	}

	return &PerformanceResponse{
		FilterType:      filterType,
		Bulan:           month,
		Tahun:           year,
		PeriodeLabel:    periodeLabel,
		TotalEmployees:  len(all),
		TeamAvgScore:    avgScore,
		MyPerformance:   myPerf,
		TopPerformance:  topPerf,
		TopTelat:        topTelat,
		TopCuti:         topCuti,
		FullLeaderboard: all,
	}, nil
}
