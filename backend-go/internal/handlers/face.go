package handlers

import (
	"errors"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"time"

	"absensi-api/internal/auth"
	"absensi-api/internal/config"
	"absensi-api/internal/face"
	"absensi-api/internal/repository"
)

type FaceHandler struct {
	repo       *repository.MySQLRepo
	cfg        *config.Config
	loc        *time.Location
	faceClient *face.Client
}

func NewFaceHandler(repo *repository.MySQLRepo, cfg *config.Config, loc *time.Location, faceClient *face.Client) *FaceHandler {
	return &FaceHandler{
		repo:       repo,
		cfg:        cfg,
		loc:        loc,
		faceClient: faceClient,
	}
}

// GET /api/v1/face/status
func (h *FaceHandler) GetStatus(w http.ResponseWriter, r *http.Request) {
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

	info := h.repo.GetFaceVerificationInfo(r.Context(), emp)
	WriteOK(w, "", info)
}

// POST /api/v1/face/enroll (multipart: photo_front [required], photo_left [optional], photo_right [optional])
func (h *FaceHandler) Enroll(w http.ResponseWriter, r *http.Request) {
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

	// Cek apakah wajah sudah dikunci (Approved) — hanya Admin yang dapat reset
	existing, err := h.repo.GetFaceProfile(r.Context(), emp.NIP)
	if err == nil && existing != nil && strings.EqualFold(existing.Status, "approved") {
		WriteError(w, http.StatusForbidden, "Data wajah Anda sudah terverifikasi dan terkunci. Hubungi HR/Admin jika perlu reset wajah.")
		return
	}

	r.Body = http.MaxBytesReader(w, r.Body, 24<<20) // maks 24 MB (3 foto)
	if err := r.ParseMultipartForm(20 << 20); err != nil {
		WriteError(w, http.StatusBadRequest, "Gagal membaca upload foto pendaftaran wajah.")
		return
	}

	readPhoto := func(field string) ([]byte, string, error) {
		f, _, err := r.FormFile(field)
		if err != nil {
			if errors.Is(err, http.ErrMissingFile) {
				return nil, "", nil
			}
			return nil, "", err
		}
		defer f.Close()
		b, err := io.ReadAll(io.LimitReader(f, 8<<20))
		if err != nil || len(b) == 0 {
			return nil, "", errors.New("file foto kosong")
		}
		mt := http.DetectContentType(b)
		switch mt {
		case "image/jpeg":
			return b, ".jpg", nil
		case "image/png":
			return b, ".png", nil
		default:
			return nil, "", errors.New("format foto harus JPEG atau PNG")
		}
	}

	frontBytes, frontExt, err := readPhoto("photo_front")
	if err != nil {
		WriteError(w, http.StatusBadRequest, "Foto wajah depan tidak valid: "+err.Error())
		return
	}
	if len(frontBytes) == 0 {
		// Terima juga alias field "photo" untuk fallback 1 foto
		frontBytes, frontExt, err = readPhoto("photo")
		if err != nil || len(frontBytes) == 0 {
			WriteError(w, http.StatusBadRequest, "Foto wajah depan (photo_front) wajib dilampirkan.")
			return
		}
	}

	leftBytes, leftExt, err := readPhoto("photo_left")
	if err != nil {
		WriteError(w, http.StatusBadRequest, "Foto wajah kiri tidak valid: "+err.Error())
		return
	}
	rightBytes, rightExt, err := readPhoto("photo_right")
	if err != nil {
		WriteError(w, http.StatusBadRequest, "Foto wajah kanan tidak valid: "+err.Error())
		return
	}

	// Ekstrak embedding dari setiap sudut melalui face-service (YuNet + SFace)
	frontRes, err := h.faceClient.ExtractEmbedding(r.Context(), frontBytes)
	if err != nil {
		var fvErr *face.FaceValidationError
		if errors.As(err, &fvErr) {
			WriteError(w, http.StatusUnprocessableEntity, "Foto depan: "+fvErr.Error())
			return
		}
		WriteError(w, http.StatusServiceUnavailable, "Layanan pengenalan wajah server sedang belum aktif. Coba lagi sebentar atau hubungi admin.")
		return
	}

	embeddings := [][]float64{frontRes.Embedding}

	if len(leftBytes) > 0 {
		leftRes, err := h.faceClient.ExtractEmbedding(r.Context(), leftBytes)
		if err != nil {
			var fvErr *face.FaceValidationError
			if errors.As(err, &fvErr) {
				WriteError(w, http.StatusUnprocessableEntity, "Foto toleh kiri: "+fvErr.Error())
				return
			}
			WriteError(w, http.StatusServiceUnavailable, "Layanan pengenalan wajah server sedang sibuk. Coba lagi.")
			return
		}
		// Pastikan sudut kiri masih orang yang sama dengan foto depan
		if sim := face.CosineSimilarity(frontRes.Embedding, leftRes.Embedding); sim < 0.28 {
			WriteError(w, http.StatusUnprocessableEntity, "Wajah pada foto kiri tidak sesuai dengan foto depan. Ulangi pendaftaran dengan wajah Anda sendiri.")
			return
		}
		embeddings = append(embeddings, leftRes.Embedding)
	}

	if len(rightBytes) > 0 {
		rightRes, err := h.faceClient.ExtractEmbedding(r.Context(), rightBytes)
		if err != nil {
			var fvErr *face.FaceValidationError
			if errors.As(err, &fvErr) {
				WriteError(w, http.StatusUnprocessableEntity, "Foto toleh kanan: "+fvErr.Error())
				return
			}
			WriteError(w, http.StatusServiceUnavailable, "Layanan pengenalan wajah server sedang sibuk. Coba lagi.")
			return
		}
		if sim := face.CosineSimilarity(frontRes.Embedding, rightRes.Embedding); sim < 0.28 {
			WriteError(w, http.StatusUnprocessableEntity, "Wajah pada foto kanan tidak sesuai dengan foto depan. Ulangi pendaftaran dengan wajah Anda sendiri.")
			return
		}
		embeddings = append(embeddings, rightRes.Embedding)
	}

	// Anti-duplikat: 1 wajah = 1 NIP (cek terhadap seluruh profil aktif/pending karyawan lain)
	others, err := h.repo.ListOtherFaceEmbeddings(r.Context(), emp.NIP)
	if err == nil {
		for _, other := range others {
			sim := face.BestCosine(frontRes.Embedding, other.Embeddings)
			if sim >= h.cfg.FaceDuplicateThreshold {
				WriteError(w, http.StatusConflict, "Wajah ini sudah terdaftar pada akun karyawan lain. Satu wajah hanya dapat dipakai untuk satu akun.")
				return
			}
		}
	}

	// Simpan file foto ke uploads/face_profiles/
	if err := os.MkdirAll(h.cfg.UploadFaceDir, 0o775); err != nil {
		WriteError(w, http.StatusInternalServerError, "Gagal menyiapkan folder penyimpanan foto wajah di server.")
		return
	}

	now := time.Now().In(h.loc)
	ts := now.Format("20060102_150405")
	safeNIP := strings.ReplaceAll(emp.NIP, "/", "_")

	saveFile := func(suffix string, data []byte, ext string) (string, error) {
		if len(data) == 0 {
			return "", nil
		}
		name := fmt.Sprintf("face_%s_%s_%s%s", safeNIP, suffix, ts, ext)
		full := filepath.Join(h.cfg.UploadFaceDir, name)
		if err := os.WriteFile(full, data, 0o644); err != nil {
			return "", err
		}
		return name, nil
	}

	frontName, err := saveFile("front", frontBytes, frontExt)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "Gagal menyimpan foto wajah depan.")
		return
	}
	leftName, err := saveFile("left", leftBytes, leftExt)
	if err != nil {
		_ = os.Remove(filepath.Join(h.cfg.UploadFaceDir, frontName))
		WriteError(w, http.StatusInternalServerError, "Gagal menyimpan foto wajah kiri.")
		return
	}
	rightName, err := saveFile("right", rightBytes, rightExt)
	if err != nil {
		_ = os.Remove(filepath.Join(h.cfg.UploadFaceDir, frontName))
		if leftName != "" {
			_ = os.Remove(filepath.Join(h.cfg.UploadFaceDir, leftName))
		}
		WriteError(w, http.StatusInternalServerError, "Gagal menyimpan foto wajah kanan.")
		return
	}

	err = h.repo.UpsertFaceProfile(r.Context(), repository.UpsertFaceProfileParams{
		NIP:        emp.NIP,
		NIK:        emp.NIK,
		Nama:       emp.Nama,
		Status:     "pending",
		Embeddings: embeddings,
		PhotoFront: frontName,
		PhotoLeft:  leftName,
		PhotoRight: rightName,
		EnrolledBy: "user",
	})
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "Gagal menyimpan profil wajah ke database.")
		return
	}

	info := h.repo.GetFaceVerificationInfo(r.Context(), emp)
	WriteOK(w, "Wajah berhasil didaftarkan! Menunggu persetujuan HR/Admin agar aktif.", info)
}

