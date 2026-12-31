package domain

import (
	"fmt"
	"strings"
	"time"
)

type ShiftInfo struct {
	Code              string `json:"code"`
	Name              string `json:"name"`
	Schedule          string `json:"schedule"`
	CheckInLimit      string `json:"check_in_limit"`
	MinCheckOutTime   string `json:"min_check_out_time"`
	IsPastCheckInLock bool   `json:"is_past_check_in_lock"`
	IsBeforeCheckOut  bool   `json:"is_before_check_out"`
	IsBypass          bool   `json:"is_bypass"`
}

func ShiftDisplayName(code string) string {
	switch code {
	case "P":
		return "Pagi"
	case "P8":
		return "Pagi (08:00)"
	case "M":
		return "Tengah"
	case "N", "S":
		return "Siang"
	case "T":
		return "Harco (HC)"
	case "TEST":
		return "Shift Testing (24 Jam)"
	default:
		if code == "" {
			return "Reguler"
		}
		return code
	}
}

func ResolveShiftInfo(shiftCode, nip string, now time.Time) ShiftInfo {
	isBypass := shiftCode == "TEST" || nip == "TEST001"
	isSaturday := now.Weekday() == time.Saturday

	schedule := "09.00 - 18.00"
	limitH, limitM := 10, 0
	minOutH := 15
	if isSaturday {
		minOutH = 13
	}

	if isBypass {
		schedule = "Bisa Masuk & Pulang Kapan Saja (Test Mode)"
		limitH, limitM = 23, 59
	} else if isSaturday {
		if shiftCode == "P8" {
			schedule = "08.00 - 13.00"
			limitH, limitM = 9, 0
		} else {
			schedule = "08.30 - 13.00"
			limitH, limitM = 9, 30
		}
	} else {
		switch shiftCode {
		case "P":
			schedule = "07.00 - 16.00"
			limitH, limitM = 8, 0
		case "P8":
			schedule = "08.00 - 17.00"
			limitH, limitM = 9, 0
		case "M":
			schedule = "08.30 - 17.30"
			limitH, limitM = 9, 30
		case "N":
			schedule = "09.00 - 18.00"
			limitH, limitM = 10, 0
		case "S":
			schedule = "09.30 - 18.30"
			limitH, limitM = 10, 30
		case "T":
			schedule = "09.10 - 18.00"
			limitH, limitM = 10, 10
		default:
			schedule = "09.00 - 18.00"
			limitH, limitM = 10, 0
		}
	}

	currH, currM, _ := now.Clock()
	isPastCheckIn := !isBypass && (currH > limitH || (currH == limitH && currM >= limitM))
	isBeforeCheckOut := !isBypass && currH < minOutH

	return ShiftInfo{
		Code:              shiftCode,
		Name:              ShiftDisplayName(shiftCode),
		Schedule:          schedule,
		CheckInLimit:      fmt.Sprintf("%02d:%02d", limitH, limitM),
		MinCheckOutTime:   fmt.Sprintf("%02d:00", minOutH),
		IsPastCheckInLock: isPastCheckIn,
		IsBeforeCheckOut:  isBeforeCheckOut,
		IsBypass:          isBypass,
	}
}

// LateMinutesForScan menghitung menit keterlambatan sesuai logika karyawan/data.php.
func LateMinutesForScan(shiftCode string, scanTime time.Time) int {
	effectiveShift := shiftCode
	if scanTime.Weekday() == time.Saturday {
		switch effectiveShift {
		case "T":
			effectiveShift = "TW"
		case "P8":
			effectiveShift = "P8W"
		default:
			effectiveShift = "W"
		}
	}

	var expectedH, expectedM int
	switch effectiveShift {
	case "P":
		expectedH, expectedM = 7, 0
	case "P8", "P8W":
		expectedH, expectedM = 8, 0
	case "M", "W":
		expectedH, expectedM = 8, 30
	case "S", "T", "TW":
		expectedH, expectedM = 9, 30
	default:
		expectedH, expectedM = 9, 0
	}

	expected := time.Date(
		scanTime.Year(), scanTime.Month(), scanTime.Day(),
		expectedH, expectedM, 0, 0, scanTime.Location(),
	)
	if scanTime.After(expected) {
		return int(scanTime.Sub(expected).Seconds() / 60)
	}
	return 0
}

