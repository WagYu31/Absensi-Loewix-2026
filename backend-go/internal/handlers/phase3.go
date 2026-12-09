package handlers

import (
	"net/http"
	"strconv"
	"strings"
	"time"

	"absensi-api/internal/auth"
)

// GET /api/v1/calendar?bulan=12&tahun=2026
func (h *Phase2Handler) GetWorkCalendar(w http.ResponseWriter, r *http.Request) {
	if _, ok := auth.ClaimsFromContext(r.Context()); !ok {
		WriteError(w, http.StatusUnauthorized, "Sesi login tidak ditemukan.")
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

	res, err := h.repo.GetWorkCalendar(r.Context(), year, month, now)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "Gagal memuat kalender kerja.")
		return
	}
	WriteOK(w, "", res)
}

// GET /api/v1/performance?type=monthly&bulan=12&tahun=2026
func (h *Phase2Handler) GetPerformance(w http.ResponseWriter, r *http.Request) {
	claims, ok := auth.ClaimsFromContext(r.Context())
	if !ok {
		WriteError(w, http.StatusUnauthorized, "Sesi login tidak ditemukan.")
		return
	}

	now := time.Now().In(h.loc)
	filterType := strings.ToLower(strings.TrimSpace(r.URL.Query().Get("type")))
	if filterType != "yearly" {
		filterType = "monthly"
	}
	month := int(now.Month())
	year := now.Year()

	if mStr := strings.TrimSpace(r.URL.Query().Get("bulan")); mStr != "" {
		if m, err := strconv.Atoi(mStr); err == nil && m >= 1 && m <= 12 {
			month = m
		}
	}
	if yStr := strings.TrimSpace(r.URL.Query().Get("tahun")); yStr != "" {
		if y, err := strconv.Atoi(yStr); err == nil && y >= 2026 && y <= 2100 {
			year = y
		}
	}

	res, err := h.repo.GetPerformance(r.Context(), claims.NIP, filterType, year, month, now)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "Gagal memuat data kinerja karyawan.")
		return
	}
	WriteOK(w, "", res)
}
