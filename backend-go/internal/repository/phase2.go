package repository

import (
	"context"
	"database/sql"
	"fmt"
	"html"
	"net/url"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"time"

	"absensi-api/internal/domain"
)

// ==================== SLIP GAJI ====================

type PayslipLineItem struct {
	Deskripsi       string  `json:"deskripsi"`
	Jumlah          float64 `json:"jumlah"`
	JumlahFormatted string  `json:"jumlah_formatted"`
}

type PayslipLeaveMeta struct {
	Jatah                  int  `json:"jatah"`
	TerpakaiYTD            int  `json:"terpakai_ytd"`
	TerpakaiBulanLalu      int  `json:"terpakai_bulan_lalu"`
	HariKenaDenda          int  `json:"hari_kena_denda"`
	IsNewRule              bool `json:"is_new_rule"`
	PotongAbsensiBulanLalu int  `json:"potong_absensi_bulan_lalu"`
	SisaMenitCarry         int  `json:"sisa_menit_carry"`
	Free300Active          bool `json:"free_300_aktif"`
	Free300Remaining       int  `json:"free_300_sisa"`
}

type PayslipResponse struct {
	Bulan                       int               `json:"bulan"`
	Tahun                       int               `json:"tahun"`
	PeriodeLabel                string            `json:"periode_label"`
	TanggalBayar                string            `json:"tanggal_bayar"`
	Nama                        string            `json:"nama"`
	NIK                         string            `json:"nik"`
	NIP                         string            `json:"nip"`
	Jabatan                     string            `json:"jabatan"`
	NamaBank                    string            `json:"nama_bank"`
	NomorRekening               string            `json:"nomor_rekening"`
	Pendapatan                  []PayslipLineItem `json:"pendapatan"`
	Potongan                    []PayslipLineItem `json:"potongan"`
	SubtotalPendapatan          float64           `json:"subtotal_pendapatan"`
	SubtotalPendapatanFormatted string            `json:"subtotal_pendapatan_formatted"`
	SubtotalPotongan            float64           `json:"subtotal_potongan"`
	SubtotalPotonganFormatted   string            `json:"subtotal_potongan_formatted"`
	GajiBersih                  float64           `json:"gaji_bersih"`
	GajiBersihFormatted         string            `json:"gaji_bersih_formatted"`
	InfoCuti                    PayslipLeaveMeta  `json:"info_cuti"`
}

func (r *MySQLRepo) computeLegacyMonthLeavePenalty(
	ctx context.Context,
	emp *Employee,
	targetYear, targetMonth int,
	gajiPokok, tunJabatan, tmk float64,
	loc *time.Location,
) (jatah, cutiYTD, cutiMonth, hariDenda int, dendaRp float64) {
	monthStart := time.Date(targetYear, time.Month(targetMonth), 1, 0, 0, 0, 0, loc)
	monthEnd := monthStart.AddDate(0, 1, -1)
	yearStart := time.Date(targetYear, time.January, 1, 0, 0, 0, 0, loc)

	var tglMasukDT time.Time
	if emp.TanggalMasuk != "" && emp.TanggalMasuk != "0000-00-00" {
		tglMasukDT, _ = time.ParseInLocation("2006-01-02", emp.TanggalMasuk[:min(10, len(emp.TanggalMasuk))], loc)
	}
	_ = r.db.QueryRowContext(ctx, `SELECT COALESCE(jumlah, 0) FROM jatah_cuti_tahunan WHERE tahun = ? LIMIT 1`, targetYear).Scan(&jatah)
	if tglMasukDT.IsZero() || tglMasukDT.AddDate(0, 6, 0).After(monthEnd) {
		jatah = 0
	}

	holidays := r.loadHolidays(ctx, targetYear, targetYear)
	rowsCuti, err := r.db.QueryContext(
		ctx,
		`SELECT DATE_FORMAT(tgl_mulai, '%Y-%m-%d'), DATE_FORMAT(tgl_selesai, '%Y-%m-%d')
		 FROM cuti
		 WHERE nip = ? AND verif = 'Disetujui' AND potong_gaji = 1
		   AND deleted_at IS NULL
		   AND tgl_selesai >= ? AND tgl_mulai <= ?`,
		emp.NIP, yearStart.Format("2006-01-02"), monthEnd.Format("2006-01-02"),
	)
	if err == nil {
		defer rowsCuti.Close()
		for rowsCuti.Next() {
			var sStr, eStr string
			if rowsCuti.Scan(&sStr, &eStr) != nil {
				continue
			}
			sDT, err1 := time.ParseInLocation("2006-01-02", sStr, loc)
			eDT, err2 := time.ParseInLocation("2006-01-02", eStr, loc)
			if err1 != nil || err2 != nil {
				continue
			}
			sYTD := sDT
			if sYTD.Before(yearStart) {
				sYTD = yearStart
			}
			eYTD := eDT
			if eYTD.After(monthEnd) {
				eYTD = monthEnd
			}
			cutiYTD += domain.CountWorkdays(sYTD, eYTD, holidays)

			sBln := sDT
			if sBln.Before(monthStart) {
				sBln = monthStart
			}
			cutiMonth += domain.CountWorkdays(sBln, eYTD, holidays)
		}
	}

	hariDenda, dendaRp = domain.ComputeLeavePenaltyForYear(targetYear, gajiPokok, tunJabatan, tmk, jatah, cutiYTD, cutiMonth)
	return jatah, cutiYTD, cutiMonth, hariDenda, dendaRp
}

