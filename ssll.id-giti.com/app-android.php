<?php
declare(strict_types=1);

$downloadsDir = __DIR__ . '/downloads/android';
$metaPath = $downloadsDir . '/version.json';

$meta = [
    'version_code' => 1,
    'version_name' => '1.0.0',
    'min_required_code' => 1,
    'apk_file' => 'AbsensiLoewix-v1.0.0-release.apk',
    'sha256' => '',
    'changelog' => 'Versi terbaru aplikasi Absensi Loewix untuk Android.',
    'released_at' => date('Y-m-d'),
];

if (is_file($metaPath)) {
    $rawMeta = file_get_contents($metaPath);
    $decoded = is_string($rawMeta) ? json_decode($rawMeta, true) : null;
    if (is_array($decoded)) {
        $meta = array_merge($meta, $decoded);
    }
}

$apkName = basename((string)($meta['apk_file'] ?? ''));
if ($apkName === '' || !preg_match('/^[A-Za-z0-9._-]+\.apk$/', $apkName)) {
    $apkName = 'AbsensiLoewix-v1.0.0-release.apk';
}

$realDir = realpath($downloadsDir);
$candidatePath = $downloadsDir . '/' . $apkName;
$realApkPath = ($realDir !== false && is_file($candidatePath)) ? realpath($candidatePath) : false;
$fileAvailable = ($realDir !== false && $realApkPath !== false && strpos($realApkPath, $realDir . DIRECTORY_SEPARATOR) === 0);

$fileSizeBytes = $fileAvailable ? (int)filesize($realApkPath) : 0;
$computedSha256 = trim((string)($meta['sha256'] ?? ''));
if ($computedSha256 === '' && $fileAvailable) {
    $computedSha256 = (string)hash_file('sha256', $realApkPath);
}

$scheme = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') ? 'https' : 'http';
$host = $_SERVER['HTTP_HOST'] ?? 'ssll.id-giti.com';
$basePageUrl = $scheme . '://' . $host . '/app-android.php';
$directDownloadUrl = $basePageUrl . '?dl=1';

