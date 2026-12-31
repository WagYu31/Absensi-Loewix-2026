<?php
/**
 * Gateway Pengajuan & Kuota Cuti (Tahun 2027+) untuk Aplikasi Teknisi & Aplikasi Mobile Loewix Sales.
 * Menghubungkan teknisi_id / sales_id ke sistem pusat Absensi Loewix (127.0.0.1:8080/api/v1/integrations/field-leaves).
 */
header('Content-Type: application/json');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, Accept');
header('Cache-Control: no-store, no-cache, must-revalidate, max-age=0');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(200);
    exit;
}

date_default_timezone_set('Asia/Jakarta');

$envPath = __DIR__ . '/../.env';
$envVars = [];
if (is_file($envPath)) {
    foreach (file($envPath, FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES) as $line) {
        $t = trim($line);
        if ($t === '' || $t[0] === '#' || strpos($t, '=') === false) {
            continue;
        }
        [$k, $v] = explode('=', $t, 2);
        $envVars[trim($k)] = trim(trim($v), "\"'");
    }
}

$conn = new mysqli(
    $envVars['DB_HOST'] ?? 'localhost',
    $envVars['DB_USERNAME'] ?? 'teknisi_api_root',
    $envVars['DB_PASSWORD'] ?? '',
    $envVars['DB_DATABASE'] ?? 'teknisi_api_root'
);
if ($conn->connect_error) {
    http_response_code(500);
    echo json_encode(['success' => false, 'message' => 'Koneksi database gagal.']);
    exit;
}
$conn->set_charset('utf8mb4');

$method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
$jsonInput = [];
if ($method === 'POST') {
    $ct = strtolower((string)($_SERVER['CONTENT_TYPE'] ?? ''));
    if (strpos($ct, 'application/json') !== false) {
        $raw = (string)file_get_contents('php://input');
        $decoded = json_decode($raw, true);
        if (is_array($decoded)) {
            $jsonInput = $decoded;
        }
    }
}

$param = function (string $key, string $default = '') use ($jsonInput): string {
    if (isset($jsonInput[$key]) && !is_array($jsonInput[$key])) {
        return trim((string)$jsonInput[$key]);
    }
    if (isset($_POST[$key])) {
        return trim((string)$_POST[$key]);
    }
    if (isset($_GET[$key])) {
        return trim((string)$_GET[$key]);
    }
    return $default;
};

$role = strtolower($param('role'));
$actorId = (int)$param('actor_id', '0');

if (!in_array($role, ['teknisi', 'sales'], true) || $actorId <= 0) {
    http_response_code(400);
    echo json_encode(['success' => false, 'message' => 'Parameter role dan actor_id wajib valid.']);
    $conn->close();
    exit;
}