func (r *MySQLRepo) GetPayslip(ctx context.Context, emp *Employee, year, month int, now time.Time) (*PayslipResponse, error) {
	loc := now.Location()
	periodStart := time.Date(year, time.Month(month), 1, 0, 0, 0, 0, loc)
	prevMonthStart := periodStart.AddDate(0, -1, 0)
	prevYear, prevMonthEnum, _ := prevMonthStart.Date()

	var totalGanti, totalBonus, totalDenda, totalCashbon float64
	_ = r.db.QueryRowContext(
		ctx,
		`SELECT
			COALESCE((SELECT SUM(jumlah) FROM tunjangan_lainnya WHERE nip = ? AND MONTH(tanggal) = ? AND YEAR(tanggal) = ? AND ket1 = 'ganti'), 0),
			COALESCE((SELECT SUM(jumlah) FROM tunjangan_lainnya WHERE nip = ? AND MONTH(tanggal) = ? AND YEAR(tanggal) = ? AND ket1 = 'bonus'), 0),
			COALESCE((SELECT SUM(jumlah) FROM denda WHERE nip = ? AND MONTH(tanggal) = ? AND YEAR(tanggal) = ?), 0),
			COALESCE((SELECT SUM(bayar) FROM bayar_cashbon WHERE nip = ? AND MONTH(tanggal) = ? AND YEAR(tanggal) = ?), 0)`,
		emp.NIP, month, year,
		emp.NIP, month, year,
		emp.NIP, month, year,
		emp.NIP, month, year,
	).Scan(&totalGanti, &totalBonus, &totalDenda, &totalCashbon)

	var rincianGaji, rincianTunJabatan float64
	_ = r.db.QueryRowContext(
		ctx,
		`SELECT COALESCE(gaji, 0), COALESCE(tunjangan_jabatan, 0)
		 FROM rincian_gaji
		 WHERE nip = ? AND MONTH(tanggal) = ? AND YEAR(tanggal) = ?
		 LIMIT 1`,
		emp.NIP, month, year,
	).Scan(&rincianGaji, &rincianTunJabatan)

	gajiPokok := emp.GajiPokok
	if rincianGaji != 0 {
		gajiPokok = rincianGaji
	}
	tunJabatan := rincianTunJabatan
	gajiMingguan := 0.0
	if emp.JenisGaji == "mingguan" {
		gajiMingguan = emp.Gaji1
	}

	var tglMasukDT time.Time
	if emp.TanggalMasuk != "" && emp.TanggalMasuk != "0000-00-00" {
		tglMasukDT, _ = time.ParseInLocation("2006-01-02", emp.TanggalMasuk[:min(10, len(emp.TanggalMasuk))], loc)
	}
	tmk := domain.TunjanganMasaKerja(tglMasukDT, now)

	// <= Des 2026: pakai M-1 (/ 26)
	// Jan 2027 (transisi): GABUNG kelebihan cuti Des 2026 (/ 26) + pro-rate berjalan Jan 2027 (Gapok / 25)
	// >= Feb 2027: langsung potong bulan berjalan itu juga (year, month) dengan Gapok / 25
	isNewPayslipRule := domain.IsAttendanceLeaveRuleActive(year)
	isCombinedJan2027 := year == domain.AttendanceLeaveCutoffYear && month == 1
	var (
		jatah                  int
		cutiYTD                int
		cutiPrevMonth          int
		potongAbsensiBulanLalu int
		sisaMenitCarrySlip     int
		free300ActiveSlip      bool
		free300RemSlip         int
		hariDendaLegacy        int
		dendaCutiLegacy        float64
		hariDendaNew           int
		dendaCutiNew           float64
		hariDenda              int
		dendaCuti              float64
	)

	if !isNewPayslipRule {
		jatah, cutiYTD, cutiPrevMonth, hariDenda, dendaCuti = r.computeLegacyMonthLeavePenalty(
			ctx, emp, prevYear, int(prevMonthEnum), gajiPokok, tunJabatan, tmk, loc,
		)
	} else {
		if isCombinedJan2027 {
			_, _, _, hariDendaLegacy, dendaCutiLegacy = r.computeLegacyMonthLeavePenalty(
				ctx, emp, domain.AttendanceLeaveCutoffYear-1, 12, gajiPokok, tunJabatan, tmk, loc,
			)
		}
		cycleStart, cycleEnd := domain.PayrollCycleWindow(year, month, loc)
		holidaysCurr := r.loadHolidays(ctx, cycleStart.Year(), cycleEnd.Year())
		rowsCurrCuti, errCurr := r.db.QueryContext(
			ctx,
			`SELECT DATE_FORMAT(tgl_mulai, '%Y-%m-%d'), DATE_FORMAT(tgl_selesai, '%Y-%m-%d')
			 FROM cuti
			 WHERE nip = ? AND verif = 'Disetujui' AND potong_gaji = 1
			   AND deleted_at IS NULL
			   AND tgl_selesai >= ? AND tgl_mulai <= ?`,
			emp.NIP, cycleStart.Format("2006-01-02"), cycleEnd.Format("2006-01-02"),
		)
		if errCurr == nil {
			defer rowsCurrCuti.Close()
			for rowsCurrCuti.Next() {
				var sStr, eStr string
				if rowsCurrCuti.Scan(&sStr, &eStr) != nil {
					continue
				}
				sDT, err1 := time.ParseInLocation("2006-01-02", sStr, loc)
				eDT, err2 := time.ParseInLocation("2006-01-02", eStr, loc)
				if err1 != nil || err2 != nil {
					continue
				}
				if sDT.Before(cycleStart) {
					sDT = cycleStart
				}
				if eDT.After(cycleEnd) {
					eDT = cycleEnd
				}
				cutiPrevMonth += domain.CountWorkdays(sDT, eDT, holidaysCurr)
			}
		}

		if absPen, penErr := r.ComputeAttendancePenaltySummary(ctx, emp, year, month, now); penErr == nil && absPen != nil {
			jatah = absPen.JatahEfektif
			cutiYTD = absPen.YTDTotalTerpakai
			potongAbsensiBulanLalu = absPen.TotalLeaveDeducted
			cutiPrevMonth += potongAbsensiBulanLalu
			sisaMenitCarrySlip = absPen.CarryOutMinutes
			free300ActiveSlip = absPen.Free300Active
			free300RemSlip = absPen.Free300Remaining
			hariDendaNew = absPen.OverflowDaysMonth
			if hariDendaNew > 0 {
				dendaCutiNew = gajiPokok / 25.0 * float64(hariDendaNew)
			}
		}
		hariDenda = hariDendaLegacy + hariDendaNew
		dendaCuti = dendaCutiLegacy + dendaCutiNew
	}

	pendapatan := []PayslipLineItem{
		{Deskripsi: "Gaji Pokok", Jumlah: gajiPokok, JumlahFormatted: domain.FormatRupiah(gajiPokok)},
	}
	if tunJabatan > 0 {
		pendapatan = append(pendapatan, PayslipLineItem{Deskripsi: "Tunjangan Jabatan", Jumlah: tunJabatan, JumlahFormatted: domain.FormatRupiah(tunJabatan)})
	}
	if tmk > 0 {
		pendapatan = append(pendapatan, PayslipLineItem{Deskripsi: "Tunjangan Masa Kerja", Jumlah: tmk, JumlahFormatted: domain.FormatRupiah(tmk)})
	}
	if totalBonus > 0 {
		pendapatan = append(pendapatan, PayslipLineItem{Deskripsi: "Bonus", Jumlah: totalBonus, JumlahFormatted: domain.FormatRupiah(totalBonus)})
	}
	if totalGanti > 0 {
		pendapatan = append(pendapatan, PayslipLineItem{Deskripsi: "Pendapatan Lain (Ganti)", Jumlah: totalGanti, JumlahFormatted: domain.FormatRupiah(totalGanti)})
	}

	potongan := []PayslipLineItem{}
	if totalDenda > 0 {
		potongan = append(potongan, PayslipLineItem{Deskripsi: "Denda", Jumlah: totalDenda, JumlahFormatted: domain.FormatRupiah(totalDenda)})
	}
	if isCombinedJan2027 {
		if dendaCutiLegacy > 0 {
			descLeg := fmt.Sprintf("Denda Cuti Des 2026 (%d hari lebih)", hariDendaLegacy)
			potongan = append(potongan, PayslipLineItem{Deskripsi: descLeg, Jumlah: dendaCutiLegacy, JumlahFormatted: domain.FormatRupiah(dendaCutiLegacy)})
		}
		if dendaCutiNew > 0 {
			descNew := fmt.Sprintf("Denda Cuti Jan 2027 (%d hari lebih)", hariDendaNew)
			potongan = append(potongan, PayslipLineItem{Deskripsi: descNew, Jumlah: dendaCutiNew, JumlahFormatted: domain.FormatRupiah(dendaCutiNew)})
		}
	} else if dendaCuti > 0 {
		desc := fmt.Sprintf("Denda Cuti (%d hari lebih)", hariDenda)
		potongan = append(potongan, PayslipLineItem{Deskripsi: desc, Jumlah: dendaCuti, JumlahFormatted: domain.FormatRupiah(dendaCuti)})
	}
	if totalCashbon > 0 {
		potongan = append(potongan, PayslipLineItem{Deskripsi: "Bayar Cashbon", Jumlah: totalCashbon, JumlahFormatted: domain.FormatRupiah(totalCashbon)})
	}
	if gajiMingguan > 0 {
		potongan = append(potongan, PayslipLineItem{Deskripsi: "Gaji Mingguan Telah Dibayar", Jumlah: gajiMingguan, JumlahFormatted: domain.FormatRupiah(gajiMingguan)})
	}

	subPendapatan := 0.0
	for _, it := range pendapatan {
		subPendapatan += it.Jumlah
	}
	subPotongan := 0.0
	for _, it := range potongan {
		subPotongan += it.Jumlah
	}
	gajiBersih := subPendapatan - subPotongan
	payday := domain.LastSaturdayOfMonth(year, time.Month(month), loc)

	return &PayslipResponse{
		Bulan:                       month,
		Tahun:                       year,
		PeriodeLabel:                fmt.Sprintf("%s %d", domain.IndonesianMonths[month], year),
		TanggalBayar:                domain.FormatDateID(payday),
		Nama:                        emp.Nama,
		NIK:                         emp.NIK,
		NIP:                         emp.NIP,
		Jabatan:                     emp.Jabatan,
		NamaBank:                    emp.NamaBank,
		NomorRekening:               emp.NomorRekening,
		Pendapatan:                  pendapatan,
		Potongan:                    potongan,
		SubtotalPendapatan:          subPendapatan,
		SubtotalPendapatanFormatted: domain.FormatRupiah(subPendapatan),
		SubtotalPotongan:            subPotongan,
		SubtotalPotonganFormatted:   domain.FormatRupiah(subPotongan),
		GajiBersih:                  gajiBersih,
		GajiBersihFormatted:         domain.FormatRupiah(gajiBersih),
		InfoCuti: PayslipLeaveMeta{
			Jatah:                  jatah,
			TerpakaiYTD:            cutiYTD,
			TerpakaiBulanLalu:      cutiPrevMonth,
			HariKenaDenda:          hariDenda,
			IsNewRule:              isNewPayslipRule,
			PotongAbsensiBulanLalu: potongAbsensiBulanLalu,
			SisaMenitCarry:         sisaMenitCarrySlip,
			Free300Active:          free300ActiveSlip,
			Free300Remaining:       free300RemSlip,
		},
	}, nil
}

