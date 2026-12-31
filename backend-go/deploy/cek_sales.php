<?php
/**
 * Self-Check End-to-End Integrasi Auto-Absensi Aplikasi Mobile Loewix Sales (Opsi A & Multi-Visit)
 * Jalankan: sudo php backend-go/deploy/cek_sales.php
 */

$webroot = '/www/wwwroot/ssll.id-giti.com';
$connFile = is_file($webroot . '/conn.php') ? ($webroot . '/conn.php') : (__DIR__ . '/../../ssll.id-giti.com/conn.php');
include $connFile;

echo "=== VERIFIKASI END-TO-END AUTO-ABSENSI SALES ===\n";

$secretFile = $webroot . '/api-go/.field_sync_secret';
$tekSecretFile = '/www/wwwroot/teknisi-api-github.id-giti.com/storage/app/.absensi_field_sync_secret';
$tekPubDir = '/www/wwwroot/teknisi-api-github.id-giti.com/public';
$otaApkFile = '/www/wwwroot/jadwal.id-giti.com/staff/download/LoewixSales-v2.2.3.apk';
$otaVerFile = '/www/wwwroot/jadwal.id-giti.com/staff/api_sales_version.php';

$secret = is_readable($secretFile) ? trim((string)file_get_contents($secretFile)) : '';
$tekSecret = is_readable($tekSecretFile) ? trim((string)file_get_contents($tekSecretFile)) : '';
$secretOk = ($secret !== '' && $secret === $tekSecret);

$hookFiles = [
    $tekPubDir . '/api_sales_absensi_helper.php',
    $tekPubDir . '/api_sales_clockin.php',
    $tekPubDir . '/api_sales_clockout.php',
    $tekPubDir . '/api_sales_update_report.php',
];
$hookOk = true;
foreach ($hookFiles as $hf) {
    if (!is_file($hf) || strpos((string)file_get_contents($hf), 'syncSalesToAbsensiLoewix') === false) {
        $hookOk = false;
        break;
    }
}
$otaOk = is_file($otaApkFile) && filesize($otaApkFile) > 15000000
    && is_file($otaVerFile) && strpos((string)file_get_contents($otaVerFile), '2.2.3') !== false;

echo "[File & OTA] Secret Match   : " . ($secretOk ? "OK" : "GAGAL") . "\n";
echo "[File & OTA] Hook API Sales : " . ($hookOk ? "OK (clockin + clockout + report aktif)" : "BELUM UPDATE (jalankan install_aapanel.sh)") . "\n";
echo "[File & OTA] APK v2.2.3     : " . ($otaOk ? "OK (siap download OTA)" : "BELUM ADA (jalankan install_aapanel.sh)") . "\n\n";

function hitSalesFieldApi(string $secret, array $payload): array {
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
    $conn->query("DELETE FROM absen_manual WHERE nip = 'TEST003' OR pin = 'TEST003' OR nip = '999003'");
    $conn->query("DELETE FROM absen WHERE pin = 'TEST003' OR nip = '999003' OR nip = 'TEST003'");
};

// Pastikan Sales Testing memakai Shift M saat pengujian aturan nyata
$conn->query("UPDATE karyawan SET shifting = 'M' WHERE nip = 'TEST003'");
$conn->query("DELETE FROM shift_req WHERE nip = 'TEST003'");
$cleanTest();

// Ambil 1 karyawan aktif non-testing untuk memastikan gate 2027-01-01 aman
$realNik = '503';
$realNama = 'Karyawan Asli';
$resReal = $conn->query("SELECT nik, nama FROM karyawan WHERE status_karyawan = 'aktif' AND nik IS NOT NULL AND nik != '' AND nip NOT IN ('TEST001','TEST002','TEST003') AND nik NOT IN ('999001','999002','999003') LIMIT 1");
if ($resReal && ($rowReal = $resReal->fetch_assoc())) {
    $realNik = (string)$rowReal['nik'];
    $realNama = (string)$rowReal['nama'];
}

// 1. Sales asli sebelum 1 Jan 2027 -> wajib di-skip (not_yet_active)
$r1 = hitSalesFieldApi($secret, [
    'source' => 'sales', 'nik' => $realNik, 'nama' => $realNama, 'tipe_absen' => 'masuk',
    'latitude' => -6.1302, 'longitude' => 106.7514, 'timestamp' => '2026-12-28 08:20:00',
]);
$ok1 = (($r1['data']['synced'] ?? true) === false && ($r1['data']['reason'] ?? '') === 'not_yet_active');
echo "1. Sales Asli sblm 1 Jan 2027           : " . ($ok1 ? "AMAN (otomatis skip sampai 2027-01-01)" : "GAGAL: " . json_encode($r1)) . "\n";

