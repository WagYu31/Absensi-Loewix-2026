package handlers

import (
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"time"

	"absensi-api/internal/auth"
	"absensi-api/internal/config"
	"absensi-api/internal/repository"
)

type Phase2Handler struct {
	repo *repository.MySQLRepo
	cfg  *config.Config
	loc  *time.Location
}

func NewPhase2Handler(repo *repository.MySQLRepo, cfg *config.Config, loc *time.Location) *Phase2Handler {
	return &Phase2Handler{repo: repo, cfg: cfg, loc: loc}
}

// GET /api/v1/payroll/slip?bulan=12&tahun=2026
func (h *Phase2Handler) GetPayslip(w http.ResponseWriter, r *http.Request) {
	claims, ok := auth.ClaimsFromContext(r.Context())
	if !ok {
		WriteError(w, http.StatusUnauthorized, "Sesi login tidak ditemukan.")
		return
	}
	emp, err := h.repo.FindEmployeeByNIP(r.Context(), claims.NIP)
	if err != nil {
		if errors.Is(err, repository.ErrNotFound) {
			WriteError(w, http.StatusNotFound, "Data karyawan tidak ditemukan.")
			return
		}
		WriteError(w, http.StatusInternalServerError, "Gagal memuat data karyawan.")
		return
	}

	now := time.Now().In(h.loc)
	month := int(now.Month())
	year := now.Year()

	if mStr := strings.TrimSpace(r.URL.Query().Get("bulan")); mStr != "" {
		if m, err := strconv.Atoi(mStr); err == nil && m >= 1 && m <= 12 {
			month = m
		}
	}
	if yStr := strings.TrimSpace(r.URL.Query().Get("tahun")); yStr != "" {
		if y, err := strconv.Atoi(yStr); err == nil && y >= 2020 && y <= 2100 {
			year = y
		}
	}

	slip, err := h.repo.GetPayslip(r.Context(), emp, year, month, now)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "Gagal memuat slip gaji.")
		return
	}
	WriteOK(w, "", slip)
}

// GET /api/v1/leaves?tahun=2026
func (h *Phase2Handler) GetLeaves(w http.ResponseWriter, r *http.Request) {
	claims, ok := auth.ClaimsFromContext(r.Context())
	if !ok {
		WriteError(w, http.StatusUnauthorized, "Sesi login tidak ditemukan.")
		return
	}
	emp, err := h.repo.FindEmployeeByNIP(r.Context(), claims.NIP)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "Gagal memuat data karyawan.")
		return
	}

	now := time.Now().In(h.loc)
	year := now.Year()
	if yStr := strings.TrimSpace(r.URL.Query().Get("tahun")); yStr != "" {
		if y, err := strconv.Atoi(yStr); err == nil && y >= 2020 && y <= 2100 {
			year = y
		}
	}

	res, err := h.repo.GetLeaves(r.Context(), emp, year, now)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "Gagal memuat data cuti.")
		return
	}
	WriteOK(w, "", res)
}

type createLeaveJSON struct {
	TglMulai   string `json:"tgl_mulai"`
	TglSelesai string `json:"tgl_selesai"`
	Jenis      string `json:"jenis"`
	Keterangan string `json:"keterangan"`
}

func normalizeLeaveJenis(raw string) (string, bool) {
	switch strings.ToLower(strings.TrimSpace(raw)) {
	case "cuti", "izin", "sakit", "dipotong":
		return "dipotong", true
	case "cuti_khusus", "khusus":
		return "khusus", true
	case "hak":
		return "hak", true
	default:
		return "", false
	}
}

