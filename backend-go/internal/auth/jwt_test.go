package auth

import (
	"testing"
	"time"

	"golang.org/x/crypto/bcrypt"
)

func TestVerifyPasswordPHPBcrypt(t *testing.T) {
	// Generate bcrypt hash then convert prefix to PHP's $2y$ format to verify cross-compatibility.
	raw, err := bcrypt.GenerateFromPassword([]byte("rahasia123"), bcrypt.MinCost)
	if err != nil {
		t.Fatalf("failed to generate bcrypt: %v", err)
	}
	phpHash := "$2y$" + string(raw[4:])

	if !VerifyPassword("rahasia123", phpHash) {
		t.Fatalf("expected PHP $2y$ hash to verify")
	}
	if VerifyPassword("salah", phpHash) {
		t.Fatalf("expected wrong password to fail")
	}
}

func TestJWTRoundTrip(t *testing.T) {
	mgr := NewManager("super-secret-test-key-32-chars-minimum", time.Hour)
	token, _, err := mgr.GenerateToken("16577", "577", "karyawan", "wahyu")
	if err != nil {
		t.Fatalf("generate token failed: %v", err)
	}
	claims, err := mgr.ParseToken(token)
	if err != nil {
		t.Fatalf("parse token failed: %v", err)
	}
	if claims.NIP != "16577" || claims.NIK != "577" || claims.Role != "karyawan" {
		t.Fatalf("unexpected claims: %+v", claims)
	}
}
