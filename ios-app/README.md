# Absensi Loewix — iOS Native App (SwiftUI, Fase 1)

Aplikasi iOS native (SwiftUI, minimum **iOS 16.0**) yang berkomunikasi dengan Go REST API di `https://ssll.id-giti.com/api/v1`.

## Fitur Fase 1
- **Login & Keamanan:** Akun sama dengan web, token JWT disimpan di iOS Keychain, plus opsi kunci aplikasi dengan **Face ID**.
- **Beranda:** Status presensi hari ini, kartu Estimasi Gaji Bersih (Take Home Pay) dengan tombol sembunyikan/tampilkan nominal + rincian komponen, serta ringkasan absensi bulan lalu.
- **Presensi (Kamera + GPS):** Jam WIB real-time, info jadwal shift, deteksi jarak GPS real-time ke titik kantor (radius 150 m), kamera depan native, dan upload foto presensi.
- **Riwayat:** Filter bulan & tahun, KPI (Hadir, Terlambat, Jam Kerja), status verifikasi, dan pratinjau foto presensi.
- **Profil:** Data kepegawaian, rekening penggajian, edit kontak/alamat, pengaturan Face ID, dan Logout.

## Cara Menjalankan di Xcode
1. Buka `ios-app/AbsensiLoewix.xcodeproj` di Xcode.
2. Untuk tes di **iPhone Simulator**: pilih iPhone di toolbar atas lalu tekan **Cmd + R**.
   - *Tips:* Di Simulator (tanpa kamera fisik), tombol kamera otomatis membuka galeri foto. Di layar Login tersedia menu **Pengaturan Server API** jika ingin mengarahkan ke `http://127.0.0.1:8080/api/v1` saat pengembangan lokal.
3. Untuk pasang langsung ke **iPhone fisik via kabel USB**:
   - Buka tab **Signing & Capabilities** pada target `AbsensiLoewix`, pilih **Team** (Apple ID Anda), dan ubah Bundle Identifier jika perlu.
   - Sambungkan iPhone, pilih device Anda, lalu tekan **Cmd + R**.
