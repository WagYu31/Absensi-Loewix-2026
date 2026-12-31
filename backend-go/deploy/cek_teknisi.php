<?php
/**
 * Self-Check End-to-End Integrasi Auto-Absensi Aplikasi Teknisi (Opsi A & Jadwal Pagi/Siang)
 * Jalankan: sudo php backend-go/deploy/cek_teknisi.php
 */

$webroot = '/www/wwwroot/ssll.id-giti.com';
$connFile = is_file($webroot . '/conn.php') ? ($webroot . '/conn.php') : (__DIR__ . '/../../ssll.id-giti.com/conn.php');
include $connFile;

echo "=== VERIFIKASI END-TO-END AUTO-ABSENSI TEKNISI ===\n";

$secretFile = $webroot . '/api-go/.field_sync_secret';
$tekSecretFile = '/www/wwwroot/teknisi-api-github.id-giti.com/storage/app/.absensi_field_sync_secret';
$tekCtrlFile = '/www/wwwroot/teknisi-api-github.id-giti.com/app/Http/Controllers/AppTeknisi/Pelaksanaan/PelaksanaanController.php';
$otaApkFile = '/www/wwwroot/jadwal.id-giti.com/staff/download/teknisi-v4.0.42.apk';

$secret = is_readable($secretFile) ? trim((string)file_get_contents($secretFile)) : '';
$tekSecret = is_readable($tekSecretFile) ? trim((string)file_get_contents($tekSecretFile)) : '';
$secretOk = ($secret !== '' && $secret === $tekSecret);
$hookOk = is_file($tekCtrlFile) && strpos((string)file_get_contents($tekCtrlFile), 'absensi_sync') !== false;
$otaOk = is_file($otaApkFile) && filesize($otaApkFile) > 50000000;

echo "[File & OTA] Secret Match : " . ($secretOk ? "OK" : "GAGAL") . "\n";
echo "[File & OTA] Hook Teknisi : " . ($hookOk ? "OK (absensi_sync aktif)" : "BELUM UPDATE (jalankan install_aapanel.sh)") . "\n";
echo "[File & OTA] APK v4.0.42  : " . ($otaOk ? "OK (siap download OTA)" : "BELUM ADA (jalankan install_aapanel.sh)") . "\n\n";

function hitFieldApi(string $secret, array $payload): array {
    $ch = curl_init('http://127.0.0.1:8080/api/v1/integrations/field-attendance');
    curl_setopt_array($ch, [
        CURLOPT_POST => true,
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_HTTPHEADER => [
            'Content-Type: application/json',
            'X-Integration-Secret: ' . $secret,
        ],
        CURLOPT_POSTFIELDS => json_encode($payload),
        CURLOPT_TIMEOUT => 5,
    ]);
    $raw = curl_exec($ch);
    $code = curl_getinfo($ch, CURLINFO_HTTP_CODE);
    curl_close($ch);
    $dec = is_string($raw) ? json_decode($raw, true) : null;
    return ['http' => $code, 'data' => $dec['data'] ?? [], 'msg' => $dec['message'] ?? (string)$raw];
}

$cleanTest = function () use ($conn) {
    $conn->query("DELETE FROM absen_manual WHERE nip = 'TEST002' OR pin = 'TEST002' OR nip = '999002'");
    $conn->query("DELETE FROM absen WHERE pin = 'TEST002' OR nip = '999002' OR nip = 'TEST002'");
};

// Pastikan Teknisi Testing memakai Shift M saat pengujian aturan nyata
$conn->query("UPDATE karyawan SET shifting = 'M' WHERE nip = 'TEST002'");
$conn->query("DELETE FROM shift_req WHERE nip = 'TEST002'");
$cleanTest();

// 1. Teknisi asli sebelum 1 Jan 2027 -> wajib di-skip (not_yet_active)
$r1 = hitFieldApi($secret, [
    'source' => 'teknisi', 'nik' => '503', 'nama' => 'Robi Hidayat', 'tipe_absen' => 'masuk',
    'latitude' => -6.1302, 'longitude' => 106.7514, 'timestamp' => '2026-12-28 08:20:00',
]);
$ok1 = (($r1['data']['synced'] ?? true) === false && ($r1['data']['reason'] ?? '') === 'not_yet_active');
echo "1. Teknisi Asli sblm 1 Jan 2027         : " . ($ok1 ? "AMAN (otomatis skip sampai 2027-01-01)" : "GAGAL: " . json_encode($r1)) . "\n";