func (r *MySQLRepo) loadHolidays(ctx context.Context, y1, y2 int) map[string]bool {
	holidays := make(map[string]bool)
	rows, err := r.db.QueryContext(
		ctx,
		`SELECT DATE_FORMAT(tanggal_merah, '%Y-%m-%d')
		 FROM kalender_kerja
		 WHERE LOWER(COALESCE(libur, '')) = 'yes'
		   AND (YEAR(tanggal_merah) = ? OR YEAR(tanggal_merah) = ?)
		   AND deleted_at IS NULL`,
		y1, y2,
	)
	if err == nil {
		defer rows.Close()
		for rows.Next() {
			var dt string
			if rows.Scan(&dt) == nil && dt != "" {
				holidays[dt] = true
			}
		}
	}
	return holidays
}

// ==================== CUTI ====================

type LeaveStats struct {
	Tahun            int  `json:"tahun"`
	Jatah            int  `json:"jatah"`
	TerpakaiPotong   int  `json:"terpakai_potong"`
	TidakPotong      int  `json:"tidak_potong"`
	Sisa             int  `json:"sisa"`
	CutiHak          int  `json:"cuti_hak"`
	CutiKhusus       int  `json:"cuti_khusus"`
	CutiLainnya      int  `json:"cuti_lainnya"`
	IsNewRule        bool `json:"is_new_rule"`
	PotongAbsensi    int  `json:"potong_absensi"`
	PotongTelat      int  `json:"potong_telat"`
	PotongLupa       int  `json:"potong_lupa"`
	SisaMenitCarry   int  `json:"sisa_menit_carry"`
	Free300Active    bool `json:"free_300_aktif"`
	Free300Remaining int  `json:"free_300_sisa"`
	BatasBulanan     int  `json:"batas_cuti_bulanan"`
	TerpakaiBulanan  int  `json:"terpakai_cuti_bulanan"`
	SisaHakBulan     int  `json:"sisa_hak_cuti_bulan"`
	ProrateYTD       int  `json:"ytd_prorate_cuti"`
}

