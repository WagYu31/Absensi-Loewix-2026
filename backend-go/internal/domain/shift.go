package domain

import (
	"fmt"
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