// POST /api/v1/leaves
func (h *Phase2Handler) CreateLeave(w http.ResponseWriter, r *http.Request) {
	claims, ok := auth.ClaimsFromContext(r.Context())
	if !ok {
		WriteError(w, http.StatusUnauthorized, "Sesi login tidak ditemukan.")
		return
	}

	r.Body = http.MaxBytesReader(w, r.Body, 8<<20)

	var (
		tglMulai   string
		tglSelesai string
		jenis      string
		keterangan string
		buktiBytes []byte
		buktiExt   string
	)

	ct := strings.ToLower(r.Header.Get("Content-Type"))
	if strings.HasPrefix(ct, "multipart/form-data") {
		if err := r.ParseMultipartForm(6 << 20); err != nil {
			WriteError(w, http.StatusBadRequest, "Gagal membaca form pengajuan cuti (maksimal lampiran 5 MB).")
			return
		}
		tglMulai = strings.TrimSpace(r.FormValue("tgl_mulai"))
		tglSelesai = strings.TrimSpace(r.FormValue("tgl_selesai"))
		jenis = strings.ToLower(strings.TrimSpace(r.FormValue("jenis")))
		keterangan = strings.TrimSpace(r.FormValue("keterangan"))

		file, header, err := r.FormFile("bukti")
		if err == nil {
			defer file.Close()
			buktiBytes, err = io.ReadAll(io.LimitReader(file, 5*1024*1024+1))
			if err != nil {
				WriteError(w, http.StatusBadRequest, "Gagal membaca file lampiran bukti.")
				return
			}
			if len(buktiBytes) > 5*1024*1024 {
				WriteError(w, http.StatusBadRequest, "Ukuran lampiran bukti maksimal 5 MB.")
				return
			}
			ext := strings.ToLower(filepath.Ext(header.Filename))
			switch ext {
			case ".jpg", ".jpeg", ".png", ".pdf":
				buktiExt = ext
			default:
				mimeType := http.DetectContentType(buktiBytes)
				switch mimeType {
				case "image/jpeg":
					buktiExt = ".jpg"
				case "image/png":
					buktiExt = ".png"
				case "application/pdf":
					buktiExt = ".pdf"
				default:
					WriteError(w, http.StatusBadRequest, "Format lampiran hanya mendukung JPG, PNG, atau PDF.")
					return
				}
			}
		}
	} else {
		var req createLeaveJSON
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
			WriteError(w, http.StatusBadRequest, "Format data pengajuan cuti tidak valid.")
			return
		}
		tglMulai = strings.TrimSpace(req.TglMulai)
		tglSelesai = strings.TrimSpace(req.TglSelesai)
		jenis = strings.ToLower(strings.TrimSpace(req.Jenis))
		keterangan = strings.TrimSpace(req.Keterangan)
	}

	if tglMulai == "" || tglSelesai == "" || jenis == "" || keterangan == "" {
		WriteError(w, http.StatusBadRequest, "Tanggal mulai, tanggal selesai, jenis cuti, dan keterangan wajib diisi.")
		return
	}
	normJenis, okJenis := normalizeLeaveJenis(jenis)
	if !okJenis {
		WriteError(w, http.StatusBadRequest, "Jenis cuti tidak valid.")
		return
	}
	jenis = normJenis

	sDT, err1 := time.ParseInLocation("2006-01-02", tglMulai, h.loc)
	eDT, err2 := time.ParseInLocation("2006-01-02", tglSelesai, h.loc)
	if err1 != nil || err2 != nil {
		WriteError(w, http.StatusBadRequest, "Format tanggal harus YYYY-MM-DD.")
		return
	}
	if eDT.Before(sDT) {
		WriteError(w, http.StatusBadRequest, "Tanggal selesai tidak boleh sebelum tanggal mulai.")
		return
	}

	now := time.Now().In(h.loc)
	buktiFilename := ""
	buktiFullPath := ""
	if len(buktiBytes) > 0 {
		dir := filepath.Join(h.cfg.UploadRootDir, "bukti_cuti")
		if err := os.MkdirAll(dir, 0o775); err != nil {
			WriteError(w, http.StatusInternalServerError, "Gagal menyiapkan folder upload bukti cuti.")
			return
		}
		buktiFilename = fmt.Sprintf("bukti_cuti_%s_%d%s", claims.NIP, now.Unix(), buktiExt)
		buktiFullPath = filepath.Join(dir, buktiFilename)
		if err := os.WriteFile(buktiFullPath, buktiBytes, 0o664); err != nil {
			WriteError(w, http.StatusInternalServerError, "Gagal menyimpan file bukti cuti.")
			return
		}
	}

	err := h.repo.InsertLeave(r.Context(), repository.InsertLeaveParams{
		NIP:        claims.NIP,
		TglMulai:   tglMulai,
		TglSelesai: tglSelesai,
		Jenis:      jenis,
		Keterangan: keterangan,
		BuktiFile:  buktiFilename,
		Now:        now,
	})
	if err != nil {
		if buktiFullPath != "" {
			_ = os.Remove(buktiFullPath)
		}
		WriteError(w, http.StatusInternalServerError, "Gagal menyimpan pengajuan cuti ke database.")
		return
	}

	WriteOK(w, "Pengajuan cuti berhasil dikirim dan menunggu persetujuan Admin.", map[string]any{
		"status": "Pending",
	})
}