type LeaveItem struct {
	ID             int    `json:"id"`
	TglMulai       string `json:"tgl_mulai"`
	TglSelesai     string `json:"tgl_selesai"`
	TglMulaiID     string `json:"tgl_mulai_id"`
	TglSelesaiID   string `json:"tgl_selesai_id"`
	DurasiHari     int    `json:"durasi_hari"`
	Jenis          string `json:"jenis"`
	JenisLabel     string `json:"jenis_label"`
	Keterangan     string `json:"keterangan"`
	Verif          string `json:"verif"`
	PotongGaji     bool   `json:"potong_gaji"`
	BuktiURL       string `json:"bukti_url,omitempty"`
	CreatedAtLabel string `json:"created_at_label"`
}

type LeavesResponse struct {
	Stats LeaveStats  `json:"stats"`
	Items []LeaveItem `json:"items"`
}

func leaveTypeLabel(jenis string) string {
	switch strings.ToLower(strings.TrimSpace(jenis)) {
	case "hak":
		return "Cuti Hak"
	case "khusus":
		return "Cuti Khusus"
	case "dipotong":
		return "Cuti Lainnya"
	default:
		if jenis == "" {
			return "Cuti"
		}
		return strings.ToUpper(jenis[:1]) + jenis[1:]
	}
}

