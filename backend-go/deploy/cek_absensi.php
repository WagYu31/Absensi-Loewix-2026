<?php
/**
 * Self-Check End-to-End Aplikasi Absensi (Android APK, iOS PWA, Go API, Face Service, & Aturan 2027)
 * Jalankan: sudo php backend-go/deploy/cek_absensi.php
 */

$webroot = '/www/wwwroot/ssll.id-giti.com';
$baseDir = is_dir($webroot) ? $webroot : realpath(__DIR__ . '/../../ssll.id-giti.com');
$connFile = $baseDir . '/conn.php';
$helperFile = $baseDir . '/attendance_penalty_helper.php';

include $connFile;
include_once $helperFile;

echo "=== VERIFIKASI END-TO-END APLIKASI ABSENSI & ATURAN 2027 ===\n";

// Pastikan akun testkaryawan (TEST001 / Shift TEST 24 Jam) tersedia
$aNip = 'TEST001';
$aNik = '999001';
$aNama = 'Karyawan Testing';
$aUser = 'testkaryawan';
$aPass = 'test123456';
$aHash = password_hash($aPass, PASSWORD_DEFAULT);

$resK = $conn->query("SELECT nip FROM karyawan WHERE nip = 'TEST001' OR nik = '999001' LIMIT 1");
if ($resK && $resK->num_rows > 0) {
    $conn->query("UPDATE karyawan SET nip = 'TEST001', nik = '999001', nama = 'Karyawan Testing', status_karyawan = 'aktif', pin_absen = 'TEST001', jabatan = 'Staff Testing', shifting = 'TEST', deleted_at = NULL WHERE nip = 'TEST001' OR nik = '999001' LIMIT 1");
} else {
    $stK = $conn->prepare("INSERT INTO karyawan (nip, nik, nama, status_karyawan, pin_absen, jabatan, shifting, tanggal_masuk) VALUES (?, ?, ?, 'aktif', ?, 'Staff Testing', 'TEST', CURDATE())");
    if ($stK) {
        $stK->bind_param('ssss', $aNip, $aNik, $aNama, $aNip);
        $stK->execute();
        $stK->close();
    }
}
$resU = $conn->query("SELECT nip FROM users WHERE username = 'testkaryawan' OR nip = 'TEST001' LIMIT 1");
if ($resU && $resU->num_rows > 0) {
    $stU = $conn->prepare("UPDATE users SET nip = 'TEST001', username = 'testkaryawan', password = ?, role = 'karyawan' WHERE username = 'testkaryawan' OR nip = 'TEST001' LIMIT 1");
    if ($stU) {
        $stU->bind_param('s', $aHash);
        $stU->execute();
        $stU->close();
    }
} else {
    $stU = $conn->prepare("INSERT INTO users (nip, username, password, role) VALUES (?, ?, ?, 'karyawan')");
    if ($stU) {
        $stU->bind_param('sss', $aNip, $aUser, $aHash);
        $stU->execute();
        $stU->close();
    }
}
$conn->query("DELETE FROM shift_req WHERE nip = 'TEST001'");
$conn->query("INSERT INTO shift_req (nip, tgl_mulai, tgl_selesai, shifting) VALUES ('TEST001', '2026-01-01', '2027-12-31', 'TEST')");

// Cek file distribusi Android APK & iOS PWA
$metaFile = $baseDir . '/downloads/android/version.json';
$meta = is_file($metaFile) ? (json_decode((string)file_get_contents($metaFile), true) ?: []) : [];
$apkName = basename((string)($meta['apk_file'] ?? 'AbsensiLoewix-v1.0.1-release.apk'));
$apkPath = $baseDir . '/downloads/android/' . $apkName;
$apkOk = is_file($apkPath) && filesize($apkPath) > 5000000;
$iosOk = is_file($baseDir . '/ios/index.html') && is_file($baseDir . '/ios/app.js') && is_file($baseDir . '/ios/manifest.webmanifest');

