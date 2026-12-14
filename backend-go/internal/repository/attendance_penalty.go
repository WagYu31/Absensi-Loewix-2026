package repository

import (
	"context"
	"fmt"
	"strings"
	"time"

	"absensi-api/internal/domain"
)

// AttendancePenaltySummary merangkum hasil perhitungan konversi keterlambatan (480m = 1 cuti + carry-over)
// dan lupa absen (1x = 1 cuti) untuk periode >= 1 Januari 2027.
type AttendancePenaltySummary struct {
	IsNewRule          bool `json:"is_new_rule"`
	MenitPerCuti       int  `json:"menit_per_cuti"`
	RawLateMinutes     int  `json:"raw_telat_menit"`
	CarryInMinutes     int  `json:"carry_in_menit"`
	TotalMinutes       int  `json:"total_menit_terhitung"`
	LeaveFromLate      int  `json:"potong_cuti_telat"`
	CarryOutMinutes    int  `json:"carry_out_menit"`
	MissingInCount     int  `json:"tidak_absen_masuk"`
	MissingOutCount    int  `json:"tidak_absen_pulang"`
	MissingTotalCount  int  `json:"lupa_absen_count"`
	LeaveFromMissing   int  `json:"potong_cuti_lupa"`
	TotalLeaveDeducted int  `json:"potong_cuti_bulan"`
	YTDCutiTelat       int  `json:"ytd_cuti_telat"`
	YTDCutiLupa        int  `json:"ytd_cuti_lupa"`
	YTDCutiAbsensi     int  `json:"ytd_potong_cuti_absensi"`
}

func isBypassAttendanceEmployee(emp *Employee) bool {
	if emp == nil {
		return true
	}
	nip := strings.ToUpper(strings.TrimSpace(emp.NIP))
	nik := strings.TrimSpace(emp.NIK)
	shift := strings.ToUpper(strings.TrimSpace(emp.Shifting))
	return nip == "TEST001" || shift == "TEST" || nip == "001" || nip == "70326" || nik == "114"
}

func expectedCheckInForAttendanceRule(shiftCode string, dt time.Time) time.Time {
	eff := strings.TrimSpace(shiftCode)
	if dt.Weekday() == time.Saturday {
		switch eff {
		case "T":
			eff = "TW"
		case "P8":
			eff = "P8W"
		default:
			eff = "W"
		}
	}
	var h, m int
	switch eff {
	case "P":
		h, m = 7, 0
	case "P8", "P8W":
		h, m = 8, 0
	case "M", "W":
		h, m = 8, 30
	case "N":
		h, m = 9, 0
	case "S":
		h, m = 9, 30
	case "T", "TW":
		h, m = 9, 10
	default:
		h, m = 9, 0
	}
	return time.Date(dt.Year(), dt.Month(), dt.Day(), h, m, 0, 0, dt.Location())
}

type shiftReqRange struct {
	start string
	end   string
	shift string
}

type absenDaySpan struct {
	inDT  time.Time
	outDT time.Time
}