func (r *MySQLRepo) GetLeaves(ctx context.Context, emp *Employee, year int, now time.Time) (*LeavesResponse, error) {
	loc := now.Location()
	holidays := r.loadHolidays(ctx, year, year)

	globalJatah := 0
	_ = r.db.QueryRowContext(ctx, `SELECT COALESCE(jumlah, 0) FROM jatah_cuti_tahunan WHERE tahun = ? LIMIT 1`, year).Scan(&globalJatah)

	jatah := 0
	if emp.TanggalMasuk != "" && emp.TanggalMasuk != "0000-00-00" {
		if tglMasuk, err := time.ParseInLocation("2006-01-02", emp.TanggalMasuk[:min(10, len(emp.TanggalMasuk))], loc); err == nil {
			if !tglMasuk.AddDate(0, 6, 0).After(now) {
				jatah = globalJatah
			}
		}
	}

	stats := LeaveStats{Tahun: year, Jatah: jatah}

	yearStart := fmt.Sprintf("%04d-01-01", year)
	yearEnd := fmt.Sprintf("%04d-12-31", year)
	rowsStat, err := r.db.QueryContext(
		ctx,
		`SELECT DATE_FORMAT(tgl_mulai, '%Y-%m-%d'), DATE_FORMAT(tgl_selesai, '%Y-%m-%d'),
		        LOWER(COALESCE(jenis, '')), COALESCE(potong_gaji, 0)
		 FROM cuti
		 WHERE verif = 'Disetujui' AND deleted_at IS NULL
		   AND nip = ? AND tgl_selesai >= ? AND tgl_mulai <= ?`,
		emp.NIP, yearStart, yearEnd,
	)
	if err == nil {
		defer rowsStat.Close()
		for rowsStat.Next() {
			var sStr, eStr, jenis string
			var potong int
			if rowsStat.Scan(&sStr, &eStr, &jenis, &potong) != nil {
				continue
			}
			sDT, err1 := time.ParseInLocation("2006-01-02", sStr, loc)
			eDT, err2 := time.ParseInLocation("2006-01-02", eStr, loc)
			if err1 != nil || err2 != nil {
				continue
			}
			dur := domain.CountWorkdays(sDT, eDT, holidays)
			switch jenis {
			case "hak":
				stats.CutiHak += dur
			case "khusus":
				stats.CutiKhusus += dur
			case "dipotong":
				stats.CutiLainnya += dur
			}
			if potong == 1 {
				stats.TerpakaiPotong += dur
			} else {
				stats.TidakPotong += dur
			}
		}
	}
	if domain.IsAttendanceLeaveRuleActive(year) {
		stats.IsNewRule = true
		cutoffMonth := 12
		if year == now.Year() {
			cutoffMonth = int(now.Month())
		} else if year > now.Year() {
			cutoffMonth = 1
		}
		if absPen, penErr := r.ComputeAttendancePenaltySummary(ctx, emp, year, cutoffMonth, now); penErr == nil && absPen != nil {
			stats.Jatah = absPen.JatahEfektif
			stats.PotongTelat = absPen.YTDCutiTelat
			stats.PotongLupa = absPen.YTDCutiLupa
			stats.PotongAbsensi = absPen.YTDCutiAbsensi
			stats.SisaMenitCarry = absPen.CarryOutMinutes
			stats.Free300Active = absPen.Free300Active
			stats.Free300Remaining = absPen.Free300Remaining
			stats.BatasBulanan = absPen.BatasCutiBulanIni
			stats.TerpakaiBulanan = absPen.TerpakaiCutiBulan
			stats.SisaHakBulan = absPen.SisaHakCutiBulan
			stats.ProrateYTD = absPen.YTDProrateCuti
			stats.TerpakaiPotong = absPen.YTDQuotaTerpakai
		}
	}
	stats.Sisa = stats.Jatah - stats.TerpakaiPotong

	items := make([]LeaveItem, 0)
	rows, err := r.db.QueryContext(
		ctx,
		`SELECT id,
		        COALESCE(DATE_FORMAT(tgl_mulai, '%Y-%m-%d'), ''),
		        COALESCE(DATE_FORMAT(tgl_selesai, '%Y-%m-%d'), ''),
		        COALESCE(jenis, ''),
		        COALESCE(keterangan, ''),
		        COALESCE(bukti, ''),
		        COALESCE(verif, 'Pending'),
		        COALESCE(potong_gaji, 0),
		        COALESCE(DATE_FORMAT(created_at, '%Y-%m-%d %H:%i:%s'), '')
		 FROM cuti
		 WHERE nip = ? AND deleted_at IS NULL
		 ORDER BY created_at DESC, id DESC
		 LIMIT 50`,
		emp.NIP,
	)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	for rows.Next() {
		var id, potong int
		var tMulai, tSelesai, jenis, ket, bukti, verif, createdStr string
		if err := rows.Scan(&id, &tMulai, &tSelesai, &jenis, &ket, &bukti, &verif, &potong, &createdStr); err != nil {
			continue
		}
		sDT, err1 := time.ParseInLocation("2006-01-02", tMulai, loc)
		eDT, err2 := time.ParseInLocation("2006-01-02", tSelesai, loc)
		dur := 0
		sID, eID := tMulai, tSelesai
		if err1 == nil {
			sID = domain.FormatDateID(sDT)
		}
		if err2 == nil {
			eID = domain.FormatDateID(eDT)
		}
		if err1 == nil && err2 == nil {
			dur = domain.CountWorkdays(sDT, eDT, holidays)
		}

		buktiURL := ""
		if strings.TrimSpace(bukti) != "" {
			buktiURL = r.publicBaseURL + "/uploads/bukti_cuti/" + strings.TrimSpace(bukti)
		}

		createdLabel := createdStr
		if cDT, err := time.ParseInLocation("2006-01-02 15:04:05", createdStr, loc); err == nil {
			createdLabel = domain.FormatDateID(cDT)
		}

		items = append(items, LeaveItem{
			ID:             id,
			TglMulai:       tMulai,
			TglSelesai:     tSelesai,
			TglMulaiID:     sID,
			TglSelesaiID:   eID,
			DurasiHari:     dur,
			Jenis:          jenis,
			JenisLabel:     leaveTypeLabel(jenis),
			Keterangan:     ket,
			Verif:          verif,
			PotongGaji:     potong == 1,
			BuktiURL:       buktiURL,
			CreatedAtLabel: createdLabel,
		})
	}

	return &LeavesResponse{Stats: stats, Items: items}, nil
}

