package repository

import "testing"

func TestTruncateRunes(t *testing.T) {
	tests := []struct {
		name     string
		input    string
		maxRunes int
		want     string
	}{
		{
			name:     "ipv6 fits within 64",
			input:    "  2404:c0:5c50::1:b8c3:8de6  ",
			maxRunes: 64,
			want:     "2404:c0:5c50::1:b8c3:8de6",
		},
		{
			name:     "exceeds limit is truncated cleanly",
			input:    "2001:0db8:85a3:0000:0000:8a2e:0370:7334",
			maxRunes: 20,
			want:     "2001:0db8:85a3:0000:",
		},
		{
			name:     "multibyte utf8 safe",
			input:    "Lokasi Kantor 📍 Jakarta",
			maxRunes: 15,
			want:     "Lokasi Kantor 📍",
		},
		{
			name:     "non positive max returns empty",
			input:    "abc",
			maxRunes: 0,
			want:     "",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := truncateRunes(tc.input, tc.maxRunes); got != tc.want {
				t.Fatalf("truncateRunes(%q, %d) = %q, want %q", tc.input, tc.maxRunes, got, tc.want)
			}
		})
	}
}

func TestCheckoutWithoutCheckinDoesNotPolluteMasuk(t *testing.T) {
	pulang := &AttendancePunch{TipeAbsen: "pulang", Jam: "18:05:12"}
	if isValidMachineCheckInFallback("18:05:12", pulang) {
		t.Fatal("expected afternoon pulang scan in absen not to be used as masuk fallback")
	}
	if isValidMachineCheckInFallback("15:01:00", nil) {
		t.Fatal("expected >= 12:00 scan not to be used as morning masuk fallback")
	}
	if !isValidMachineCheckInFallback("08:42:10", pulang) {
		t.Fatal("expected morning machine scan < 12:00 to be valid masuk fallback")
	}

	// History merge: pulang-only manual punch + synced absen mirror must keep masuk == nil
	grpPulangOnly := &historyDayGroup{}
	mergeHistoryDayRecord(grpPulangOnly, &historyRawRec{
		hasImg: true,
		punch:  &AttendancePunch{TipeAbsen: "pulang", Jam: "18:10:00"},
	})
	mergeHistoryDayRecord(grpPulangOnly, &historyRawRec{
		hasImg: false,
		punch:  &AttendancePunch{TipeAbsen: "mesin", Jam: "18:10:00"},
	})
	if grpPulangOnly.masuk != nil {
		t.Fatalf("expected masuk to remain nil on pulang-only day, got %+v", grpPulangOnly.masuk.punch)
	}
	if grpPulangOnly.pulang == nil || grpPulangOnly.pulang.punch.Jam != "18:10:00" {
		t.Fatalf("expected pulang 18:10:00, got %+v", grpPulangOnly.pulang)
	}

	// History merge: TEST001 evening manual masuk + synced absen mirror must NOT create fake pulang
	grpTestEveningIn := &historyDayGroup{}
	mergeHistoryDayRecord(grpTestEveningIn, &historyRawRec{
		hasImg: true,
		punch:  &AttendancePunch{TipeAbsen: "masuk", Jam: "19:35:00"},
	})
	mergeHistoryDayRecord(grpTestEveningIn, &historyRawRec{
		hasImg: false,
		punch:  &AttendancePunch{TipeAbsen: "mesin", Jam: "19:35:00"},
	})
	if grpTestEveningIn.masuk == nil || grpTestEveningIn.masuk.punch.Jam != "19:35:00" {
		t.Fatalf("expected masuk 19:35:00, got %+v", grpTestEveningIn.masuk)
	}
	if grpTestEveningIn.pulang != nil {
		t.Fatalf("expected pulang to remain nil after evening TEST masuk, got %+v", grpTestEveningIn.pulang.punch)
	}

	// History merge: pure fingerprint machine morning + evening scans
	grpMachine := &historyDayGroup{}
	mergeHistoryDayRecord(grpMachine, &historyRawRec{
		hasImg: false,
		punch:  &AttendancePunch{TipeAbsen: "mesin", Jam: "08:31:00"},
	})
	mergeHistoryDayRecord(grpMachine, &historyRawRec{
		hasImg: false,
		punch:  &AttendancePunch{TipeAbsen: "mesin", Jam: "17:45:00"},
	})
	if grpMachine.masuk == nil || grpMachine.masuk.punch.Jam != "08:31:00" {
		t.Fatalf("expected machine masuk 08:31:00, got %+v", grpMachine.masuk)
	}
	if grpMachine.pulang == nil || grpMachine.pulang.punch.Jam != "17:45:00" {
		t.Fatalf("expected machine pulang 17:45:00, got %+v", grpMachine.pulang)
	}
}
