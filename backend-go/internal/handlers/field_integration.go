package handlers

import (
	"crypto/subtle"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"log"
	"math"
	"net"
	"net/http"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"time"

	"absensi-api/internal/config"
	"absensi-api/internal/domain"
	"absensi-api/internal/repository"
)

type FieldIntegrationHandler struct {
	repo *repository.MySQLRepo
	cfg  *config.Config
	loc  *time.Location
}

func NewFieldIntegrationHandler(repo *repository.MySQLRepo, cfg *config.Config, loc *time.Location) *FieldIntegrationHandler {
	return &FieldIntegrationHandler{repo: repo, cfg: cfg, loc: loc}
}

type FieldAttendanceRequest struct {
	Source                string   `json:"source"`
	TipeAbsen             string   `json:"tipe_absen"` // "masuk" | "pulang" | "attach_photo"
	NIK                   string   `json:"nik"`
	Nama                  string   `json:"nama"`
	Latitude              *float64 `json:"latitude"`
	Longitude             *float64 `json:"longitude"`
	CustomerNama          string   `json:"customer_nama"`
	Alamat                string   `json:"alamat"`
	KegiatanKode          string   `json:"kegiatan_kode"`
	Timestamp             string   `json:"timestamp,omitempty"`
	HasRemainingTaskToday bool     `json:"has_remaining_task_today"`
	LocalPhotoPath        string   `json:"local_photo_path,omitempty"`
}

func isDirectLoopbackRequest(r *http.Request) bool {
	if strings.TrimSpace(r.Header.Get("X-Real-IP")) != "" || strings.TrimSpace(r.Header.Get("X-Forwarded-For")) != "" {
		return false
	}
	host, _, err := net.SplitHostPort(strings.TrimSpace(r.RemoteAddr))
	if err != nil {
		host = strings.TrimSpace(r.RemoteAddr)
	}
	ip := net.ParseIP(host)
	return ip != nil && ip.IsLoopback()
}

func isFieldSyncTestAccount(nik, nama string) bool {
	cleanNIK := strings.TrimSpace(nik)
	return cleanNIK == "999001" || cleanNIK == "999002" || cleanNIK == "999003" ||
		strings.Contains(strings.ToLower(nama), "testing")
}

func (h *FieldIntegrationHandler) authorize(r *http.Request) bool {
	expected := strings.TrimSpace(h.cfg.FieldSyncSecret)
	provided := strings.TrimSpace(r.Header.Get("X-Integration-Secret"))
	if expected != "" {
		return len(provided) == len(expected) && subtle.ConstantTimeCompare([]byte(provided), []byte(expected)) == 1
	}
	// Fallback hanya jika file secret belum dibuat dan panggilan murni loopback lokal tanpa proxy Nginx.
	return isDirectLoopbackRequest(r)
}

