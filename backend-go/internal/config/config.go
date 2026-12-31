package config

import (
	"bufio"
	"fmt"
	"net/url"
	"os"
	"strconv"
	"strings"
	"time"
)

type Config struct {
	Addr                string
	PublicBaseURL       string
	DBHost              string
	DBPort              string
	DBUser              string
	DBPass              string
	DBName              string
	JWTSecret           string
	JWTExpiry           time.Duration
	UploadAttendanceDir    string
	UploadRootDir          string
	UploadFaceDir          string
	OfficeLat              float64
	OfficeLon              float64
	OfficeRadiusMeters     float64
	FaceServiceURL         string
	FaceMatchThreshold     float64
	FaceDuplicateThreshold float64
	FieldSyncSecret        string
	FieldSyncActiveFrom    string
	AllowedFieldPhotoDir   string
	FieldDBHost            string
	FieldDBPort            string
	FieldDBUser            string
	FieldDBPass            string
	FieldDBName            string
}

func Load() (*Config, error) {
	// Muat file .env lokal jika tersedia (tidak menimpa environment variable sistem).
	loadDotEnv(".env")

	expiryHours := getEnvInt("JWT_EXPIRY_HOURS", 720) // default 30 hari

	cfg := &Config{
		Addr:                getEnv("APP_ADDR", "127.0.0.1:8080"),
		PublicBaseURL:       strings.TrimRight(getEnv("PUBLIC_BASE_URL", "https://ssll.id-giti.com"), "/"),
		DBHost:              getEnv("DB_HOST", "127.0.0.1"),
		DBPort:              getEnv("DB_PORT", "3306"),
		DBUser:              getEnv("DB_USER", "u836263092_ssll"),
		DBPass:              getEnv("DB_PASS", ""),
		DBName:              getEnv("DB_NAME", "u836263092_ssll"),
		JWTSecret:           getEnv("JWT_SECRET", ""),
		JWTExpiry:           time.Duration(expiryHours) * time.Hour,
		UploadAttendanceDir:    getEnv("UPLOAD_ATTENDANCE_DIR", "../ssll.id-giti.com/uploads/attendance"),
		UploadRootDir:          getEnv("UPLOAD_ROOT_DIR", "../ssll.id-giti.com/uploads"),
		UploadFaceDir:          getEnv("UPLOAD_FACE_DIR", ""),
		OfficeLat:              getEnvFloat("OFFICE_LAT", -6.130189784035325),
		OfficeLon:              getEnvFloat("OFFICE_LON", 106.75142085117402),
		OfficeRadiusMeters:     getEnvFloat("OFFICE_RADIUS_METERS", 150),
		FaceServiceURL:         strings.TrimRight(getEnv("FACE_SERVICE_URL", "http://127.0.0.1:8091"), "/"),
		FaceMatchThreshold:     getEnvFloat("FACE_MATCH_THRESHOLD", 0.34),
		FaceDuplicateThreshold: getEnvFloat("FACE_DUPLICATE_THRESHOLD", 0.48),
		FieldSyncSecret:        getEnv("FIELD_SYNC_SECRET", ""),
		FieldSyncActiveFrom:    getEnv("FIELD_SYNC_ACTIVE_FROM", "2027-01-01"),
		AllowedFieldPhotoDir:   getEnv("ALLOWED_FIELD_PHOTO_DIR", "/www/wwwroot/teknisi-api-github.id-giti.com/storage/app/public/image"),
	}
	if cfg.FieldSyncSecret == "" {
		secretFile := getEnv("FIELD_SYNC_SECRET_FILE", "/www/wwwroot/ssll.id-giti.com/api-go/.field_sync_secret")
		if b, err := os.ReadFile(secretFile); err == nil {
			cfg.FieldSyncSecret = strings.TrimSpace(string(b))
		}
	}
	cfg.FieldDBHost = getEnv("FIELD_DB_HOST", "")
	cfg.FieldDBPort = getEnv("FIELD_DB_PORT", "")
	cfg.FieldDBUser = getEnv("FIELD_DB_USER", "")
	cfg.FieldDBPass = getEnv("FIELD_DB_PASS", "")
	cfg.FieldDBName = getEnv("FIELD_DB_NAME", "")
	if cfg.FieldDBName == "" || cfg.FieldDBUser == "" {
		fieldEnvPath := getEnv("FIELD_APP_ENV_FILE", "/www/wwwroot/teknisi-api-github.id-giti.com/.env")
		if m := readDotEnvMap(fieldEnvPath); len(m) > 0 {
			if cfg.FieldDBHost == "" {
				cfg.FieldDBHost = m["DB_HOST"]
			}
			if cfg.FieldDBPort == "" {
				cfg.FieldDBPort = m["DB_PORT"]
			}
			if cfg.FieldDBUser == "" {
				cfg.FieldDBUser = m["DB_USERNAME"]
			}
			if cfg.FieldDBPass == "" {
				cfg.FieldDBPass = m["DB_PASSWORD"]
			}
			if cfg.FieldDBName == "" {
				cfg.FieldDBName = m["DB_DATABASE"]
			}
		}
	}
	if cfg.FieldDBHost == "" {
		cfg.FieldDBHost = "127.0.0.1"
	}
	if cfg.FieldDBPort == "" {
		cfg.FieldDBPort = "3306"
	}
	if cfg.UploadFaceDir == "" {
		cfg.UploadFaceDir = strings.TrimRight(cfg.UploadRootDir, "/") + "/face_profiles"
	}

	if cfg.JWTSecret == "" {
		return nil, fmt.Errorf("JWT_SECRET wajib diisi di environment atau file .env")
	}

	return cfg, nil
}

