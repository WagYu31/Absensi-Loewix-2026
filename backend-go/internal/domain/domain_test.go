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

	ledger := SimulateYearlyLeaveLedger([]MonthlyLeaveLedgerInput{
		{Year: 2027, Month: 1, EffectiveQuota: 15, EligibleForPostQuota: true, PaidLeaveDays: 3, MissingCheckInCount: 12, RawLateMinutes: 0},
		{Year: 2027, Month: 2, EffectiveQuota: 15, EligibleForPostQuota: true, PaidLeaveDays: 0, RawLateMinutes: 200},
		{Year: 2027, Month: 3, EffectiveQuota: 15, EligibleForPostQuota: true, PaidLeaveDays: 0, RawLateMinutes: 580},
	})
	if !ledger[0].Free300Active || ledger[0].Free300Remaining != 300 || ledger[0].OverflowDaysMonth != 0 {
		t.Fatalf("expected month 1 to activate 300m free after 15d used: %+v", ledger[0])
	}
	if ledger[1].Free300UsedMonth != 200 || ledger[1].Free300Remaining != 100 || ledger[1].OverflowDaysMonth != 0 {
		t.Fatalf("expected month 2 200m absorbed cleanly: %+v", ledger[1])
	}
	if ledger[2].Free300UsedMonth != 100 || ledger[2].Free300Remaining != 0 || ledger[2].OverflowDaysMonth != 1 {
		t.Fatalf("expected month 3 100m free + 480m => 1 overflow day: %+v", ledger[2])
	}

	// Uji batas pengambilan cuti per bulan (Jan=3, Feb=4, Mar=5, Apr..Des=6 hr/bln):
	// Jan (cap 3): ambil 5 hr + lupa masuk 2x -> 3 masuk kuota, 2 prorate; sisa kuota = 10, Free300 belum aktif
	// Feb (cap 4): ambil 4 hr -> 4 masuk kuota, 0 prorate; sisa kuota = 6
	// Mar (cap 5): ambil 2 hr -> 2 masuk kuota, 0 prorate, sisa hak Mar = 3; sisa kuota = 4
	// Apr (cap 6): ambil 6 hr saat kuota sisa 4 -> 4 masuk kuota, 2 prorate (karena kuota habis); sisa kuota = -2
	// Mei..Des tetap batas 6/bulan.
	if MonthlyLeaveRequestCap(15, 2027, 4) != 6 || MonthlyLeaveRequestCap(15, 2027, 12) != 6 {
		t.Fatalf("expected month 4..12 monthly cap to equal 6")
	}
	plus2 := SimulateYearlyLeaveLedger([]MonthlyLeaveLedgerInput{
		{Year: 2027, Month: 1, EffectiveQuota: 15, EligibleForPostQuota: true, PaidLeaveDays: 5, MissingCheckInCount: 2, RawLateMinutes: 0},
		{Year: 2027, Month: 2, EffectiveQuota: 15, EligibleForPostQuota: true, PaidLeaveDays: 4, MissingCheckInCount: 0, RawLateMinutes: 0},
		{Year: 2027, Month: 3, EffectiveQuota: 15, EligibleForPostQuota: true, PaidLeaveDays: 2, MissingCheckInCount: 0, RawLateMinutes: 0},
		{Year: 2027, Month: 4, EffectiveQuota: 15, EligibleForPostQuota: true, PaidLeaveDays: 6, MissingCheckInCount: 0, RawLateMinutes: 0},
	})
	if plus2[0].MonthlyCapCumulative != 3 || plus2[0].PaidLeaveCoveredMonth != 3 || plus2[0].PaidLeaveProrateMonth != 2 ||
		plus2[0].OverflowDaysMonth != 2 || plus2[0].QuotaRemaining != 10 || plus2[0].Free300Active || plus2[0].SisaCutiTahun != 10 {
		t.Fatalf("unexpected Jan +2 rule result: %+v", plus2[0])
	}
	if plus2[1].MonthlyCapCumulative != 4 || plus2[1].PaidLeaveCoveredMonth != 4 || plus2[1].PaidLeaveProrateMonth != 0 ||
		plus2[1].OverflowDaysMonth != 0 || plus2[1].QuotaRemaining != 6 || plus2[1].MonthlyCapRemaining != 0 {
		t.Fatalf("unexpected Feb +2 rule result: %+v", plus2[1])
	}
	if plus2[2].MonthlyCapCumulative != 5 || plus2[2].PaidLeaveCoveredMonth != 2 || plus2[2].QuotaRemaining != 4 || plus2[2].MonthlyCapRemaining != 3 {
		t.Fatalf("unexpected Mar +2 rule result: %+v", plus2[2])
	}
	if plus2[3].MonthlyCapCumulative != 6 || plus2[3].PaidLeaveCoveredMonth != 4 || plus2[3].PaidLeaveProrateMonth != 2 ||
		plus2[3].QuotaRemaining != 0 || plus2[3].SisaCutiTahun != -2 || !plus2[3].Free300Active {
		t.Fatalf("unexpected Apr +2 rule result: %+v", plus2[3])
	}
}
