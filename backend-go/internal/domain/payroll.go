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

// ComputeLeavePenalty menghitung denda cuti sesuai rumus slip-gaji.php / data.php / penggajian.php.
func ComputeLeavePenalty(gajiPokok, tunjanganJabatan, tmk float64, jatah, cutiYTD, cutiBulanLalu int) (int, float64) {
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
	denda := (gajiPokok + tunjanganJabatan + tmk) / 26.0 * float64(hariDenda)
	return hariDenda, denda
}

// LastSaturdayOfMonth mengembalikan hari Sabtu terakhir di bulan & tahun yang diberikan.
func LastSaturdayOfMonth(year int, month time.Month, loc *time.Location) time.Time {
	d := time.Date(year, month+1, 0, 0, 0, 0, 0, loc)
	for d.Weekday() != time.Saturday {
		d = d.AddDate(0, 0, -1)
	}
	return d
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