func (c *Config) MySQLDSN() string {
	tz := url.QueryEscape("'+07:00'")
	loc := url.QueryEscape("Asia/Jakarta")
	return fmt.Sprintf(
		"%s:%s@tcp(%s:%s)/%s?charset=utf8mb4&parseTime=true&loc=%s&time_zone=%s",
		c.DBUser, c.DBPass, c.DBHost, c.DBPort, c.DBName, loc, tz,
	)
}

func (c *Config) FieldMySQLDSN() string {
	if strings.TrimSpace(c.FieldDBName) == "" || strings.TrimSpace(c.FieldDBUser) == "" {
		return ""
	}
	tz := url.QueryEscape("'+07:00'")
	loc := url.QueryEscape("Asia/Jakarta")
	return fmt.Sprintf(
		"%s:%s@tcp(%s:%s)/%s?charset=utf8mb4&parseTime=true&loc=%s&time_zone=%s",
		c.FieldDBUser, c.FieldDBPass, c.FieldDBHost, c.FieldDBPort, c.FieldDBName, loc, tz,
	)
}

func readDotEnvMap(path string) map[string]string {
	out := make(map[string]string)
	f, err := os.Open(path)
	if err != nil {
		return out
	}
	defer f.Close()

	scanner := bufio.NewScanner(f)
	for scanner.Scan() {
		line := strings.TrimSpace(scanner.Text())
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		idx := strings.IndexByte(line, '=')
		if idx <= 0 {
			continue
		}
		key := strings.TrimSpace(line[:idx])
		val := strings.Trim(strings.TrimSpace(line[idx+1:]), `"'`)
		out[key] = val
	}
	return out
}

func loadDotEnv(path string) {
	f, err := os.Open(path)
	if err != nil {
		return
	}
	defer f.Close()

	scanner := bufio.NewScanner(f)
	for scanner.Scan() {
		line := strings.TrimSpace(scanner.Text())
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		idx := strings.IndexByte(line, '=')
		if idx <= 0 {
			continue
		}
		key := strings.TrimSpace(line[:idx])
		val := strings.TrimSpace(line[idx+1:])
		val = strings.Trim(val, `"'`)
		if _, exists := os.LookupEnv(key); !exists {
			_ = os.Setenv(key, val)
		}
	}
}

func getEnv(key, fallback string) string {
	if v := strings.TrimSpace(os.Getenv(key)); v != "" {
		return v
	}
	return fallback
}

func getEnvInt(key string, fallback int) int {
	if v := strings.TrimSpace(os.Getenv(key)); v != "" {
		if n, err := strconv.Atoi(v); err == nil {
			return n
		}
	}
	return fallback
}

func getEnvFloat(key string, fallback float64) float64 {
	if v := strings.TrimSpace(os.Getenv(key)); v != "" {
		if f, err := strconv.ParseFloat(v, 64); err == nil {
			return f
		}
	}
	return fallback
}