type InsertLeaveParams struct {
	NIP        string
	TglMulai   string
	TglSelesai string
	Jenis      string
	Keterangan string
	BuktiFile  string
	Now        time.Time
}

func (r *MySQLRepo) InsertLeave(ctx context.Context, p InsertLeaveParams) error {
	var buktiArg any
	if strings.TrimSpace(p.BuktiFile) != "" {
		buktiArg = p.BuktiFile
	}
	_, err := r.db.ExecContext(
		ctx,
		`INSERT INTO cuti (nip, tgl_mulai, tgl_selesai, jenis, keterangan, bukti, verif, created_at)
		 VALUES (?, ?, ?, ?, ?, ?, 'Pending', ?)`,
		p.NIP, p.TglMulai, p.TglSelesai, p.Jenis, p.Keterangan, buktiArg, p.Now.Format("2006-01-02 15:04:05"),
	)
	return err
}

// ==================== CASHBON ====================

type CashbonItem struct {
	ID                       int     `json:"id"`
	Tanggal                  string  `json:"tanggal"`
	TanggalID                string  `json:"tanggal_id"`
	Jumlah                   float64 `json:"jumlah"`
	JumlahFormatted          string  `json:"jumlah_formatted"`
	Cicil                    int     `json:"cicil"`
	CicilanPerBulanFormatted string  `json:"cicilan_per_bulan_formatted"`
	Keterangan               string  `json:"keterangan"`
	Status                   string  `json:"status"`
}

type CashbonResponse struct {
	HasActiveRequest   bool          `json:"has_active_request"`
	EligibleTenure     bool          `json:"eligible_tenure"`
	MaxLimit           float64       `json:"max_limit"`
	MaxLimitFormatted  string        `json:"max_limit_formatted"`
	Items              []CashbonItem `json:"items"`
}