// POST /api/v1/integrations/field-attendance
func (h *FieldIntegrationHandler) SyncFieldAttendance(w http.ResponseWriter, r *http.Request) {
	if !h.authorize(r) {
		WriteError(w, http.StatusForbidden, "Akses integrasi ditolak.")
		return
	}

	r.Body = http.MaxBytesReader(w, r.Body, 1<<20)
	var req FieldAttendanceRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		WriteError(w, http.StatusBadRequest, "Payload JSON integrasi tidak valid.")
		return
	}

	tipe := strings.ToLower(strings.TrimSpace(req.TipeAbsen))
	if tipe != "masuk" && tipe != "pulang" && tipe != "attach_photo" {
		WriteError(w, http.StatusBadRequest, "tipe_absen harus 'masuk', 'pulang', atau 'attach_photo'.")
		return
	}

	eventTime := time.Now().In(h.loc)
	if ts := strings.TrimSpace(req.Timestamp); ts != "" {
		if parsed, parseErr := time.ParseInLocation("2006-01-02 15:04:05", ts, h.loc); parseErr == nil {
			eventTime = parsed
		}
	}
	dateYMD := eventTime.Format("2006-01-02")

	if activeFrom := strings.TrimSpace(h.cfg.FieldSyncActiveFrom); !isFieldSyncTestAccount(req.NIK, req.Nama) && activeFrom != "" && dateYMD < activeFrom {
		WriteOK(w, "Integrasi absensi lapangan terjadwal aktif mulai "+activeFrom+".", map[string]any{
			"synced":      false,
			"reason":      "not_yet_active",
			"active_from": activeFrom,
		})
		return
	}

	emp, err := h.repo.FindEmployeeForFieldSync(r.Context(), req.NIK, req.Nama)
	if err != nil {
		if errors.Is(err, repository.ErrNotFound) {
			WriteOK(w, "Karyawan tidak ditemukan di database Absensi.", map[string]any{
				"synced": false,
				"reason": "employee_not_found",
			})
			return
		}
		WriteError(w, http.StatusInternalServerError, "Gagal mencari data karyawan.")
		return
	}

	// Salin foto dokumentasi kunjungan bila tersedia di direktori resmi server
	copiedPhoto := h.copyAllowedFieldPhoto(emp.NIP, eventTime, req.LocalPhotoPath)

	if tipe == "attach_photo" {
		if copiedPhoto != "" {
			_ = h.repo.AttachFieldPhotoIfEmpty(r.Context(), emp, dateYMD, copiedPhoto)
		}
		WriteOK(w, "Sinkronisasi foto kunjungan selesai.", map[string]any{
			"synced": copiedPhoto != "",
			"photo":  copiedPhoto,
		})
		return
	}

	if req.Latitude == nil || req.Longitude == nil || !domain.IsValidCoordinates(*req.Latitude, *req.Longitude) {
		WriteOK(w, "Koordinat GPS kunjungan tidak valid.", map[string]any{
			"synced": false,
			"reason": "invalid_coordinates",
		})
		return
	}

	distMeters := domain.HaversineMeters(*req.Latitude, *req.Longitude, h.cfg.OfficeLat, h.cfg.OfficeLon)
	distKm := math.Round((distMeters/1000.0)*10) / 10
	koordStr := fmt.Sprintf("%.7f,%.7f", *req.Latitude, *req.Longitude)

	sourceLabel := "Kunjungan Teknisi"
	deviceLabel := "App Teknisi Loewix"
	if strings.EqualFold(strings.TrimSpace(req.Source), "sales") {
		sourceLabel = "Kunjungan Sales"
		deviceLabel = "App Sales Loewix"
	}

	lokasiParts := []string{}
	if cn := strings.TrimSpace(req.CustomerNama); cn != "" {
		lokasiParts = append(lokasiParts, cn)
	}
	if al := strings.TrimSpace(req.Alamat); al != "" {
		lokasiParts = append(lokasiParts, al)
	}
	lokasiDesc := strings.Join(lokasiParts, " — ")
	if lokasiDesc == "" {
		lokasiDesc = "Lokasi Customer"
	}
	lokasiFinal := fmt.Sprintf("[%s] %s (%.1f km dari kantor)", sourceLabel, lokasiDesc, distKm)

	effShift := h.repo.GetEffectiveShift(r.Context(), emp, dateYMD)
	shiftInfo := domain.ResolveShiftInfo(effShift, emp.NIP, eventTime)

	if tipe == "masuk" {
		todayAtt, attErr := h.repo.GetTodayAttendance(r.Context(), emp, dateYMD)
		if attErr != nil {
			WriteError(w, http.StatusInternalServerError, "Gagal memeriksa presensi hari ini.")
			return
		}
		if !shiftInfo.IsBypass && todayAtt != nil && todayAtt.Masuk != nil {
			WriteOK(w, "Karyawan sudah memiliki Absen Masuk hari ini.", map[string]any{
				"synced": false,
				"reason": "already_checked_in",
			})
			return
		}
		if shiftInfo.IsPastCheckInLock {
			actorLabel := "teknisi"
			if strings.EqualFold(strings.TrimSpace(req.Source), "sales") {
				actorLabel = "sales"
			}
			warnMsg := fmt.Sprintf(
				"Kunjungan dimulai lewat batas absen pagi (%s WIB). Absen Masuk lapangan terkunci — %s wajib sudah Absen Masuk di kantor.",
				shiftInfo.CheckInLimit, actorLabel,
			)
			WriteOK(w, warnMsg, map[string]any{
				"synced":              false,
				"reason":              "past_morning_checkin_limit",
				"must_checkin_office": true,
				"warning_title":       "Batas Absen Pagi Terlewat!",
				"warning_message":     warnMsg,
				"check_in_limit":      shiftInfo.CheckInLimit,
				"distance_km":         distKm,
			})
			return
		}

		err = h.repo.InsertAttendance(r.Context(), repository.InsertAttendanceParams{
			Now:             eventTime,
			TipeAbsen:       "masuk",
			ImageFilename:   copiedPhoto,
			Pin:             emp.PinAbsen,
			NIP:             emp.NIP,
			NIK:             emp.NIK,
			Nama:            emp.Nama,
			LokasiAbsen:     lokasiFinal,
			LokasiKoordinat: koordStr,
			IPAddress:       ClientIP(r),
			DeviceName:      deviceLabel + " (Auto Clock-In)",
			VerifStatus:     "Yes",
		})
		if err != nil {
			log.Printf("[field-sync] gagal simpan masuk nip=%s: %v", emp.NIP, err)
			WriteError(w, http.StatusInternalServerError, "Gagal menyimpan Absen Masuk lapangan.")
			return
		}

		WriteOK(w, "Absen Masuk lapangan tercatat otomatis.", map[string]any{
			"synced":      true,
			"tipe_absen":  "masuk",
			"nip":         emp.NIP,
			"jam":         eventTime.Format("15:04:05"),
			"distance_km": distKm,
		})
		return
	}

	// tipe == "pulang" (Opsi A berdasarkan jarak GPS dari kantor PIK)
	stdEndMin := domain.FieldStandardEndMinutes(req.Source, effShift, eventTime)
	minOutMin, tierLabel := domain.MinFieldCheckOutMinutesForSource(req.Source, effShift, emp.NIP, eventTime, distKm)
	currMin := eventTime.Hour()*60 + eventTime.Minute()

	if !shiftInfo.IsBypass && req.HasRemainingTaskToday && currMin < stdEndMin {
		WriteOK(w, "Masih ada jadwal kunjungan aktif lain hari ini sebelum jam pulang shift.", map[string]any{
			"synced":      false,
			"reason":      "has_remaining_task_today",
			"distance_km": distKm,
		})
		return
	}

	if !shiftInfo.IsBypass && currMin < minOutMin {
		minStr := fmt.Sprintf("%02d:%02d", minOutMin/60, minOutMin%60)
		var warnTitle, warnMsg string
		if distKm < 15.0 {
			warnTitle = "Wajib Absen Pulang di Kantor!"
			warnMsg = fmt.Sprintf(
				"Tugas pelanggan selesai, namun lokasi masih Dekat Kantor (%.1f km < 15 km) & belum pukul %s WIB. Absen Pulang belum tercatat — silakan kembali ke kantor untuk Absen Pulang.",
				distKm, minStr,
			)
		} else {
			warnTitle = "Belum Masuk Jam Pulang Lapangan!"
			warnMsg = fmt.Sprintf(
				"Tugas pelanggan selesai pukul %s WIB (sebelum batas pulang lapangan %s WIB untuk jarak %.1f km). Absen Pulang belum tercatat — silakan kembali ke kantor untuk Absen Pulang.",
				eventTime.Format("15:04"), minStr, distKm,
			)
		}
		WriteOK(w, warnMsg, map[string]any{
			"synced":             false,
			"reason":             "before_min_field_checkout",
			"must_return_office": true,
			"warning_title":      warnTitle,
			"warning_message":    warnMsg,
			"distance_km":        distKm,
			"tier":               tierLabel,
			"min_checkout_time":  minStr,
		})
		return
	}

	err = h.repo.UpsertFieldCheckOut(r.Context(), repository.InsertAttendanceParams{
		Now:             eventTime,
		TipeAbsen:       "pulang",
		ImageFilename:   copiedPhoto,
		Pin:             emp.PinAbsen,
		NIP:             emp.NIP,
		NIK:             emp.NIK,
		Nama:            emp.Nama,
		LokasiAbsen:     lokasiFinal,
		LokasiKoordinat: koordStr,
		IPAddress:       ClientIP(r),
		DeviceName:      fmt.Sprintf("%s (%s)", deviceLabel, tierLabel),
		VerifStatus:     "Yes",
	})
	if err != nil {
		log.Printf("[field-sync] gagal simpan pulang nip=%s: %v", emp.NIP, err)
		WriteError(w, http.StatusInternalServerError, "Gagal menyimpan Absen Pulang lapangan.")
		return
	}

	WriteOK(w, "Absen Pulang lapangan tercatat otomatis.", map[string]any{
		"synced":      true,
		"tipe_absen":  "pulang",
		"nip":         emp.NIP,
		"jam":         eventTime.Format("15:04:05"),
		"distance_km": distKm,
		"tier":        tierLabel,
	})
}