// ComputeAttendancePenaltySummary menghitung konversi potongan cuti & carry-over menit
// dari Januari 2027 sampai (targetYear, targetMonth). Untuk tahun <= 2026 mengembalikan IsNewRule = false.
func (r *MySQLRepo) ComputeAttendancePenaltySummary(ctx context.Context, emp *Employee, targetYear, targetMonth int, now time.Time) (*AttendancePenaltySummary, error) {
	if !domain.IsAttendanceLeaveRuleActive(targetYear) || targetMonth < 1 || targetMonth > 12 {
		return &AttendancePenaltySummary{
			IsNewRule:    false,
			MenitPerCuti: domain.MinutesPerLeaveDay,
		}, nil
	}

	if isBypassAttendanceEmployee(emp) {
		return &AttendancePenaltySummary{
			IsNewRule:    true,
			MenitPerCuti: domain.MinutesPerLeaveDay,
		}, nil
	}

	loc := now.Location()
	todayStr := now.Format("2006-01-02")
	rangeStartStr := fmt.Sprintf("%04d-01-01", domain.AttendanceLeaveCutoffYear)
	targetMonthEnd := time.Date(targetYear, time.Month(targetMonth)+1, 0, 23, 59, 59, 0, loc)
	rangeEndStr := targetMonthEnd.Format("2006-01-02")

	// 1. Holidays across range
	holidays := make(map[string]bool)
	rowsH, err := r.db.QueryContext(
		ctx,
		`SELECT DATE_FORMAT(tanggal_merah, '%Y-%m-%d')
		 FROM kalender_kerja
		 WHERE libur = 'yes' AND tanggal_merah BETWEEN ? AND ? AND deleted_at IS NULL`,
		rangeStartStr, rangeEndStr,
	)
	if err == nil {
		defer rowsH.Close()
		for rowsH.Next() {
			var dtStr string
			if rowsH.Scan(&dtStr) == nil && dtStr != "" {
				holidays[dtStr] = true
			}
		}
	}

	// 2. Approved leaves overlapping range
	leaveDates := make(map[string]bool)
	rowsC, err := r.db.QueryContext(
		ctx,
		`SELECT DATE_FORMAT(tgl_mulai, '%Y-%m-%d'), DATE_FORMAT(tgl_selesai, '%Y-%m-%d')
		 FROM cuti
		 WHERE nip = ? AND verif LIKE 'Disetujui%' AND deleted_at IS NULL
		   AND tgl_selesai >= ? AND tgl_mulai <= ?`,
		emp.NIP, rangeStartStr, rangeEndStr,
	)
	if err == nil {
		defer rowsC.Close()
		rangeStartDT, _ := time.ParseInLocation("2006-01-02", rangeStartStr, loc)
		rangeEndDT, _ := time.ParseInLocation("2006-01-02", rangeEndStr, loc)
		for rowsC.Next() {
			var sStr, eStr string
			if rowsC.Scan(&sStr, &eStr) != nil {
				continue
			}
			sDT, err1 := time.ParseInLocation("2006-01-02", sStr, loc)
			eDT, err2 := time.ParseInLocation("2006-01-02", eStr, loc)
			if err1 != nil || err2 != nil {
				continue
			}
			if sDT.Before(rangeStartDT) {
				sDT = rangeStartDT
			}
			if eDT.After(rangeEndDT) {
				eDT = rangeEndDT
			}
			for d := sDT; !d.After(eDT); d = d.AddDate(0, 0, 1) {
				leaveDates[d.Format("2006-01-02")] = true
			}
		}
	}

	// 3. Shift requests overlapping range
	pin := strings.TrimSpace(emp.PinAbsen)
	if pin == "" {
		pin = emp.NIP
	}
	var shiftReqs []shiftReqRange
	rowsS, err := r.db.QueryContext(
		ctx,
		`SELECT DATE_FORMAT(tgl_mulai, '%Y-%m-%d'), DATE_FORMAT(tgl_selesai, '%Y-%m-%d'), COALESCE(shifting, '')
		 FROM shift_req
		 WHERE (nip = ? OR nip = ?) AND tgl_selesai >= ? AND tgl_mulai <= ?
		 ORDER BY id DESC`,
		pin, emp.NIP, rangeStartStr, rangeEndStr,
	)
	if err == nil {
		defer rowsS.Close()
		for rowsS.Next() {
			var sStr, eStr, sh string
			if rowsS.Scan(&sStr, &eStr, &sh) == nil && sh != "" {
				shiftReqs = append(shiftReqs, shiftReqRange{start: sStr, end: eStr, shift: sh})
			}
		}
	}

	// 4. Absen scans grouped by date
	nikKey := emp.NIK
	if nikKey == "" {
		nikKey = emp.NIP
	}
	absenByMonth := make(map[string]map[string]absenDaySpan)
	rowsA, err := r.db.QueryContext(
		ctx,
		`SELECT
			DATE_FORMAT(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s'), '%Y-%m') AS ym_key,
			DATE_FORMAT(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s'), '%Y-%m-%d') AS date_key,
			DATE_FORMAT(MIN(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')), '%Y-%m-%d %H:%i:%s') AS tgl_in,
			DATE_FORMAT(MAX(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')), '%Y-%m-%d %H:%i:%s') AS tgl_out
		 FROM absen
		 WHERE (nip = ? OR nip = ? OR pin = ? OR pin = ?)
		   AND STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s') BETWEEN ? AND ?
		 GROUP BY ym_key, date_key`,
		nikKey, emp.NIP, pin, nikKey,
		rangeStartStr+" 00:00:00",
		rangeEndStr+" 23:59:59",
	)
	if err == nil {
		defer rowsA.Close()
		for rowsA.Next() {
			var ymKey, dateKey, inStr, outStr string
			if rowsA.Scan(&ymKey, &dateKey, &inStr, &outStr) != nil || dateKey == "" {
				continue
			}
			inDT, err1 := time.ParseInLocation("2006-01-02 15:04:05", inStr, loc)
			outDT, err2 := time.ParseInLocation("2006-01-02 15:04:05", outStr, loc)
			if err1 != nil {
				continue
			}
			if err2 != nil {
				outDT = inDT
			}
			if absenByMonth[ymKey] == nil {
				absenByMonth[ymKey] = make(map[string]absenDaySpan)
			}
			absenByMonth[ymKey][dateKey] = absenDaySpan{inDT: inDT, outDT: outDT}
		}
	}

	var monthlyRaw []domain.MonthlyAttendanceRaw
	type missingDetail struct {
		inCount  int
		outCount int
	}
	missingByYM := make(map[string]missingDetail)

	for y := domain.AttendanceLeaveCutoffYear; y <= targetYear; y++ {
		maxM := 12
		if y == targetYear {
			maxM = targetMonth
		}
		for m := 1; m <= maxM; m++ {
			ymKey := fmt.Sprintf("%04d-%02d", y, m)
			dayMap := absenByMonth[ymKey]
			daysInMonth := time.Date(y, time.Month(m)+1, 0, 0, 0, 0, 0, loc).Day()

			lateMenit := 0
			missIn := 0
			missOut := 0

			for d := 1; d <= daysInMonth; d++ {
				dateStr := fmt.Sprintf("%04d-%02d-%02d", y, m, d)
				if dateStr > todayStr {
					break
				}
				dt, _ := time.ParseInLocation("2006-01-02", dateStr, loc)
				if dt.Weekday() == time.Sunday || holidays[dateStr] || leaveDates[dateStr] {
					_ = dt
				}

				span, ok := dayMap[dateStr]
				if !ok {
					continue
				}

				isErrorMasuk := false
				inSec := span.inDT.Hour()*3600 + span.inDT.Minute()*60 + span.inDT.Second()
				outSec := span.outDT.Hour()*3600 + span.outDT.Minute()*60 + span.outDT.Second()

				if span.outDT.Equal(span.inDT) {
					if inSec >= 12*3600 {
						if dateStr != todayStr {
							missIn++
						}
						isErrorMasuk = true
					} else if dateStr != todayStr {
						missOut++
					}
				} else {
					if inSec > 13*3600 {
						if dateStr != todayStr {
							missIn++
						}
						isErrorMasuk = true
					}
					if outSec < 11*3600 && dateStr != todayStr {
						missOut++
					}
				}

				if !isErrorMasuk {
					effShift := emp.Shifting
					for _, sr := range shiftReqs {
						if dateStr >= sr.start && dateStr <= sr.end {
							effShift = sr.shift
							break
						}
					}
					expected := expectedCheckInForAttendanceRule(effShift, span.inDT)
					if span.inDT.After(expected) {
						lateMenit += int(span.inDT.Sub(expected).Seconds() / 60)
					}
				}
			}

			missingByYM[ymKey] = missingDetail{inCount: missIn, outCount: missOut}
			monthlyRaw = append(monthlyRaw, domain.MonthlyAttendanceRaw{
				Year:              y,
				Month:             m,
				RawLateMinutes:    lateMenit,
				MissingPunchCount: missIn, // Hanya lupa absen masuk yang memotong cuti; lupa pulang tidak memotong cuti
			})
		}
	}

	converted := domain.ComputeSequentialLeaveConversion(monthlyRaw)
	ytdTelat := 0
	ytdLupa := 0
	for _, c := range converted {
		if c.Year == targetYear {
			ytdTelat += c.LeaveFromLate
			ytdLupa += c.MissingPunchCount
		}
	}

	last := converted[len(converted)-1]
	lastYM := fmt.Sprintf("%04d-%02d", last.Year, last.Month)
	md := missingByYM[lastYM]

	return &AttendancePenaltySummary{
		IsNewRule:          true,
		MenitPerCuti:       domain.MinutesPerLeaveDay,
		RawLateMinutes:     last.RawLateMinutes,
		CarryInMinutes:     last.CarryInMinutes,
		TotalMinutes:       last.TotalMinutes,
		LeaveFromLate:      last.LeaveFromLate,
		CarryOutMinutes:    last.CarryOutMinutes,
		MissingInCount:     md.inCount,
		MissingOutCount:    md.outCount,
		MissingTotalCount:  md.inCount + md.outCount,
		LeaveFromMissing:   md.inCount,
		TotalLeaveDeducted: last.TotalLeaveDeducted,
		YTDCutiTelat:       ytdTelat,
		YTDCutiLupa:        ytdLupa,
		YTDCutiAbsensi:     ytdTelat + ytdLupa,
	}, nil
}