// 2. Jadwal kunjungan jam 11, Sales langsung datang ke toko & Clock-In pukul 08:20 (<= 08:30)
$r2 = hitSalesFieldApi($secret, [
    'source' => 'sales', 'nik' => '999003', 'nama' => 'Sales Testing', 'tipe_absen' => 'masuk',
    'customer_nama' => 'Toko CCTV Depok', 'alamat' => 'Depok',
    'latitude' => -6.3910, 'longitude' => 106.8220, 'timestamp' => '2026-12-28 08:20:00',
]);
$resLabel = $conn->query("SELECT device_name FROM absen_manual WHERE nip = 'TEST003' AND LOWER(tipe_absen) = 'masuk' ORDER BY id DESC LIMIT 1");
$devLabel = ($resLabel && ($rl = $resLabel->fetch_assoc())) ? (string)$rl['device_name'] : '';
$ok2 = (($r2['data']['synced'] ?? false) === true && stripos($devLabel, 'App Sales') !== false);
echo "2. Clock-In di Toko Jadwal jam 08:20    : " . ($ok2 ? "AMAN (Absen Masuk APPROVED otomatis, label App Sales)" : "GAGAL: " . json_encode($r2)) . "\n";

// 3. Sales sudah absen pagi, lalu mulai kunjungan berikutnya jam 11:00
$r3 = hitSalesFieldApi($secret, [
    'source' => 'sales', 'nik' => '999003', 'nama' => 'Sales Testing', 'tipe_absen' => 'masuk',
    'latitude' => -6.3910, 'longitude' => 106.8220, 'timestamp' => '2026-12-28 11:00:00',
]);
$ok3 = (($r3['data']['synced'] ?? true) === false && ($r3['data']['reason'] ?? '') === 'already_checked_in' && empty($r3['data']['must_checkin_office']));
echo "3. Sudah Absen Pagi -> Toko ke-2 11:00  : " . ($ok3 ? "AMAN (jam pagi tidak tertimpa & tanpa warning)" : "GAGAL: " . json_encode($r3)) . "\n";

// 4. Multi-visit (2 toko sehari): selesai toko #1 di Depok jam 16:10 tapi masih ada toko #2 hari ini
$r4 = hitSalesFieldApi($secret, [
    'source' => 'sales', 'nik' => '999003', 'nama' => 'Sales Testing', 'tipe_absen' => 'pulang',
    'latitude' => -6.3910, 'longitude' => 106.8220, 'timestamp' => '2026-12-28 16:10:00',
    'has_remaining_task_today' => true,
]);
$ok4 = (($r4['data']['synced'] ?? true) === false && ($r4['data']['reason'] ?? '') === 'has_remaining_task_today' && empty($r4['data']['must_return_office']));
echo "4. Selesai Toko #1 (Masih Ada Toko #2)  : " . ($ok4 ? "AMAN (belum dicatat pulang sampai kunjungan terakhir)" : "GAGAL: " . json_encode($r4)) . "\n";

// 5. Clock-Out Depok (~30 km) jam 16:15 (< 16:30 karena Sales pulang dasar 18:00 - 90m = 16:30) -> terkunci
$r5 = hitSalesFieldApi($secret, [
    'source' => 'sales', 'nik' => '999003', 'nama' => 'Sales Testing', 'tipe_absen' => 'pulang',
    'latitude' => -6.3910, 'longitude' => 106.8220, 'timestamp' => '2026-12-28 16:15:00',
    'has_remaining_task_today' => false,
]);
$ok5 = (($r5['data']['synced'] ?? true) === false && ($r5['data']['must_return_office'] ?? false) === true && ($r5['data']['min_checkout_time'] ?? '') === '16:30');
echo "5. Clock-Out Depok (30km) jam 16:15     : " . ($ok5 ? "AMAN (Terkunci sblm 16:30 — patokan pulang Sales 18:00)" : "GAGAL: " . json_encode($r5)) . "\n";