echo "[Distribusi] Android APK (" . $apkName . ") : " . ($apkOk ? "OK (siap di /app-android.php)" : "BELUM ADA") . "\n";
echo "[Distribusi] iOS PWA (/ios/)                    : " . ($iosOk ? "OK (siap di Safari iPhone)" : "BELUM ADA") . "\n\n";

function callAbsensiApi(string $method, string $path, string $token = '', ?array $jsonBody = null): array {
    $ch = curl_init('http://127.0.0.1:8080' . $path);
    $headers = ['Accept: application/json'];
    if ($token !== '') {
        $headers[] = 'Authorization: Bearer ' . $token;
    }
    $opts = [
        CURLOPT_CUSTOMREQUEST  => $method,
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_TIMEOUT        => 8,
    ];
    if ($jsonBody !== null) {
        $headers[] = 'Content-Type: application/json';
        $opts[CURLOPT_POSTFIELDS] = json_encode($jsonBody);
    }
    $opts[CURLOPT_HTTPHEADER] = $headers;
    curl_setopt_array($ch, $opts);
    $raw = curl_exec($ch);
    $code = curl_getinfo($ch, CURLINFO_HTTP_CODE);
    curl_close($ch);
    $dec = is_string($raw) ? json_decode($raw, true) : null;
    return [
        'http'    => $code,
        'success' => (bool)($dec['success'] ?? false),
        'data'    => $dec['data'] ?? [],
        'msg'     => $dec['message'] ?? (string)$raw,
    ];
}

// Bersihkan record TEST001 hari ini sebelum & sesudah tes
$todayYmd = date('Y-m-d');
$createdPhotos = [];
$cleanTodayTest001 = function () use ($conn, $baseDir, $todayYmd, &$createdPhotos) {
    $resF = $conn->query("SELECT image FROM absen_manual WHERE (nip = 'TEST001' OR pin = 'TEST001') AND DATE(tgl_absen) = '" . $conn->real_escape_string($todayYmd) . "'");
    if ($resF) {
        while ($rf = $resF->fetch_assoc()) {
            if (!empty($rf['image'])) {
                $createdPhotos[] = basename((string)$rf['image']);
            }
        }
    }
    $conn->query("DELETE FROM absen_manual WHERE (nip = 'TEST001' OR pin = 'TEST001') AND DATE(tgl_absen) = '" . $conn->real_escape_string($todayYmd) . "'");
    $conn->query("DELETE FROM absen WHERE (pin = 'TEST001' OR nip = '999001' OR nip = 'TEST001') AND tanggal = '" . $conn->real_escape_string($todayYmd) . "'");
    foreach (array_unique($createdPhotos) as $fn) {
        $fp = $baseDir . '/uploads/attendance/' . $fn;
        if (strpos($fn, 'presensi_TEST001_') === 0 && is_file($fp)) {
            @unlink($fp);
        }
    }
};
$cleanTodayTest001();

// 1. Health Check Go API + DB + Face Service (YuNet + SFace)
$h = callAbsensiApi('GET', '/api/v1/health');
$ok1 = ($h['http'] === 200 && ($h['data']['db'] ?? '') === 'connected' && ($h['data']['face_service'] ?? false) === true);
echo "1. Health Go API + DB + Face Service    : " . ($ok1 ? "AMAN (DB connected & YuNet+SFace aktif)" : "GAGAL: " . json_encode($h)) . "\n";

// 2. Login JWT akun testkaryawan + Dashboard
$lg = callAbsensiApi('POST', '/api/v1/auth/login', '', ['username' => $aUser, 'password' => $aPass]);
$token = (string)($lg['data']['token'] ?? '');
$dash = ($token !== '') ? callAbsensiApi('GET', '/api/v1/dashboard', $token) : ['http' => 0];
$ok2 = ($lg['http'] === 200 && $token !== '' && $dash['http'] === 200);
echo "2. Login Mobile App & Dashboard         : " . ($ok2 ? "AMAN (testkaryawan JWT & Dashboard OK)" : "GAGAL: " . json_encode($lg)) . "\n";

// PNG 1x1 transparan valid untuk uji upload selfie
$tinyPngBase64 = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';

