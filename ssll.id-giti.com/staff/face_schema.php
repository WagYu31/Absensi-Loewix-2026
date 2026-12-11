<?php
// Helper skema database & client layanan pengenalan wajah (YuNet + SFace pada 127.0.0.1:8091)

if (!function_exists('ensure_face_column')) {
    function ensure_face_column($conn, $table, $column, $definition) {
        $safeTable = $conn->real_escape_string($table);
        $safeCol = $conn->real_escape_string($column);
        $res = @$conn->query("SELECT COUNT(*) AS cnt FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = '$safeTable' AND COLUMN_NAME = '$safeCol'");
        if ($res && $row = $res->fetch_assoc()) {
            if ((int)$row['cnt'] === 0) {
                @$conn->query("ALTER TABLE `$safeTable` ADD COLUMN `$safeCol` $definition");
            }
        }
    }
}

if (!function_exists('ensure_face_schema')) {
    function ensure_face_schema($conn) {
        ensure_face_column($conn, 'karyawan', 'face_verif_mode', "VARCHAR(16) NOT NULL DEFAULT 'off'");
        @$conn->query("
            CREATE TABLE IF NOT EXISTS face_profiles (
                id INT AUTO_INCREMENT PRIMARY KEY,
                nip VARCHAR(50) NOT NULL UNIQUE,
                nik VARCHAR(50) NOT NULL DEFAULT '',
                nama VARCHAR(150) NOT NULL DEFAULT '',
                status VARCHAR(20) NOT NULL DEFAULT 'pending',
                embeddings_json LONGTEXT NOT NULL,
                photo_front VARCHAR(255) NOT NULL DEFAULT '',
                photo_left VARCHAR(255) NOT NULL DEFAULT '',
                photo_right VARCHAR(255) NOT NULL DEFAULT '',
                enrolled_by VARCHAR(32) NOT NULL DEFAULT 'user',
                reject_reason VARCHAR(255) NOT NULL DEFAULT '',
                reviewed_by VARCHAR(100) NOT NULL DEFAULT '',
                reviewed_at DATETIME NULL,
                created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
                updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
                INDEX idx_face_status (status)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
        ");
        ensure_face_column($conn, 'absen_manual', 'face_score', "DECIMAL(5,2) NULL");
        ensure_face_column($conn, 'absen_manual', 'face_cosine', "DECIMAL(6,4) NULL");
        ensure_face_column($conn, 'absen_manual', 'face_status', "VARCHAR(32) NULL");
        ensure_face_column($conn, 'absen_manual', 'liveness_passed', "TINYINT(1) NULL");
    }
}

if (!function_exists('face_service_request')) {
    function face_service_request($path, $payload = null, $timeout = 8) {
        $base = getenv('FACE_SERVICE_URL') ?: 'http://127.0.0.1:8091';
        $url = rtrim($base, '/') . $path;
        $ch = curl_init($url);
        curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
        curl_setopt($ch, CURLOPT_CONNECTTIMEOUT, 3);
        curl_setopt($ch, CURLOPT_TIMEOUT, $timeout);
        if ($payload !== null) {
            $json = json_encode($payload);
            curl_setopt($ch, CURLOPT_POST, true);
            curl_setopt($ch, CURLOPT_POSTFIELDS, $json);
            curl_setopt($ch, CURLOPT_HTTPHEADER, ['Content-Type: application/json']);
        }
        $body = curl_exec($ch);
        $httpCode = (int)curl_getinfo($ch, CURLINFO_HTTP_CODE);
        $err = curl_error($ch);
        curl_close($ch);

        if ($body === false || $httpCode === 0) {
            return ['_transport_error' => true, 'ok' => false, 'message' => 'Layanan pengenalan wajah tidak terjangkau: ' . $err, 'http_code' => 0];
        }
        $decoded = json_decode($body, true);
        if (!is_array($decoded)) {
            return ['_transport_error' => true, 'ok' => false, 'message' => 'Respons layanan wajah tidak valid.', 'http_code' => $httpCode];
        }
        $decoded['http_code'] = $httpCode;
        return $decoded;
    }
}

if (!function_exists('face_cosine_similarity')) {
    function face_cosine_similarity($a, $b) {
        if (!is_array($a) || !is_array($b) || count($a) === 0 || count($a) !== count($b)) {
            return 0.0;
        }
        $dot = 0.0; $na = 0.0; $nb = 0.0;
        $n = count($a);
        for ($i = 0; $i < $n; $i++) {
            $va = (float)$a[$i];
            $vb = (float)$b[$i];
            $dot += $va * $vb;
            $na += $va * $va;
            $nb += $vb * $vb;
        }
        $den = sqrt($na) * sqrt($nb);
        return $den > 0.0 ? ($dot / $den) : 0.0;
    }
}
