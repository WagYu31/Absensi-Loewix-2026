<?php
ob_start();
header('Content-Type: application/json; charset=utf-8');
date_default_timezone_set('Asia/Jakarta');
session_start();

function face_json($success, $message, $extra = []) {
    ob_clean();
    echo json_encode(array_merge(['success' => $success, 'message' => $message], $extra));
    exit();
}

if (!isset($_SESSION['nip']) || !in_array($_SESSION['role'] ?? '', ['admin', 'superadmin'])) {
    face_json(false, 'Akses ditolak. Hanya Admin yang diizinkan.');
}

include '../conn.php';
require_once __DIR__ . '/face_schema.php';
ensure_face_schema($conn);

$action = trim($_POST['action'] ?? '');
$adminName = $_SESSION['nama'] ?? $_SESSION['nip'] ?? 'Admin';

if ($action === 'set_mode') {
    $nip = trim($_POST['nip'] ?? '');
    $mode = strtolower(trim($_POST['mode'] ?? 'off'));
    if ($nip === '' || !in_array($mode, ['off', 'trial', 'strict'], true)) {
        face_json(false, 'Parameter NIP atau mode tidak valid.');
    }
    $st = $conn->prepare("UPDATE karyawan SET face_verif_mode = ? WHERE nip = ?");
    $st->bind_param("ss", $mode, $nip);
    if (!$st->execute()) {
        face_json(false, 'Gagal memperbarui mode verifikasi wajah: ' . $st->error);
    }
    $st->close();
    $labels = ['off' => 'OFF (Normal)', 'trial' => 'Uji Coba (Catat Skor)', 'strict' => 'Wajib (Strict)'];
    face_json(true, 'Mode diubah ke ' . $labels[$mode], ['mode' => $mode]);
}

if ($action === 'bulk_mode') {
    $mode = strtolower(trim($_POST['mode'] ?? ''));
    if (!in_array($mode, ['off', 'trial', 'strict'], true)) {
        face_json(false, 'Mode massal tidak valid.');
    }
    $st = $conn->prepare("UPDATE karyawan SET face_verif_mode = ? WHERE status_karyawan = 'aktif' AND deleted_at IS NULL");
    $st->bind_param("s", $mode);
    if (!$st->execute()) {
        face_json(false, 'Gagal memperbarui mode massal: ' . $st->error);
    }
    $affected = $st->affected_rows;
    $st->close();
    face_json(true, "Berhasil menerapkan mode '$mode' untuk karyawan aktif ($affected diperbarui).");
}

if ($action === 'approve') {
    $nip = trim($_POST['nip'] ?? '');
    if ($nip === '') face_json(false, 'NIP wajib diisi.');
    $st = $conn->prepare("UPDATE face_profiles SET status = 'approved', reject_reason = '', reviewed_by = ?, reviewed_at = NOW() WHERE nip = ?");
    $st->bind_param("ss", $adminName, $nip);
    if (!$st->execute() || $st->affected_rows === 0) {
        face_json(false, 'Profil wajah tidak ditemukan atau sudah disetujui.');
    }
    $st->close();
    face_json(true, 'Wajah karyawan berhasil di-Approve dan sekarang aktif & terkunci.');
}

if ($action === 'reject') {
    $nip = trim($_POST['nip'] ?? '');
    $reason = trim($_POST['reason'] ?? 'Foto kurang jelas / tidak sesuai');
    if ($nip === '') face_json(false, 'NIP wajib diisi.');
    $st = $conn->prepare("UPDATE face_profiles SET status = 'rejected', reject_reason = ?, reviewed_by = ?, reviewed_at = NOW() WHERE nip = ?");
    $st->bind_param("sss", $reason, $adminName, $nip);
    if (!$st->execute()) {
        face_json(false, 'Gagal menolak profil wajah.');
    }
    $st->close();
    face_json(true, 'Pendaftaran wajah ditolak. Karyawan dapat mendaftar ulang dari HP.');
}

if ($action === 'reset') {
    $nip = trim($_POST['nip'] ?? '');
    if ($nip === '') face_json(false, 'NIP wajib diisi.');
    $st = $conn->prepare("DELETE FROM face_profiles WHERE nip = ?");
    $st->bind_param("s", $nip);
    if (!$st->execute()) {
        face_json(false, 'Gagal mereset wajah karyawan.');
    }
    $st->close();
    face_json(true, 'Data wajah karyawan berhasil di-reset. Karyawan dapat mendaftar ulang.');
}

