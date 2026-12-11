package handlers

import (
	"errors"
	"fmt"
	"net/http"
	"time"

	"absensi-api/internal/auth"
	"absensi-api/internal/config"
	"absensi-api/internal/domain"
	"absensi-api/internal/repository"
)

type DashboardHandler struct {
	repo *repository.MySQLRepo
	cfg  *config.Config
	loc  *time.Location
}

func NewDashboardHandler(repo *repository.MySQLRepo, cfg *config.Config, loc *time.Location) *DashboardHandler {
	return &DashboardHandler{repo: repo, cfg: cfg, loc: loc}
}

type GeofenceConfig struct {
	OfficeLat    float64 `json:"office_lat"`
	OfficeLon    float64 `json:"office_lon"`
	RadiusMeters float64 `json:"radius_meters"`
}

type DashboardData struct {
	ServerTimeWIB      string                           `json:"server_time_wib"`
	ServerDateLabel    string                           `json:"server_date_label"`
	Employee           *repository.Employee             `json:"employee"`
	Shift              domain.ShiftInfo                 `json:"shift"`
	Geofence           GeofenceConfig                   `json:"geofence"`
	Today              *repository.TodayAttendance      `json:"today"`
	AttendanceSummary  *repository.AttendanceSummary    `json:"attendance_summary"`
	PayrollEstimate    *repository.PayrollEstimate      `json:"payroll_estimate"`
	LatestAnnouncement *repository.AnnouncementItem     `json:"latest_announcement,omitempty"`
	FaceVerification   *repository.FaceVerificationInfo `json:"face_verification,omitempty"`
}

func (h *DashboardHandler) GetDashboard(w http.ResponseWriter, r *http.Request) {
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
		WriteError(w, http.StatusInternalServerError, "Gagal memuat status presensi hari ini.")
		return
	}

	summary, payroll, err := h.repo.GetDashboardMetrics(r.Context(), emp, now)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "Gagal memuat ringkasan dashboard.")
		return
	}

	var latestAnn *repository.AnnouncementItem
	if anns, err := h.repo.GetAnnouncements(r.Context(), 1, h.loc); err == nil && len(anns) > 0 {
		latestAnn = &anns[0]
	}

	dateLabel := fmt.Sprintf("%s, %s", domain.IndonesianDays[now.Weekday()], domain.FormatDateID(now))
	faceInfo := h.repo.GetFaceVerificationInfo(r.Context(), emp)

	WriteOK(w, "", DashboardData{
		ServerTimeWIB:   now.Format(time.RFC3339),
		ServerDateLabel: dateLabel,
		Employee:        emp,
		Shift:           shiftInfo,
		Geofence: GeofenceConfig{
			OfficeLat:    h.cfg.OfficeLat,
			OfficeLon:    h.cfg.OfficeLon,
			RadiusMeters: h.cfg.OfficeRadiusMeters,
		},
		Today:              todayAtt,
		AttendanceSummary:  summary,
		PayrollEstimate:    payroll,
		LatestAnnouncement: latestAnn,
		FaceVerification:   faceInfo,
	})
}