// GET /api/v1/cashbon
func (h *Phase2Handler) GetCashbon(w http.ResponseWriter, r *http.Request) {
	claims, ok := auth.ClaimsFromContext(r.Context())
	if !ok {
		WriteError(w, http.StatusUnauthorized, "Sesi login tidak ditemukan.")
		return
	}
	emp, err := h.repo.FindEmployeeByNIP(r.Context(), claims.NIP)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "Gagal memuat data karyawan.")
		return
	}

	res, err := h.repo.GetCashbon(r.Context(), emp, time.Now().In(h.loc))
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "Gagal memuat data cashbon.")
		return
	}
	WriteOK(w, "", res)
}

type createCashbonJSON struct {
	Jumlah     int    `json:"jumlah"`
	Cicil      int    `json:"cicil"`
	Keterangan string `json:"keterangan"`
}

// POST /api/v1/cashbon
func (h *Phase2Handler) CreateCashbon(w http.ResponseWriter, r *http.Request) {
	claims, ok := auth.ClaimsFromContext(r.Context())
	if !ok {
		WriteError(w, http.StatusUnauthorized, "Sesi login tidak ditemukan.")
		return
	}
	var req createCashbonJSON
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1<<20)).Decode(&req); err != nil {
		WriteError(w, http.StatusBadRequest, "Format data pengajuan cashbon tidak valid.")
		return
	}
	req.Keterangan = strings.TrimSpace(req.Keterangan)

	if req.Jumlah < 50000 {
		WriteError(w, http.StatusBadRequest, "Jumlah pengajuan cashbon minimal Rp 50.000.")
		return
	}
	if req.Cicil < 1 || req.Cicil > 12 {
		WriteError(w, http.StatusBadRequest, "Rencana cicilan harus antara 1 sampai 12 bulan.")
		return
	}
	if req.Keterangan == "" {
		WriteError(w, http.StatusBadRequest, "Alasan atau keterangan pengajuan wajib diisi.")
		return
	}

	hasActive, err := h.repo.HasActiveCashbon(r.Context(), claims.NIP)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "Gagal memeriksa status cashbon aktif.")
		return
	}
	if hasActive {
		WriteError(w, http.StatusConflict, "Anda masih memiliki pengajuan cashbon yang sedang diproses atau belum lunas.")
		return
	}

	now := time.Now().In(h.loc)
	if err := h.repo.InsertCashbon(r.Context(), claims.NIP, req.Jumlah, req.Cicil, req.Keterangan, now); err != nil {
		WriteError(w, http.StatusInternalServerError, "Gagal menyimpan pengajuan cashbon.")
		return
	}

	WriteOK(w, "Pengajuan cashbon berhasil dikirim dan menunggu persetujuan Manajemen.", map[string]any{
		"status": "Pending",
	})
}

// GET /api/v1/announcements
func (h *Phase2Handler) GetAnnouncements(w http.ResponseWriter, r *http.Request) {
	items, err := h.repo.GetAnnouncements(r.Context(), 30, h.loc)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "Gagal memuat pengumuman.")
		return
	}
	WriteOK(w, "", map[string]any{
		"items": items,
	})
}
