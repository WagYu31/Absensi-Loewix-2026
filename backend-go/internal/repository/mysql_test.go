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
