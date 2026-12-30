package handlers

import (
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log"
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
	"absensi-api/internal/face"
	"absensi-api/internal/repository"
)

type AttendanceHandler struct {
	repo       *repository.MySQLRepo
	cfg        *config.Config
	loc        *time.Location
	faceClient *face.Client
}

func NewAttendanceHandler(repo *repository.MySQLRepo, cfg *config.Config, loc *time.Location, faceClient *face.Client) *AttendanceHandler {
	return &AttendanceHandler{repo: repo, cfg: cfg, loc: loc, faceClient: faceClient}
}

type TodayStatusResponse struct {
	ServerTimeWIB    string                           `json:"server_time_wib"`
	Shift            domain.ShiftInfo                 `json:"shift"`
	Geofence         GeofenceConfig                   `json:"geofence"`
	Today            *repository.TodayAttendance      `json:"today"`
	FaceVerification *repository.FaceVerificationInfo `json:"face_verification,omitempty"`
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

	faceInfo := h.repo.GetFaceVerificationInfo(r.Context(), emp)

	WriteOK(w, "", TodayStatusResponse{
		ServerTimeWIB: now.Format(time.RFC3339),
		Shift:         shiftInfo,
		Geofence: GeofenceConfig{
			OfficeLat:    h.cfg.OfficeLat,
			OfficeLon:    h.cfg.OfficeLon,
			RadiusMeters: h.cfg.OfficeRadiusMeters,
		},
		Today:            todayAtt,
		FaceVerification: faceInfo,
	})
}

type submitJSONPayload struct {
	TipeAbsen      string   `json:"tipe_absen"`
	FotoAbsen      string   `json:"foto_absen"`
	LokasiAbsen    string   `json:"lokasi_absen"`
	Latitude       *float64 `json:"latitude"`
	Longitude      *float64 `json:"longitude"`
	DeviceName     string   `json:"device_name"`
	LivenessPassed *bool    `json:"liveness_passed,omitempty"`
}