func (h *FieldIntegrationHandler) copyAllowedFieldPhoto(nip string, ts time.Time, rawPath string) string {
	rawPath = strings.TrimSpace(rawPath)
	allowedBase := strings.TrimSpace(h.cfg.AllowedFieldPhotoDir)
	if rawPath == "" || allowedBase == "" {
		return ""
	}
	cleanTarget := filepath.Clean(rawPath)
	if resolvedTarget, err := filepath.EvalSymlinks(cleanTarget); err == nil {
		cleanTarget = resolvedTarget
	}
	allowedDirs := []string{
		filepath.Clean(allowedBase),
		"/www/wwwroot/teknisi-api-github.id-giti.com/public/storage/image",
	}
	isAllowed := false
	for _, dir := range allowedDirs {
		if dir == "" {
			continue
		}
		cleanDir := filepath.Clean(dir)
		if resolvedDir, err := filepath.EvalSymlinks(cleanDir); err == nil {
			cleanDir = resolvedDir
		}
		if strings.HasPrefix(cleanTarget, cleanDir+string(os.PathSeparator)) {
			isAllowed = true
			break
		}
	}
	if !isAllowed {
		return ""
	}
	ext := strings.ToLower(filepath.Ext(cleanTarget))
	if ext != ".jpg" && ext != ".jpeg" && ext != ".png" {
		return ""
	}
	data, err := os.ReadFile(cleanTarget)
	if err != nil || len(data) == 0 || len(data) > 10<<20 {
		return ""
	}
	if err := os.MkdirAll(h.cfg.UploadAttendanceDir, 0o775); err != nil {
		return ""
	}
	if ext == ".jpeg" {
		ext = ".jpg"
	}
	filename := fmt.Sprintf("presensi_%s_%s_field%s", nip, ts.Format("20060102_150405"), ext)
	dst := filepath.Join(h.cfg.UploadAttendanceDir, filename)
	if err := os.WriteFile(dst, data, 0o664); err != nil {
		return ""
	}
	return filename
}

