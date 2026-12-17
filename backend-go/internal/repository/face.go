package repository

import (
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"log"
	"strings"
)

type FaceVerificationInfo struct {
	Mode         string `json:"mode"`                    // off, trial, strict
	ProfileState string `json:"profile_state"`           // unregistered, pending, approved, rejected
	RejectReason string `json:"reject_reason,omitempty"` // alasan jika ditolak admin
	PhotoFront   string `json:"photo_front,omitempty"`   // URL publik foto referensi depan
	EnrolledAt   string `json:"enrolled_at,omitempty"`
	CanPunchNow  bool   `json:"can_punch_now"`
	MustEnroll   bool   `json:"must_enroll"`
	Notice       string `json:"notice,omitempty"`
}

type FaceProfileRecord struct {
	ID           int64
	NIP          string
	NIK          string
	Nama         string
	Status       string
	Embeddings   [][]float64
	PhotoFront   string
	PhotoLeft    string
	PhotoRight   string
	EnrolledBy   string
	RejectReason string
	UpdatedAt    string
}

type EmployeeFaceEmbedding struct {
	NIP        string
	Nama       string
	Embeddings [][]float64
}

func (r *MySQLRepo) EnsureFaceSchema(ctx context.Context) {
	// 1. Kolom face_verif_mode pada tabel karyawan (default 'off' agar aman untuk semua karyawan)
	r.ensureColumn(ctx, "karyawan", "face_verif_mode", "VARCHAR(16) NOT NULL DEFAULT 'off'")

	// 2. Tabel face_profiles untuk menyimpan profil & vektor embedding wajah
	_, err := r.db.ExecContext(ctx, `
		CREATE TABLE IF NOT EXISTS face_profiles (
			id INT AUTO_INCREMENT PRIMARY KEY,
			nip VARCHAR(50) NOT NULL UNIQUE,
			nik VARCHAR(50) NOT NULL DEFAULT '',
			nama VARCHAR(150) NOT NULL DEFAULT '',
			status VARCHAR(20) NOT NULL DEFAULT 'pending',
			embeddings_json LONGTEXT NOT NULL,
			photo_front VARCHAR(255) NOT NULL DEFAULT '',
			photo_left VARCHAR(255) NOT NULL DEFAULT '',
			photo_right VARCHAR(255) NOT NULL DEFAULT '',
			enrolled_by VARCHAR(32) NOT NULL DEFAULT 'user',
			reject_reason VARCHAR(255) NOT NULL DEFAULT '',
			reviewed_by VARCHAR(100) NOT NULL DEFAULT '',
			reviewed_at DATETIME NULL,
			created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
			updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			INDEX idx_face_status (status)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
	`)
	if err != nil {
		log.Printf("[face-schema] peringatan buat tabel face_profiles: %v", err)
	}

	// 3. Kolom log skor wajah & kolom operasional absen_manual / absen
	r.ensureVarcharColumn(ctx, "absen_manual", "pin", 50)
	r.ensureVarcharColumn(ctx, "absen_manual", "nip", 50)
	r.ensureVarcharColumn(ctx, "absen", "pin", 50)
	r.ensureVarcharColumn(ctx, "absen", "nip", 50)
	r.ensureVarcharColumn(ctx, "absen_manual", "ip", 64)
	r.ensureVarcharColumn(ctx, "absen_manual", "device_name", 255)
	r.ensureColumn(ctx, "absen_manual", "face_score", "DECIMAL(5,2) NULL")
	r.ensureColumn(ctx, "absen_manual", "face_cosine", "DECIMAL(6,4) NULL")
	r.ensureColumn(ctx, "absen_manual", "face_status", "VARCHAR(32) NULL")
	r.ensureColumn(ctx, "absen_manual", "liveness_passed", "TINYINT(1) NULL")
}

func (r *MySQLRepo) ensureVarcharColumn(ctx context.Context, table, column string, minLen int) {
	var maxLen sql.NullInt64
	err := r.db.QueryRowContext(
		ctx,
		`SELECT CHARACTER_MAXIMUM_LENGTH FROM INFORMATION_SCHEMA.COLUMNS
		 WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?`,
		table, column,
	).Scan(&maxLen)
	if errors.Is(err, sql.ErrNoRows) {
		q := fmt.Sprintf("ALTER TABLE %s ADD COLUMN %s VARCHAR(%d) NULL", table, column, minLen)
		if _, err := r.db.ExecContext(ctx, q); err != nil {
			log.Printf("[schema] gagal tambah kolom %s.%s: %v", table, column, err)
		}
		return
	}
	if err != nil {
		log.Printf("[schema] cek kolom %s.%s gagal: %v", table, column, err)
		return
	}
	if !maxLen.Valid || maxLen.Int64 < int64(minLen) {
		q := fmt.Sprintf("ALTER TABLE %s MODIFY COLUMN %s VARCHAR(%d) NULL", table, column, minLen)
		if _, err := r.db.ExecContext(ctx, q); err != nil {
			log.Printf("[schema] gagal perlebar kolom %s.%s: %v", table, column, err)
		}
	}
}

