<?php
/**
 * Helper Sinkronisasi Otomatis Kunjungan Sales (Clock-In & Clock-Out) ke Sistem Absensi Loewix.
 * Non-blocking (timeout <= 2 detik & try/catch penuh) agar tidak pernah mengganggu transaksi aplikasi Sales.
 */

if (!function_exists('syncSalesToAbsensiLoewix')) {
    function syncSalesToAbsensiLoewix(
        mysqli $conn,
        string $tipeAbsen,
        int $salesId,
        int $kegiatanId,
        $lat,
        $lon,
        string $nowStr,
        array $savedImages = []
    ): ?array {
        try {
            $stmtSales = $conn->prepare("SELECT id, nik, nama FROM sales WHERE id = ? LIMIT 1");
            if (!$stmtSales) {
                return null;
            }
            $stmtSales->bind_param('i', $salesId);
            $stmtSales->execute();
            $salesRow = $stmtSales->get_result()->fetch_assoc();
            $stmtSales->close();

            if (!$salesRow) {
                return null;
            }

            $nikTrim = trim((string)($salesRow['nik'] ?? ''));
            $namaTrim = trim((string)($salesRow['nama'] ?? ''));
            $isTestAccount = in_array($nikTrim, ['999001', '999002', '999003'], true)
                || stripos($namaTrim, 'testing') !== false;

            $todayYmd = substr($nowStr, 0, 10);
            if (!$isTestAccount && $todayYmd < '2027-01-01') {
                return null;
            }

            $customerNama = '';
            $alamat = '';
            $kodeKegiatan = '';
            $stmtKeg = $conn->prepare("
                SELECT ks.kode, sc.nama AS customer_nama, sc.alamat, sc.kota
                FROM kegiatan_sales ks
                LEFT JOIN sales_customer sc ON sc.id = ks.id_customer
                WHERE ks.id = ? LIMIT 1
            ");
            if ($stmtKeg) {
                $stmtKeg->bind_param('i', $kegiatanId);
                $stmtKeg->execute();
                $kegRow = $stmtKeg->get_result()->fetch_assoc();
                $stmtKeg->close();
                if ($kegRow) {
                    $kodeKegiatan = (string)($kegRow['kode'] ?? '');
                    $customerNama = trim((string)($kegRow['customer_nama'] ?? ''));
                    $alamatParts = array_filter([
                        trim((string)($kegRow['alamat'] ?? '')),
                        trim((string)($kegRow['kota'] ?? '')),
                    ]);
                    $alamat = implode(', ', $alamatParts);
                }
            }

            $hasRemainingToday = false;
            if ($tipeAbsen === 'pulang') {
                $stmtRem = $conn->prepare("
                    SELECT 1
                    FROM team_kegiatan_sales tks
                    JOIN kegiatan_sales ks ON ks.id = tks.id_kegiatan_sales AND ks.deleted_at IS NULL
                    LEFT JOIN pelaksanaan_sales ps
                        ON ps.kegiatan_id = tks.id_kegiatan_sales
                       AND ps.sales_id = tks.id_sales
                    WHERE tks.id_sales = ?
                      AND tks.id_kegiatan_sales != ?
                      AND tks.deleted_at IS NULL
                      AND DATE(ks.jadwal) = ?
                      AND ks.status NOT IN ('waiting', 'dibatalkan', 'reschedule', 'cancelled', 'selesai')
                      AND (ks.reschedule_reason IS NULL OR ks.reschedule_reason = '')
                      AND (ps.co_at IS NULL OR ps.co_at = '' OR ps.co_at = '0000-00-00 00:00:00')
                    LIMIT 1
                ");
                if ($stmtRem) {
                    $stmtRem->bind_param('iis', $salesId, $kegiatanId, $todayYmd);
                    $stmtRem->execute();
                    $hasRemainingToday = (bool)$stmtRem->get_result()->fetch_assoc();
                    $stmtRem->close();
                }
            }

            $localPhotoPath = '';
            foreach ($savedImages as $fn) {
                if (empty($fn) || !is_string($fn)) {
                    continue;
                }
                $ext = strtolower(pathinfo($fn, PATHINFO_EXTENSION));
                if (!in_array($ext, ['jpg', 'jpeg', 'png'], true)) {
                    continue;
                }
                $cand1 = __DIR__ . '/storage/image/' . basename($fn);
                $cand2 = dirname(__DIR__) . '/storage/app/public/image/' . basename($fn);
                if (@is_file($cand1)) {
                    $rp = @realpath($cand1);
                    $localPhotoPath = $rp ?: $cand1;
                    break;
                }
                if (@is_file($cand2)) {
                    $rp = @realpath($cand2);
                    $localPhotoPath = $rp ?: $cand2;
                    break;
                }
            }

            $secret = '';
            $secretFile = dirname(__DIR__) . '/storage/app/.absensi_field_sync_secret';
            if (@is_file($secretFile) && @is_readable($secretFile)) {
                $secret = trim((string)@file_get_contents($secretFile));
            }

            $payload = [
                'source'                   => 'sales',
                'tipe_absen'               => $tipeAbsen,
                'nik'                      => $nikTrim,
                'nama'                     => $namaTrim,
                'latitude'                 => is_numeric($lat) ? (float)$lat : null,
                'longitude'                => is_numeric($lon) ? (float)$lon : null,
                'customer_nama'            => $customerNama,
                'alamat'                   => $alamat,
                'kegiatan_kode'            => $kodeKegiatan,
                'timestamp'                => $nowStr,
                'has_remaining_task_today' => $hasRemainingToday,
                'local_photo_path'         => $localPhotoPath,
            ];

            $ch = curl_init('http://127.0.0.1:8080/api/v1/integrations/field-attendance');
            if ($ch === false) {
                return null;
            }
            $headers = ['Content-Type: application/json', 'Accept: application/json'];
            if ($secret !== '') {
                $headers[] = 'X-Integration-Secret: ' . $secret;
            }
            curl_setopt_array($ch, [
                CURLOPT_POST              => true,
                CURLOPT_RETURNTRANSFER    => true,
                CURLOPT_HTTPHEADER        => $headers,
                CURLOPT_POSTFIELDS        => json_encode($payload),
                CURLOPT_CONNECTTIMEOUT_MS => 800,
                CURLOPT_TIMEOUT_MS        => 2000,
            ]);
            $rawResp = curl_exec($ch);
            curl_close($ch);

            if (is_string($rawResp) && $rawResp !== '') {
                $decoded = json_decode($rawResp, true);
                if (is_array($decoded) && isset($decoded['data']) && is_array($decoded['data'])) {
                    return $decoded['data'];
                }
            }
            return null;
        } catch (\Throwable $e) {
            error_log('Sales Absensi Loewix sync skipped: ' . $e->getMessage());
            return null;
        }
    }
}