// GET /api/v1/integrations/field-leaves?nik=...&nama=...&tahun=2027
func (h *FieldIntegrationHandler) GetFieldLeaves(w http.ResponseWriter, r *http.Request) {
	if !h.authorize(r) {
		WriteError(w, http.StatusForbidden, "Akses integrasi ditolak.")
		return
	}
	nik := strings.TrimSpace(r.URL.Query().Get("nik"))
	nama := strings.TrimSpace(r.URL.Query().Get("nama"))
	if nik == "" && nama == "" {
		WriteError(w, http.StatusBadRequest, "Identitas karyawan (NIK/Nama) wajib disertakan.")
		return
	}

	emp, err := h.repo.FindEmployeeForFieldSync(r.Context(), nik, nama)
	if err != nil {
		if errors.Is(err, repository.ErrNotFound) {
			WriteError(w, http.StatusNotFound, "Data karyawan belum terhubung di Master Karyawan Absensi. Hubungi HRD.")
			return
		}
		WriteError(w, http.StatusInternalServerError, "Gagal memuat data karyawan.")
		return
	}

	now := time.Now().In(h.loc)
	year := now.Year()
	if yStr := strings.TrimSpace(r.URL.Query().Get("tahun")); yStr != "" {
		if y, yErr := strconv.Atoi(yStr); yErr == nil && y >= 2020 && y <= 2100 {
			year = y
		}
	}

	res, err := h.repo.GetLeaves(r.Context(), emp, year, now)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "Gagal memuat data kuota dan riwayat cuti.")
		return
	}
	WriteOK(w, "", res)
}