if ($action === 'admin_enroll') {
    $nip = trim($_POST['nip'] ?? '');
    if ($nip === '') face_json(false, 'NIP karyawan wajib dipilih.');

    $stKar = $conn->prepare("SELECT nip, nik, nama FROM karyawan WHERE nip = ? AND deleted_at IS NULL LIMIT 1");
    $stKar->bind_param("s", $nip);
    $stKar->execute();
    $resKar = $stKar->get_result();
    $kar = $resKar ? $resKar->fetch_assoc() : null;
    $stKar->close();
    if (!$kar) face_json(false, 'Data karyawan tidak ditemukan.');

    $imgBytes = null;
    $ext = '.jpg';
    if (!empty($_FILES['photo']['tmp_name']) && is_uploaded_file($_FILES['photo']['tmp_name'])) {
        $imgBytes = file_get_contents($_FILES['photo']['tmp_name']);
        $mime = mime_content_type($_FILES['photo']['tmp_name']);
        if ($mime === 'image/png') $ext = '.png';
        elseif ($mime !== 'image/jpeg') face_json(false, 'Format foto harus JPG atau PNG.');
    } elseif (!empty($_POST['photo_base64'])) {
        $b64 = trim($_POST['photo_base64']);
        if (strpos($b64, ',') !== false) $b64 = explode(',', $b64, 2)[1];
        $imgBytes = base64_decode(str_replace(' ', '+', $b64));
    }

    if (empty($imgBytes)) {
        face_json(false, 'Foto wajah wajib diunggah atau diambil dari kamera.');
    }

    // Ekstrak embedding via face-service lokal
    $embResp = face_service_request('/embed', ['image_base64' => base64_encode($imgBytes)], 10);
    if (!empty($embResp['_transport_error'])) {
        face_json(false, 'Face engine server (127.0.0.1:8091) belum aktif. Jalankan instalasi face-service terlebih dahulu.');
    }
    if (empty($embResp['ok']) || empty($embResp['embedding'])) {
        face_json(false, $embResp['message'] ?? 'Wajah tidak terdeteksi jelas pada foto.');
    }

    $newVec = $embResp['embedding'];

    // Cek anti-duplikat terhadap karyawan lain
    $stOther = $conn->prepare("SELECT nip, nama, embeddings_json FROM face_profiles WHERE nip <> ? AND status IN ('approved', 'pending')");
    $stOther->bind_param("s", $nip);
    $stOther->execute();
    $resOther = $stOther->get_result();
    while ($resOther && $o = $resOther->fetch_assoc()) {
        $oVecs = json_decode($o['embeddings_json'], true);
        if (is_array($oVecs)) {
            foreach ($oVecs as $ov) {
                if (face_cosine_similarity($newVec, $ov) >= 0.48) {
                    $stOther->close();
                    face_json(false, 'Wajah ini terdeteksi sudah terdaftar pada akun ' . $o['nama'] . ' (' . $o['nip'] . ').');
                }
            }
        }
    }
    $stOther->close();

    $uploadDir = __DIR__ . '/../uploads/face_profiles/';
    if (!is_dir($uploadDir)) {
        @mkdir($uploadDir, 0775, true);
    }
    $safeNip = preg_replace('/[^a-zA-Z0-9_-]/', '_', $nip);
    $filename = 'face_' . $safeNip . '_admin_' . date('Ymd_His') . $ext;
    if (@file_put_contents($uploadDir . $filename, $imgBytes) === false) {
        face_json(false, 'Gagal menyimpan file foto ke folder uploads/face_profiles/.');
    }
    @chmod($uploadDir . $filename, 0644);

    $embJson = json_encode([$newVec]);
    $stUp = $conn->prepare("
        INSERT INTO face_profiles (nip, nik, nama, status, embeddings_json, photo_front, photo_left, photo_right, enrolled_by, reject_reason, reviewed_by, reviewed_at)
        VALUES (?, ?, ?, 'approved', ?, ?, '', '', 'admin', '', ?, NOW())
        ON DUPLICATE KEY UPDATE
            nik = VALUES(nik),
            nama = VALUES(nama),
            status = 'approved',
            embeddings_json = VALUES(embeddings_json),
            photo_front = VALUES(photo_front),
            photo_left = '',
            photo_right = '',
            enrolled_by = 'admin',
            reject_reason = '',
            reviewed_by = VALUES(reviewed_by),
            reviewed_at = NOW(),
            updated_at = CURRENT_TIMESTAMP
    ");
    $stUp->bind_param("ssssss", $kar['nip'], $kar['nik'], $kar['nama'], $embJson, $filename, $adminName);
    if (!$stUp->execute()) {
        face_json(false, 'Gagal menyimpan profil wajah ke database: ' . $stUp->error);
    }
    $stUp->close();

    face_json(true, "Wajah {$kar['nama']} berhasil didaftarkan oleh Admin dan langsung aktif (Approved)!");
}

face_json(false, 'Aksi tidak dikenali.');
