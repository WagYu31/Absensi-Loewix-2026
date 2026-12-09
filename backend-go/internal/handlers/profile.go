package handlers

import (
	"encoding/json"
	"errors"
	"net/http"

	"absensi-api/internal/auth"
	"absensi-api/internal/repository"
)

type ProfileHandler struct {
	repo *repository.MySQLRepo
}

func NewProfileHandler(repo *repository.MySQLRepo) *ProfileHandler {
	return &ProfileHandler{repo: repo}
}

func (h *ProfileHandler) GetProfile(w http.ResponseWriter, r *http.Request) {
	claims, ok := auth.ClaimsFromContext(r.Context())
	if !ok {
		WriteError(w, http.StatusUnauthorized, "Sesi login tidak ditemukan.")
		return
	}
	emp, err := h.repo.FindEmployeeByNIP(r.Context(), claims.NIP)
	if err != nil {
		if errors.Is(err, repository.ErrNotFound) {
			WriteError(w, http.StatusNotFound, "Data profil tidak ditemukan.")
			return
		}
		WriteError(w, http.StatusInternalServerError, "Gagal memuat profil karyawan.")
		return
	}
	WriteOK(w, "", emp)
}

func (h *ProfileHandler) UpdateProfile(w http.ResponseWriter, r *http.Request) {
	claims, ok := auth.ClaimsFromContext(r.Context())
	if !ok {
		WriteError(w, http.StatusUnauthorized, "Sesi login tidak ditemukan.")
		return
	}
	var req repository.UpdateProfileInput
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1<<20)).Decode(&req); err != nil {
		WriteError(w, http.StatusBadRequest, "Format data profil tidak valid.")
		return
	}
	if err := h.repo.UpdateEmployeeProfile(r.Context(), claims.NIP, req); err != nil {
		if errors.Is(err, repository.ErrNotFound) {
			WriteError(w, http.StatusNotFound, "Data karyawan tidak ditemukan.")
			return
		}
		WriteError(w, http.StatusInternalServerError, "Gagal menyimpan perubahan profil.")
		return
	}
	updated, err := h.repo.FindEmployeeByNIP(r.Context(), claims.NIP)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "Profil diperbarui tetapi gagal memuat ulang data.")
		return
	}
	WriteOK(w, "Profil berhasil diperbarui.", updated)
}