func (r *MySQLRepo) ensureColumn(ctx context.Context, table, column, definition string) {
	var count int
	err := r.db.QueryRowContext(
		ctx,
		`SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
		 WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?`,
		table, column,
	).Scan(&count)
	if err != nil {
		log.Printf("[face-schema] cek kolom %s.%s gagal: %v", table, column, err)
		return
	}
	if count == 0 {
		if _, err := r.db.ExecContext(ctx, "ALTER TABLE "+table+" ADD COLUMN "+column+" "+definition); err != nil {
			log.Printf("[face-schema] gagal tambah kolom %s.%s: %v", table, column, err)
		}
	}
}

func normalizeFaceMode(raw string) string {
	switch strings.ToLower(strings.TrimSpace(raw)) {
	case "trial":
		return "trial"
	case "strict":
		return "strict"
	default:
		return "off"
	}
}

func (r *MySQLRepo) GetEmployeeFaceMode(ctx context.Context, nip string) string {
	var raw sql.NullString
	err := r.db.QueryRowContext(
		ctx,
		`SELECT COALESCE(face_verif_mode, 'off') FROM karyawan WHERE nip = ? LIMIT 1`,
		nip,
	).Scan(&raw)
	if err != nil || !raw.Valid {
		return "off"
	}
	return normalizeFaceMode(raw.String)
}

func (r *MySQLRepo) GetFaceProfile(ctx context.Context, nip string) (*FaceProfileRecord, error) {
	var rec FaceProfileRecord
	var embJSON string
	var updatedAt sql.NullString

	err := r.db.QueryRowContext(
		ctx,
		`SELECT id, nip, COALESCE(nik, ''), COALESCE(nama, ''), COALESCE(status, 'pending'),
		        COALESCE(embeddings_json, '[]'),
		        COALESCE(photo_front, ''), COALESCE(photo_left, ''), COALESCE(photo_right, ''),
		        COALESCE(enrolled_by, 'user'), COALESCE(reject_reason, ''),
		        COALESCE(DATE_FORMAT(updated_at, '%Y-%m-%d %H:%i:%s'), '')
		 FROM face_profiles
		 WHERE nip = ?
		 LIMIT 1`,
		nip,
	).Scan(
		&rec.ID, &rec.NIP, &rec.NIK, &rec.Nama, &rec.Status,
		&embJSON,
		&rec.PhotoFront, &rec.PhotoLeft, &rec.PhotoRight,
		&rec.EnrolledBy, &rec.RejectReason, &updatedAt,
	)
	if errors.Is(err, sql.ErrNoRows) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	if updatedAt.Valid {
		rec.UpdatedAt = updatedAt.String
	}
	var parsed [][]float64
	if err := json.Unmarshal([]byte(embJSON), &parsed); err == nil {
		rec.Embeddings = parsed
	}
	return &rec, nil
}

func (r *MySQLRepo) buildFacePhotoURL(filename string) string {
	clean := strings.TrimSpace(strings.TrimLeft(filename, "/"))
	if clean == "" {
		return ""
	}
	if strings.HasPrefix(clean, "uploads/") {
		return r.publicBaseURL + "/" + clean
	}
	return r.publicBaseURL + "/uploads/face_profiles/" + clean
}

