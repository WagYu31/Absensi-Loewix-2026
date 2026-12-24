<?php
session_start();

// Only allow admin/superadmin
if (!isset($_SESSION['nip']) || !in_array($_SESSION['role'], ['admin', 'superadmin'])) {
    echo json_encode(['status' => 'error', 'message' => 'Akses tidak diizinkan.']);
    exit();
}

include '../conn.php';

header('Content-Type: application/json; charset=utf-8');

$action = $_POST['action'] ?? '';
$cuti_id = isset($_POST['cuti_id']) ? (int)$_POST['cuti_id'] : 0;

if (empty($action) || $cuti_id <= 0) {
    echo json_encode(['status' => 'error', 'message' => 'Parameter tidak lengkap.']);
    exit();
}

switch ($action) {

    case 'terima':
        $jenis_cuti = $_POST['jenis_cuti'] ?? '';
        $allowed_jenis = ['hak', 'khusus', 'dipotong'];
        if (!in_array(strtolower($jenis_cuti), $allowed_jenis)) {
            echo json_encode(['status' => 'error', 'message' => 'Jenis cuti tidak valid.']);
            exit();
        }

        // Determine potong_gaji based on jenis cuti
        $potong_gaji = (strtolower($jenis_cuti) === 'dipotong') ? '1' : '0';

        $stmt = $conn->prepare("UPDATE cuti SET verif = 'Disetujui', jenis = ?, potong_gaji = ? WHERE id = ? AND deleted_at IS NULL");
        $stmt->bind_param("ssi", $jenis_cuti, $potong_gaji, $cuti_id);

        if ($stmt->execute()) {
            if ($stmt->affected_rows > 0) {
                echo json_encode(['status' => 'success', 'message' => 'Pengajuan cuti berhasil disetujui.']);
            } else {
                echo json_encode(['status' => 'error', 'message' => 'Data cuti tidak ditemukan atau sudah dihapus.']);
            }
        } else {
            echo json_encode(['status' => 'error', 'message' => 'Gagal menyetujui cuti: ' . $stmt->error]);
        }
        $stmt->close();
        break;

    case 'tolak':
        $reason = $_POST['reason'] ?? '';
        $reason = trim($reason);

        $stmt = $conn->prepare("UPDATE cuti SET verif = 'Ditolak', reason = ? WHERE id = ? AND deleted_at IS NULL");
        $stmt->bind_param("si", $reason, $cuti_id);

        if ($stmt->execute()) {
            if ($stmt->affected_rows > 0) {
                echo json_encode(['status' => 'success', 'message' => 'Pengajuan cuti berhasil ditolak.']);
            } else {
                echo json_encode(['status' => 'error', 'message' => 'Data cuti tidak ditemukan atau sudah dihapus.']);
            }
        } else {
            echo json_encode(['status' => 'error', 'message' => 'Gagal menolak cuti: ' . $stmt->error]);
        }
        $stmt->close();
        break;

    case 'delete':
        // Soft delete
        $stmt = $conn->prepare("UPDATE cuti SET deleted_at = NOW() WHERE id = ? AND deleted_at IS NULL");
        $stmt->bind_param("i", $cuti_id);

        if ($stmt->execute()) {
            if ($stmt->affected_rows > 0) {
                echo json_encode(['status' => 'success', 'message' => 'Data pengajuan cuti berhasil dihapus.']);
            } else {
                echo json_encode(['status' => 'error', 'message' => 'Data cuti tidak ditemukan atau sudah dihapus sebelumnya.']);
            }
        } else {
            echo json_encode(['status' => 'error', 'message' => 'Gagal menghapus cuti: ' . $stmt->error]);
        }
        $stmt->close();
        break;

    default:
        echo json_encode(['status' => 'error', 'message' => 'Aksi tidak dikenali: ' . htmlspecialchars($action)]);
        break;
}

$conn->close();
?>
