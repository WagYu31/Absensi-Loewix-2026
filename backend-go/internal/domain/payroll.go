package domain

import (
	"fmt"
	"math"
	"strings"
	"time"
)

// TunjanganMasaKerja menghitung TMK sesuai karyawan/data.php.
func TunjanganMasaKerja(tanggalMasuk, now time.Time) float64 {
	if tanggalMasuk.IsZero() || tanggalMasuk.After(now) {
		return 0
	}
	years, months := diffYearsMonths(tanggalMasuk, now)
	lamaKerja := years*12 + months

	switch {
	case lamaKerja < 12:
		return 0
	case lamaKerja < 24:
		return 100000
	case lamaKerja < 36:
		return 200000
	case lamaKerja < 48:
		return 300000
	case lamaKerja < 60:
		return 400000
	case lamaKerja < 120:
		return 500000
	case lamaKerja < 180:
		return 1000000
	default:
		return 1500000
	}
}

func diffYearsMonths(from, to time.Time) (int, int) {
	y1, m1, d1 := from.Date()
	y2, m2, d2 := to.Date()

	years := y2 - y1
	months := int(m2) - int(m1)
	if d2 < d1 {
		months--
	}
	if months < 0 {
		years--
		months += 12
	}
	if years < 0 {
		return 0, 0
	}
	return years, months
}

// CountWorkdays menghitung jumlah hari kerja (tidak termasuk Minggu dan tanggal merah) pada rentang inklusif [start, end].
func CountWorkdays(start, end time.Time, holidays map[string]bool) int {
	if start.IsZero() || end.IsZero() || start.After(end) {
		return 0
	}
	count := 0
	for d := start; !d.After(end); d = d.AddDate(0, 0, 1) {
		if d.Weekday() == time.Sunday {
			continue
		}
		if holidays[d.Format("2006-01-02")] {
			continue
		}
		count++
	}
	return count
}

const (
	// AttendanceLeaveCutoffYear adalah tahun awal berlakunya kebijakan konversi telat/lupa absen ke potongan cuti.
	AttendanceLeaveCutoffYear = 2027
	// MinutesPerLeaveDay adalah nilai 1 hari cuti dalam menit keterlambatan (8 jam kerja).
	MinutesPerLeaveDay = 480
	// AnnualBonusFreeDays2027 adalah tambahan 3 hari free di atas 12 cuti tahunan (total 15 hari).
	AnnualBonusFreeDays2027 = 3
	// PostQuotaFreeLateMinutes adalah jatah gratis 300 menit keterlambatan yang aktif setelah 15 hari cuti habis.
	PostQuotaFreeLateMinutes = 300
	// LeaveRequestMonthlyBuffer2027 adalah buffer +2 untuk batas pengajuan cuti bulanan (Jan=3, Feb=4, Mar=5, Apr-Des=6 hr/bln).
	LeaveRequestMonthlyBuffer2027 = 2
	// LeaveRequestMonthlyMaxCap2027 adalah batas maksimal pengajuan cuti per bulan (6 hari/bulan mulai April).
	LeaveRequestMonthlyMaxCap2027 = 6
)

// MonthlyLeaveRequestCap mengembalikan batas maksimal pengambilan cuti per bulan (>= 2027: Bln 1=3, Bln 2=4, Bln 3=5, Bln 4..12=6 hr/bln).
func MonthlyLeaveRequestCap(effectiveQuota, year, month int) int {
	if effectiveQuota <= 0 {
		return 0
	}
	if !IsAttendanceLeaveRuleActive(year) || month < 1 {
		return effectiveQuota
	}
	cap := min(LeaveRequestMonthlyMaxCap2027, month+LeaveRequestMonthlyBuffer2027)
	if cap > effectiveQuota {
		return effectiveQuota
	}
	return cap
}

// IsAttendanceLeaveRuleActive mengembalikan true jika periode absensi mengikuti aturan baru (>= 1 Jan 2027).
func IsAttendanceLeaveRuleActive(year int) bool {
	return year >= AttendanceLeaveCutoffYear
}

