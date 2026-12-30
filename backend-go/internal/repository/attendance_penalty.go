package repository

import (
	"context"
	"fmt"
	"strings"
	"time"

	"absensi-api/internal/domain"
)

// AttendancePenaltySummary merangkum hasil perhitungan konversi keterlambatan (480m = 1 cuti + carry-over),
// lupa absen masuk (1x = 1 cuti; lupa pulang tidak memotong), jatah 15 hari (12+3 free), dan free 300m saat 15 hari habis.
type AttendancePenaltySummary struct {
	IsNewRule          bool `json:"is_new_rule"`
	MenitPerCuti       int  `json:"menit_per_cuti"`
	JatahEfektif       int  `json:"jatah_efektif"`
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
	YTDPaidLeave       int  `json:"ytd_paid_leave"`
	YTDTotalTerpakai   int  `json:"ytd_total_terpakai"`
	SisaCutiTahun      int  `json:"sisa_cuti_tahun"`
	Free300Active      bool `json:"free_300_aktif"`
	Free300UsedMonth   int  `json:"free_300_terpakai_bulan"`
	Free300UsedYTD     int  `json:"free_300_terpakai_ytd"`
	Free300Remaining   int  `json:"free_300_sisa"`
	OverflowDaysMonth  int  `json:"hari_denda_bulan"`
	BatasCutiBulanIni  int  `json:"batas_cuti_bulanan"`
	TerpakaiCutiBulan  int  `json:"terpakai_cuti_bulanan"`
	SisaHakCutiBulan   int  `json:"sisa_hak_cuti_bulan"`
	ProrateCutiBulan   int  `json:"prorate_cuti_bulan"`
	YTDProrateCuti     int  `json:"ytd_prorate_cuti"`
	YTDQuotaTerpakai   int  `json:"ytd_quota_terpakai"`
}