if (($_GET['format'] ?? '') === 'json') {
    header('Content-Type: application/json; charset=utf-8');
    header('Cache-Control: no-store, no-cache, must-revalidate, max-age=0');
    echo json_encode([
        'success' => true,
        'version_code' => (int)($meta['version_code'] ?? 1),
        'version_name' => (string)($meta['version_name'] ?? '1.0.0'),
        'min_required_code' => (int)($meta['min_required_code'] ?? 1),
        'apk_file' => $apkName,
        'apk_url' => $directDownloadUrl,
        'landing_url' => $basePageUrl,
        'file_available' => $fileAvailable,
        'file_size_bytes' => $fileSizeBytes,
        'sha256' => $computedSha256,
        'changelog' => (string)($meta['changelog'] ?? ''),
        'released_at' => (string)($meta['released_at'] ?? ''),
    ], JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
    exit;
}

if (($_GET['dl'] ?? '') === '1') {
    if (!$fileAvailable || $fileSizeBytes <= 0) {
        http_response_code(404);
        header('Content-Type: text/html; charset=utf-8');
        echo '<!DOCTYPE html><html lang="id"><head><meta charset="UTF-8"><title>APK Belum Tersedia</title></head><body style="font-family:sans-serif;padding:2rem;"><h2>File APK belum tersedia di server</h2><p>Admin belum mengunggah file <code>' . htmlspecialchars($apkName) . '</code> ke folder <code>downloads/android/</code>.</p><p><a href="app-android.php">Kembali</a></p></body></html>';
        exit;
    }

    if (ob_get_level() > 0) {
        ob_end_clean();
    }
    header('Content-Description: File Transfer');
    header('Content-Type: application/vnd.android.package-archive');
    header('Content-Disposition: attachment; filename="' . $apkName . '"');
    header('X-Content-Type-Options: nosniff');
    header('Content-Length: ' . $fileSizeBytes);
    header('Cache-Control: no-store, no-cache, must-revalidate, max-age=0');
    readfile($realApkPath);
    exit;
}

$sizeLabel = $fileAvailable
    ? ($fileSizeBytes >= 1048576
        ? number_format($fileSizeBytes / 1048576, 2) . ' MB'
        : max(1, (int)round($fileSizeBytes / 1024)) . ' KB')
    : 'Belum diunggah';
?>
<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Download Absensi Loewix Android</title>
    <link href="https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:wght@400;500;600;700;800&display=swap" rel="stylesheet">
    <style>
        * { box-sizing: border-box; }
        body {
            margin: 0;
            font-family: 'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, sans-serif;
            background: linear-gradient(160deg, #eff6ff 0%, #f8fafc 45%, #eef2ff 100%);
            color: #0f172a;
            min-height: 100vh;
            display: flex;
            align-items: center;
            justify-content: center;
            padding: 20px;
        }
        .card {
            width: 100%;
            max-width: 540px;
            background: #ffffff;
            border: 1px solid #e2e8f0;
            border-radius: 24px;
            box-shadow: 0 24px 60px rgba(15, 23, 42, 0.08);
            overflow: hidden;
        }
        .hero {
            background: linear-gradient(135deg, #0f172a 0%, #1e1b4b 55%, #0369a1 100%);
            color: #ffffff;
            padding: 28px 26px 24px;
        }
        .pill {
            display: inline-flex;
            align-items: center;
            gap: 6px;
            padding: 5px 11px;
            border-radius: 999px;
            background: rgba(255, 255, 255, 0.14);
            border: 1px solid rgba(255, 255, 255, 0.22);
            font-size: 12px;
            font-weight: 700;
        }
        .hero h1 {
            margin: 14px 0 6px;
            font-size: 22px;
            font-weight: 800;
            letter-spacing: -0.02em;
        }
        .hero p {
            margin: 0;
            font-size: 13.5px;
            color: rgba(255, 255, 255, 0.82);
            line-height: 1.5;
        }
        .content {
            padding: 24px 26px 26px;
            display: flex;
            flex-direction: column;
            gap: 18px;
        }
        .meta-grid {
            display: grid;
            grid-template-columns: repeat(3, 1fr);
            gap: 10px;
        }
        @media (max-width: 480px) {
            .meta-grid { grid-template-columns: 1fr; }
        }
        .meta-box {
            background: #f8fafc;
            border: 1px solid #e2e8f0;
            border-radius: 14px;
            padding: 11px 12px;
        }
        .meta-lbl {
            font-size: 11px;
            font-weight: 700;
            text-transform: uppercase;
            color: #64748b;
            letter-spacing: 0.4px;
        }
        .meta-val {
            font-size: 14px;
            font-weight: 800;
            color: #0f172a;
            margin-top: 3px;
        }
        .changelog {
            background: #f8fafc;
            border: 1px solid #e2e8f0;
            border-radius: 14px;
            padding: 14px 16px;
            font-size: 13.5px;
            line-height: 1.55;
            color: #334155;
        }
        .changelog strong {
            display: block;
            margin-bottom: 4px;
            color: #0f172a;
            font-size: 13px;
        }
        .btn-dl {
            display: flex;
            align-items: center;
            justify-content: center;
            gap: 10px;
            width: 100%;
            padding: 14px 18px;
            border-radius: 14px;
            background: linear-gradient(135deg, #2563eb 0%, #1d4ed8 100%);
            color: #ffffff;
            text-decoration: none;
            font-weight: 800;
            font-size: 15px;
            box-shadow: 0 10px 24px rgba(37, 99, 235, 0.28);
            border: 0;
            cursor: pointer;
        }
        .btn-dl.disabled {
            background: #94a3b8;
            box-shadow: none;
            pointer-events: none;
        }
        .steps {
            border-top: 1px solid #e2e8f0;
            padding-top: 16px;
        }
        .steps h2 {
            margin: 0 0 10px;
            font-size: 13px;
            font-weight: 800;
            color: #0f172a;
        }
        .steps ol {
            margin: 0;
            padding-left: 18px;
            font-size: 13px;
            line-height: 1.6;
            color: #475569;
        }
        .sha-box {
            font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
            font-size: 11px;
            color: #64748b;
            background: #f8fafc;
            border: 1px solid #e2e8f0;
            border-radius: 10px;
            padding: 8px 10px;
            word-break: break-all;
        }
    </style>
</head>
<body>
    <main class="card">
        <div class="hero">
            <span class="pill">Distribusi Resmi Internal · Android</span>
            <h1>Absensi Loewix untuk Android</h1>
            <p>Unduh installer resmi perusahaan langsung dari server <strong>ssll.id-giti.com</strong>.</p>
        </div>

        <div class="content">
            <div class="meta-grid">
                <div class="meta-box">
                    <div class="meta-lbl">Versi</div>
                    <div class="meta-val">v<?php echo htmlspecialchars((string)$meta['version_name']); ?> (Build <?php echo (int)$meta['version_code']; ?>)</div>
                </div>
                <div class="meta-box">
                    <div class="meta-lbl">Ukuran File</div>
                    <div class="meta-val"><?php echo htmlspecialchars($sizeLabel); ?></div>
                </div>
                <div class="meta-box">
                    <div class="meta-lbl">Tanggal Rilis</div>
                    <div class="meta-val"><?php echo htmlspecialchars((string)($meta['released_at'] ?: '-')); ?></div>
                </div>
            </div>

            <div class="changelog">
                <strong>Catatan Rilis</strong>
                <?php echo nl2br(htmlspecialchars((string)$meta['changelog'])); ?>
            </div>

            <?php if ($fileAvailable): ?>
                <a class="btn-dl" href="?dl=1">
                    <span>Download APK (<?php echo htmlspecialchars($sizeLabel); ?>)</span>
                </a>
            <?php else: ?>
                <div class="btn-dl disabled">File APK Belum Diunggah ke Server</div>
            <?php endif; ?>

            <?php if ($computedSha256 !== ''): ?>
                <div class="sha-box">SHA-256: <?php echo htmlspecialchars($computedSha256); ?></div>
            <?php endif; ?>

            <div class="steps">
                <h2>Panduan Instalasi di HP Android</h2>
                <ol>
                    <li>Tekan tombol <strong>Download APK</strong> di atas sampai unduhan selesai.</li>
                    <li>Buka file APK yang terunduh. Jika HP meminta izin, pilih <strong>Izinkan dari sumber ini</strong>.</li>
                    <li>Jika muncul notifikasi <em>Google Play Protect / Aplikasi tidak dikenal</em>, pilih <strong>Tetap instal</strong> (aman karena bukan dari Play Store).</li>
                </ol>
            </div>
        </div>
    </main>
</body>
</html>