// EffectiveAnnualLeaveQuota mengembalikan jatah cuti efektif per tahun untuk karyawan memenuhi masa kerja.
// Mulai 2027: 12 cuti tahunan + 3 hari free = 15 hari (tidak mendobel jika admin sudah mengisi >= 15).
func EffectiveAnnualLeaveQuota(globalJatah, year int, eligibleSixMonths bool) int {
	if !eligibleSixMonths {
		return 0
	}
	if !IsAttendanceLeaveRuleActive(year) {
		return globalJatah
	}
	if globalJatah <= 0 {
		return 12 + AnnualBonusFreeDays2027
	}
	if globalJatah <= 12 {
		return globalJatah + AnnualBonusFreeDays2027
	}
	return globalJatah
}

// MonthlyLeaveLedgerInput adalah input bulanan untuk simulasi kronologis cuti, free 300m, dan denda gaji.
type MonthlyLeaveLedgerInput struct {
	Year                 int
	Month                int
	EffectiveQuota       int
	EligibleForPostQuota bool
	PrevYearTailOverflow int
	PaidLeaveDays        int
	RawLateMinutes       int
	MissingCheckInCount  int
	IsYearEndTail        bool
}

// MonthlyLeaveLedgerResult adalah hasil bulanan lengkap setelah memperhitungkan metode +2, 12+3 cuti, 480m, carry-over, dan free 300m.
type MonthlyLeaveLedgerResult struct {
	Year                    int
	Month                   int
	EffectiveQuota          int
	MonthlyCapCumulative    int
	MonthlyCapUsedYTD       int
	MonthlyCapRemaining     int
	RawLateMinutes          int
	CarryInMinutes          int
	TotalMinutes            int
	LeaveFromLate           int
	CarryOutMinutes         int
	MissingCheckIn          int
	PaidLeaveDays           int
	PaidLeaveCoveredMonth   int
	PaidLeaveProrateMonth   int
	TotalLeaveAbsensi       int
	QuotaRemaining          int
	SisaCutiTahun           int
	YTDQuotaUsedTotal       int
	YTDProrateDays          int
	Free300Active           bool
	Free300UsedMonth        int
	Free300Remaining        int
	OverflowDaysMonth       int
}

