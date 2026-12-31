package repository

import (
	"context"
	"database/sql"
	"strings"
	"time"
)

const (
	TeknisiAppPortalBlockMsg = "Akses ditutup: Akun Teknisi tidak menggunakan Aplikasi/Web Absensi. Silakan gunakan Aplikasi Teknisi Loewix (dan Mesin Fingerprint saat di kantor)."
	SalesAppPortalBlockMsg   = "Akses ditutup: Akun Sales tidak menggunakan Aplikasi/Web Absensi. Silakan gunakan Aplikasi Loewix Sales (dan Mesin Fingerprint saat di kantor)."
	fieldSnapshotTTL         = 60 * time.Second
)

type FieldAccountSnapshot struct {
	TeknisiNIKs     map[string]bool
	TeknisiNames    map[string]bool
	SalesNIKs       map[string]bool
	SalesNames      map[string]bool
	BlockedMsgByNIP map[string]string
	FetchedAt       time.Time
}

func (r *MySQLRepo) SetFieldAppDB(db *sql.DB) {
	r.fieldSnapMu.Lock()
	defer r.fieldSnapMu.Unlock()
	r.fieldDB = db
	r.fieldSnap = nil
}

func (r *MySQLRepo) PingFieldAppDB(ctx context.Context) error {
	r.fieldSnapMu.RLock()
	fdb := r.fieldDB
	r.fieldSnapMu.RUnlock()
	if fdb == nil {
		return nil
	}
	return fdb.PingContext(ctx)
}

func cleanFieldIDKey(v string) string {
	s := strings.TrimSpace(v)
	if s == "" || s == "0" || s == "000" || s == "-" || strings.EqualFold(s, "null") {
		return ""
	}
	return strings.ToUpper(s)
}

func cleanFieldNameKey(v string) string {
	return strings.ToLower(strings.Join(strings.Fields(v), " "))
}

// ClassifyRestrictedFieldApp mengecek apakah karyawan terdaftar sebagai pengguna aktif
// Aplikasi Teknisi (user_teknisi) atau Aplikasi Mobile Loewix Sales (user_sales).
// Akun testing khusus Aplikasi Absensi (TEST001) dan tim Developer IT tidak pernah diblokir.
func ClassifyRestrictedFieldApp(emp *Employee, snap *FieldAccountSnapshot) (string, string) {
	if emp == nil || snap == nil {
		return "", ""
	}
	if strings.EqualFold(strings.TrimSpace(emp.NIP), "TEST001") {
		return "", ""
	}
	if strings.Contains(strings.ToLower(emp.Jabatan), "developer") {
		return "", ""
	}

	nikKey := cleanFieldIDKey(emp.NIK)
	nameKey := cleanFieldNameKey(emp.Nama)

	if nikKey != "" && snap.TeknisiNIKs[nikKey] {
		return "teknisi", TeknisiAppPortalBlockMsg
	}
	if nikKey != "" && snap.SalesNIKs[nikKey] {
		return "sales", SalesAppPortalBlockMsg
	}
	if nameKey != "" && snap.TeknisiNames[nameKey] {
		return "teknisi", TeknisiAppPortalBlockMsg
	}
	if nameKey != "" && snap.SalesNames[nameKey] {
		return "sales", SalesAppPortalBlockMsg
	}
	return "", ""
}

func (r *MySQLRepo) CheckRestrictedFieldApp(ctx context.Context, emp *Employee) (string, string) {
	snap := r.getOrRefreshFieldSnapshot(ctx)
	return ClassifyRestrictedFieldApp(emp, snap)
}

func (r *MySQLRepo) CheckRestrictedFieldAppByNIP(ctx context.Context, nip string) (string, string) {
	cleanNIP := strings.TrimSpace(nip)
	if cleanNIP == "" || strings.EqualFold(cleanNIP, "TEST001") {
		return "", ""
	}
	snap := r.getOrRefreshFieldSnapshot(ctx)
	if snap == nil {
		return "", ""
	}
	if msg, blocked := snap.BlockedMsgByNIP[cleanNIP]; blocked {
		if msg == TeknisiAppPortalBlockMsg {
			return "teknisi", msg
		}
		return "sales", msg
	}
	return "", ""
}

func (r *MySQLRepo) getOrRefreshFieldSnapshot(ctx context.Context) *FieldAccountSnapshot {
	r.fieldSnapMu.RLock()
	fdb := r.fieldDB
	cur := r.fieldSnap
	r.fieldSnapMu.RUnlock()

	if fdb == nil {
		return nil
	}
	if cur != nil && time.Since(cur.FetchedAt) < fieldSnapshotTTL {
		return cur
	}

	qCtx, cancel := context.WithTimeout(ctx, 2*time.Second)
	defer cancel()

	fresh, err := r.loadFieldAccountSnapshot(qCtx, fdb)
	if err != nil {
		return cur
	}

	r.fieldSnapMu.Lock()
	r.fieldSnap = fresh
	r.fieldSnapMu.Unlock()
	return fresh
}