type FaceVerifyResponse struct {
	Matched  bool    `json:"matched"`
	Mode     string  `json:"mode"`
	Status   string  `json:"status"`
	ScorePct float64 `json:"score_pct"`
}

// POST /api/v1/face/verify (multipart: photo, liveness_passed)
// Memeriksa kecocokan identitas wajah sebelum layar Konfirmasi Presensi ditampilkan.
func (h *FaceHandler) Verify(w http.ResponseWriter, r *http.Request) {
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

	faceMode := h.repo.GetEmployeeFaceMode(r.Context(), emp.NIP)
	if faceMode == "off" {
		WriteOK(w, "", FaceVerifyResponse{Matched: true, Mode: "off", Status: "off", ScorePct: 100})
		return
	}

	r.Body = http.MaxBytesReader(w, r.Body, 10<<20)
	if err := r.ParseMultipartForm(8 << 20); err != nil {
		WriteError(w, http.StatusBadRequest, "Gagal membaca foto verifikasi wajah.")
		return
	}

	lv := strings.ToLower(strings.TrimSpace(r.FormValue("liveness_passed")))
	livenessPassed := (lv == "1" || lv == "true" || lv == "yes")
	if faceMode == "strict" && !livenessPassed {
		WriteError(w, http.StatusBadRequest, "Verifikasi liveness wajah diperlukan. Kedipkan mata di kamera.")
		return
	}

	f, _, err := r.FormFile("photo")
	if err != nil {
		WriteError(w, http.StatusBadRequest, "Foto wajah wajib dilampirkan.")
		return
	}
	defer f.Close()
	imageBytes, err := io.ReadAll(io.LimitReader(f, 8<<20))
	if err != nil || len(imageBytes) == 0 {
		WriteError(w, http.StatusBadRequest, "Data foto wajah kosong.")
		return
	}

	prof, profErr := h.repo.GetFaceProfile(r.Context(), emp.NIP)
	profStatus := "unregistered"
	if profErr == nil && prof != nil {
		profStatus = strings.ToLower(strings.TrimSpace(prof.Status))
	}

	if profStatus != "approved" || prof == nil || len(prof.Embeddings) == 0 {
		if faceMode == "strict" {
			if profStatus == "pending" {
				WriteError(w, http.StatusForbidden, "Data wajah Anda sedang menunggu persetujuan HR/Admin.")
				return
			}
			WriteError(w, http.StatusForbidden, "Verifikasi wajah wajib aktif. Silakan daftarkan wajah Anda terlebih dahulu.")
			return
		}
		WriteOK(w, "Mode Uji Coba: profil wajah belum aktif.", FaceVerifyResponse{
			Matched:  true,
			Mode:     faceMode,
			Status:   "trial_" + profStatus,
			ScorePct: 0,
		})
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
			WriteOK(w, fvErr.Error(), FaceVerifyResponse{Matched: false, Mode: faceMode, Status: "trial_" + fvErr.Code})
			return
		}
		if faceMode == "strict" {
			WriteError(w, http.StatusServiceUnavailable, "Layanan pengenalan wajah server sedang belum aktif. Coba sebentar lagi.")
			return
		}
		WriteOK(w, "", FaceVerifyResponse{Matched: true, Mode: faceMode, Status: "service_unavailable"})
		return
	}

	bestCos := face.BestCosine(embRes.Embedding, prof.Embeddings)
	scorePct := face.CosineToPercent(bestCos, h.cfg.FaceMatchThreshold)
	matched := bestCos >= h.cfg.FaceMatchThreshold

	if !matched && faceMode == "strict" {
		WriteError(
			w,
			http.StatusForbidden,
			fmt.Sprintf("Wajah tidak cocok (skor %.0f%%). Gunakan wajah Anda sendiri di tempat yang terang.", scorePct),
		)
		return
	}

	msg := fmt.Sprintf("Wajah & Liveness terverifikasi (%.0f%% cocok)", scorePct)
	status := "matched"
	if !matched {
		status = "trial_mismatch"
		msg = fmt.Sprintf("Uji Coba Wajah: skor %.0f%% (tidak memblokir)", scorePct)
	}
	WriteOK(w, msg, FaceVerifyResponse{
		Matched:  matched,
		Mode:     faceMode,
		Status:   status,
		ScorePct: scorePct,
	})
}