// SimulateYearlyLeaveLedger menjalankan simulasi berurutan lintas bulan/tahun.
func SimulateYearlyLeaveLedger(inputs []MonthlyLeaveLedgerInput) []MonthlyLeaveLedgerResult {
	out := make([]MonthlyLeaveLedgerResult, 0, len(inputs))
	var (
		carry                 int
		currYear              = -1
		quotaRem              int
		free300Rem            int
		ytdOverflowAfterQuota int
		ytdProrateDays        int
	)

	for _, in := range inputs {
		if in.Year != currYear {
			currYear = in.Year
			carry = 0
			quotaRem = in.EffectiveQuota
			ytdOverflowAfterQuota = 0
			ytdProrateDays = 0
			if in.EligibleForPostQuota && IsAttendanceLeaveRuleActive(in.Year) {
				free300Rem = PostQuotaFreeLateMinutes
			} else {
				free300Rem = 0
			}
		}

		rawLate := max(0, in.RawLateMinutes)
		missIn := max(0, in.MissingCheckInCount)
		paidLeave := max(0, in.PaidLeaveDays)
		totalMenit := carry + rawLate
		overflow := max(0, in.PrevYearTailOverflow)

		// 1. Batas bulanan (Jan=3, Feb=4, Mar=5, Apr..Des=6 hr/bln) berlaku gabungan untuk:
		//    pengajuan cuti + lupa absen masuk + konversi telat 480 menit.
		monthlyCap := MonthlyLeaveRequestCap(in.EffectiveQuota, in.Year, in.Month)
		monthUsedFromCap := 0
		if in.IsYearEndTail && len(out) > 0 && out[len(out)-1].Year == in.Year && out[len(out)-1].Month == 12 {
			monthUsedFromCap = out[len(out)-1].MonthlyCapUsedYTD
		}

		consumeFromMonthlyAndAnnual := func(days int) (covered int, overCap int, overQuota int) {
			if days <= 0 {
				return 0, 0, 0
			}
			availCap := max(0, monthlyCap-monthUsedFromCap)
			desiredWithinCap := min(days, availCap)
			covered = min(quotaRem, desiredWithinCap)
			overQuota = desiredWithinCap - covered
			overCap = days - desiredWithinCap

			quotaRem -= covered
			monthUsedFromCap += covered
			ytdOverflowAfterQuota += overQuota
			return covered, overCap, overQuota
		}

		coveredPaid, overCapPaid, overQuotaPaid := consumeFromMonthlyAndAnnual(paidLeave)
		proratePaid := overCapPaid + overQuotaPaid
		overflow += proratePaid

		// 2. Lupa absen masuk juga memakai sisa batas bulanan & sisa kuota tahunan 15 hari.
		if missIn > 0 {
			_, overCapMiss, overQuotaMiss := consumeFromMonthlyAndAnnual(missIn)
			overflow += overCapMiss + overQuotaMiss
		}

		// 3. Konversi keterlambatan 480 menit = 1 hari cuti selama kuota tahunan & batas bulan masih ada.
		cutiTelat := 0
		remMenit := totalMenit
		for remMenit >= MinutesPerLeaveDay && quotaRem > 0 && monthUsedFromCap < monthlyCap {
			remMenit -= MinutesPerLeaveDay
			quotaRem--
			monthUsedFromCap++
			cutiTelat++
		}

		// 4. Penanganan sisa menit:
		//    - Jika kuota 15 hari SUDAH HABIS (quotaRem == 0): aktifkan Free 300 menit, kelebihannya pro-rate.
		//    - Jika kuota tahunan masih ada (>0) tetapi batas bulan (3/4/5/6) SUDAH HABIS: tiap 480m langsung kena pro-rate.
		free300Active := in.EligibleForPostQuota && quotaRem <= 0
		free300Used := 0
		if quotaRem <= 0 && remMenit > 0 {
			if free300Rem > 0 {
				absorb := min(remMenit, free300Rem)
				free300Rem -= absorb
				remMenit -= absorb
				free300Used = absorb
			}
			if remMenit >= MinutesPerLeaveDay {
				extraDays := remMenit / MinutesPerLeaveDay
				remMenit = remMenit % MinutesPerLeaveDay
				cutiTelat += extraDays
				overflow += extraDays
				ytdOverflowAfterQuota += extraDays
			}
		} else if monthUsedFromCap >= monthlyCap && remMenit >= MinutesPerLeaveDay {
			extraDays := remMenit / MinutesPerLeaveDay
			remMenit = remMenit % MinutesPerLeaveDay
			cutiTelat += extraDays
			overflow += extraDays
		}

		ytdProrateDays += overflow

		sisaTahun := quotaRem - ytdOverflowAfterQuota
		ytdQuotaUsed := in.EffectiveQuota - sisaTahun
		monthlyCapRem := min(quotaRem, max(0, monthlyCap-monthUsedFromCap))

		out = append(out, MonthlyLeaveLedgerResult{
			Year:                  in.Year,
			Month:                 in.Month,
			EffectiveQuota:        in.EffectiveQuota,
			MonthlyCapCumulative:  monthlyCap,
			MonthlyCapUsedYTD:     monthUsedFromCap,
			MonthlyCapRemaining:   monthlyCapRem,
			RawLateMinutes:        rawLate,
			CarryInMinutes:        carry,
			TotalMinutes:          totalMenit,
			LeaveFromLate:         cutiTelat,
			CarryOutMinutes:       remMenit,
			MissingCheckIn:        missIn,
			PaidLeaveDays:         paidLeave,
			PaidLeaveCoveredMonth: coveredPaid,
			PaidLeaveProrateMonth: proratePaid,
			TotalLeaveAbsensi:     cutiTelat + missIn,
			QuotaRemaining:        quotaRem,
			SisaCutiTahun:         sisaTahun,
			YTDQuotaUsedTotal:     ytdQuotaUsed,
			YTDProrateDays:        ytdProrateDays,
			Free300Active:         free300Active,
			Free300UsedMonth:      free300Used,
			Free300Remaining:      free300Rem,
			OverflowDaysMonth:     overflow,
		})
		carry = remMenit
	}
	return out
}