// 6. Selesai kunjungan terakhir di Depok (~30 km) jam 16:40 (>= 16:30) -> Absen Pulang APPROVED otomatis
$r6 = hitSalesFieldApi($secret, [
    'source' => 'sales', 'nik' => '999003', 'nama' => 'Sales Testing', 'tipe_absen' => 'pulang',
    'customer_nama' => 'Toko CCTV Depok 2', 'alamat' => 'Depok',
    'latitude' => -6.3910, 'longitude' => 106.8220, 'timestamp' => '2026-12-28 16:40:00',
    'has_remaining_task_today' => false,
]);
$ok6 = (($r6['data']['synced'] ?? false) === true && ($r6['data']['tier'] ?? '') === 'Jauh 25-40km');
echo "6. Clock-Out Depok (30km) jam 16:40     : " . ($ok6 ? "AMAN (Absen Pulang APPROVED otomatis, 0 potongan)" : "GAGAL: " . json_encode($r6)) . "\n";

// 7. Baru mulai kunjungan pertama jam 11:00 TANPA absen pagi sebelumnya -> terkunci + animasi warning pagi
$cleanTest();
$r7 = hitSalesFieldApi($secret, [
    'source' => 'sales', 'nik' => '999003', 'nama' => 'Sales Testing', 'tipe_absen' => 'masuk',
    'latitude' => -6.3910, 'longitude' => 106.8220, 'timestamp' => '2026-12-28 11:00:00',
]);
$ok7 = (($r7['data']['synced'] ?? true) === false && ($r7['data']['must_checkin_office'] ?? false) === true);
echo "7. Baru Clock-In jam 11 Tanpa Absen Pagi: " . ($ok7 ? "AMAN (Terkunci + Animasi Peringatan Pagi)" : "GAGAL: " . json_encode($r7)) . "\n";

// 8. Uji Kuota & Pengajuan Cuti Sales (field-leaves)
$conn->query("DELETE FROM cuti WHERE nip = 'TEST003'");
$chLvG = curl_init('http://127.0.0.1:8080/api/v1/integrations/field-leaves?nik=999003&nama=Sales+Testing&tahun=2027');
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
        'source' => 'sales', 'nik' => '999003', 'nama' => 'Sales Testing',
        'tgl_mulai' => '2027-01-12', 'tgl_selesai' => '2027-01-12',
        'jenis' => 'cuti', 'keterangan' => 'Self-check pengajuan cuti sales',
    ]),
    CURLOPT_TIMEOUT => 5,
]);
$decLvP = json_decode((string)curl_exec($chLvP), true);
curl_close($chLvP);
$ok8 = (!empty($decLvG['success']) && !empty($decLvP['success']));
$conn->query("DELETE FROM cuti WHERE nip = 'TEST003'");
echo "8. Menu Kuota & Pengajuan Cuti Sales    : " . ($ok8 ? "AMAN (Kuota & Pengajuan Cuti masuk ke HRD)" : "GAGAL: " . json_encode([$decLvG, $decLvP])) . "\n";

// 9. Uji Menu Slip Gaji Sales (field-payslip + api_field_slip_gaji.php)
$salSlipHookFile = $tekPubDir . '/api_field_slip_gaji.php';
$chSlpS = curl_init('http://127.0.0.1:8080/api/v1/integrations/field-payslip?nik=999003&nama=Sales+Testing&bulan=12&tahun=2026');
curl_setopt_array($chSlpS, [
    CURLOPT_RETURNTRANSFER => true,
    CURLOPT_HTTPHEADER => ['Accept: application/json', 'X-Integration-Secret: ' . $secret],
    CURLOPT_TIMEOUT => 5,
]);
$decSlpS = json_decode((string)curl_exec($chSlpS), true);
curl_close($chSlpS);
$ok9 = (!empty($decSlpS['success']) && isset($decSlpS['data']['gaji_bersih_formatted']) && is_file($salSlipHookFile));
echo "9. Menu Slip Gaji Bulanan Sales         : " . ($ok9 ? "AMAN (Slip Gaji HRD & api_field_slip_gaji.php aktif)" : "GAGAL: " . json_encode($decSlpS)) . "\n";

// Bersihkan kembali data simulasi Sales Testing agar tetap kosong untuk tes HP
$cleanTest();

$allOk = $secretOk && $hookOk && $otaOk && $ok1 && $ok2 && $ok3 && $ok4 && $ok5 && $ok6 && $ok7 && $ok8 && $ok9;
echo "\nKESIMPULAN: " . ($allOk ? "SEMUA 9 SKENARIO SALES + SLIP GAJI + CUTI + OTA LULUS 100% (Data Sales Testing sudah dikosongkan kembali)" : "ADA ITEM YANG PERLU DICEK DI ATAS") . "\n";
