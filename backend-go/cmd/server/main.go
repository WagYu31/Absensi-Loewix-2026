package main

import (
	"context"
	"database/sql"
	"errors"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"
	_ "time/tzdata"

	_ "github.com/go-sql-driver/mysql"

	"absensi-api/internal/auth"
	"absensi-api/internal/config"
	"absensi-api/internal/face"
	"absensi-api/internal/handlers"
	"absensi-api/internal/repository"
)

func main() {
	cfg, err := config.Load()
	if err != nil {
		log.Fatalf("gagal memuat konfigurasi: %v", err)
	}

	loc, err := time.LoadLocation("Asia/Jakarta")
	if err != nil {
		log.Fatalf("gagal memuat timezone Asia/Jakarta: %v", err)
	}

	db, err := sql.Open("mysql", cfg.MySQLDSN())
	if err != nil {
		log.Fatalf("gagal inisialisasi koneksi MySQL: %v", err)
	}
	defer db.Close()

	db.SetMaxOpenConns(25)
	db.SetMaxIdleConns(10)
	db.SetConnMaxLifetime(5 * time.Minute)

	ctxPing, cancelPing := context.WithTimeout(context.Background(), 5*time.Second)
	if err := db.PingContext(ctxPing); err != nil {
		log.Printf("PERINGATAN: belum dapat ping MySQL saat startup: %v", err)
	} else {
		log.Printf("Terhubung ke MySQL %s/%s", cfg.DBHost, cfg.DBName)
	}
	cancelPing()

	repo := repository.NewMySQLRepo(db, cfg.PublicBaseURL, cfg.UploadAttendanceDir, cfg.UploadRootDir)
	schemaCtx, cancelSchema := context.WithTimeout(context.Background(), 10*time.Second)
	repo.EnsureFaceSchema(schemaCtx)
	cancelSchema()

	faceClient := face.NewClient(cfg.FaceServiceURL)
	jwtMgr := auth.NewManager(cfg.JWTSecret, cfg.JWTExpiry)

	authHandler := handlers.NewAuthHandler(repo, jwtMgr)
	dashHandler := handlers.NewDashboardHandler(repo, cfg, loc)
	attHandler := handlers.NewAttendanceHandler(repo, cfg, loc, faceClient)
	profHandler := handlers.NewProfileHandler(repo)
	phase2Handler := handlers.NewPhase2Handler(repo, cfg, loc)
	faceHandler := handlers.NewFaceHandler(repo, cfg, loc, faceClient)
	fieldHandler := handlers.NewFieldIntegrationHandler(repo, cfg, loc)

	onUnauth := func(w http.ResponseWriter, msg string) {
		handlers.WriteError(w, http.StatusUnauthorized, msg)
	}

	mux := http.NewServeMux()

	// Public endpoints
	mux.HandleFunc("GET /api/v1/health", func(w http.ResponseWriter, r *http.Request) {
		dbStatus := "connected"
		ctx, cancel := context.WithTimeout(r.Context(), 2*time.Second)
		defer cancel()
		if err := repo.Ping(ctx); err != nil {
			dbStatus = "disconnected"
		}
		handlers.WriteOK(w, "OK", map[string]any{
			"status":       "ok",
			"time_wib":     time.Now().In(loc).Format(time.RFC3339),
			"db":           dbStatus,
			"face_service": faceClient.Health(ctx),
		})
	})
	mux.HandleFunc("POST /api/v1/auth/login", authHandler.Login)

	// Protected endpoints (JWT Bearer)
	mux.HandleFunc("GET /api/v1/auth/me", jwtMgr.RequireAuth(authHandler.Me, onUnauth))
	mux.HandleFunc("GET /api/v1/dashboard", jwtMgr.RequireAuth(dashHandler.GetDashboard, onUnauth))
	mux.HandleFunc("GET /api/v1/attendance/today", jwtMgr.RequireAuth(attHandler.GetToday, onUnauth))
	mux.HandleFunc("POST /api/v1/attendance/submit", jwtMgr.RequireAuth(attHandler.Submit, onUnauth))
	mux.HandleFunc("GET /api/v1/attendance/history", jwtMgr.RequireAuth(attHandler.GetHistory, onUnauth))
	mux.HandleFunc("GET /api/v1/profile", jwtMgr.RequireAuth(profHandler.GetProfile, onUnauth))
	mux.HandleFunc("PUT /api/v1/profile", jwtMgr.RequireAuth(profHandler.UpdateProfile, onUnauth))

	// Fase 2 endpoints (Slip Gaji, Cuti, Cashbon, Pengumuman)
	mux.HandleFunc("GET /api/v1/payroll/slip", jwtMgr.RequireAuth(phase2Handler.GetPayslip, onUnauth))
	mux.HandleFunc("GET /api/v1/leaves", jwtMgr.RequireAuth(phase2Handler.GetLeaves, onUnauth))
	mux.HandleFunc("POST /api/v1/leaves", jwtMgr.RequireAuth(phase2Handler.CreateLeave, onUnauth))
	mux.HandleFunc("GET /api/v1/cashbon", jwtMgr.RequireAuth(phase2Handler.GetCashbon, onUnauth))
	mux.HandleFunc("POST /api/v1/cashbon", jwtMgr.RequireAuth(phase2Handler.CreateCashbon, onUnauth))
	mux.HandleFunc("GET /api/v1/announcements", jwtMgr.RequireAuth(phase2Handler.GetAnnouncements, onUnauth))

	// Kalender Kerja & Kinerja Saya
	mux.HandleFunc("GET /api/v1/calendar", jwtMgr.RequireAuth(phase2Handler.GetWorkCalendar, onUnauth))
	mux.HandleFunc("GET /api/v1/performance", jwtMgr.RequireAuth(phase2Handler.GetPerformance, onUnauth))

	// Verifikasi Wajah (Staged Rollout & Enrollment)
	mux.HandleFunc("GET /api/v1/face/status", jwtMgr.RequireAuth(faceHandler.GetStatus, onUnauth))
	mux.HandleFunc("POST /api/v1/face/enroll", jwtMgr.RequireAuth(faceHandler.Enroll, onUnauth))
	mux.HandleFunc("POST /api/v1/face/verify", jwtMgr.RequireAuth(faceHandler.Verify, onUnauth))
	mux.HandleFunc("POST /api/v1/face/detect-frame", jwtMgr.RequireAuth(faceHandler.DetectFrame, onUnauth))

	// Integrasi Internal Server-to-Server (Auto Clock-In/Out Kunjungan Lapangan Teknisi)
	mux.HandleFunc("POST /api/v1/integrations/field-attendance", fieldHandler.SyncFieldAttendance)

	srv := &http.Server{
		Addr:              cfg.Addr,
		Handler:           handlers.WithMiddleware(mux),
		ReadHeaderTimeout: 10 * time.Second,
		ReadTimeout:       30 * time.Second,
		WriteTimeout:      30 * time.Second,
		IdleTimeout:       60 * time.Second,
	}

	go func() {
		log.Printf("Absensi Loewix Go API berjalan di http://%s (WIB)", cfg.Addr)
		if err := srv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			log.Fatalf("HTTP server berhenti tidak terduga: %v", err)
		}
	}()

	stop := make(chan os.Signal, 1)
	signal.Notify(stop, syscall.SIGINT, syscall.SIGTERM)
	<-stop

	log.Println("Mematikan server dengan aman...")
	shutdownCtx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	if err := srv.Shutdown(shutdownCtx); err != nil {
		log.Printf("error saat shutdown: %v", err)
	}
}
