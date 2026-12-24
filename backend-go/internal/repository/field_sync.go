package repository

import (
	"context"
	"database/sql"
	"errors"
	"fmt"
	"strings"
)

// FindEmployeeForFieldSync mencari karyawan aktif berdasarkan NIK (prioritas utama) atau Nama lengkap.
func (r *MySQLRepo) FindEmployeeForFieldSync(ctx context.Context, nik, nama string) (*Employee, error) {
	cleanNIK := strings.TrimSpace(nik)
	cleanNama := strings.TrimSpace(nama)

	var nip string
	if cleanNIK != "" && cleanNIK != "000" && cleanNIK != "-" {
		err := r.db.QueryRowContext(
			ctx,
			`SELECT COALESCE(nip, '')
			 FROM karyawan
			 WHERE LOWER(COALESCE(status_karyawan, '')) = 'aktif'
			   AND deleted_at IS NULL
			   AND TRIM(nik) = ?
			 LIMIT 1`,
			cleanNIK,
		).Scan(&nip)
		if err != nil && !errors.Is(err, sql.ErrNoRows) {
			return nil, err
		}
	}

	if nip == "" && cleanNama != "" {
		err := r.db.QueryRowContext(
			ctx,
			`SELECT COALESCE(nip, '')
			 FROM karyawan
			 WHERE LOWER(COALESCE(status_karyawan, '')) = 'aktif'
			   AND deleted_at IS NULL
			   AND LOWER(TRIM(nama)) = LOWER(TRIM(?))
			 LIMIT 1`,
			cleanNama,
		).Scan(&nip)
		if err != nil && !errors.Is(err, sql.ErrNoRows) {
			return nil, err
		}
	}

	if strings.TrimSpace(nip) == "" {
		return nil, ErrNotFound
	}
	emp, err := r.FindEmployeeByNIP(ctx, nip)
	if err != nil {
		return nil, err
	}
	if strings.TrimSpace(emp.PinAbsen) == "" {
		emp.PinAbsen = emp.NIP
	}
	if strings.TrimSpace(emp.NIK) == "" {
		emp.NIK = emp.NIP
	}
	return emp, nil
}

// UpsertFieldCheckOut menyimpan atau memperbarui Absen Pulang lapangan hari itu (verif='Yes')
// dan menyinkronkannya ke tabel absen (MAX(tgl_scan) dipakai rekap sebagai jam pulang).
func (r *MySQLRepo) UpsertFieldCheckOut(ctx context.Context, p InsertAttendanceParams) error {
	dateYMD := p.Now.Format("2006-01-02")
	var existingID int
	var existingTimeStr string
	err := r.db.QueryRowContext(
		ctx,
		`SELECT id, DATE_FORMAT(tgl_absen, '%Y-%m-%d %H:%i:%s')
		 FROM absen_manual
		 WHERE (nip = ? OR nip = ? OR pin = ?)
		   AND DATE(tgl_absen) = ?
		   AND LOWER(COALESCE(tipe_absen, '')) = 'pulang'
		 ORDER BY tgl_absen DESC, id DESC
		 LIMIT 1`,
		p.NIP, p.NIK, p.Pin, dateYMD,
	).Scan(&existingID, &existingTimeStr)

	if errors.Is(err, sql.ErrNoRows) {
		return r.InsertAttendance(ctx, p)
	}
	if err != nil {
		return err
	}

	tglAbsenStr := p.Now.Format("2006-01-02 15:04:05")
	if tglAbsenStr < existingTimeStr {
		// Jangan menimpa absen pulang yang lebih akhir dengan timestamp lebih awal.
		return nil
	}

	tx, err := r.db.BeginTx(ctx, nil)
	if err != nil {
		return err
	}
	defer tx.Rollback()

	if strings.TrimSpace(p.ImageFilename) != "" {
		_, err = tx.ExecContext(
			ctx,
			`UPDATE absen_manual
			 SET tgl_absen = ?, image = ?, lokasi_absen = ?, lokasi_koordinat = ?, ip = ?, device_name = ?, verif = 'Yes'
			 WHERE id = ?`,
			tglAbsenStr,
			truncateRunes(p.ImageFilename, 255),
			truncateRunes(p.LokasiAbsen, 500),
			truncateRunes(p.LokasiKoordinat, 255),
			truncateRunes(p.IPAddress, 64),
			truncateRunes(p.DeviceName, 255),
			existingID,
		)
	} else {
		_, err = tx.ExecContext(
			ctx,
			`UPDATE absen_manual
			 SET tgl_absen = ?, lokasi_absen = ?, lokasi_koordinat = ?, ip = ?, device_name = ?, verif = 'Yes'
			 WHERE id = ?`,
			tglAbsenStr,
			truncateRunes(p.LokasiAbsen, 500),
			truncateRunes(p.LokasiKoordinat, 255),
			truncateRunes(p.IPAddress, 64),
			truncateRunes(p.DeviceName, 255),
			existingID,
		)
	}
	if err != nil {
		return fmt.Errorf("update absen_manual pulang: %w", err)
	}

	tglScan := p.Now.Format("02-01-2006 15:04:05")
	jam := p.Now.Format("15:04:05")
	_, err = tx.ExecContext(
		ctx,
		`INSERT INTO absen (tgl_scan, tanggal, jam, pin, nip, nama) VALUES (?, ?, ?, ?, ?, ?)`,
		tglScan, dateYMD, jam,
		truncateRunes(p.Pin, 50),
		truncateRunes(p.NIK, 50),
		truncateRunes(p.Nama, 100),
	)
	if err != nil {
		return fmt.Errorf("insert absen pulang: %w", err)
	}

	return tx.Commit()
}

// AttachFieldPhotoIfEmpty melampirkan foto dokumentasi kunjungan ke record absen_manual lapangan hari itu yang belum punya foto.
func (r *MySQLRepo) AttachFieldPhotoIfEmpty(ctx context.Context, emp *Employee, dateYMD, imageFilename string) error {
	if strings.TrimSpace(imageFilename) == "" {
		return nil
	}
	res, err := r.db.ExecContext(
		ctx,
		`UPDATE absen_manual
		 SET image = ?
		 WHERE (nip = ? OR nip = ? OR pin = ?)
		   AND DATE(tgl_absen) = ?
		   AND LOWER(COALESCE(tipe_absen, '')) = 'pulang'
		   AND (device_name LIKE '%App Teknisi%' OR device_name LIKE '%App Sales%')
		   AND (image IS NULL OR image = '')`,
		truncateRunes(imageFilename, 255), emp.NIP, emp.NIK, emp.PinAbsen, dateYMD,
	)
	if err != nil {
		return err
	}
	if n, _ := res.RowsAffected(); n > 0 {
		return nil
	}
	_, err = r.db.ExecContext(
		ctx,
		`UPDATE absen_manual
		 SET image = ?
		 WHERE (nip = ? OR nip = ? OR pin = ?)
		   AND DATE(tgl_absen) = ?
		   AND LOWER(COALESCE(tipe_absen, '')) = 'masuk'
		   AND (device_name LIKE '%App Teknisi%' OR device_name LIKE '%App Sales%')
		   AND (image IS NULL OR image = '')`,
		truncateRunes(imageFilename, 255), emp.NIP, emp.NIK, emp.PinAbsen, dateYMD,
	)
	return err
}
