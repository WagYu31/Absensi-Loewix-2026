package repository

import "testing"

func TestClassifyRestrictedFieldApp(t *testing.T) {
	snap := &FieldAccountSnapshot{
		TeknisiNIKs: map[string]bool{
			"503":    true,
			"528":    true,
			"999002": true,
		},
		TeknisiNames: map[string]bool{
			"robi hidayat":    true,
			"teknisi testing": true,
		},
		SalesNIKs: map[string]bool{
			"554":    true,
			"560":    true,
			"999003": true,
			"577":    true, // simulasi jika developer pernah menaruh NIK sendiri di tabel sales
		},
		SalesNames: map[string]bool{
			"vahmi wahpudin": true,
			"sales testing":  true,
		},
	}

	cases := []struct {
		name     string
		emp      *Employee
		wantKind string
	}{
		{
			name:     "Teknisi aktif di user_teknisi diblokir",
			emp:      &Employee{NIP: "24025", NIK: "503", Nama: "Robi Hidayat", Jabatan: "Teknisi"},
			wantKind: "teknisi",
		},
		{
			name:     "IT Support yang punya akun Aplikasi Teknisi (NIK 528) ikut diblokir",
			emp:      &Employee{NIP: "30520", NIK: "528", Nama: "Ahmad Febry Setiawan", Jabatan: "IT Support"},
			wantKind: "teknisi",
		},
		{
			name:     "Teknisi Testing (NIK 999002) diblokir dari Absensi",
			emp:      &Employee{NIP: "TEST002", NIK: "999002", Nama: "Teknisi Testing", Jabatan: "Teknisi Testing"},
			wantKind: "teknisi",
		},
		{
			name:     "Sales aktif di user_sales diblokir",
			emp:      &Employee{NIP: "51884", NIK: "554", Nama: "Vahmi Wahpudin", Jabatan: "Sales"},
			wantKind: "sales",
		},
		{
			name:     "Sales Testing (NIK 999003) diblokir dari Absensi",
			emp:      &Employee{NIP: "TEST003", NIK: "999003", Nama: "Sales Testing", Jabatan: "Sales Testing"},
			wantKind: "sales",
		},
		{
			name:     "Admin Sales kantor tanpa akun Aplikasi Mobile Sales TETAP BISA buka Absensi",
			emp:      &Employee{NIP: "05062", NIK: "546", Nama: "Edi Suprianto", Jabatan: "Admin Sales"},
			wantKind: "",
		},
		{
			name:     "Karyawan produksi reguler TETAP BISA buka Absensi",
			emp:      &Employee{NIP: "03008", NIK: "204", Nama: "Suryadi", Jabatan: "Staff Produksi"},
			wantKind: "",
		},
		{
			name:     "Akun testkaryawan (TEST001) khusus uji Absensi TETAP BISA buka Absensi",
			emp:      &Employee{NIP: "TEST001", NIK: "999001", Nama: "Karyawan Testing", Jabatan: "Staff Testing"},
			wantKind: "",
		},
		{
			name:     "Developer IT tidak pernah ikut terblokir walau NIK ada di user_sales",
			emp:      &Employee{NIP: "16577", NIK: "577", Nama: "Wahyu Utomo", Jabatan: "Fullstack Developer"},
			wantKind: "",
		},
	}

	for _, tc := range cases {
		gotKind, gotMsg := ClassifyRestrictedFieldApp(tc.emp, snap)
		if gotKind != tc.wantKind {
			t.Fatalf("%s: got kind=%q (msg=%q), want %q", tc.name, gotKind, gotMsg, tc.wantKind)
		}
		if tc.wantKind != "" && gotMsg == "" {
			t.Fatalf("%s: expected non-empty block message", tc.name)
		}
	}

	// Sebelum 2027-01-01 (mis. 2026-12-31): Teknisi & Sales asli TETAP BISA login Absensi,
	// hanya akun testing (TEST002 / TEST003) yang terkunci untuk kebutuhan self-check.
	realTek := &Employee{NIP: "24025", NIK: "503", Nama: "Robi Hidayat", Jabatan: "Teknisi"}
	realSal := &Employee{NIP: "51884", NIK: "554", Nama: "Vahmi Wahpudin", Jabatan: "Sales"}
	testTek := &Employee{NIP: "TEST002", NIK: "999002", Nama: "Teknisi Testing", Jabatan: "Teknisi Testing"}
	testSal := &Employee{NIP: "TEST003", NIK: "999003", Nama: "Sales Testing", Jabatan: "Sales Testing"}

	if k, _ := ClassifyRestrictedFieldAppAt(realTek, snap, "2026-12-31", DefaultFieldBlockActiveFrom); k != "" {
		t.Fatalf("expected real Teknisi NOT blocked on 2026-12-31, got %q", k)
	}
	if k, _ := ClassifyRestrictedFieldAppAt(realSal, snap, "2026-12-31", DefaultFieldBlockActiveFrom); k != "" {
		t.Fatalf("expected real Sales NOT blocked on 2026-12-31, got %q", k)
	}
	if k, _ := ClassifyRestrictedFieldAppAt(testTek, snap, "2026-12-31", DefaultFieldBlockActiveFrom); k != "teknisi" {
		t.Fatalf("expected Teknisi Testing blocked on 2026-12-31 for self-check, got %q", k)
	}
	if k, _ := ClassifyRestrictedFieldAppAt(testSal, snap, "2026-12-31", DefaultFieldBlockActiveFrom); k != "sales" {
		t.Fatalf("expected Sales Testing blocked on 2026-12-31 for self-check, got %q", k)
	}

	// Mulai 2027-01-01 (tgl 1): Teknisi & Sales asli otomatis terkunci dari Aplikasi/Web Absensi.
	if k, _ := ClassifyRestrictedFieldAppAt(realTek, snap, "2027-01-01", DefaultFieldBlockActiveFrom); k != "teknisi" {
		t.Fatalf("expected real Teknisi blocked starting 2027-01-01, got %q", k)
	}
	if k, _ := ClassifyRestrictedFieldAppAt(realSal, snap, "2027-01-01", DefaultFieldBlockActiveFrom); k != "sales" {
		t.Fatalf("expected real Sales blocked starting 2027-01-01, got %q", k)
	}
}