func isBypassAttendanceEmployee(emp *Employee) bool {
	if emp == nil {
		return true
	}
	nip := strings.ToUpper(strings.TrimSpace(emp.NIP))
	nik := strings.TrimSpace(emp.NIK)
	shift := strings.ToUpper(strings.TrimSpace(emp.Shifting))
	return nip == "TEST001" || nip == "TEST002" || nip == "TEST003" || shift == "TEST" || nip == "001" || nip == "70326" || nik == "114" || nik == "999002" || nik == "999003"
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

// ComputeAttendancePenaltySummary menghitung konversi potongan cuti, carry-over menit,
// kuota efektif (12 + 3 free = 15 hari), serta free 300m pasca kuota habis dari Jan 2027 s/d (targetYear, targetMonth).
func (r *MySQLRepo) ComputeAttendancePenaltySummary(ctx context.Context, emp *Employee, targetYear, targetMonth int, now time.Time) (*AttendancePenaltySummary, error) {
	if !domain.IsAttendanceLeaveRuleActive(targetYear) || targetMonth < 1 || targetMonth > 12 {
		return &AttendancePenaltySummary{
			IsNewRule:    false,
			MenitPerCuti: domain.MinutesPerLeaveDay,
		}, nil
	}

	if isBypassAttendanceEmployee(emp) {
		cap := domain.MonthlyLeaveRequestCap(15, targetYear, targetMonth)
		return &AttendancePenaltySummary{
			IsNewRule:         true,
			MenitPerCuti:      domain.MinutesPerLeaveDay,
			JatahEfektif:      15,
			SisaCutiTahun:     15,
			BatasCutiBulanIni: cap,
			SisaHakCutiBulan:  cap,
		}, nil
	}

	loc := now.Location()
	todayStr := now.Format("2006-01-02")
	rangeStartStr := fmt.Sprintf("%04d-01-01", domain.AttendanceLeaveCutoffYear)
	targetMonthEnd := time.Date(targetYear, time.Month(targetMonth)+1, 0, 23, 59, 59, 0, loc)
	rangeEndStr := targetMonthEnd.Format("2006-01-02")

	// 0. Global jatah per year
	globalJatahByYear := make(map[int]int)
	if rowsJ, err := r.db.QueryContext(ctx, `SELECT tahun, jumlah FROM jatah_cuti_tahunan`); err == nil {
		defer rowsJ.Close()
		for rowsJ.Next() {
			var thn, jml int
			if rowsJ.Scan(&thn, &jml) == nil {
				globalJatahByYear[thn] = jml
			}
		}
	}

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
	paidLeaveDates := make(map[string]bool)
	rowsC, err := r.db.QueryContext(
		ctx,
		`SELECT DATE_FORMAT(tgl_mulai, '%Y-%m-%d'), DATE_FORMAT(tgl_selesai, '%Y-%m-%d'), COALESCE(potong_gaji, 0)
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
			var potong int
			if rowsC.Scan(&sStr, &eStr, &potong) != nil {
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
				dStr := d.Format("2006-01-02")
				leaveDates[dStr] = true
				if potong == 1 && d.Weekday() != time.Sunday && !holidays[dStr] {
					paidLeaveDates[dStr] = true
				}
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
	absenByDate := make(map[string]absenDaySpan)
	rowsA, err := r.db.QueryContext(
		ctx,
		`SELECT
			DATE_FORMAT(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s'), '%Y-%m-%d') AS date_key,
			DATE_FORMAT(MIN(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')), '%Y-%m-%d %H:%i:%s') AS tgl_in,
			DATE_FORMAT(MAX(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')), '%Y-%m-%d %H:%i:%s') AS tgl_out
		 FROM absen
		 WHERE (nip = ? OR nip = ? OR pin = ? OR pin = ?)
		   AND STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s') BETWEEN ? AND ?
		 GROUP BY date_key`,
		nikKey, emp.NIP, pin, nikKey,
		rangeStartStr+" 00:00:00",
		rangeEndStr+" 23:59:59",
	)
	if err == nil {
		defer rowsA.Close()
		for rowsA.Next() {
			var dateKey, inStr, outStr string
			if rowsA.Scan(&dateKey, &inStr, &outStr) != nil || dateKey == "" {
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
			absenByDate[dateKey] = absenDaySpan{inDT: inDT, outDT: outDT}
		}
	}

	var tglMasukDT time.Time
	if emp.TanggalMasuk != "" && emp.TanggalMasuk != "0000-00-00" {
		tglMasukDT, _ = time.ParseInLocation("2006-01-02", emp.TanggalMasuk[:min(10, len(emp.TanggalMasuk))], loc)
	}

	evalRange := func(winStart, winEnd time.Time) (lateMenit, missIn, missOut, paidDays int) {
		for d := winStart; !d.After(winEnd); d = d.AddDate(0, 0, 1) {
			dateStr := d.Format("2006-01-02")
			if paidLeaveDates[dateStr] {
				paidDays++
			}
			if dateStr > todayStr {
				continue
			}
			span, ok := absenByDate[dateStr]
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
				// Hanya anggap tidak absen masuk bila 2 scan sore berdekatan (< 1 jam, misal double-tap mesin saat pulang)
				if inSec > 13*3600 && span.outDT.Sub(span.inDT) < time.Hour {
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
		return lateMenit, missIn, missOut, paidDays
	}

	type missingDetail struct {
		inCount  int
		outCount int
	}
	missingByYM := make(map[string]missingDetail)
	var ledgerInputs []domain.MonthlyLeaveLedgerInput
	pendingTailOverflow := 0

	for y := domain.AttendanceLeaveCutoffYear; y <= targetYear; y++ {
		maxM := 12
		if y == targetYear {
			maxM = targetMonth
		}
		cutoffMonth := 12
		if y == targetYear {
			cutoffMonth = targetMonth
		}
		cutoffDT := time.Date(y, time.Month(cutoffMonth)+1, 0, 0, 0, 0, 0, loc)
		eligible := !tglMasukDT.IsZero() && !tglMasukDT.AddDate(0, 6, 0).After(cutoffDT)
		effQuota := domain.EffectiveAnnualLeaveQuota(globalJatahByYear[y], y, eligible)

		for m := 1; m <= maxM; m++ {
			ymKey := fmt.Sprintf("%04d-%02d", y, m)
			winStart, winEnd := domain.PayrollCycleWindow(y, m, loc)
			lateMenit, missIn, missOut, paidDays := evalRange(winStart, winEnd)

			prevTail := 0
			if m == 1 {
				prevTail = pendingTailOverflow
				pendingTailOverflow = 0
			}

			missingByYM[ymKey] = missingDetail{inCount: missIn, outCount: missOut}
			ledgerInputs = append(ledgerInputs, domain.MonthlyLeaveLedgerInput{
				Year:                 y,
				Month:                m,
				EffectiveQuota:       effQuota,
				EligibleForPostQuota: eligible,
				PrevYearTailOverflow: prevTail,
				PaidLeaveDays:        paidDays,
				RawLateMinutes:       lateMenit,
				MissingCheckInCount:  missIn,
			})

			// Sisa hari akhir tahun setelah cut-off H-3 Desember (mis. 23..31 Des YYYY):
			// tetap memakai sisa jatah cuti tahun YYYY, dan bila timbul pro-rate baru ditagihkan pada gajian Januari (YYYY+1).
			if m == 12 && y < targetYear {
				tailStart := winEnd.AddDate(0, 0, 1)
				tailEnd := time.Date(y, time.December, 31, 0, 0, 0, 0, loc)
				if !tailStart.After(tailEnd) {
					tLate, tMissIn, _, tPaid := evalRange(tailStart, tailEnd)
					tailSim := domain.SimulateYearlyLeaveLedger(append(
						append([]domain.MonthlyLeaveLedgerInput(nil), ledgerInputs...),
						domain.MonthlyLeaveLedgerInput{
							Year:                 y,
							Month:                12,
							EffectiveQuota:       effQuota,
							EligibleForPostQuota: eligible,
							PaidLeaveDays:        tPaid,
							RawLateMinutes:       tLate,
							MissingCheckInCount:  tMissIn,
							IsYearEndTail:        true,
						},
					))
					pendingTailOverflow = tailSim[len(tailSim)-1].OverflowDaysMonth
				}
			}
		}
	}

	converted := domain.SimulateYearlyLeaveLedger(ledgerInputs)
	ytdTelat := 0
	ytdLupa := 0
	ytdPaid := 0
	ytdFreeUsed := 0
	for _, c := range converted {
		if c.Year == targetYear {
			ytdTelat += c.LeaveFromLate
			ytdLupa += c.MissingCheckIn
			ytdPaid += c.PaidLeaveDays
			ytdFreeUsed += c.Free300UsedMonth
		}
	}

	last := converted[len(converted)-1]
	lastYM := fmt.Sprintf("%04d-%02d", last.Year, last.Month)
	md := missingByYM[lastYM]
	ytdAbsensi := ytdTelat + ytdLupa

	return &AttendancePenaltySummary{
		IsNewRule:          true,
		MenitPerCuti:       domain.MinutesPerLeaveDay,
		JatahEfektif:       last.EffectiveQuota,
		RawLateMinutes:     last.RawLateMinutes,
		CarryInMinutes:     last.CarryInMinutes,
		TotalMinutes:       last.TotalMinutes,
		LeaveFromLate:      last.LeaveFromLate,
		CarryOutMinutes:    last.CarryOutMinutes,
		MissingInCount:     md.inCount,
		MissingOutCount:    md.outCount,
		MissingTotalCount:  md.inCount + md.outCount,
		LeaveFromMissing:   md.inCount,
		TotalLeaveDeducted: last.TotalLeaveAbsensi,
		YTDCutiTelat:       ytdTelat,
		YTDCutiLupa:        ytdLupa,
		YTDCutiAbsensi:     ytdAbsensi,
		YTDPaidLeave:       ytdPaid,
		YTDTotalTerpakai:   last.YTDQuotaUsedTotal,
		SisaCutiTahun:      last.SisaCutiTahun,
		Free300Active:      last.Free300Active,
		Free300UsedMonth:   last.Free300UsedMonth,
		Free300UsedYTD:     ytdFreeUsed,
		Free300Remaining:   last.Free300Remaining,
		OverflowDaysMonth:  last.OverflowDaysMonth,
		BatasCutiBulanIni:  last.MonthlyCapCumulative,
		TerpakaiCutiBulan:  last.MonthlyCapUsedYTD,
		SisaHakCutiBulan:   last.MonthlyCapRemaining,
		ProrateCutiBulan:   last.PaidLeaveProrateMonth,
		YTDProrateCuti:     last.YTDProrateDays,
		YTDQuotaTerpakai:   last.YTDQuotaUsedTotal,
	}, nil
}