// ShiftStandardEndMinutes mengembalikan jam pulang standar shift dalam menit sejak 00:00 WIB.
func ShiftStandardEndMinutes(shiftCode string, dt time.Time) int {
	if dt.Weekday() == time.Saturday {
		if shiftCode == "T" || shiftCode == "TW" {
			return 14 * 60 // 14:00
		}
		return 13 * 60 // 13:00
	}
	switch shiftCode {
	case "P":
		return 16 * 60 // 16:00
	case "P8":
		return 17 * 60 // 17:00
	case "M":
		return 17*60 + 30 // 17:30
	case "S":
		return 18*60 + 30 // 18:30
	case "N", "T":
		return 18 * 60 // 18:00
	default:
		return 18 * 60 // 18:00
	}
}

// FieldStandardEndMinutes mengembalikan jam pulang dasar kunjungan lapangan:
//   - Sales: pukul 18:00 WIB pada Senin–Jumat, pukul 13:00 WIB pada Sabtu.
//   - Teknisi (lainnya): mengikuti ShiftStandardEndMinutes (Shift M 17:30, Sabtu 13:00).
func FieldStandardEndMinutes(source, shiftCode string, dt time.Time) int {
	if strings.EqualFold(strings.TrimSpace(source), "sales") {
		if dt.Weekday() == time.Saturday {
			return 13 * 60 // 13:00
		}
		return 18 * 60 // 18:00
	}
	return ShiftStandardEndMinutes(shiftCode, dt)
}

// MinFieldCheckOutMinutes menghitung batas minimal jam pulang lapangan (default Teknisi / shift).
func MinFieldCheckOutMinutes(shiftCode, nip string, dt time.Time, distKm float64) (minMinutes int, tierLabel string) {
	return MinFieldCheckOutMinutesForSource("teknisi", shiftCode, nip, dt, distKm)
}

// MinFieldCheckOutMinutesForSource menghitung batas minimal jam pulang lapangan (dalam menit sejak 00:00)
// sesuai Opsi A berdasarkan jarak lurus GPS lokasi customer dari Kantor PIK:
//   - Dekat (< 15 km): buffer 0 menit (Teknisi >= 17:30, Sales >= 18:00, Sabtu >= 13:00)
//   - Menengah (15 - < 25 km): buffer 60 menit (Teknisi >= 16:30, Sales >= 17:00, Sabtu >= 12:00)
//   - Jauh (25 - 40 km, mis. Depok/Bekasi): buffer 90 menit (Teknisi >= 16:00, Sales >= 16:30, Sabtu >= 11:30)
//   - Luar Kota (> 40 km, mis. Bogor/Cikarang): buffer 120 menit (Teknisi >= 15:30, Sales >= 16:00, Sabtu >= 11:15)
//
// Selalu dijaga minimal pukul 11:15 (675 menit) agar tidak pernah terkena filter error pulang (< 11:00).
func MinFieldCheckOutMinutesForSource(source, shiftCode, nip string, dt time.Time, distKm float64) (minMinutes int, tierLabel string) {
	if shiftCode == "TEST" || nip == "TEST001" {
		return 0, "Test Bypass"
	}
	baseEnd := FieldStandardEndMinutes(source, shiftCode, dt)
	buffer := 0
	switch {
	case distKm > 40.0:
		buffer = 120
		tierLabel = "Luar Kota >40km"
	case distKm >= 25.0:
		buffer = 90
		tierLabel = "Jauh 25-40km"
	case distKm >= 15.0:
		buffer = 60
		tierLabel = "Menengah 15-25km"
	default:
		buffer = 0
		tierLabel = "Dekat <15km"
	}
	minOut := baseEnd - buffer
	const safeFloor = 11*60 + 15 // 11:15 WIB
	if minOut < safeFloor {
		minOut = safeFloor
	}
	return minOut, tierLabel
}