func (r *MySQLRepo) loadFieldAccountSnapshot(ctx context.Context, fdb *sql.DB) (*FieldAccountSnapshot, error) {
	snap := &FieldAccountSnapshot{
		TeknisiNIKs:     make(map[string]bool),
		TeknisiNames:    make(map[string]bool),
		SalesNIKs:       make(map[string]bool),
		SalesNames:      make(map[string]bool),
		BlockedMsgByNIP: make(map[string]string),
		FetchedAt:       time.Now(),
	}

	hasTable := make(map[string]bool)
	hasCol := make(map[string]bool)
	colRows, err := fdb.QueryContext(
		ctx,
		`SELECT LOWER(TABLE_NAME), LOWER(COLUMN_NAME)
		 FROM INFORMATION_SCHEMA.COLUMNS
		 WHERE TABLE_SCHEMA = DATABASE()
		   AND LOWER(TABLE_NAME) IN ('teknisi', 'user_teknisi', 'sales', 'user_sales')`,
	)
	if err != nil {
		return nil, err
	}
	for colRows.Next() {
		var tbl, col string
		if colRows.Scan(&tbl, &col) == nil {
			hasTable[tbl] = true
			hasCol[tbl+"."+col] = true
		}
	}
	colRows.Close()

	// 1. Akun aktif Aplikasi Teknisi (user_teknisi JOIN teknisi)
	if hasTable["user_teknisi"] && hasTable["teknisi"] {
		tNikExpr := "''"
		if hasCol["teknisi.nik"] {
			tNikExpr = "COALESCE(TRIM(t.nik), '')"
		}
		tNamaExpr := "''"
		if hasCol["teknisi.nama"] {
			tNamaExpr = "COALESCE(TRIM(t.nama), '')"
		}
		utNamaExpr := "''"
		if hasCol["user_teknisi.nama"] {
			utNamaExpr = "COALESCE(TRIM(ut.nama), '')"
		}
		var whereParts []string
		if hasCol["teknisi.deleted_at"] {
			whereParts = append(whereParts, "t.deleted_at IS NULL")
		}
		if hasCol["user_teknisi.deleted_at"] {
			whereParts = append(whereParts, "ut.deleted_at IS NULL")
		}
		qTek := "SELECT " + tNikExpr + ", " + tNamaExpr + ", " + utNamaExpr +
			" FROM user_teknisi ut JOIN teknisi t ON t.id = ut.teknisi_id"
		if len(whereParts) > 0 {
			qTek += " WHERE " + strings.Join(whereParts, " AND ")
		}
		rowsTek, errTek := fdb.QueryContext(ctx, qTek)
		if errTek == nil {
			for rowsTek.Next() {
				var nik, nama1, nama2 string
				if rowsTek.Scan(&nik, &nama1, &nama2) == nil {
					if k := cleanFieldIDKey(nik); k != "" {
						snap.TeknisiNIKs[k] = true
					}
					if n1 := cleanFieldNameKey(nama1); n1 != "" {
						snap.TeknisiNames[n1] = true
					}
					if n2 := cleanFieldNameKey(nama2); n2 != "" {
						snap.TeknisiNames[n2] = true
					}
				}
			}
			rowsTek.Close()
		}
	}

	// 2. Akun aktif Aplikasi Mobile Loewix Sales (user_sales JOIN sales)
	if hasTable["user_sales"] && hasTable["sales"] {
		sNikExpr := "''"
		if hasCol["sales.nik"] {
			sNikExpr = "COALESCE(TRIM(s.nik), '')"
		}
		sNipExpr := "''"
		if hasCol["sales.nip"] {
			sNipExpr = "COALESCE(TRIM(s.nip), '')"
		}
		sNamaExpr := "''"
		if hasCol["sales.nama"] {
			sNamaExpr = "COALESCE(TRIM(s.nama), '')"
		}
		usNamaExpr := "''"
		if hasCol["user_sales.nama"] {
			usNamaExpr = "COALESCE(TRIM(us.nama), '')"
		}
		var whereParts []string
		if hasCol["sales.deleted_at"] {
			whereParts = append(whereParts, "s.deleted_at IS NULL")
		}
		if hasCol["user_sales.deleted_at"] {
			whereParts = append(whereParts, "us.deleted_at IS NULL")
		}
		qSales := "SELECT " + sNikExpr + ", " + sNipExpr + ", " + sNamaExpr + ", " + usNamaExpr +
			" FROM user_sales us JOIN sales s ON s.id = us.sales_id"
		if len(whereParts) > 0 {
			qSales += " WHERE " + strings.Join(whereParts, " AND ")
		}
		rowsSales, errSales := fdb.QueryContext(ctx, qSales)
		if errSales == nil {
			for rowsSales.Next() {
				var nik, nip, nama1, nama2 string
				if rowsSales.Scan(&nik, &nip, &nama1, &nama2) == nil {
					if k := cleanFieldIDKey(nik); k != "" {
						snap.SalesNIKs[k] = true
					}
					if k2 := cleanFieldIDKey(nip); k2 != "" {
						snap.SalesNIKs[k2] = true
					}
					if n1 := cleanFieldNameKey(nama1); n1 != "" {
						snap.SalesNames[n1] = true
					}
					if n2 := cleanFieldNameKey(nama2); n2 != "" {
						snap.SalesNames[n2] = true
					}
				}
			}
			rowsSales.Close()
		}
	}

	// 3. Peta cepat NIP -> pesan blokir untuk pemeriksaan token JWT tanpa query per-request
	if r.db != nil {
		rowsEmp, errEmp := r.db.QueryContext(
			ctx,
			`SELECT COALESCE(nip, ''), COALESCE(nik, ''), COALESCE(nama, ''), COALESCE(jabatan, '')
			 FROM karyawan
			 WHERE LOWER(COALESCE(status_karyawan, '')) = 'aktif'
			   AND deleted_at IS NULL`,
		)
		if errEmp == nil {
			for rowsEmp.Next() {
				var e Employee
				if rowsEmp.Scan(&e.NIP, &e.NIK, &e.Nama, &e.Jabatan) == nil {
					if _, msg := ClassifyRestrictedFieldApp(&e, snap); msg != "" {
						snap.BlockedMsgByNIP[strings.TrimSpace(e.NIP)] = msg
					}
				}
			}
			rowsEmp.Close()
		}
	}

	return snap, nil
}