$nik = '';
$nama = '';
if ($role === 'teknisi') {
    $stmt = $conn->prepare("
        SELECT COALESCE(t.nik, '') AS nik, COALESCE(t.nama, '') AS nama
        FROM teknisi t
        JOIN user_teknisi ut ON ut.teknisi_id = t.id
        WHERE t.id = ?
        LIMIT 1
    ");
    if ($stmt) {
        $stmt->bind_param('i', $actorId);
        $stmt->execute();
        if ($row = $stmt->get_result()->fetch_assoc()) {
            $nik = trim((string)$row['nik']);
            $nama = trim((string)$row['nama']);
        }
        $stmt->close();
    }
} else {
    $stmt = $conn->prepare("
        SELECT COALESCE(s.nik, '') AS nik, COALESCE(s.nama, '') AS nama
        FROM sales s
        JOIN user_sales us ON us.sales_id = s.id AND us.deleted_at IS NULL
        WHERE s.id = ? AND s.deleted_at IS NULL
        LIMIT 1
    ");
    if ($stmt) {
        $stmt->bind_param('i', $actorId);
        $stmt->execute();
        if ($row = $stmt->get_result()->fetch_assoc()) {
            $nik = trim((string)$row['nik']);
            $nama = trim((string)$row['nama']);
        }
        $stmt->close();
    }
}
$conn->close();

if ($nik === '' && $nama === '') {
    http_response_code(404);
    echo json_encode(['success' => false, 'message' => 'Akun pengguna tidak ditemukan atau tidak aktif.']);
    exit;
}

$secret = '';
$secretFile = dirname(__DIR__) . '/storage/app/.absensi_field_sync_secret';
if (@is_file($secretFile) && @is_readable($secretFile)) {
    $secret = trim((string)@file_get_contents($secretFile));
}

$headers = ['Accept: application/json'];
if ($secret !== '') {
    $headers[] = 'X-Integration-Secret: ' . $secret;
}

if ($method === 'GET') {
    $tahun = (int)$param('tahun', date('Y'));
    if ($tahun < 2020 || $tahun > 2100) {
        $tahun = (int)date('Y');
    }
    $qs = http_build_query([
        'nik'   => $nik,
        'nama'  => $nama,
        'tahun' => $tahun,
    ]);
    $ch = curl_init('http://127.0.0.1:8080/api/v1/integrations/field-leaves?' . $qs);
    curl_setopt_array($ch, [
        CURLOPT_RETURNTRANSFER    => true,
        CURLOPT_HTTPHEADER        => $headers,
        CURLOPT_CONNECTTIMEOUT_MS => 1500,
        CURLOPT_TIMEOUT_MS        => 6000,
    ]);
    $rawResp = curl_exec($ch);
    $httpCode = (int)curl_getinfo($ch, CURLINFO_HTTP_CODE);
    curl_close($ch);

    if (!is_string($rawResp) || $rawResp === '') {
        http_response_code(502);
        echo json_encode(['success' => false, 'message' => 'Layanan pusat cuti HRD sedang tidak merespons.']);
        exit;
    }
    http_response_code($httpCode > 0 ? $httpCode : 200);
    echo $rawResp;
    exit;
}

if ($method === 'POST') {
    $buktiBase64 = $param('bukti_base64');
    $buktiExt = $param('bukti_ext');

    if ($buktiBase64 === '' && isset($_FILES['bukti']) && ($_FILES['bukti']['error'] ?? UPLOAD_ERR_NO_FILE) === UPLOAD_ERR_OK) {
        $tmpName = (string)($_FILES['bukti']['tmp_name'] ?? '');
        $origName = (string)($_FILES['bukti']['name'] ?? '');
        if ($tmpName !== '' && is_uploaded_file($tmpName)) {
            $bytes = @file_get_contents($tmpName);
            if (is_string($bytes) && $bytes !== '') {
                $buktiBase64 = base64_encode($bytes);
                $ext = strtolower((string)pathinfo($origName, PATHINFO_EXTENSION));
                if ($ext !== '') {
                    $buktiExt = '.' . $ext;
                }
            }
        }
    }

    $payload = [
        'source'       => $role,
        'nik'          => $nik,
        'nama'         => $nama,
        'tgl_mulai'    => $param('tgl_mulai'),
        'tgl_selesai'  => $param('tgl_selesai'),
        'jenis'        => $param('jenis'),
        'keterangan'   => $param('keterangan'),
        'bukti_base64' => $buktiBase64,
        'bukti_ext'    => $buktiExt,
    ];

    $headers[] = 'Content-Type: application/json';
    $ch = curl_init('http://127.0.0.1:8080/api/v1/integrations/field-leaves');
    curl_setopt_array($ch, [
        CURLOPT_POST              => true,
        CURLOPT_RETURNTRANSFER    => true,
        CURLOPT_HTTPHEADER        => $headers,
        CURLOPT_POSTFIELDS        => json_encode($payload),
        CURLOPT_CONNECTTIMEOUT_MS => 1500,
        CURLOPT_TIMEOUT_MS        => 8000,
    ]);
    $rawResp = curl_exec($ch);
    $httpCode = (int)curl_getinfo($ch, CURLINFO_HTTP_CODE);
    curl_close($ch);

    if (!is_string($rawResp) || $rawResp === '') {
        http_response_code(502);
        echo json_encode(['success' => false, 'message' => 'Gagal menghubungi server pusat cuti HRD.']);
        exit;
    }
    http_response_code($httpCode > 0 ? $httpCode : 200);
    echo $rawResp;
    exit;
}

http_response_code(405);
echo json_encode(['success' => false, 'message' => 'Metode HTTP tidak didukung.']);
