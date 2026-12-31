package handlers

import (
	"encoding/json"
	"errors"
	"net/http"
	"strings"
	"time"

	"absensi-api/internal/auth"
	"absensi-api/internal/repository"
)

type AuthHandler struct {
	repo *repository.MySQLRepo
	jwt  *auth.Manager
}

func NewAuthHandler(repo *repository.MySQLRepo, jwtMgr *auth.Manager) *AuthHandler {
	return &AuthHandler{repo: repo, jwt: jwtMgr}
}

type loginRequest struct {
	Username string `json:"username"`
	Password string `json:"password"`
}

type loginData struct {
	Token                string               `json:"token,omitempty"`
	ExpiresAt            string               `json:"expires_at,omitempty"`
	Role                 string               `json:"role"`
	ClassicAdminRedirect bool                 `json:"classic_admin_redirect,omitempty"`
	Employee             *repository.Employee `json:"employee,omitempty"`
}

func (h *AuthHandler) Login(w http.ResponseWriter, r *http.Request) {
	var req loginRequest
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1<<20)).Decode(&req); err != nil {
		WriteError(w, http.StatusBadRequest, "Format request login tidak valid.")
		return
	}
	req.Username = strings.TrimSpace(req.Username)
	if req.Username == "" || req.Password == "" {
		WriteError(w, http.StatusBadRequest, "Username dan password wajib diisi.")
		return
	}

	user, err := h.repo.FindUserByUsername(r.Context(), req.Username)
	if err != nil {
		if errors.Is(err, repository.ErrNotFound) {
			WriteError(w, http.StatusUnauthorized, "Login gagal! Periksa kembali username dan password Anda.")
			return
		}
		WriteError(w, http.StatusInternalServerError, "Gagal memeriksa akun pada server.")
		return
	}

	if !auth.VerifyPassword(req.Password, user.PasswordHash) {
		WriteError(w, http.StatusUnauthorized, "Login gagal! Periksa kembali username dan password Anda.")
		return
	}

	roleLower := strings.ToLower(strings.TrimSpace(user.Role))
	if roleLower != "karyawan" {
		if roleLower == "superadmin" || roleLower == "admin" || roleLower == "hrd" || roleLower == "owner" {
			WriteOK(w, "Mengalihkan ke Dashboard Admin...", loginData{
				Role:                 roleLower,
				ClassicAdminRedirect: true,
			})
			return
		}
		WriteError(w, http.StatusForbidden, "Akun ini tidak memiliki akses ke portal presensi.")
		return
	}

	emp, err := h.repo.FindEmployeeByNIP(r.Context(), user.NIP)
	if err != nil {
		if errors.Is(err, repository.ErrNotFound) {
			WriteError(w, http.StatusNotFound, "Data karyawan tidak ditemukan untuk akun ini.")
			return
		}
		WriteError(w, http.StatusInternalServerError, "Gagal memuat data karyawan.")
		return
	}

	if kind, blockMsg := h.repo.CheckRestrictedFieldApp(r.Context(), emp); kind != "" {
		WriteError(w, http.StatusForbidden, blockMsg)
		return
	}

	token, exp, err := h.jwt.GenerateToken(emp.NIP, emp.NIK, user.Role, req.Username)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "Gagal membuat sesi login.")
		return
	}

	WriteOK(w, "Login berhasil.", loginData{
		Token:     token,
		ExpiresAt: exp.Format(time.RFC3339),
		Role:      user.Role,
		Employee:  emp,
	})
}

func (h *AuthHandler) Me(w http.ResponseWriter, r *http.Request) {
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
		WriteError(w, http.StatusInternalServerError, "Gagal memuat profil karyawan.")
		return
	}
	WriteOK(w, "", emp)
}