// 3. Submit Selfie Absen Masuk + GPS Kantor PIK
$inResp = callAbsensiApi('POST', '/api/v1/attendance/submit', $token, [
    'tipe_absen'   => 'masuk',
    'foto_absen'   => $tinyPngBase64,
    'lokasi_absen' => 'Kantor PIK (Self-Check)',
    'latitude'     => -6.130190,
    'longitude'    => 106.751421,
    'device_name'  => 'Android App Self-Check',
]);
$ok3 = ($inResp['http'] === 200 && ($inResp['data']['verif'] ?? '') === 'Yes');
echo "3. Submit Selfie Absen Masuk + GPS      : " . ($ok3 ? "AMAN (Tersimpan & Verif=Yes)" : "GAGAL: " . json_encode($inResp)) . "\n";

// 4. Submit Selfie Absen Pulang + Cek Today & History
$outResp = callAbsensiApi('POST', '/api/v1/attendance/submit', $token, [
    'tipe_absen'   => 'pulang',
    'foto_absen'   => $tinyPngBase64,
    'lokasi_absen' => 'Kantor PIK (Self-Check)',
    'latitude'     => -6.130190,
    'longitude'    => 106.751421,
    'device_name'  => 'Android App Self-Check',
]);
$todayResp = callAbsensiApi('GET', '/api/v1/attendance/today', $token);
$histResp = callAbsensiApi('GET', '/api/v1/attendance/history', $token);
$ok4 = ($outResp['http'] === 200
    && !empty($todayResp['data']['today']['masuk'])
    && !empty($todayResp['data']['today']['pulang'])
    && $histResp['http'] === 200);
echo "4. Submit Selfie Pulang & Riwayat       : " . ($ok4 ? "AMAN (Masuk & Pulang terbaca di Today/History)" : "GAGAL: " . json_encode($outResp)) . "\n";

// 5. Semua Endpoint Modul Mobile (Wajah, Cuti, Slip Gaji, Kalender, Kinerja, Pengumuman)
$epChecks = [
    '/api/v1/face/status',
    '/api/v1/leaves?tahun=2027',
    '/api/v1/payroll/slip',
    '/api/v1/calendar?tahun=2027&bulan=1',
    '/api/v1/performance',
    '/api/v1/announcements',
];
$ok5 = true;
$failedEp = '';
foreach ($epChecks as $ep) {
    $rEp = callAbsensiApi('GET', $ep, $token);
    if ($rEp['http'] !== 200 || !$rEp['success']) {
        $ok5 = false;
        $failedEp = $ep . ' (HTTP ' . $rEp['http'] . ')';
        break;
    }
}
echo "5. Modul Wajah/Cuti/Slip/Kalender 2027  : " . ($ok5 ? "AMAN (6 endpoint mobile HTTP 200 OK)" : "GAGAL di " . $failedEp) . "\n";

// 6. Kuota Cuti 2027 (Efektif 15 hari, tidak mendobel bila DB diisi 12 atau 15) & Batas Bulanan (3 -> 4 -> 5 -> 6)
$resJ27 = $conn->query("SELECT jumlah FROM jatah_cuti_tahunan WHERE tahun = '2027' LIMIT 1");
$j27 = ($resJ27 && ($rj = $resJ27->fetch_assoc())) ? (int)$rj['jumlah'] : 0;
$eff27 = getEffectiveAnnualLeaveQuota($j27, 2027, true);
$cap1 = getMonthlyLeaveRequestCap($eff27, 2027, 1);
$cap2 = getMonthlyLeaveRequestCap($eff27, 2027, 2);
$cap3 = getMonthlyLeaveRequestCap($eff27, 2027, 3);
$cap4 = getMonthlyLeaveRequestCap($eff27, 2027, 4);
$ok6 = ($eff27 === 15 && $cap1 === 3 && $cap2 === 4 && $cap3 === 5 && $cap4 === 6);
echo "6. Kuota Cuti 2027 (15hr & Cap 3-4-5-6) : " . ($ok6 ? "AMAN (DB=$j27 -> Efektif=$eff27 hr, Jan=3, Feb=4, Mar=5, Apr+=6)" : "GAGAL: j27=$j27 eff=$eff27 caps=$cap1/$cap2/$cap3/$cap4") . "\n";