type SubmitAttendanceResponse struct {
	Verif          string                      `json:"verif"`
	DistanceMeters *float64                    `json:"distance_meters,omitempty"`
	FaceScore      *float64                    `json:"face_score,omitempty"`
	FaceStatus     string                      `json:"face_status,omitempty"`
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
		tipeAbsen      string
		lokasiAbsen    string
		deviceName     string
		latPtr         *float64
		lonPtr         *float64
		livenessPassed *bool
		imageBytes     []byte
		ext            string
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

		if lv := strings.ToLower(strings.TrimSpace(r.FormValue("liveness_passed"))); lv != "" {
			b := (lv == "1" || lv == "true" || lv == "yes")
			livenessPassed = &b
		}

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
		livenessPassed = payload.LivenessPassed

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
		if tipeAbsen == "masuk" && todayAtt.Pulang != nil {
			WriteError(w, http.StatusConflict, "Anda sudah melakukan absen pulang hari ini pada pukul "+todayAtt.Pulang.Jam+" WIB.")
			return
		}
		if tipeAbsen == "pulang" && todayAtt.Pulang != nil {
			WriteError(w, http.StatusConflict, "Anda sudah melakukan absen pulang hari ini pada pukul "+todayAtt.Pulang.Jam+" WIB.")
			return
		}
	}

	// Absen Masuk tetap dibuka tanpa kunci 1 jam agar menit keterlambatan aktual tercatat;
	// hanya Absen Pulang yang menunggu jam buka pulang shift.
	if tipeAbsen == "pulang" && shiftInfo.IsBeforeCheckOut {
		WriteError(w, http.StatusForbidden, "Absen pulang terkunci! Absen pulang baru dapat dilakukan mulai pukul "+shiftInfo.MinCheckOutTime+" WIB.")
		return
	}

	// Verifikasi wajah bertahap per karyawan (off | trial | strict)
	var (
		faceScorePtr  *float64
		faceCosinePtr *float64
		faceStatus    string
		faceMsgSuffix string
	)
	faceMode := h.repo.GetEmployeeFaceMode(r.Context(), emp.NIP)
	if faceMode == "trial" || faceMode == "strict" {
		prof, profErr := h.repo.GetFaceProfile(r.Context(), emp.NIP)
		profStatus := "unregistered"
		if profErr == nil && prof != nil {
			profStatus = strings.ToLower(strings.TrimSpace(prof.Status))
		}

		if profStatus != "approved" || prof == nil || len(prof.Embeddings) == 0 {
			if faceMode == "strict" {
				if profStatus == "pending" {
					WriteError(w, http.StatusForbidden, "Data wajah Anda sedang menunggu persetujuan HR/Admin. Hubungi admin agar disetujui sebelum presensi.")
					return
				}
				WriteError(w, http.StatusForbidden, "Verifikasi wajah wajib aktif. Silakan daftarkan wajah Anda terlebih dahulu sebelum presensi.")
				return
			}
			// Mode trial: catat status tapi tidak memblokir absen
			if profStatus == "pending" {
				faceStatus = "pending_approval"
			} else {
				faceStatus = "unregistered"
			}
		} else {
			if faceMode == "strict" && (livenessPassed == nil || !*livenessPassed) {
				WriteError(w, http.StatusBadRequest, "Verifikasi liveness wajah diperlukan. Gunakan kamera verifikasi wajah dan kedipkan mata.")
				return
			}
			embRes, embErr := h.faceClient.ExtractEmbedding(r.Context(), imageBytes)
			if embErr != nil {
				var fvErr *face.FaceValidationError
				if errors.As(embErr, &fvErr) {
					if faceMode == "strict" {
						WriteError(w, http.StatusUnprocessableEntity, fvErr.Error())
						return
					}
					faceStatus = "trial_" + fvErr.Code
				} else {
					if faceMode == "strict" {
						WriteError(w, http.StatusServiceUnavailable, "Layanan pengenalan wajah server sedang belum aktif. Coba lagi sebentar atau hubungi admin.")
						return
					}
					faceStatus = "service_unavailable"
				}
			} else {
				bestCos := face.BestCosine(embRes.Embedding, prof.Embeddings)
				scorePct := face.CosineToPercent(bestCos, h.cfg.FaceMatchThreshold)
				cosRounded := math.Round(bestCos*10000) / 10000
				faceScorePtr = &scorePct
				faceCosinePtr = &cosRounded

				if bestCos >= h.cfg.FaceMatchThreshold {
					if faceMode == "trial" {
						faceStatus = "trial_matched"
						faceMsgSuffix = fmt.Sprintf(" (Uji Coba Wajah: %.0f%% cocok)", scorePct)
					} else {
						faceStatus = "matched"
						faceMsgSuffix = fmt.Sprintf(" (Wajah terverifikasi %.0f%%)", scorePct)
					}
				} else {
					if faceMode == "strict" {
						WriteError(w, http.StatusForbidden, fmt.Sprintf("Verifikasi wajah tidak cocok (skor %.0f%%). Pastikan pencahayaan cukup dan gunakan wajah Anda sendiri.", scorePct))
						return
					}
					faceStatus = "trial_mismatch"
					faceMsgSuffix = fmt.Sprintf(" (Uji Coba Wajah: skor %.0f%% — tercatat untuk evaluasi)", scorePct)
				}
			}
		}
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
		FaceScore:       faceScorePtr,
		FaceCosine:      faceCosinePtr,
		FaceStatus:      faceStatus,
		LivenessPassed:  livenessPassed,
	})
	if err != nil {
		log.Printf("[attendance/submit] gagal simpan DB nip=%s tipe=%s ip=%s verif=%s: %v", emp.NIP, tipeAbsen, ClientIP(r), verifStatus, err)
		_ = os.Remove(fullpath)
		WriteError(w, http.StatusInternalServerError, "Gagal menyimpan data presensi ke database.")
		return
	}

	msg := "Presensi " + tipeAbsen + " berhasil dicatat." + faceMsgSuffix
	if verifStatus != "Yes" {
		msg = "Presensi " + tipeAbsen + " tercatat di luar radius kantor (>150m) dan menunggu verifikasi Admin agar terbaca di rekap." + faceMsgSuffix
	}

	WriteOK(w, msg, SubmitAttendanceResponse{
		Verif:          verifStatus,
		DistanceMeters: distPtr,
		FaceScore:      faceScorePtr,
		FaceStatus:     faceStatus,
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
