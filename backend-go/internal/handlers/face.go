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
