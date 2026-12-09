package domain

import (
	"math"
	"testing"
	"time"
)

func TestHaversineMeters(t *testing.T) {
	officeLat, officeLon := -6.130189784035325, 106.75142085117402
	if d := HaversineMeters(officeLat, officeLon, officeLat, officeLon); d != 0 {
		t.Fatalf("expected 0m at exact office coordinate, got %f", d)
	}
	// ~111 meters north
	d := HaversineMeters(officeLat+0.001, officeLon, officeLat, officeLon)
	if d < 100 || d > 120 {
		t.Fatalf("expected ~111m, got %f", d)
	}
}

func TestResolveShiftInfo(t *testing.T) {
	loc := time.FixedZone("WIB", 7*3600)
	// Senin 08:05 shift P (limit 08:00) -> terkunci masuk & belum boleh pulang
	monMorning := time.Date(2026, 12, 7, 8, 5, 0, 0, loc)
	info := ResolveShiftInfo("P", "16577", monMorning)
	if !info.IsPastCheckInLock {
		t.Fatal("expected shift P at 08:05 to be past check-in lock")
	}
	if !info.IsBeforeCheckOut {
		t.Fatal("expected 08:05 to be before check-out time (15:00)")
	}

	// Sabtu 13:15 shift N -> boleh pulang (min 13:00)
	satAfternoon := time.Date(2026, 12, 12, 13, 15, 0, 0, loc)
	infoSat := ResolveShiftInfo("N", "16577", satAfternoon)
	if infoSat.IsBeforeCheckOut {
		t.Fatal("expected Saturday 13:15 to allow check-out")
	}

	// TEST mode selalu terbuka
	infoTest := ResolveShiftInfo("TEST", "TEST001", monMorning)
	if infoTest.IsPastCheckInLock || infoTest.IsBeforeCheckOut {
		t.Fatal("expected TEST shift to bypass locks")
	}
}

func TestComputeLeavePenalty(t *testing.T) {
	// Contoh kasus Chika (jatah 12, YTD 15, bln ini 2, gaji+tunj = 5.200.000) -> denda 400.000
	days, amount := ComputeLeavePenalty(5000000, 0, 200000, 12, 15, 2)
	if days != 2 {
		t.Fatalf("expected 2 excess days, got %d", days)
	}
	if math.Round(amount) != 400000 {
		t.Fatalf("expected Rp 400.000, got %f", amount)
	}

	// Sisa minus tapi bulan ini cuti 0 -> tidak dipotong lagi
	days2, amount2 := ComputeLeavePenalty(5000000, 0, 0, 12, 14, 0)
	if days2 != 0 || amount2 != 0 {
		t.Fatalf("expected 0 penalty when current month leave is 0, got %d / %f", days2, amount2)
	}
}

func TestTunjanganMasaKerjaAndRupiah(t *testing.T) {
	loc := time.FixedZone("WIB", 7*3600)
	now := time.Date(2026, 12, 9, 0, 0, 0, 0, loc)
	join2Years := time.Date(2024, 10, 1, 0, 0, 0, 0, loc)
	if got := TunjanganMasaKerja(join2Years, now); got != 200000 {
		t.Fatalf("expected TMK 200000 for ~26 months tenure, got %f", got)
	}
	if got := FormatRupiah(5200000); got != "Rp 5.200.000" {
		t.Fatalf("unexpected Rupiah formatting: %s", got)
	}
	if got := FormatRupiah(-100000); got != "Rp -100.000" {
		t.Fatalf("unexpected negative Rupiah formatting: %s", got)
	}
}