func (r *MySQLRepo) GetFaceVerificationInfo(ctx context.Context, emp *Employee) *FaceVerificationInfo {
	mode := r.GetEmployeeFaceMode(ctx, emp.NIP)
	info := &FaceVerificationInfo{
		Mode:         mode,
		ProfileState: "unregistered",
		CanPunchNow:  true,
		MustEnroll:   false,
	}

	prof, err := r.GetFaceProfile(ctx, emp.NIP)
	if err == nil && prof != nil {
		info.ProfileState = strings.ToLower(strings.TrimSpace(prof.Status))
		if info.ProfileState == "" {
			info.ProfileState = "pending"
		}
		info.RejectReason = prof.RejectReason
		info.PhotoFront = r.buildFacePhotoURL(prof.PhotoFront)
		info.EnrolledAt = prof.UpdatedAt
	}

	switch mode {
	case "off":
		info.CanPunchNow = true
		info.MustEnroll = false
		info.Notice = ""

	case "trial":
		info.CanPunchNow = true
		switch info.ProfileState {
		case "unregistered":
			info.MustEnroll = true
			info.Notice = "Akun Anda terpilih untuk uji coba Verifikasi Wajah. Daftarkan wajah Anda sekarang agar skor kecocokan mulai tercatat."
		case "rejected":
			info.MustEnroll = true
			reason := info.RejectReason
			if reason == "" {
				reason = "Foto kurang jelas"
			}
			info.Notice = "Pendaftaran wajah ditolak HR (" + reason + "). Silakan daftar ulang di tempat terang."
		case "pending":
			info.MustEnroll = false
			info.Notice = "Pendaftaran wajah sedang menunggu persetujuan HR. Selama uji coba, Anda tetap bisa melakukan presensi."
		case "approved":
			info.MustEnroll = false
			info.Notice = "Mode Uji Coba Aktif — verifikasi wajah & liveness berjalan dan skor kemiripan dicatat tanpa memblokir absen."
		}

	case "strict":
		switch info.ProfileState {
		case "unregistered":
			info.CanPunchNow = false
			info.MustEnroll = true
			info.Notice = "Verifikasi wajah wajib aktif untuk akun Anda. Daftarkan wajah terlebih dahulu sebelum melakukan presensi."
		case "rejected":
			info.CanPunchNow = false
			info.MustEnroll = true
			reason := info.RejectReason
			if reason == "" {
				reason = "Foto kurang jelas"
			}
			info.Notice = "Pendaftaran wajah ditolak HR (" + reason + "). Silakan daftar ulang wajah Anda."
		case "pending":
			info.CanPunchNow = false
			info.MustEnroll = false
			info.Notice = "Data wajah Anda menunggu persetujuan HR. Hubungi admin agar segera di-Approve sebelum presensi."
		case "approved":
			info.CanPunchNow = true
			info.MustEnroll = false
			info.Notice = "Verifikasi wajah & liveness wajib aktif pada setiap presensi."
		}
	}

	return info
}

func (r *MySQLRepo) ListOtherFaceEmbeddings(ctx context.Context, excludeNIP string) ([]EmployeeFaceEmbedding, error) {
	rows, err := r.db.QueryContext(
		ctx,
		`SELECT nip, COALESCE(nama, ''), COALESCE(embeddings_json, '[]')
		 FROM face_profiles
		 WHERE nip <> ? AND status IN ('approved', 'pending')`,
		excludeNIP,
	)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var list []EmployeeFaceEmbedding
	for rows.Next() {
		var item EmployeeFaceEmbedding
		var rawJSON string
		if err := rows.Scan(&item.NIP, &item.Nama, &rawJSON); err != nil {
			continue
		}
		if err := json.Unmarshal([]byte(rawJSON), &item.Embeddings); err == nil && len(item.Embeddings) > 0 {
			list = append(list, item)
		}
	}
	return list, nil
}

type UpsertFaceProfileParams struct {
	NIP        string
	NIK        string
	Nama       string
	Status     string
	Embeddings [][]float64
	PhotoFront string
	PhotoLeft  string
	PhotoRight string
	EnrolledBy string
}

func (r *MySQLRepo) UpsertFaceProfile(ctx context.Context, p UpsertFaceProfileParams) error {
	embBytes, err := json.Marshal(p.Embeddings)
	if err != nil {
		return err
	}
	status := p.Status
	if status == "" {
		status = "pending"
	}
	enrolledBy := p.EnrolledBy
	if enrolledBy == "" {
		enrolledBy = "user"
	}

	_, err = r.db.ExecContext(
		ctx,
		`INSERT INTO face_profiles (
			nip, nik, nama, status, embeddings_json, photo_front, photo_left, photo_right, enrolled_by, reject_reason, reviewed_by, reviewed_at
		) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, '', '', NULL)
		ON DUPLICATE KEY UPDATE
			nik = VALUES(nik),
			nama = VALUES(nama),
			status = VALUES(status),
			embeddings_json = VALUES(embeddings_json),
			photo_front = VALUES(photo_front),
			photo_left = VALUES(photo_left),
			photo_right = VALUES(photo_right),
			enrolled_by = VALUES(enrolled_by),
			reject_reason = '',
			reviewed_by = '',
			reviewed_at = NULL,
			updated_at = CURRENT_TIMESTAMP`,
		p.NIP, p.NIK, p.Nama, status, string(embBytes),
		p.PhotoFront, p.PhotoLeft, p.PhotoRight, enrolledBy,
	)
	return err
}