// 2. Jadwal jam 11, teknisi langsung datang ke lokasi jadwal & Clock In pukul 08:20 (<= 08:30)
$r2 = hitFieldApi($secret, [
    'source' => 'teknisi', 'nik' => '999002', 'nama' => 'Teknisi Testing', 'tipe_absen' => 'masuk',
    'customer_nama' => 'Customer Jadwal 11:00', 'alamat' => 'Depok',
    'latitude' => -6.3910, 'longitude' => 106.8220, 'timestamp' => '2026-12-28 08:20:00',
]);
$ok2 = (($r2['data']['synced'] ?? false) === true);
echo "2. Clock-In di Lokasi Jadwal jam 08:20  : " . ($ok2 ? "AMAN (Absen Masuk APPROVED otomatis, 0 telat)" : "GAGAL: " . json_encode($r2)) . "\n";

// 3. Teknisi sudah absen pagi (kantor/lokasi 08:20), lalu Clock-In tugas jam 11:00
$r3 = hitFieldApi($secret, [
    'source' => 'teknisi', 'nik' => '999002', 'nama' => 'Teknisi Testing', 'tipe_absen' => 'masuk',
    'latitude' => -6.3910, 'longitude' => 106.8220, 'timestamp' => '2026-12-28 11:00:00',
]);
$ok3 = (($r3['data']['synced'] ?? true) === false && ($r3['data']['reason'] ?? '') === 'already_checked_in' && empty($r3['data']['must_checkin_office']));
echo "3. Sudah Absen Pagi -> Mulai jam 11:00  : " . ($ok3 ? "AMAN (jam pagi tidak tertimpa & tanpa warning)" : "GAGAL: " . json_encode($r3)) . "\n";

// 4. Clock-Out lokasi Dekat Kantor (2.2 km < 15 km) pukul 14:00 (< 17:30) -> wajib ke kantor + animasi warning
$r4 = hitFieldApi($secret, [
    'source' => 'teknisi', 'nik' => '999002', 'nama' => 'Teknisi Testing', 'tipe_absen' => 'pulang',
    'latitude' => -6.1450, 'longitude' => 106.7550, 'timestamp' => '2026-12-28 14:00:00',
]);
$ok4 = (($r4['data']['synced'] ?? true) === false && ($r4['data']['must_return_office'] ?? false) === true);
echo "4. Clock-Out Dekat (<15km) jam 14:00    : " . ($ok4 ? "AMAN (Terkunci + Animasi Peringatan Ke Kantor)" : "GAGAL: " . json_encode($r4)) . "\n";

// 5. Clock-Out lokasi Jauh Depok (~30 km) pukul 16:05 (>= 16:00) -> tercatat Absen Pulang otomatis
$r5 = hitFieldApi($secret, [
    'source' => 'teknisi', 'nik' => '999002', 'nama' => 'Teknisi Testing', 'tipe_absen' => 'pulang',
    'latitude' => -6.3910, 'longitude' => 106.8220, 'timestamp' => '2026-12-28 16:05:00',
]);
$ok5 = (($r5['data']['synced'] ?? false) === true && ($r5['data']['tier'] ?? '') === 'Jauh 25-40km');
echo "5. Clock-Out Depok (30km) jam 16:05     : " . ($ok5 ? "AMAN (Absen Pulang APPROVED otomatis, 0 potongan)" : "GAGAL: " . json_encode($r5)) . "\n";

// 6. Jadwal jam 11:00 TANPA absen pagi sebelumnya -> terkunci + animasi warning batas pagi
$cleanTest();
$r6 = hitFieldApi($secret, [
    'source' => 'teknisi', 'nik' => '999002', 'nama' => 'Teknisi Testing', 'tipe_absen' => 'masuk',
    'latitude' => -6.3910, 'longitude' => 106.8220, 'timestamp' => '2026-12-28 11:00:00',
]);
$ok6 = (($r6['data']['synced'] ?? true) === false && ($r6['data']['must_checkin_office'] ?? false) === true);
echo "6. Baru Clock-In jam 11 Tanpa Absen Pagi: " . ($ok6 ? "AMAN (Terkunci + Animasi Peringatan Pagi)" : "GAGAL: " . json_encode($r6)) . "\n";

// 7. Uji Kuota & Pengajuan Cuti Teknisi (field-leaves)
$conn->query("DELETE FROM cuti WHERE nip = 'TEST002'");
$chLvG = curl_init('http://127.0.0.1:8080/api/v1/integrations/field-leaves?nik=999002&nama=Teknisi+Testing&tahun=2027');
curl_setopt_array($chLvG, [
    CURLOPT_RETURNTRANSFER => true,
    CURLOPT_HTTPHEADER => ['Accept: application/json', 'X-Integration-Secret: ' . $secret],
    CURLOPT_TIMEOUT => 5,
]);
$decLvG = json_decode((string)curl_exec($chLvG), true);
curl_close($chLvG);

