package handlers

import (
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"math"
	"net/http"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"time"

	"absensi-api/internal/auth"
	"absensi-api/internal/config"
	"absensi-api/internal/domain"
	"absensi-api/internal/repository"
)

type AttendanceHandler struct {
	repo *repository.MySQLRepo
	cfg  *config.Config
	loc  *time.Location
}

func NewAttendanceHandler(repo *repository.MySQLRepo, cfg *config.Config, loc *time.Location) *AttendanceHandler {
	return &AttendanceHandler{repo: repo, cfg: cfg, loc: loc}
}

type TodayStatusResponse struct {
	ServerTimeWIB string                      `json:"server_time_wib"`
	Shift         domain.ShiftInfo            `json:"shift"`
	Geofence      GeofenceConfig              `json:"geofence"`
	Today         *repository.TodayAttendance `json:"today"`
}

func (h *AttendanceHandler) GetToday(w http.ResponseWriter, r *http.Request) {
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
	todayYMD := now.Format("2006-01-02")
	effShift := h.repo.GetEffectiveShift(r.Context(), emp, todayYMD)
	shiftInfo := domain.ResolveShiftInfo(effShift, emp.NIP, now)

	todayAtt, err := h.repo.GetTodayAttendance(r.Context(), emp, todayYMD)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "Gagal memuat presensi hari ini.")
		return
	}

	WriteOK(w, "", TodayStatusResponse{
		ServerTimeWIB: now.Format(time.RFC3339),
		Shift:         shiftInfo,
		Geofence: GeofenceConfig{
			OfficeLat:    h.cfg.OfficeLat,
			OfficeLon:    h.cfg.OfficeLon,
			RadiusMeters: h.cfg.OfficeRadiusMeters,
		},
		Today: todayAtt,
	})
}

type submitJSONPayload struct {
	TipeAbsen   string   `json:"tipe_absen"`
	FotoAbsen   string   `json:"foto_absen"`
	LokasiAbsen string   `json:"lokasi_absen"`
	Latitude    *float64 `json:"latitude"`
	Longitude   *float64 `json:"longitude"`
	DeviceName  string   `json:"device_name"`
}

type SubmitAttendanceResponse struct {
	Verif          string                      `json:"verif"`
	DistanceMeters *float64                    `json:"distance_meters,omitempty"`
	Punch          *repository.AttendancePunch `json:"punch"`
}

