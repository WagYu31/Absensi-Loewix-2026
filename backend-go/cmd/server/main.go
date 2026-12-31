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
	repo.SetFieldBlockPolicy(cfg.FieldSyncActiveFrom, loc)
	if fieldDSN := cfg.FieldMySQLDSN(); fieldDSN != "" {
		fieldDB, errField := sql.Open("mysql", fieldDSN)
		if errField != nil {
			log.Printf("PERINGATAN: gagal membuka koneksi DB aplikasi Teknisi/Sales: %v", errField)
		} else {
			defer fieldDB.Close()
			fieldDB.SetMaxOpenConns(10)
			fieldDB.SetMaxIdleConns(4)
			fieldDB.SetConnMaxLifetime(5 * time.Minute)
			ctxFP, cancelFP := context.WithTimeout(context.Background(), 4*time.Second)
			if errPing := fieldDB.PingContext(ctxFP); errPing != nil {
				log.Printf("PERINGATAN: belum dapat ping DB aplikasi Teknisi/Sales saat startup: %v", errPing)
			} else {
				log.Printf("Terhubung ke DB Aplikasi Teknisi/Sales %s/%s", cfg.FieldDBHost, cfg.FieldDBName)
			}
			cancelFP()
			repo.SetFieldAppDB(fieldDB)
		}
	}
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
	requireEmployeeAuth := func(next http.HandlerFunc) http.HandlerFunc {
		return jwtMgr.RequireAuth(func(w http.ResponseWriter, r *http.Request) {
			if claims, ok := auth.ClaimsFromContext(r.Context()); ok {
				if _, blockMsg := repo.CheckRestrictedFieldAppByNIP(r.Context(), claims.NIP); blockMsg != "" {
					onUnauth(w, blockMsg)
					return
				}
			}
			next(w, r)
		}, onUnauth)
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
		fieldDBStatus := "not_configured"
		if cfg.FieldMySQLDSN() != "" {
			fieldDBStatus = "connected"
			if err := repo.PingFieldAppDB(ctx); err != nil {
				fieldDBStatus = "disconnected"
			}
		}
		handlers.WriteOK(w, "OK", map[string]any{
			"status":       "ok",
			"time_wib":     time.Now().In(loc).Format(time.RFC3339),
			"db":           dbStatus,
			"field_db":     fieldDBStatus,
			"face_service": faceClient.Health(ctx),
		})
	})
	mux.HandleFunc("POST /api/v1/auth/login", authHandler.Login)

	// Protected endpoints (JWT Bearer + blokir otomatis akun Aplikasi Teknisi & Sales)
	mux.HandleFunc("GET /api/v1/auth/me", requireEmployeeAuth(authHandler.Me))
	mux.HandleFunc("GET /api/v1/dashboard", requireEmployeeAuth(dashHandler.GetDashboard))
	mux.HandleFunc("GET /api/v1/attendance/today", requireEmployeeAuth(attHandler.GetToday))
	mux.HandleFunc("POST /api/v1/attendance/submit", requireEmployeeAuth(attHandler.Submit))
	mux.HandleFunc("GET /api/v1/attendance/history", requireEmployeeAuth(attHandler.GetHistory))
	mux.HandleFunc("GET /api/v1/profile", requireEmployeeAuth(profHandler.GetProfile))
	mux.HandleFunc("PUT /api/v1/profile", requireEmployeeAuth(profHandler.UpdateProfile))

	// Fase 2 endpoints (Slip Gaji, Cuti, Cashbon, Pengumuman)
	mux.HandleFunc("GET /api/v1/payroll/slip", requireEmployeeAuth(phase2Handler.GetPayslip))
	mux.HandleFunc("GET /api/v1/leaves", requireEmployeeAuth(phase2Handler.GetLeaves))
	mux.HandleFunc("POST /api/v1/leaves", requireEmployeeAuth(phase2Handler.CreateLeave))
	mux.HandleFunc("GET /api/v1/cashbon", requireEmployeeAuth(phase2Handler.GetCashbon))
	mux.HandleFunc("POST /api/v1/cashbon", requireEmployeeAuth(phase2Handler.CreateCashbon))
	mux.HandleFunc("GET /api/v1/announcements", requireEmployeeAuth(phase2Handler.GetAnnouncements))

	// Kalender Kerja & Kinerja Saya
	mux.HandleFunc("GET /api/v1/calendar", requireEmployeeAuth(phase2Handler.GetWorkCalendar))
	mux.HandleFunc("GET /api/v1/performance", requireEmployeeAuth(phase2Handler.GetPerformance))

	// Verifikasi Wajah (Staged Rollout & Enrollment)
	mux.HandleFunc("GET /api/v1/face/status", requireEmployeeAuth(faceHandler.GetStatus))
	mux.HandleFunc("POST /api/v1/face/enroll", requireEmployeeAuth(faceHandler.Enroll))
	mux.HandleFunc("POST /api/v1/face/verify", requireEmployeeAuth(faceHandler.Verify))
	mux.HandleFunc("POST /api/v1/face/detect-frame", requireEmployeeAuth(faceHandler.DetectFrame))

	// Integrasi Internal Server-to-Server (Auto Clock-In/Out, Pengajuan Cuti & Slip Gaji Aplikasi Teknisi/Sales)
	mux.HandleFunc("POST /api/v1/integrations/field-attendance", fieldHandler.SyncFieldAttendance)
	mux.HandleFunc("GET /api/v1/integrations/field-leaves", fieldHandler.GetFieldLeaves)
	mux.HandleFunc("POST /api/v1/integrations/field-leaves", fieldHandler.CreateFieldLeave)
	mux.HandleFunc("GET /api/v1/integrations/field-payslip", fieldHandler.GetFieldPayslip)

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