// 7. Cut-Off Siklus Gajian H-3 Sebelum Sabtu Terakhir (Tidak Ada Tanggal Terlewat)
$wJan = getPayrollCycleWindow(2027, 1);
$wFeb = getPayrollCycleWindow(2027, 2);
$ok7 = (($wJan['payday'] ?? '') === '2027-01-30'
    && ($wJan['start'] ?? '') === '2027-01-01'
    && ($wJan['end'] ?? '') === '2027-01-27'
    && ($wFeb['payday'] ?? '') === '2027-02-27'
    && ($wFeb['start'] ?? '') === '2027-01-28'
    && ($wFeb['end'] ?? '') === '2027-02-24');
echo "7. Siklus Cut-Off H-3 Rabu Sblm Gajian  : " . ($ok7 ? "AMAN (Jan: 1-27 Jan, Feb: 28 Jan-24 Feb, 0 bolong)" : "GAGAL: " . json_encode([$wJan, $wFeb])) . "\n";

// 8. Mesin Simulasi 2027 (480m = 1 Cuti, 15hr Habis -> Free 300m -> Pro-Rate Gaji / 25)
$simEmp = ['nip' => 'SIM_CEK', 'nik' => 'SIM', 'shifting' => 'N', 'tanggal_masuk' => '2025-01-01'];
$paidByM = ['2027-01' => 2, '2027-02' => 4, '2027-03' => 5, '2027-04' => 3]; // 14 hari cuti form
$absByM = [];
for ($m = 1; $m <= 6; $m++) {
    $ym = sprintf('2027-%02d', $m);
    $telat = 0;
    if ($m === 1) $telat = 480; // +1 hari dari telat 480m (2+1=3 <= cap Jan 3) -> total 15 hari habis di April!
    if ($m === 5) $telat = 200; // Masuk Free 300m -> 0 denda, sisa free 100m
    if ($m === 6) $telat = 580; // 580 - 100 free = 480m -> tepat 1 hari pro-rate (/25)!
    $absByM[$ym] = ['__sim_override' => [
        'menit_terlambat' => $telat, 'tidak_absen_masuk' => 0, 'tidak_absen_pulang' => 0,
        'lupa_absen' => 0, 'lupa_absen_potong' => 0, 'hadir' => 25, 'cuti' => ($paidByM[$ym] ?? 0), 'alfa' => 0,
    ]];
}
$rJan = simulateYearlyLeaveAndPenaltyTimeline($simEmp, 2027, 1, [2027 => 12], $absByM, [], [], $paidByM, [], '2027-12-31');
$rMay = simulateYearlyLeaveAndPenaltyTimeline($simEmp, 2027, 5, [2027 => 12], $absByM, [], [], $paidByM, [], '2027-12-31');
$rJun = simulateYearlyLeaveAndPenaltyTimeline($simEmp, 2027, 6, [2027 => 12], $absByM, [], [], $paidByM, [], '2027-12-31');
$div27 = getLeavePenaltyWorkdaysDivisor(2027);
$ok8 = ($div27 === 25
    && (int)($rJan['cuti_dari_telat'] ?? -1) === 1
    && (int)($rMay['sisa_cuti_tahun'] ?? -1) === 0
    && (int)($rMay['hari_denda_bulan'] ?? -1) === 0
    && (int)($rMay['free300_sisa'] ?? -1) === 100
    && (int)($rJun['hari_denda_bulan'] ?? -1) === 1);
echo "8. Rumus 480m + Free 300m + Pro-Rate /25: " . ($ok8 ? "AMAN (15hr habis -> Free 300m aktif -> lebihnya /25)" : "GAGAL: " . json_encode([$rMay, $rJun])) . "\n";