// POST /api/v1/face/detect-frame (multipart: photo)
// Deteksi cepat kotak wajah & sudut 3D YuNet (~3 ms) untuk pemindai Web iOS tanpa bergantung WebGL Safari.
func (h *FaceHandler) DetectFrame(w http.ResponseWriter, r *http.Request) {
	if _, ok := auth.ClaimsFromContext(r.Context()); !ok {
		WriteError(w, http.StatusUnauthorized, "Sesi login tidak ditemukan.")
		return
	}

	r.Body = http.MaxBytesReader(w, r.Body, 2<<20)
	if err := r.ParseMultipartForm(2 << 20); err != nil {
		WriteError(w, http.StatusBadRequest, "Gagal membaca frame pemindaian wajah.")
		return
	}

	f, _, err := r.FormFile("photo")
	if err != nil {
		WriteError(w, http.StatusBadRequest, "Frame foto wajib dilampirkan.")
		return
	}
	defer f.Close()

	imageBytes, err := io.ReadAll(io.LimitReader(f, 2<<20))
	if err != nil || len(imageBytes) == 0 {
		WriteError(w, http.StatusBadRequest, "Frame foto kosong.")
		return
	}

	res, err := h.faceClient.DetectFrame(r.Context(), imageBytes)
	if err != nil {
		var fvErr *face.FaceValidationError
		if errors.As(err, &fvErr) {
			WriteError(w, http.StatusUnprocessableEntity, fvErr.Error())
			return
		}
		WriteError(w, http.StatusServiceUnavailable, "Layanan deteksi wajah belum aktif.")
		return
	}

	WriteOK(w, "", res)
}
