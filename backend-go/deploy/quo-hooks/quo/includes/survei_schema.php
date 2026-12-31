<?php
/**
 * quo/includes/survei_schema.php
 * Auto-migration & helper perhitungan titik kamera untuk integrasi Form Survei Teknisi -> Quotation.
 */

if (!function_exists('ensureSurveiTeknisiSchema')) {
    function ensureSurveiTeknisiSchema(mysqli $conn): void
    {
        static $done = false;
        if ($done) {
            return;
        }
        $done = true;

        $conn->query("CREATE TABLE IF NOT EXISTS `survei_teknisi` (
            `id` INT AUTO_INCREMENT PRIMARY KEY,
            `kode_kegiatan` VARCHAR(64) NOT NULL,
            `kegiatan_id` INT NOT NULL DEFAULT 0,
            `jadwal_customer_id` INT NOT NULL DEFAULT 0,
            `teknisi_id` INT NOT NULL DEFAULT 0,
            `nama_teknisi` VARCHAR(150) NOT NULL DEFAULT '',
            `nama_customer` VARCHAR(255) NOT NULL DEFAULT '',
            `telp_customer` VARCHAR(60) NOT NULL DEFAULT '',
            `alamat_customer` TEXT NULL,
            `jenis_bangunan` VARCHAR(150) NOT NULL DEFAULT '',
            `lebar_bangunan` VARCHAR(100) NOT NULL DEFAULT '',
            `tinggi_bangunan` VARCHAR(100) NOT NULL DEFAULT '',
            `detail_lantai` VARCHAR(255) NOT NULL DEFAULT '',
            `hdd` VARCHAR(150) NOT NULL DEFAULT '',
            `catatan_khusus` TEXT NULL,
            `jumlah_kamera` INT NOT NULL DEFAULT 0,
            `jumlah_foto` INT NOT NULL DEFAULT 0,
            `status_penawaran` VARCHAR(20) NOT NULL DEFAULT 'pending',
            `quotation_id` INT NULL DEFAULT NULL,
            `quoted_by_user_id` INT NULL DEFAULT NULL,
            `quoted_at` DATETIME NULL DEFAULT NULL,
            `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
            `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
            UNIQUE KEY `uniq_kode_kegiatan` (`kode_kegiatan`),
            KEY `idx_status_penawaran` (`status_penawaran`),
            KEY `idx_quotation_id` (`quotation_id`),
            KEY `idx_updated_at` (`updated_at`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci");

        $conn->query("CREATE TABLE IF NOT EXISTS `survei_teknisi_items` (
            `id` INT AUTO_INCREMENT PRIMARY KEY,
            `survei_id` INT NOT NULL,
            `urutan` INT NOT NULL DEFAULT 1,
            `barang_id` INT NULL DEFAULT NULL,
            `kode_barang` VARCHAR(100) NOT NULL DEFAULT '',
            `nama_barang` VARCHAR(255) NOT NULL DEFAULT '',
            `deskripsi_barang` TEXT NULL,
            `satuan` VARCHAR(50) NOT NULL DEFAULT 'UNIT',
            `harga_satuan` DECIMAL(15,2) NOT NULL DEFAULT 0.00,
            `jumlah` INT NOT NULL DEFAULT 1,
            `camera_units` INT NOT NULL DEFAULT 0,
            KEY `idx_survei_id` (`survei_id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci");

        $conn->query("CREATE TABLE IF NOT EXISTS `survei_teknisi_fotos` (
            `id` INT AUTO_INCREMENT PRIMARY KEY,
            `survei_id` INT NOT NULL,
            `urutan` INT NOT NULL DEFAULT 1,
            `foto_file` VARCHAR(255) NOT NULL,
            `keterangan_titik` VARCHAR(255) NOT NULL DEFAULT '',
            `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
            KEY `idx_survei_id` (`survei_id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci");
    }
}

if (!function_exists('surveiEstimateCameraUnitsPerItem')) {
    /**
     * Menghitung berapa unit kamera per 1 qty barang katalog quo.id-giti.com:
     * - Kamera satuan (IP Camera, AHD Camera, PTZ, Speed Dome, Wifi Camera) => 1
     * - Paket CCTV (misal "PAKET ... 8 KAMERA" atau "PAKET ... 8 CHANNEL / 16 CH") => N
     * - Aksesoris / NVR / DVR / HDD / Kabel / Bracket / Housing / Sparepart => 0
     */
    function surveiEstimateCameraUnitsPerItem(string $rawName, string $rawDesc = ''): int
    {
        $name = strtoupper(trim($rawName));
        if ($name === '') {
            return 0;
        }

        // 1. Exclude spareparts, accessories, cables, storage, mounts, power, services
        $nonCameraPrefixes = [
            'PARTS ', 'PART ', 'MAINBOARD ', 'IRCUT ', 'INFRA RED ',
            'BRACKET', 'HOUSING', 'KABEL', 'CABLE', 'CONNECTOR',
            'HDD', 'SSD', 'SDCARD', 'MICRO SD', 'MICROSD',
            'MONITOR', 'LED TV', 'POE ', 'PSU', 'POWER ', 'ADAPTOR',
            'SWITCH', 'ROUTER', 'ACCESS POINT', 'MIKROTIK',
            'BIAYA ', 'INSTALASI ', 'MATERIAL CCTV', 'BATERAI', 'KIPAS',
            'CONDUIT', 'METAL CONDUIT', 'PROTECTOR', 'DURADUS', 'BOX PANEL',
            'HDMI', 'BALUN', 'JACK ', 'PLUG BOOT', 'SAMBUNGAN', 'STEKER', 'STOP KONTAK',
            'AUTO FACE TRACKING GIMBAL',
        ];
        foreach ($nonCameraPrefixes as $prefix) {
            if (strpos($name, $prefix) === 0) {
                return 0;
            }
        }
        if (preg_match('/\b(BRACKET|HOUSING|MAINBOARD|SPAREPART|KABEL\s+LAN|KABEL\s+RG|KABEL\s+UTP|CONNECTOR|HARDDISK)\b/', $name)
            && strpos($name, 'PAKET') === false) {
            return 0;
        }

        // 2. Bundle / Paket CCTV
        if (strpos($name, 'PAKET') !== false) {
            if (preg_match('/\b(KABEL|CONNECTOR|BNC|PLUG\s*BOOT|RAK|RACK)\b/', $name)
                && !preg_match('/\b(KAMERA|CAMERA|IPCAM|AHD)\b/', $name)) {
                return 0;
            }
            if (preg_match('/\b(\d{1,3})\s*(?:KAMERA|CAMERA|CAM|TITIK)\b/', $name, $m)) {
                return max(0, intval($m[1]));
            }
            if (preg_match('/\b(IPCAM|IP\s*CAM|CAMERA|KAMERA|AHD|CCTV|FULL\s*COLOR|FULLCOLOR|XVR|NVR|DVR|DAHUA|LOEWIX)\b/', $name)
                && preg_match('/\b(\d{1,3})\s*(?:CHANNEL|CH)\b/', $name, $mCh)) {
                return max(0, intval($mCh[1]));
            }
            if (preg_match('/\b(IPCAM|IP\s*CAM|CAMERA|KAMERA)\b/', $name)) {
                return 1;
            }
            return 0;
        }

        // 3. Exclude standalone recorders / switches / power supplies that contain "LOEWIX ..."
        if (preg_match('/\b(NVR|DVR|XVR|POE\s+SWITCH|SWITCH\s+GIGABIT|GIGABIT\s+POE|POE\s+EXTENDER|POE\s+INJECTOR|ADAPTOR|PSU)\b/', $name)
            && !preg_match('/\b(CAMERA|KAMERA|IPCAM|SPEED\s*DOME|PTZ)\b/', $name)) {
            return 0;
        }

        // 4. Individual Camera detection
        if (preg_match('/\b(CAMERA|KAMERA|IPCAM|IP\s*CAM|AHDCAM|AHD\s*CAM|SPEED\s*DOME|SPEEDDOME|PTZ)\b/', $name)) {
            return 1;
        }
        // Loewix camera naming fallback e.g. "LOEWIX #LWX-HDW1200CLQ 2MP INDOOR AHD FULLCOLOR"
        if (preg_match('/\b\d+\s*MP\b/', $name) && preg_match('/\b(INDOOR|OUTDOOR|AHD|FULLCOLOR|FULL\s*COLOR|CATEYES|CAT\s*EYES|BULLET|DOME)\b/', $name)) {
            return 1;
        }

        return 0;
    }
}

if (!function_exists('surveiCountPendingQuotations')) {
    function surveiCountPendingQuotations(mysqli $conn): int
    {
        ensureSurveiTeknisiSchema($conn);
        $res = @$conn->query("SELECT COUNT(*) AS cnt FROM `survei_teknisi` WHERE `status_penawaran` = 'pending'");
        if ($res && ($row = $res->fetch_assoc())) {
            return intval($row['cnt']);
        }
        return 0;
    }
}