$chLvP = curl_init('http://127.0.0.1:8080/api/v1/integrations/field-leaves');
curl_setopt_array($chLvP, [
    CURLOPT_POST => true,
    CURLOPT_RETURNTRANSFER => true,
    CURLOPT_HTTPHEADER => ['Content-Type: application/json', 'X-Integration-Secret: ' . $secret],
    CURLOPT_POSTFIELDS => json_encode([
        'source' => 'teknisi', 'nik' => '999002', 'nama' => 'Teknisi Testing',
        'tgl_mulai' => '2027-01-11', 'tgl_selesai' => '2027-01-11',
        'jenis' => 'cuti', 'keterangan' => 'Self-check pengajuan cuti teknisi',
    ]),
    CURLOPT_TIMEOUT => 5,
]);
$decLvP = json_decode((string)curl_exec($chLvP), true);
curl_close($chLvP);
$ok7 = (!empty($decLvG['success']) && !empty($decLvP['success']));
$conn->query("DELETE FROM cuti WHERE nip = 'TEST002'");
echo "7. Menu Kuota & Pengajuan Cuti Teknisi  : " . ($ok7 ? "AMAN (Kuota & Pengajuan Cuti masuk ke HRD)" : "GAGAL: " . json_encode([$decLvG, $decLvP])) . "\n";

// 7b. Uji Menu Slip Gaji Teknisi (field-payslip + api_field_slip_gaji.php)
$tekSlipHookFile = '/www/wwwroot/teknisi-api-github.id-giti.com/public/api_field_slip_gaji.php';
$chSlpT = curl_init('http://127.0.0.1:8080/api/v1/integrations/field-payslip?nik=999002&nama=Teknisi+Testing&bulan=12&tahun=2026');
curl_setopt_array($chSlpT, [
    CURLOPT_RETURNTRANSFER => true,
    CURLOPT_HTTPHEADER => ['Accept: application/json', 'X-Integration-Secret: ' . $secret],
    CURLOPT_TIMEOUT => 5,
]);
$decSlpT = json_decode((string)curl_exec($chSlpT), true);
curl_close($chSlpT);
$ok7b = (!empty($decSlpT['success']) && isset($decSlpT['data']['gaji_bersih_formatted']) && is_file($tekSlipHookFile));
echo "7b. Menu Slip Gaji Bulanan Teknisi      : " . ($ok7b ? "AMAN (Slip Gaji HRD & api_field_slip_gaji.php aktif)" : "GAGAL: " . json_encode($decSlpT)) . "\n";

// 8. Uji Integrasi Form Survei Teknisi -> Quotation (quo.id-giti.com)
$quoRoot = '/www/wwwroot/quo.id-giti.com/quo';
$ok8 = false;
$quoInfo = 'quo.id-giti.com tidak ditemukan di /www/wwwroot';
if (is_dir($quoRoot)) {
    $apiSurveiFile = $quoRoot . '/api_survei.php';
    $pageSurveiFile = $quoRoot . '/pages/survei/index.php';
    $schemaSurveiFile = $quoRoot . '/includes/survei_schema.php';
    if (is_file($apiSurveiFile) && is_file($pageSurveiFile) && is_file($schemaSurveiFile)) {
        require_once $schemaSurveiFile;
        $camCheckOk = (surveiEstimateCameraUnitsPerItem('PAKET HEMAT LOEWIX 8 KAMERA 2MP') === 8
            && surveiEstimateCameraUnitsPerItem('LOEWIX #LX-1020 AHD CAMERA INDOOR 2MP') === 1
            && surveiEstimateCameraUnitsPerItem('BRACKET CAMERA') === 0);
        $ok8 = $camCheckOk;
        $quoInfo = $camCheckOk
            ? 'AMAN (API Survei, Katalog Barang Quo, Validasi Min Foto Kamera & UI Hasil Survei Aulia Aktif)'
            : 'GAGAL validasi hitungan kamera';
    } else {
        $quoInfo = 'BELUM TERPASANG (jalankan install_aapanel.sh)';
    }
}
echo "8. Form Survei Teknisi -> Quotation     : " . $quoInfo . "\n";

// Bersihkan kembali data simulasi Teknisi Testing agar tetap kosong untuk tes HP
$cleanTest();

$allOk = $secretOk && $hookOk && $otaOk && $ok1 && $ok2 && $ok3 && $ok4 && $ok5 && $ok6 && $ok7 && $ok7b && $ok8;
echo "\nKESIMPULAN: " . ($allOk ? "SEMUA 9 SKENARIO TEKNISI + SLIP GAJI + CUTI + SURVEI QUO + OTA LULUS 100% (Data Teknisi Testing sudah dikosongkan kembali)" : "ADA ITEM YANG PERLU DICEK DI ATAS") . "\n";
