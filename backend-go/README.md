# Absensi Loewix — Go REST API (Fase 1)

REST API backend berbasis Go untuk aplikasi iOS native **Absensi Loewix**, terhubung langsung ke database MySQL produksi (`u836263092_ssll`) dan folder foto yang sama dengan web PHP (`https://ssll.id-giti.com`).

## Endpoint Fase 1 (`/api/v1`)

| Method | Path | Auth | Fungsi |
|---|---|---|---|
| `GET` | `/api/v1/health` | Publik | Cek status server, waktu WIB, & koneksi MySQL |
| `POST` | `/api/v1/auth/login` | Publik | Login pakai akun `users` (hash bcrypt PHP) -> kembalikan JWT |
| `GET` | `/api/v1/auth/me` | Bearer JWT | Data karyawan aktif |
| `GET` | `/api/v1/dashboard` | Bearer JWT | Status presensi hari ini, shift, ringkasan bulan lalu, & estimasi Take Home Pay |
| `GET` | `/api/v1/attendance/today` | Bearer JWT | Jadwal shift hari ini, konfigurasi geofence 150 m, & status Masuk/Pulang |
| `POST` | `/api/v1/attendance/submit` | Bearer JWT | Kirim presensi Masuk/Pulang (multipart `photo` atau JSON base64) + validasi waktu & radius 150 m |
| `GET` | `/api/v1/attendance/history?bulan=12&tahun=2026` | Bearer JWT | Rekap presensi bulanan (gabungan `absen_manual` & `absen`) |
| `GET` | `/api/v1/profile` | Bearer JWT | Profil lengkap karyawan |
| `PUT` | `/api/v1/profile` | Bearer JWT | Update email, HP, telepon, & alamat |

## Build & Test di Mac

```bash
cd backend-go
make test        # jalankan unit test (bcrypt PHP, JWT, geofence, shift, denda cuti)
make build-linux # hasilkan binary Linux di bin/absensi-api-linux-amd64
```

## Deploy di Server aaPanel (Ubuntu 24.04)

1. Upload/copy `bin/absensi-api-linux-amd64` ke `/www/wwwroot/ssll.id-giti.com/api-go/` dan beri izin eksekusi:
   ```bash
   mkdir -p /www/wwwroot/ssll.id-giti.com/api-go
   chmod +x /www/wwwroot/ssll.id-giti.com/api-go/absensi-api-linux-amd64
   ```
2. Buat file `/www/wwwroot/ssll.id-giti.com/api-go/.env` dari `.env.example`, isi `DB_PASS` (sama seperti `conn.php`) dan `JWT_SECRET` acak (`openssl rand -hex 32`).
3. Pasang systemd service dari `deploy/absensi-api.service`:
   ```bash
   sudo cp deploy/absensi-api.service /etc/systemd/system/absensi-api.service
   sudo systemctl daemon-reload
   sudo systemctl enable --now absensi-api
   sudo systemctl status absensi-api
   ```
4. Tambahkan blok `location ^~ /api/v1/` dari `deploy/nginx-api.conf` ke konfigurasi Nginx `ssll.id-giti.com` di aaPanel lalu reload Nginx.
5. Verifikasi:
   ```bash
   curl -s https://ssll.id-giti.com/api/v1/health
   ```