func (h *AttendanceHandler) Submit(w http.ResponseWriter, r *http.Request) {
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

	r.Body = http.MaxBytesReader(w, r.Body, 12<<20) // maks 12 MB

	var (
		tipeAbsen   string
		lokasiAbsen string
		deviceName  string
		latPtr      *float64
		lonPtr      *float64
		imageBytes  []byte
		ext         string
	)

	ct := strings.ToLower(r.Header.Get("Content-Type"))
	if strings.HasPrefix(ct, "multipart/form-data") {
		if err := r.ParseMultipartForm(10 << 20); err != nil {
			WriteError(w, http.StatusBadRequest, "Gagal membaca upload foto presensi (maksimal 10 MB).")
			return
		}
		tipeAbsen = strings.ToLower(strings.TrimSpace(r.FormValue("tipe_absen")))
		lokasiAbsen = strings.TrimSpace(r.FormValue("lokasi_absen"))
		deviceName = strings.TrimSpace(r.FormValue("device_name"))

		if v := strings.TrimSpace(r.FormValue("latitude")); v != "" {
			if f, err := strconv.ParseFloat(v, 64); err == nil {
				latPtr = &f
			}
		}
		if v := strings.TrimSpace(r.FormValue("longitude")); v != "" {
			if f, err := strconv.ParseFloat(v, 64); err == nil {
				lonPtr = &f
			}
		}

		file, _, err := r.FormFile("photo")
		if err != nil {
			WriteError(w, http.StatusBadRequest, "Foto selfie presensi wajib dilampirkan.")
			return
		}
		defer file.Close()
		imageBytes, err = io.ReadAll(io.LimitReader(file, 10<<20))
		if err != nil || len(imageBytes) == 0 {
			WriteError(w, http.StatusBadRequest, "Data foto tidak boleh kosong.")
			return
		}
	} else {
		var payload submitJSONPayload
		if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
			WriteError(w, http.StatusBadRequest, "Format data presensi tidak valid.")
			return
		}
		tipeAbsen = strings.ToLower(strings.TrimSpace(payload.TipeAbsen))
		lokasiAbsen = strings.TrimSpace(payload.LokasiAbsen)
		deviceName = strings.TrimSpace(payload.DeviceName)
		latPtr = payload.Latitude
		lonPtr = payload.Longitude

		b64 := strings.TrimSpace(payload.FotoAbsen)
		if idx := strings.Index(b64, ","); idx != -1 {
			b64 = b64[idx+1:]
		}
		b64 = strings.ReplaceAll(b64, " ", "+")
		imageBytes, err = base64.StdEncoding.DecodeString(b64)
		if err != nil || len(imageBytes) == 0 {
			WriteError(w, http.StatusBadRequest, "Data foto base64 tidak valid.")
			return
		}
	}

	if tipeAbsen != "masuk" && tipeAbsen != "pulang" {
		WriteError(w, http.StatusBadRequest, "Tipe absensi harus 'masuk' atau 'pulang'.")
		return
	}

	mimeType := http.DetectContentType(imageBytes)
	switch mimeType {
	case "image/jpeg":
		ext = ".jpg"
	case "image/png":
		ext = ".png"
	default:
		WriteError(w, http.StatusBadRequest, "Format foto tidak didukung. Gunakan foto JPEG atau PNG.")
		return
	}

	if lokasiAbsen == "" {
		lokasiAbsen = "Lokasi tidak terdeteksi"
	}
	if deviceName == "" {
		deviceName = "iOS App"
	}

	now := time.Now().In(h.loc)
	todayYMD := now.Format("2006-01-02")

	// Cek apakah sudah pernah absen tipe yang sama hari ini
	todayAtt, err := h.repo.GetTodayAttendance(r.Context(), emp, todayYMD)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "Gagal memeriksa status presensi hari ini.")
		return
	}
	effShift := h.repo.GetEffectiveShift(r.Context(), emp, todayYMD)
	shiftInfo := domain.ResolveShiftInfo(effShift, emp.NIP, now)

	if !shiftInfo.IsBypass {
		if tipeAbsen == "masuk" && todayAtt.Masuk != nil {
			WriteError(w, http.StatusConflict, "Anda sudah melakukan absen masuk hari ini pada pukul "+todayAtt.Masuk.Jam+" WIB.")
			return
		}
		if tipeAbsen == "pulang" && todayAtt.Pulang != nil {
			WriteError(w, http.StatusConflict, "Anda sudah melakukan absen pulang hari ini pada pukul "+todayAtt.Pulang.Jam+" WIB.")
			return
		}
	}

	// Validasi batas waktu shift (sama persis dengan process_attendance.php)
	if tipeAbsen == "masuk" && shiftInfo.IsPastCheckInLock {
		WriteError(w, http.StatusForbidden, "Presensi masuk terkunci! Waktu presensi masuk telah berakhir (maksimal 1 jam setelah jam masuk shift: "+shiftInfo.CheckInLimit+" WIB).")
		return
	}
	if tipeAbsen == "pulang" && shiftInfo.IsBeforeCheckOut {
		WriteError(w, http.StatusForbidden, "Absen pulang terkunci! Absen pulang baru dapat dilakukan mulai pukul "+shiftInfo.MinCheckOutTime+" WIB.")
		return
	}

	// Hitung geofence
	verifStatus := "Pending"
	koordinatStr := "Koordinat tidak valid/tersedia"
	var distPtr *float64
	if latPtr != nil && lonPtr != nil && domain.IsValidCoordinates(*latPtr, *lonPtr) {
		koordinatStr = fmt.Sprintf("%.7f,%.7f", *latPtr, *lonPtr)
		dist := domain.HaversineMeters(*latPtr, *lonPtr, h.cfg.OfficeLat, h.cfg.OfficeLon)
		rounded := math.Round(dist*10) / 10
		distPtr = &rounded
		if dist <= h.cfg.OfficeRadiusMeters {
			verifStatus = "Yes"
		}
	}
	if shiftInfo.IsBypass {
		verifStatus = "Yes"
	}

	// Simpan file foto ke folder uploads/attendance/
	if err := os.MkdirAll(h.cfg.UploadAttendanceDir, 0o775); err != nil {
		WriteError(w, http.StatusInternalServerError, "Gagal menyiapkan folder penyimpanan foto di server.")
		return
	}
	filename := fmt.Sprintf("presensi_%s_%s%s", emp.NIP, now.Format("20060102_150405"), ext)
	fullpath := filepath.Join(h.cfg.UploadAttendanceDir, filename)
	if err := os.WriteFile(fullpath, imageBytes, 0o664); err != nil {
		WriteError(w, http.StatusInternalServerError, "Gagal menyimpan foto presensi di server.")
		return
	}

	err = h.repo.InsertAttendance(r.Context(), repository.InsertAttendanceParams{
		Now:             now,
		TipeAbsen:       tipeAbsen,
		ImageFilename:   filename,
		Pin:             emp.PinAbsen,
		NIP:             emp.NIP,
		NIK:             emp.NIK,
		Nama:            emp.Nama,
		LokasiAbsen:     lokasiAbsen,
		LokasiKoordinat: koordinatStr,
		IPAddress:       ClientIP(r),
		DeviceName:      deviceName,
		VerifStatus:     verifStatus,
	})
	if err != nil {
		_ = os.Remove(fullpath)
		WriteError(w, http.StatusInternalServerError, "Gagal menyimpan data presensi ke database.")
		return
	}

	msg := "Presensi " + tipeAbsen + " berhasil dicatat."
	if verifStatus != "Yes" {
		msg = "Presensi " + tipeAbsen + " tercatat di luar radius kantor (>150m) dan menunggu verifikasi Admin agar terbaca di rekap."
	}

	WriteOK(w, msg, SubmitAttendanceResponse{
		Verif:          verifStatus,
		DistanceMeters: distPtr,
		Punch: &repository.AttendancePunch{
			TipeAbsen:       tipeAbsen,
			Jam:             now.Format("15:04:05"),
			Verif:           verifStatus,
			LokasiAbsen:     lokasiAbsen,
			LokasiKoordinat: koordinatStr,
			PhotoURL:        h.cfg.PublicBaseURL + "/uploads/attendance/" + filename,
		},
	})
}

func (h *AttendanceHandler) GetHistory(w http.ResponseWriter, r *http.Request) {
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

	history, err := h.repo.GetMonthlyAttendanceHistory(r.Context(), emp, year, month, h.loc)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "Gagal memuat riwayat presensi.")
		return
	}
	WriteOK(w, "", history)
}