func (r *MySQLRepo) GetCashbon(ctx context.Context, emp *Employee, now time.Time) (*CashbonResponse, error) {
	loc := now.Location()

	eligible := false
	if emp.TanggalMasuk != "" && emp.TanggalMasuk != "0000-00-00" {
		if tglMasuk, err := time.ParseInLocation("2006-01-02", emp.TanggalMasuk[:min(10, len(emp.TanggalMasuk))], loc); err == nil {
			eligible = !tglMasuk.AddDate(0, 6, 0).After(now)
		}
	}

	maxLimit := emp.GajiPokok
	if maxLimit > 5000000 {
		maxLimit = 5000000
	}
	if maxLimit < 0 {
		maxLimit = 0
	}

	hasActive, err := r.HasActiveCashbon(ctx, emp.NIP)
	if err != nil {
		return nil, err
	}

	items := make([]CashbonItem, 0)
	rows, err := r.db.QueryContext(
		ctx,
		`SELECT id_pc,
		        COALESCE(DATE_FORMAT(tanggal, '%Y-%m-%d'), ''),
		        COALESCE(jumlah, 0),
		        COALESCE(cicil, 1),
		        COALESCE(keterangan, ''),
		        COALESCE(status, 'Pending')
		 FROM pengajuan_cashbon
		 WHERE nip = ? AND deleted_at IS NULL
		 ORDER BY created_at DESC, id_pc DESC
		 LIMIT 30`,
		emp.NIP,
	)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	for rows.Next() {
		var id, cicil int
		var tgl, ket, status string
		var jumlah float64
		if err := rows.Scan(&id, &tgl, &jumlah, &cicil, &ket, &status); err != nil {
			continue
		}
		tglID := tgl
		if dt, err := time.ParseInLocation("2006-01-02", tgl, loc); err == nil {
			tglID = domain.FormatDateID(dt)
		}
		perBulan := jumlah
		if cicil > 0 {
			perBulan = jumlah / float64(cicil)
		}
		items = append(items, CashbonItem{
			ID:                       id,
			Tanggal:                  tgl,
			TanggalID:                tglID,
			Jumlah:                   jumlah,
			JumlahFormatted:          domain.FormatRupiah(jumlah),
			Cicil:                    cicil,
			CicilanPerBulanFormatted: domain.FormatRupiah(perBulan),
			Keterangan:               ket,
			Status:                   status,
		})
	}

	return &CashbonResponse{
		HasActiveRequest:  hasActive,
		EligibleTenure:    eligible,
		MaxLimit:          maxLimit,
		MaxLimitFormatted: domain.FormatRupiah(maxLimit),
		Items:             items,
	}, nil
}

func (r *MySQLRepo) HasActiveCashbon(ctx context.Context, nip string) (bool, error) {
	var id int
	err := r.db.QueryRowContext(
		ctx,
		`SELECT id_pc FROM pengajuan_cashbon
		 WHERE nip = ? AND status NOT IN ('Lunas', 'Ditolak', 'Dibatalkan') AND deleted_at IS NULL
		 LIMIT 1`,
		nip,
	).Scan(&id)
	if err == sql.ErrNoRows {
		return false, nil
	}
	if err != nil {
		return false, err
	}
	return true, nil
}

func (r *MySQLRepo) InsertCashbon(ctx context.Context, nip string, jumlah, cicil int, keterangan string, now time.Time) error {
	_, err := r.db.ExecContext(
		ctx,
		`INSERT INTO pengajuan_cashbon (nip, tanggal, jumlah, cicil, keterangan, status, created_at)
		 VALUES (?, ?, ?, ?, ?, 'Pending', ?)`,
		nip, now.Format("2006-01-02"), jumlah, cicil, keterangan, now.Format("2006-01-02 15:04:05"),
	)
	return err
}

// ==================== PENGUMUMAN ====================

type AnnouncementLink struct {
	Title    string `json:"title"`
	Subtitle string `json:"subtitle"`
	URL      string `json:"url"`
	Kind     string `json:"kind"` // gplay, apple, whatsapp, form, web
}

type AnnouncementItem struct {
	ID             int                `json:"id"`
	Judul          string             `json:"judul"`
	IsiPlain       string             `json:"isi_plain"`
	Snippet        string             `json:"snippet"`
	Jenis          string             `json:"jenis"`
	JenisLabel     string             `json:"jenis_label"`
	CreatedAt      string             `json:"created_at"`
	CreatedAtLabel string             `json:"created_at_label"`
	GambarURL      string             `json:"gambar_url,omitempty"`
	Links          []AnnouncementLink `json:"links"`
}

var (
	reBreakTag  = regexp.MustCompile(`(?i)<br\s*/?>|</p>\s*<p[^>]*>`)
	reHTMLTag   = regexp.MustCompile(`<[^>]+>`)
	reURLFinder = regexp.MustCompile(`https?://[^\s<>"']+`)
	reMultiWS   = regexp.MustCompile(`\s+`)
)

