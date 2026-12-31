package handlers

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"absensi-api/internal/config"
)

func TestNormalizeLeaveJenis(t *testing.T) {
	cases := []struct {
		in   string
		want string
		ok   bool
	}{
		{"cuti", "dipotong", true},
		{"izin", "dipotong", true},
		{"sakit", "dipotong", true},
		{"dipotong", "dipotong", true},
		{"cuti_khusus", "khusus", true},
		{"khusus", "khusus", true},
		{"hak", "hak", true},
		{"invalid", "", false},
	}
	for _, tc := range cases {
		got, ok := normalizeLeaveJenis(tc.in)
		if ok != tc.ok || got != tc.want {
			t.Fatalf("normalizeLeaveJenis(%q) = (%q, %v), want (%q, %v)", tc.in, got, ok, tc.want, tc.ok)
		}
	}
}

func TestFieldIntegrationAuthorizeAndPhotoGuard(t *testing.T) {
	loc := time.FixedZone("WIB", 7*3600)
	allowedDir := t.TempDir()
	uploadDir := t.TempDir()

	// 1. Saat FieldSyncSecret aktif, header X-Integration-Secret wajib cocok secara constant-time
	h := NewFieldIntegrationHandler(nil, &config.Config{
		FieldSyncSecret:      "super-secret-123",
		AllowedFieldPhotoDir: allowedDir,
		UploadAttendanceDir:  uploadDir,
	}, loc)

	reqMissing := httptest.NewRequest(http.MethodPost, "/api/v1/integrations/field-attendance", nil)
	reqMissing.RemoteAddr = "127.0.0.1:54321"
	if h.authorize(reqMissing) {
		t.Fatal("expected missing secret header to be rejected when FieldSyncSecret is configured")
	}

	reqWrong := httptest.NewRequest(http.MethodPost, "/api/v1/integrations/field-attendance", nil)
	reqWrong.RemoteAddr = "127.0.0.1:54321"
	reqWrong.Header.Set("X-Integration-Secret", "wrong-secret")
	if h.authorize(reqWrong) {
		t.Fatal("expected wrong secret header to be rejected")
	}

	reqValid := httptest.NewRequest(http.MethodPost, "/api/v1/integrations/field-attendance", nil)
	reqValid.RemoteAddr = "127.0.0.1:54321"
	reqValid.Header.Set("X-Integration-Secret", "super-secret-123")
	if !h.authorize(reqValid) {
		t.Fatal("expected valid secret header to be authorized")
	}

	// 2. Fallback tanpa secret hanya mengizinkan direct loopback (tanpa X-Real-IP / X-Forwarded-For dari Nginx)
	hFallback := NewFieldIntegrationHandler(nil, &config.Config{}, loc)
	reqProxied := httptest.NewRequest(http.MethodPost, "/api/v1/integrations/field-attendance", nil)
	reqProxied.RemoteAddr = "127.0.0.1:54321"
	reqProxied.Header.Set("X-Real-IP", "203.0.113.9")
	if hFallback.authorize(reqProxied) {
		t.Fatal("expected Nginx-proxied request with X-Real-IP to be rejected")
	}
	reqDirect := httptest.NewRequest(http.MethodPost, "/api/v1/integrations/field-attendance", nil)
	reqDirect.RemoteAddr = "127.0.0.1:54321"
	if !hFallback.authorize(reqDirect) {
		t.Fatal("expected direct loopback request without proxy headers to pass fallback")
	}

	// 3. Guard copyAllowedFieldPhoto menolak path di luar AllowedFieldPhotoDir dan menyalin foto yang sah
	outsideFile := filepath.Join(t.TempDir(), "evil.jpg")
	_ = os.WriteFile(outsideFile, []byte("fakejpg"), 0o644)
	if got := h.copyAllowedFieldPhoto("16503", time.Date(2026, 12, 26, 16, 35, 0, 0, loc), outsideFile); got != "" {
		t.Fatalf("expected path outside AllowedFieldPhotoDir to be rejected, got %q", got)
	}

	insideFile := filepath.Join(allowedDir, "visit1.jpg")
	_ = os.WriteFile(insideFile, []byte("valid-photo-bytes"), 0o644)
	copied := h.copyAllowedFieldPhoto("16503", time.Date(2026, 12, 26, 16, 35, 0, 0, loc), insideFile)
	if copied == "" {
		t.Fatal("expected valid photo inside AllowedFieldPhotoDir to be copied")
	}
	if _, err := os.Stat(filepath.Join(uploadDir, copied)); err != nil {
		t.Fatalf("expected copied photo to exist in UploadAttendanceDir: %v", err)
	}

	// 4. Sebelum tanggal aktif (2027-01-01), endpoint otomatis skip (not_yet_active) tanpa menyentuh DB
	hScheduled := NewFieldIntegrationHandler(nil, &config.Config{
		FieldSyncSecret:     "super-secret-123",
		FieldSyncActiveFrom: "2027-01-01",
	}, loc)
	reqDec := httptest.NewRequest(
		http.MethodPost,
		"/api/v1/integrations/field-attendance",
		strings.NewReader(`{"source":"teknisi","tipe_absen":"masuk","nik":"503","timestamp":"2026-12-31 08:25:00"}`),
	)
	reqDec.Header.Set("X-Integration-Secret", "super-secret-123")
	rec := httptest.NewRecorder()
	hScheduled.SyncFieldAttendance(rec, reqDec)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 OK for pre-activation skip, got %d", rec.Code)
	}
	var body struct {
		Data map[string]any `json:"data"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
		t.Fatalf("unmarshal response: %v", err)
	}
	if body.Data["synced"] != false || body.Data["reason"] != "not_yet_active" {
		t.Fatalf("expected synced=false & reason=not_yet_active on 2026-12-31, got %+v", body.Data)
	}

	// 5. Akun Teknisi Testing (NIK 999002) tetap lolos gate tanggal sebelum 2027-01-01, sedangkan teknisi asli tidak
	if isFieldSyncTestAccount("503", "Robi Hidayat") {
		t.Fatal("expected real technician 503 not to be treated as test account")
	}
	if !isFieldSyncTestAccount("999002", "Teknisi Testing") {
		t.Fatal("expected NIK 999002 Teknisi Testing to bypass pre-2027 gate")
	}
	if !isFieldSyncTestAccount("999003", "Sales Testing") {
		t.Fatal("expected NIK 999003 Sales Testing to bypass pre-2027 gate")
	}
}

func TestFieldLeavesAuthAndValidation(t *testing.T) {
	loc := time.FixedZone("WIB", 7*3600)
	h := NewFieldIntegrationHandler(nil, &config.Config{
		FieldSyncSecret: "secret-cuti-2027",
	}, loc)

	// 1. Tanpa secret -> 403 Forbidden pada GET maupun POST
	rec1 := httptest.NewRecorder()
	req1 := httptest.NewRequest(http.MethodGet, "/api/v1/integrations/field-leaves?nik=503", nil)
	h.GetFieldLeaves(rec1, req1)
	if rec1.Code != http.StatusForbidden {
		t.Fatalf("expected 403 without secret on GetFieldLeaves, got %d", rec1.Code)
	}

	rec2 := httptest.NewRecorder()
	req2 := httptest.NewRequest(http.MethodPost, "/api/v1/integrations/field-leaves", strings.NewReader(`{}`))
	h.CreateFieldLeave(rec2, req2)
	if rec2.Code != http.StatusForbidden {
		t.Fatalf("expected 403 without secret on CreateFieldLeave, got %d", rec2.Code)
	}

	// 2. Dengan secret valid tetapi tanpa NIK/Nama pada GET -> 400 Bad Request
	rec3 := httptest.NewRecorder()
	req3 := httptest.NewRequest(http.MethodGet, "/api/v1/integrations/field-leaves", nil)
	req3.Header.Set("X-Integration-Secret", "secret-cuti-2027")
	h.GetFieldLeaves(rec3, req3)
	if rec3.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 when nik & nama missing, got %d", rec3.Code)
	}

	// 3. GetFieldPayslip: tanpa secret -> 403, tanpa NIK/Nama -> 400
	rec4 := httptest.NewRecorder()
	req4 := httptest.NewRequest(http.MethodGet, "/api/v1/integrations/field-payslip?nik=503&bulan=12&tahun=2026", nil)
	h.GetFieldPayslip(rec4, req4)
	if rec4.Code != http.StatusForbidden {
		t.Fatalf("expected 403 without secret on GetFieldPayslip, got %d", rec4.Code)
	}

	rec5 := httptest.NewRecorder()
	req5 := httptest.NewRequest(http.MethodGet, "/api/v1/integrations/field-payslip?bulan=12&tahun=2026", nil)
	req5.Header.Set("X-Integration-Secret", "secret-cuti-2027")
	h.GetFieldPayslip(rec5, req5)
	if rec5.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 when nik & nama missing on GetFieldPayslip, got %d", rec5.Code)
	}
}