// GET /api/v1/integrations/field-payslip?nik=...&nama=...&bulan=12&tahun=2026
func (h *FieldIntegrationHandler) GetFieldPayslip(w http.ResponseWriter, r *http.Request) {
	if !h.authorize(r) {
		WriteError(w, http.StatusForbidden, "Akses integrasi ditolak.")
		return
	}
	nik := strings.TrimSpace(r.URL.Query().Get("nik"))
	nama := strings.TrimSpace(r.URL.Query().Get("nama"))
	if nik == "" && nama == "" {
		WriteError(w, http.StatusBadRequest, "Identitas karyawan (NIK/Nama) wajib disertakan.")
		return
	}

	emp, err := h.repo.FindEmployeeForFieldSync(r.Context(), nik, nama)
	if err != nil {
		if errors.Is(err, repository.ErrNotFound) {
			WriteError(w, http.StatusNotFound, "Data karyawan belum terhubung di Master Karyawan Absensi. Hubungi HRD.")
			return
		}
		WriteError(w, http.StatusInternalServerError, "Gagal memuat data karyawan.")
		return
	}

	now := time.Now().In(h.loc)
	month := int(now.Month())
	year := now.Year()
	if mStr := strings.TrimSpace(r.URL.Query().Get("bulan")); mStr != "" {
		if m, mErr := strconv.Atoi(mStr); mErr == nil && m >= 1 && m <= 12 {
			month = m
		}
	}
	if yStr := strings.TrimSpace(r.URL.Query().Get("tahun")); yStr != "" {
		if y, yErr := strconv.Atoi(yStr); yErr == nil && y >= 2020 && y <= 2100 {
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

type FieldCreateLeaveRequest struct {
	Source      string `json:"source"`
	NIK         string `json:"nik"`
	Nama        string `json:"nama"`
	TglMulai    string `json:"tgl_mulai"`
	TglSelesai  string `json:"tgl_selesai"`
	Jenis       string `json:"jenis"`
	Keterangan  string `json:"keterangan"`
	BuktiBase64 string `json:"bukti_base64,omitempty"`
	BuktiExt    string `json:"bukti_ext,omitempty"`
}

// POST /api/v1/integrations/field-leaves
func (h *FieldIntegrationHandler) CreateFieldLeave(w http.ResponseWriter, r *http.Request) {
	if !h.authorize(r) {
		WriteError(w, http.StatusForbidden, "Akses integrasi ditolak.")
		return
	}

	r.Body = http.MaxBytesReader(w, r.Body, 10<<20)
	var req FieldCreateLeaveRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		WriteError(w, http.StatusBadRequest, "Format data pengajuan cuti tidak valid.")
		return
	}

	emp, err := h.repo.FindEmployeeForFieldSync(r.Context(), req.NIK, req.Nama)
	if err != nil {
		if errors.Is(err, repository.ErrNotFound) {
			WriteError(w, http.StatusNotFound, "Data karyawan belum terhubung di Master Karyawan Absensi. Hubungi HRD.")
			return
		}
		WriteError(w, http.StatusInternalServerError, "Gagal memuat data karyawan.")
		return
	}

	tglMulai := strings.TrimSpace(req.TglMulai)
	tglSelesai := strings.TrimSpace(req.TglSelesai)
	keterangan := strings.TrimSpace(req.Keterangan)
	rawJenis := strings.ToLower(strings.TrimSpace(req.Jenis))
	if tglMulai == "" || tglSelesai == "" || rawJenis == "" || keterangan == "" {
		WriteError(w, http.StatusBadRequest, "Tanggal mulai, tanggal selesai, jenis cuti, dan keterangan wajib diisi.")
		return
	}

	normJenis, okJenis := normalizeLeaveJenis(rawJenis)
	if !okJenis {
		WriteError(w, http.StatusBadRequest, "Jenis cuti tidak valid.")
		return
	}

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

	var buktiBytes []byte
	var buktiExt string
	if rawB64 := strings.TrimSpace(req.BuktiBase64); rawB64 != "" {
		if idx := strings.Index(rawB64, ","); idx != -1 {
			rawB64 = rawB64[idx+1:]
		}
		rawB64 = strings.ReplaceAll(rawB64, " ", "+")
		decoded, decErr := base64.StdEncoding.DecodeString(rawB64)
		if decErr != nil || len(decoded) == 0 {
			WriteError(w, http.StatusBadRequest, "Lampiran bukti tidak dapat dibaca.")
			return
		}
		if len(decoded) > 5*1024*1024 {
			WriteError(w, http.StatusBadRequest, "Ukuran lampiran bukti maksimal 5 MB.")
			return
		}
		mimeType := http.DetectContentType(decoded)
		switch mimeType {
		case "image/jpeg":
			buktiExt = ".jpg"
		case "image/png":
			buktiExt = ".png"
		case "application/pdf":
			buktiExt = ".pdf"
		default:
			extHint := strings.ToLower(strings.TrimSpace(req.BuktiExt))
			if extHint == ".jpg" || extHint == ".jpeg" || extHint == ".png" || extHint == ".pdf" {
				if extHint == ".jpeg" {
					extHint = ".jpg"
				}
				buktiExt = extHint
			} else {
				WriteError(w, http.StatusBadRequest, "Format lampiran hanya mendukung JPG, PNG, atau PDF.")
				return
			}
		}
		buktiBytes = decoded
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
		buktiFilename = fmt.Sprintf("bukti_cuti_%s_%d%s", emp.NIP, now.Unix(), buktiExt)
		buktiFullPath = filepath.Join(dir, buktiFilename)
		if err := os.WriteFile(buktiFullPath, buktiBytes, 0o664); err != nil {
			WriteError(w, http.StatusInternalServerError, "Gagal menyimpan file bukti cuti.")
			return
		}
	}

	if err := h.repo.InsertLeave(r.Context(), repository.InsertLeaveParams{
		NIP:        emp.NIP,
		TglMulai:   tglMulai,
		TglSelesai: tglSelesai,
		Jenis:      normJenis,
		Keterangan: keterangan,
		BuktiFile:  buktiFilename,
		Now:        now,
	}); err != nil {
		if buktiFullPath != "" {
			_ = os.Remove(buktiFullPath)
		}
		WriteError(w, http.StatusInternalServerError, "Gagal menyimpan pengajuan cuti ke database.")
		return
	}

	WriteOK(w, "Pengajuan cuti berhasil dikirim dan menunggu persetujuan Admin HRD.", map[string]any{
		"status": "Pending",
	})
}