func (r *MySQLRepo) GetAnnouncements(ctx context.Context, limit int, loc *time.Location) ([]AnnouncementItem, error) {
	if limit <= 0 || limit > 100 {
		limit = 30
	}
	rows, err := r.db.QueryContext(
		ctx,
		`SELECT id,
		        COALESCE(judul, ''),
		        COALESCE(isi, ''),
		        COALESCE(jenis, 'info'),
		        COALESCE(DATE_FORMAT(created_at, '%Y-%m-%d %H:%i:%s'), ''),
		        COALESCE(gambar, '')
		 FROM pengumuman
		 WHERE deleted_at IS NULL
		 ORDER BY created_at DESC, id DESC
		 LIMIT ?`,
		limit,
	)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	items := make([]AnnouncementItem, 0)
	for rows.Next() {
		var id int
		var judulRaw, isiRaw, jenis, createdStr, gambar string
		if err := rows.Scan(&id, &judulRaw, &isiRaw, &jenis, &createdStr, &gambar); err != nil {
			continue
		}

		judul := strings.TrimSpace(html.UnescapeString(reHTMLTag.ReplaceAllString(judulRaw, "")))
		isiPlain, links := parseAnnouncementBody(isiRaw)

		snippetSrc := reURLFinder.ReplaceAllString(isiPlain, "")
		snippet := strings.TrimSpace(reMultiWS.ReplaceAllString(snippetSrc, " "))
		if len([]rune(snippet)) > 140 {
			snippet = string([]rune(snippet)[:140]) + "…"
		}

		jLow := strings.ToLower(strings.TrimSpace(jenis))
		jLabel := "Informasi"
		switch jLow {
		case "penting":
			jLabel = "Penting"
		case "acara":
			jLabel = "Acara"
		default:
			jLow = "info"
		}

		createdLabel := createdStr
		if dt, err := time.ParseInLocation("2006-01-02 15:04:05", createdStr, loc); err == nil {
			createdLabel = fmt.Sprintf("%s • %s WIB", domain.FormatDateID(dt), dt.Format("15:04"))
		}

		gambarURL := ""
		gambar = strings.TrimSpace(gambar)
		if gambar != "" {
			if r.uploadRootDir != "" {
				if _, err := os.Stat(filepath.Join(r.uploadRootDir, "pengumuman", gambar)); err == nil {
					gambarURL = r.publicBaseURL + "/uploads/pengumuman/" + gambar
				}
			} else {
				gambarURL = r.publicBaseURL + "/uploads/pengumuman/" + gambar
			}
		}

		items = append(items, AnnouncementItem{
			ID:             id,
			Judul:          judul,
			IsiPlain:       isiPlain,
			Snippet:        snippet,
			Jenis:          jLow,
			JenisLabel:     jLabel,
			CreatedAt:      createdStr,
			CreatedAtLabel: createdLabel,
			GambarURL:      gambarURL,
			Links:          links,
		})
	}
	return items, nil
}

func parseAnnouncementBody(raw string) (string, []AnnouncementLink) {
	normalized := strings.ReplaceAll(raw, "\r\n", "\n")
	normalized = strings.ReplaceAll(normalized, "\r", "\n")
	normalized = reBreakTag.ReplaceAllString(normalized, "\n")
	stripped := html.UnescapeString(reHTMLTag.ReplaceAllString(normalized, ""))

	rawURLs := reURLFinder.FindAllString(stripped, -1)
	seen := make(map[string]bool)
	links := make([]AnnouncementLink, 0)
	for _, u := range rawURLs {
		u = strings.TrimRight(u, ".,;:!?)")
		if u == "" || seen[u] {
			continue
		}
		seen[u] = true
		links = append(links, classifyAnnouncementLink(u))
	}

	// Rapikan baris kosong berlebih
	lines := strings.Split(stripped, "\n")
	cleanLines := make([]string, 0, len(lines))
	emptyRun := 0
	for _, ln := range lines {
		t := strings.TrimSpace(ln)
		if t == "" {
			emptyRun++
			if emptyRun <= 1 && len(cleanLines) > 0 {
				cleanLines = append(cleanLines, "")
			}
		} else {
			emptyRun = 0
			cleanLines = append(cleanLines, t)
		}
	}
	return strings.TrimSpace(strings.Join(cleanLines, "\n")), links
}

func classifyAnnouncementLink(rawURL string) AnnouncementLink {
	low := strings.ToLower(rawURL)
	host := "Tautan Eksternal"
	if parsed, err := url.Parse(rawURL); err == nil && parsed.Host != "" {
		host = strings.TrimPrefix(parsed.Host, "www.")
	}

	switch {
	case strings.Contains(low, "play.google.com/apps/testing"):
		return AnnouncementLink{Title: "Gabung Pengujian di Google Play", Subtitle: "play.google.com • Aktifkan status tester", URL: rawURL, Kind: "gplay"}
	case strings.Contains(low, "play.google.com"):
		return AnnouncementLink{Title: "Unduh di Google Play Store", Subtitle: "play.google.com", URL: rawURL, Kind: "gplay"}
	case strings.Contains(low, "apps.apple.com") || strings.Contains(low, "testflight.apple.com"):
		return AnnouncementLink{Title: "Buka di App Store / TestFlight", Subtitle: host, URL: rawURL, Kind: "apple"}
	case strings.Contains(low, "wa.me") || strings.Contains(low, "whatsapp.com"):
		return AnnouncementLink{Title: "Hubungi via WhatsApp", Subtitle: host, URL: rawURL, Kind: "whatsapp"}
	case strings.Contains(low, "forms.gle") || strings.Contains(low, "docs.google.com"):
		return AnnouncementLink{Title: "Buka Formulir / Dokumen", Subtitle: host, URL: rawURL, Kind: "form"}
	default:
		return AnnouncementLink{Title: "Buka Tautan", Subtitle: host, URL: rawURL, Kind: "web"}
	}
}
