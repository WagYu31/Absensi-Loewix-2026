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

func TestComputeSequentialLeaveConversion(t *testing.T) {
	if IsAttendanceLeaveRuleActive(2026) {
		t.Fatal("expected 2026 to use legacy Rupiah rule")
	}
	if !IsAttendanceLeaveRuleActive(2027) {
		t.Fatal("expected 2027 to activate 480m leave-conversion rule")
	}

	// Contoh skenario user:
	// Bln 1: telat 480m -> 1 cuti, sisa 0m
	// Bln 2: telat 600m -> 1 cuti, sisa 120m (tdk hangus)
	// Bln 3: telat 360m (+120m carry = 480m) + 1x lupa absen -> 1 + 1 = 2 cuti, sisa 0m
	res := ComputeSequentialLeaveConversion([]MonthlyAttendanceRaw{
		{Year: 2027, Month: 1, RawLateMinutes: 480, MissingPunchCount: 0},
		{Year: 2027, Month: 2, RawLateMinutes: 600, MissingPunchCount: 0},
		{Year: 2027, Month: 3, RawLateMinutes: 360, MissingPunchCount: 1},
	})
	if len(res) != 3 {
		t.Fatalf("expected 3 results, got %d", len(res))
	}
	if res[0].LeaveFromLate != 1 || res[0].CarryOutMinutes != 0 || res[0].TotalLeaveDeducted != 1 {
		t.Fatalf("unexpected month 1 result: %+v", res[0])
	}
	if res[1].CarryInMinutes != 0 || res[1].LeaveFromLate != 1 || res[1].CarryOutMinutes != 120 || res[1].TotalLeaveDeducted != 1 {
		t.Fatalf("unexpected month 2 result: %+v", res[1])
	}
	if res[2].CarryInMinutes != 120 || res[2].TotalMinutes != 480 || res[2].LeaveFromLate != 1 || res[2].CarryOutMinutes != 0 || res[2].TotalLeaveDeducted != 2 {
		t.Fatalf("unexpected month 3 result: %+v", res[2])
	}

	// Saat jatah cuti 12/15 hari habis di 2027 (YTD = 13, bln ini = 2, gapok 5jt + tunj 1jt + tmk 500rb) -> hanya Gaji Pokok / 25 = 200.000
	daysOverflow, amountOverflow := ComputeLeavePenaltyForYear(2027, 5000000, 1000000, 500000, 12, 13, 2)
	if daysOverflow != 1 || math.Round(amountOverflow) != 200000 {
		t.Fatalf("expected 1 overflow day / Rp 200.000 (gapok only / 25), got %d / %f", daysOverflow, amountOverflow)
	}

	// Cek 12 cuti + 3 free = 15 hari, dan free 300 menit aktif setelah 15 hari habis
	if got := EffectiveAnnualLeaveQuota(12, 2027, true); got != 15 {
		t.Fatalf("expected effective quota 15 when DB has 12, got %d", got)
	}
	if got := EffectiveAnnualLeaveQuota(15, 2027, true); got != 15 {
		t.Fatalf("expected effective quota 15 (no double add) when DB has 15, got %d", got)
	}

	// Skenario 15 hari habis bertahap (mengikuti batas 3, 4, 5, 6 hr/bln) lalu Free 300m aktif:
	// Bln 1 (3), Bln 2 (4), Bln 3 (5), Bln 4 (3) = 15 hari habis -> di Bln 4 Free 300m aktif, Bln 5 200m gratis, Bln 6 580m => 1 overflow.
	ledger := SimulateYearlyLeaveLedger([]MonthlyLeaveLedgerInput{
		{Year: 2027, Month: 1, EffectiveQuota: 15, EligibleForPostQuota: true, PaidLeaveDays: 3},
		{Year: 2027, Month: 2, EffectiveQuota: 15, EligibleForPostQuota: true, PaidLeaveDays: 4},
		{Year: 2027, Month: 3, EffectiveQuota: 15, EligibleForPostQuota: true, PaidLeaveDays: 5},
		{Year: 2027, Month: 4, EffectiveQuota: 15, EligibleForPostQuota: true, PaidLeaveDays: 3},
		{Year: 2027, Month: 5, EffectiveQuota: 15, EligibleForPostQuota: true, RawLateMinutes: 200},
		{Year: 2027, Month: 6, EffectiveQuota: 15, EligibleForPostQuota: true, RawLateMinutes: 580},
	})
	if !ledger[3].Free300Active || ledger[3].Free300Remaining != 300 || ledger[3].OverflowDaysMonth != 0 {
		t.Fatalf("expected month 4 to activate 300m free after 15d used: %+v", ledger[3])
	}
	if ledger[4].Free300UsedMonth != 200 || ledger[4].Free300Remaining != 100 || ledger[4].OverflowDaysMonth != 0 {
		t.Fatalf("expected month 5 200m absorbed cleanly: %+v", ledger[4])
	}
	if ledger[5].Free300UsedMonth != 100 || ledger[5].Free300Remaining != 0 || ledger[5].OverflowDaysMonth != 1 {
		t.Fatalf("expected month 6 100m free + 480m => 1 overflow day: %+v", ledger[5])
	}

	// Uji batas bulanan 3-4-5-6 berlaku untuk GABUNGAN cuti + telat 480m + lupa absen masuk:
	// Jan (cap 3): ambil cuti 3 hr (batas Jan habis) + telat 480m (1 hr) -> 1 hr telat tsb KENA PRO-RATE! Sisa kuota thn masih 12, Free300 belum aktif.
	// Feb (cap 4): ambil cuti 2 hr + lupa masuk 1x + telat 480m (total 4 hr pas batas Feb) -> 0 pro-rate, sisa kuota thn = 8.
	// Mar (cap 5): ambil cuti 4 hr + lupa masuk 2x (= 6 hr > 5) -> 5 masuk kuota, 1 kena pro-rate! Sisa kuota thn = 3.
	if MonthlyLeaveRequestCap(15, 2027, 4) != 6 || MonthlyLeaveRequestCap(15, 2027, 12) != 6 {
		t.Fatalf("expected month 4..12 monthly cap to equal 6")
	}
	plus2 := SimulateYearlyLeaveLedger([]MonthlyLeaveLedgerInput{
		{Year: 2027, Month: 1, EffectiveQuota: 15, EligibleForPostQuota: true, PaidLeaveDays: 3, RawLateMinutes: 480},
		{Year: 2027, Month: 2, EffectiveQuota: 15, EligibleForPostQuota: true, PaidLeaveDays: 2, MissingCheckInCount: 1, RawLateMinutes: 480},
		{Year: 2027, Month: 3, EffectiveQuota: 15, EligibleForPostQuota: true, PaidLeaveDays: 4, MissingCheckInCount: 2, RawLateMinutes: 0},
	})
	if plus2[0].MonthlyCapCumulative != 3 || plus2[0].PaidLeaveCoveredMonth != 3 || plus2[0].LeaveFromLate != 1 ||
		plus2[0].OverflowDaysMonth != 1 || plus2[0].QuotaRemaining != 12 || plus2[0].Free300Active || plus2[0].SisaCutiTahun != 12 {
		t.Fatalf("expected Jan (3 leave + 480m late) => 1 prorate day, 12 quota remaining: %+v", plus2[0])
	}
	if plus2[1].MonthlyCapCumulative != 4 || plus2[1].OverflowDaysMonth != 0 || plus2[1].QuotaRemaining != 8 || plus2[1].MonthlyCapRemaining != 0 {
		t.Fatalf("expected Feb (2 leave + 1 miss + 480m late = 4) => 0 overflow, 8 quota remaining: %+v", plus2[1])
	}
	if plus2[2].MonthlyCapCumulative != 5 || plus2[2].OverflowDaysMonth != 1 || plus2[2].QuotaRemaining != 3 {
		t.Fatalf("expected Mar (4 leave + 2 miss = 6 > 5) => 1 overflow, 3 quota remaining: %+v", plus2[2])
	}

	// Uji Cut-Off H-3 sebelum Sabtu terakhir setiap bulan mulai 2027:
	loc := time.FixedZone("WIB", 7*3600)
	checkWin := func(y, m int, wantStart, wantEnd string) {
		s, e := PayrollCycleWindow(y, m, loc)
		if s.Format("2006-01-02") != wantStart || e.Format("2006-01-02") != wantEnd {
			t.Fatalf("PayrollCycleWindow(%d,%d) = %s..%s, want %s..%s", y, m, s.Format("2006-01-02"), e.Format("2006-01-02"), wantStart, wantEnd)
		}
	}
	checkWin(2026, 12, "2026-12-01", "2026-12-31") // <= 2026 tetap kalender penuh
	checkWin(2027, 1, "2027-01-01", "2027-01-27")  // Sabtu 30 Jan -> H-3 = Rabu 27 Jan
	checkWin(2027, 2, "2027-01-28", "2027-02-24")  // Sabtu 27 Feb -> H-3 = Rabu 24 Feb
	checkWin(2027, 3, "2027-02-25", "2027-03-24")  // Sabtu 27 Mar -> H-3 = Rabu 24 Mar
	checkWin(2027, 4, "2027-03-25", "2027-04-21")  // Sabtu 24 Apr -> H-3 = Rabu 21 Apr
	checkWin(2027, 5, "2027-04-22", "2027-05-26")  // Sabtu 29 Mei -> H-3 = Rabu 26 Mei
	checkWin(2027, 12, "2027-11-25", "2027-12-22") // Sabtu 25 Des -> H-3 = Rabu 22 Des
}