// MonthlyAttendanceRaw adalah input akumulasi mentah per bulan untuk perhitungan konversi cuti.
type MonthlyAttendanceRaw struct {
	Year              int
	Month             int
	RawLateMinutes    int
	MissingPunchCount int
}

// MonthlyAttendanceLeaveResult menyimpan hasil konversi keterlambatan (480m = 1 cuti, sisa carry-over)
// dan lupa absen (1x = 1 cuti) untuk satu bulan.
type MonthlyAttendanceLeaveResult struct {
	Year               int
	Month              int
	RawLateMinutes     int
	CarryInMinutes     int
	TotalMinutes       int
	LeaveFromLate      int
	CarryOutMinutes    int
	MissingPunchCount  int
	TotalLeaveDeducted int
}

// ComputeSequentialLeaveConversion menghitung konversi menit telat & lupa absen secara berurutan per bulan.
// Aturan mulai Jan 2027: tidak ada kuota gratis telat; 480 menit = 1 cuti; sisa < 480 menit dibawa ke bulan berikutnya;
// lupa absen masuk = potong 1 hari cuti (lupa absen pulang tidak memotong cuti).
func ComputeSequentialLeaveConversion(months []MonthlyAttendanceRaw) []MonthlyAttendanceLeaveResult {
	out := make([]MonthlyAttendanceLeaveResult, 0, len(months))
	carry := 0
	for _, m := range months {
		rawLate := m.RawLateMinutes
		if rawLate < 0 {
			rawLate = 0
		}
		missing := m.MissingPunchCount
		if missing < 0 {
			missing = 0
		}
		totalMenit := carry + rawLate
		leaveLate := totalMenit / MinutesPerLeaveDay
		carryOut := totalMenit % MinutesPerLeaveDay
		out = append(out, MonthlyAttendanceLeaveResult{
			Year:               m.Year,
			Month:              m.Month,
			RawLateMinutes:     rawLate,
			CarryInMinutes:     carry,
			TotalMinutes:       totalMenit,
			LeaveFromLate:      leaveLate,
			CarryOutMinutes:    carryOut,
			MissingPunchCount:  missing,
			TotalLeaveDeducted: leaveLate + missing,
		})
		carry = carryOut
	}
	return out
}

// ComputeLeavePenaltyForYear menghitung denda cuti dengan dasar dan pembagi hari kerja sesuai tahun periode absensi
// (mulai tahun >= 2027 menggunakan Gaji Pokok / 25 hari kerja, sedangkan tahun <= 2026 tetap (Gaji + Tunj + TMK) / 26).
func ComputeLeavePenaltyForYear(year int, gajiPokok, tunjanganJabatan, tmk float64, jatah, cutiYTD, cutiBulanLalu int) (int, float64) {
	sisaSebelum := jatah - (cutiYTD - cutiBulanLalu)
	hariDenda := 0
	if sisaSebelum < cutiBulanLalu {
		sisaPositif := sisaSebelum
		if sisaPositif < 0 {
			sisaPositif = 0
		}
		hariDenda = cutiBulanLalu - sisaPositif
	}
	if hariDenda <= 0 {
		return 0, 0
	}
	if IsAttendanceLeaveRuleActive(year) {
		return hariDenda, gajiPokok / 25.0 * float64(hariDenda)
	}
	denda := (gajiPokok + tunjanganJabatan + tmk) / 26.0 * float64(hariDenda)
	return hariDenda, denda
}