// 9. Blokir Login Aplikasi/Web Absensi khusus Teknisi & Sales (aktif otomatis mulai 2027-01-01; sebelum tgl 1 karyawan asli tetap BISA login)
$lgTek = callAbsensiApi('POST', '/api/v1/auth/login', '', ['username' => 'teknisitesting', 'password' => 'test123456']);
$lgSal = callAbsensiApi('POST', '/api/v1/auth/login', '', ['username' => 'salestesting', 'password' => 'test123456']);
$testBlockOk = ($lgTek['http'] === 403 && stripos($lgTek['msg'], 'Aplikasi Teknisi') !== false
    && $lgSal['http'] === 403 && stripos($lgSal['msg'], 'Aplikasi Loewix Sales') !== false);

$pre2027RealOk = true;
$pre2027Note = 'aktif penuh mulai 2027-01-01';
$apiEnvFile = $baseDir . '/api-go/.env';
if (is_file($apiEnvFile)) {
    $jwtSecret = '';
    foreach (file($apiEnvFile, FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES) as $ln) {
        if (strpos($ln, 'JWT_SECRET=') === 0) {
            $jwtSecret = trim(substr($ln, strlen('JWT_SECRET=')));
            break;
        }
    }
    if ($jwtSecret !== '') {
        $resRealTek = $conn->query("
            SELECT u.username, k.nip, COALESCE(k.nik, '') AS nik
            FROM users u
            JOIN karyawan k ON k.nip = u.nip
            WHERE u.role = 'karyawan'
              AND k.deleted_at IS NULL
              AND LOWER(COALESCE(k.status_karyawan, '')) = 'aktif'
              AND (LOWER(u.username) = 'pato15' OR LOWER(COALESCE(k.jabatan, '')) LIKE '%teknisi%')
              AND k.nip NOT IN ('TEST001', 'TEST002', 'TEST003')
            ORDER BY (LOWER(u.username) = 'pato15') DESC
            LIMIT 1
        ");
        if ($resRealTek && ($rt = $resRealTek->fetch_assoc())) {
            $b64u = static fn(string $s): string => rtrim(strtr(base64_encode($s), '+/', '-_'), '=');
            $hdr = $b64u(json_encode(['alg' => 'HS256', 'typ' => 'JWT']));
            $nowTs = time();
            $pld = $b64u(json_encode([
                'nip'      => $rt['nip'],
                'nik'      => $rt['nik'],
                'role'     => 'karyawan',
                'username' => $rt['username'],
                'sub'      => $rt['nip'],
                'iss'      => 'absensi-loewix-api',
                'iat'      => $nowTs,
                'exp'      => $nowTs + 30,
            ]));
            $sig = $b64u(hash_hmac('sha256', $hdr . '.' . $pld, $jwtSecret, true));
            $meReal = callAbsensiApi('GET', '/api/v1/auth/me', $hdr . '.' . $pld . '.' . $sig);
            if ($todayYmd < '2027-01-01') {
                $pre2027RealOk = ($meReal['http'] === 200 && $meReal['success']);
                $pre2027Note = $rt['username'] . ' BISA akses hari ini (' . $todayYmd . '), otomatis terkunci mulai 2027-01-01';
            } else {
                $pre2027RealOk = ($meReal['http'] === 401);
                $pre2027Note = $rt['username'] . ' otomatis terkunci mulai 2027-01-01';
            }
        }
    }
}
$ok9 = $testBlockOk && $pre2027RealOk;
echo "9. Blokir Absensi Teknisi/Sales (Tgl 1) : " . ($ok9 ? "AMAN (Simulasi OK & " . $pre2027Note . ")" : "GAGAL: tek=" . json_encode($lgTek) . " sales=" . json_encode($lgSal) . " realOk=" . ($pre2027RealOk ? '1' : '0')) . "\n";

// Bersihkan kembali data tes hari ini agar testkaryawan bersih untuk tes HP
$cleanTodayTest001();

$allOk = $apkOk && $iosOk && $ok1 && $ok2 && $ok3 && $ok4 && $ok5 && $ok6 && $ok7 && $ok8 && $ok9;
echo "\nKESIMPULAN: " . ($allOk ? "SEMUA 9 SKENARIO ABSENSI + BLOKIR TEKNISI/SALES + ATURAN 2027 LULUS 100%" : "ADA ITEM YANG PERLU DICEK DI ATAS") . "\n";