func TestMinFieldCheckOutMinutes(t *testing.T) {
	loc := time.FixedZone("WIB", 7*3600)
	mon := time.Date(2026, 12, 28, 16, 0, 0, 0, loc) // Senin (Shift M standar 17:30 = 1050)
	sat := time.Date(2026, 12, 26, 12, 0, 0, 0, loc) // Sabtu (Shift M standar 13:00 = 780)

	cases := []struct {
		name     string
		dt       time.Time
		distKm   float64
		wantMin  int
		wantTier string
	}{
		{"Dekat PIK (<15km) Senin", mon, 8.4, 17*60 + 30, "Dekat <15km"},
		{"Menengah BSD (15-25km) Senin", mon, 20.0, 16*60 + 30, "Menengah 15-25km"},
		{"Jauh Depok/Bekasi (25-40km) Senin", mon, 32.5, 16 * 60, "Jauh 25-40km"},
		{"Luar Kota Bogor (>40km) Senin", mon, 48.2, 15*60 + 30, "Luar Kota >40km"},
		{"Dekat PIK (<15km) Sabtu", sat, 5.0, 13 * 60, "Dekat <15km"},
		{"Menengah BSD (15-25km) Sabtu", sat, 18.0, 12 * 60, "Menengah 15-25km"},
		{"Jauh Depok/Bekasi (25-40km) Sabtu", sat, 28.0, 11*60 + 30, "Jauh 25-40km"},
		{"Luar Kota Bogor (>40km) Sabtu (dijaga floor 11:15)", sat, 55.0, 11*60 + 15, "Luar Kota >40km"},
	}
	for _, tc := range cases {
		gotMin, gotTier := MinFieldCheckOutMinutes("M", "16503", tc.dt, tc.distKm)
		if gotMin != tc.wantMin || gotTier != tc.wantTier {
			t.Fatalf("%s: got (%d, %q), want (%d, %q)", tc.name, gotMin, gotTier, tc.wantMin, tc.wantTier)
		}
	}

	salesCases := []struct {
		name      string
		shiftCode string
		dt        time.Time
		distKm    float64
		wantMin   int
		wantTier  string
	}{
		{"Sales Dekat PIK (<15km) Senin (patokan 18:00 meski shift S)", "S", mon, 8.4, 18 * 60, "Dekat <15km"},
		{"Sales Menengah BSD (15-25km) Senin (patokan 18:00 meski shift P)", "P", mon, 20.0, 17 * 60, "Menengah 15-25km"},
		{"Sales Jauh Depok/Bekasi (25-40km) Senin", "M", mon, 32.5, 16*60 + 30, "Jauh 25-40km"},
		{"Sales Luar Kota Bogor (>40km) Senin", "S", mon, 48.2, 16 * 60, "Luar Kota >40km"},
		{"Sales Dekat PIK (<15km) Sabtu (13:00)", "S", sat, 5.0, 13 * 60, "Dekat <15km"},
		{"Sales Menengah BSD (15-25km) Sabtu (12:00)", "P", sat, 18.0, 12 * 60, "Menengah 15-25km"},
		{"Sales Jauh Depok/Bekasi (25-40km) Sabtu (11:30)", "T", sat, 28.0, 11*60 + 30, "Jauh 25-40km"},
		{"Sales Luar Kota Bogor (>40km) Sabtu (floor 11:15)", "S", sat, 55.0, 11*60 + 15, "Luar Kota >40km"},
	}
	for _, tc := range salesCases {
		gotMin, gotTier := MinFieldCheckOutMinutesForSource("sales", tc.shiftCode, "51884", tc.dt, tc.distKm)
		if gotMin != tc.wantMin || gotTier != tc.wantTier {
			t.Fatalf("%s: got (%d, %q), want (%d, %q)", tc.name, gotMin, gotTier, tc.wantMin, tc.wantTier)
		}
	}

	if gotMin, _ := MinFieldCheckOutMinutes("TEST", "TEST001", mon, 2.0); gotMin != 0 {
		t.Fatalf("expected TEST bypass to return 0 min, got %d", gotMin)
	}
}
