package handlers

import "testing"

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