// ComputeLeavePenalty menghitung denda cuti dengan pembagi default 26 hari kerja (aturan <= 2026).
func ComputeLeavePenalty(gajiPokok, tunjanganJabatan, tmk float64, jatah, cutiYTD, cutiBulanLalu int) (int, float64) {
	return ComputeLeavePenaltyForYear(2026, gajiPokok, tunjanganJabatan, tmk, jatah, cutiYTD, cutiBulanLalu)
}

// LastSaturdayOfMonth mengembalikan hari Sabtu terakhir di bulan & tahun yang diberikan.
func LastSaturdayOfMonth(year int, month time.Month, loc *time.Location) time.Time {
	d := time.Date(year, month+1, 0, 0, 0, 0, 0, loc)
	for d.Weekday() != time.Saturday {
		d = d.AddDate(0, 0, -1)
	}
	return d
}

// PayrollCycleCutoffDate mengembalikan tanggal tutup buku H-3 sebelum Sabtu terakhir (hari Rabu).
func PayrollCycleCutoffDate(year int, month time.Month, loc *time.Location) time.Time {
	return LastSaturdayOfMonth(year, month, loc).AddDate(0, 0, -3)
}

// PayrollCycleWindow mengembalikan rentang [start, end] inklusif untuk siklus absensi & cuti pada (year, month).
// Untuk <= 2026: tanggal 1 s/d akhir bulan kalender.
// Untuk >= 2027:
//   - Bulan 1 (Januari): 1 Jan YYYY s/d Rabu H-3 sebelum Sabtu gajian Januari.
//   - Bulan 2..12: Kamis (H-2 bulan lalu) s/d Rabu (H-3 sebelum Sabtu gajian bulan ini).
func PayrollCycleWindow(year, month int, loc *time.Location) (start, end time.Time) {
	if !IsAttendanceLeaveRuleActive(year) {
		s := time.Date(year, time.Month(month), 1, 0, 0, 0, 0, loc)
		e := s.AddDate(0, 1, -1)
		return s, e
	}
	end = PayrollCycleCutoffDate(year, time.Month(month), loc)
	if month <= 1 {
		start = time.Date(year, time.January, 1, 0, 0, 0, 0, loc)
	} else {
		prevCut := PayrollCycleCutoffDate(year, time.Month(month-1), loc)
		start = prevCut.AddDate(0, 0, 1)
	}
	return start, end
}

// FormatRupiah memformat angka ke "Rp 5.200.000".
func FormatRupiah(amount float64) string {
	rounded := int64(math.Round(amount))
	neg := rounded < 0
	if neg {
		rounded = -rounded
	}
	raw := fmt.Sprintf("%d", rounded)
	var b strings.Builder
	rem := len(raw) % 3
	if rem > 0 {
		b.WriteString(raw[:rem])
		if len(raw) > rem {
			b.WriteByte('.')
		}
	}
	for i := rem; i < len(raw); i += 3 {
		b.WriteString(raw[i : i+3])
		if i+3 < len(raw) {
			b.WriteByte('.')
		}
	}
	if neg {
		return "Rp -" + b.String()
	}
	return "Rp " + b.String()
}

var IndonesianMonths = [...]string{
	"", "Januari", "Februari", "Maret", "April", "Mei", "Juni",
	"Juli", "Agustus", "September", "Oktober", "November", "Desember",
}

var IndonesianDays = map[time.Weekday]string{
	time.Sunday:    "Minggu",
	time.Monday:    "Senin",
	time.Tuesday:   "Selasa",
	time.Wednesday: "Rabu",
	time.Thursday:  "Kamis",
	time.Friday:    "Jumat",
	time.Saturday:  "Sabtu",
}

func FormatDateID(t time.Time) string {
	return fmt.Sprintf("%02d %s %d", t.Day(), IndonesianMonths[int(t.Month())], t.Year())
}
