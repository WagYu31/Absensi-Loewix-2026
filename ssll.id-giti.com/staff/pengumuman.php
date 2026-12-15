<?php
session_start();

if (!isset($_SESSION['nip']) || !in_array($_SESSION['role'], ['admin', 'superadmin'])) {
    header('Location: ../index.php');
    exit();
}

include '../conn.php';
include '../get-kar-login-data.php';

$target_dir = "../uploads/pengumuman/";
if (!is_dir($target_dir)) {
    mkdir($target_dir, 0755, true);
}

if (empty($_SESSION['pengumuman_csrf'])) {
    $_SESSION['pengumuman_csrf'] = bin2hex(random_bytes(32));
}
$csrf_token = $_SESSION['pengumuman_csrf'];

$error_msg = '';
$success_msg = '';

// Handling Form Submission (Insert / Update / Delete)
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $posted_csrf = $_POST['csrf_token'] ?? '';
    if (!hash_equals($csrf_token, $posted_csrf)) {
        $error_msg = "Sesi formulir tidak valid atau kedaluwarsa. Muat ulang halaman lalu coba lagi.";
    } else {
        $action = $_POST['action'] ?? '';

        if ($action === 'create' || $action === 'edit') {
            $id = isset($_POST['id']) ? (int)$_POST['id'] : 0;
            $judul = trim($_POST['judul'] ?? '');
            $isi = trim($_POST['isi'] ?? '');
            $jenis = trim($_POST['jenis'] ?? 'Info');
            if (!in_array($jenis, ['Info', 'Penting', 'Acara'], true)) {
                $jenis = 'Info';
            }
            $remove_gambar = ($_POST['remove_gambar'] ?? '0') === '1';
            $nip_creator = $_SESSION['nip'];

            if ($judul === '' || $isi === '') {
                $error_msg = "Judul dan isi pengumuman tidak boleh kosong.";
            } else {
                $gambar_filename = null;
                if (isset($_FILES['gambar']) && $_FILES['gambar']['error'] !== UPLOAD_ERR_NO_FILE) {
                    if ($_FILES['gambar']['error'] === UPLOAD_ERR_OK) {
                        $file_tmp = $_FILES['gambar']['tmp_name'];
                        $file_name = $_FILES['gambar']['name'];
                        $file_size = (int)$_FILES['gambar']['size'];
                        $file_ext = strtolower(pathinfo($file_name, PATHINFO_EXTENSION));
                        $allowed_exts = ['jpg', 'jpeg', 'png', 'gif', 'webp'];

                        if (!in_array($file_ext, $allowed_exts, true)) {
                            $error_msg = "Format gambar tidak didukung (gunakan JPG, PNG, WEBP, atau GIF).";
                        } elseif ($file_size > 5 * 1024 * 1024) {
                            $error_msg = "Ukuran gambar maksimal 5 MB.";
                        } else {
                            $gambar_filename = 'announcement_' . time() . '_' . random_int(1000, 9999) . '.' . $file_ext;
                            if (!move_uploaded_file($file_tmp, $target_dir . $gambar_filename)) {
                                $gambar_filename = null;
                                $error_msg = "Gagal mengunggah gambar ke folder server.";
                            }
                        }
                    } else {
                        $error_msg = "Terjadi kendala saat mengunggah gambar. Coba pilih file lain.";
                    }
                }

                if ($error_msg === '') {
                    if ($action === 'create') {
                        $stmt = $conn->prepare("INSERT INTO pengumuman (nip, jenis, judul, isi, gambar, created_at) VALUES (?, ?, ?, ?, ?, NOW())");
                        $stmt->bind_param("sssss", $nip_creator, $jenis, $judul, $isi, $gambar_filename);
                        if ($stmt->execute()) {
                            $success_msg = "Pengumuman baru berhasil dipublikasikan!";
                        } else {
                            $error_msg = "Gagal menyimpan pengumuman ke database: " . $conn->error;
                        }
                        $stmt->close();
                    } else {
                        $remove_existing_file = function (int $annId) use ($conn, $target_dir): void {
                            $stmt_old = $conn->prepare("SELECT gambar FROM pengumuman WHERE id = ?");
                            $stmt_old->bind_param("i", $annId);
                            $stmt_old->execute();
                            $res_old = $stmt_old->get_result();
                            if ($row_old = $res_old->fetch_assoc()) {
                                if (!empty($row_old['gambar']) && file_exists($target_dir . $row_old['gambar'])) {
                                    @unlink($target_dir . $row_old['gambar']);
                                }
                            }
                            $stmt_old->close();
                        };

                        if ($gambar_filename !== null) {
                            $remove_existing_file($id);
                            $stmt = $conn->prepare("UPDATE pengumuman SET jenis = ?, judul = ?, isi = ?, gambar = ?, updated_at = NOW() WHERE id = ?");
                            $stmt->bind_param("ssssi", $jenis, $judul, $isi, $gambar_filename, $id);
                        } elseif ($remove_gambar) {
                            $remove_existing_file($id);
                            $stmt = $conn->prepare("UPDATE pengumuman SET jenis = ?, judul = ?, isi = ?, gambar = NULL, updated_at = NOW() WHERE id = ?");
                            $stmt->bind_param("sssi", $jenis, $judul, $isi, $id);
                        } else {
                            $stmt = $conn->prepare("UPDATE pengumuman SET jenis = ?, judul = ?, isi = ?, updated_at = NOW() WHERE id = ?");
                            $stmt->bind_param("sssi", $jenis, $judul, $isi, $id);
                        }

                        if ($stmt->execute()) {
                            $success_msg = "Pengumuman berhasil diperbarui!";
                        } else {
                            $error_msg = "Gagal memperbarui pengumuman: " . $conn->error;
                        }
                        $stmt->close();
                    }
                }
            }
        } elseif ($action === 'delete') {
            $id = isset($_POST['id']) ? (int)$_POST['id'] : 0;
            if ($id > 0) {
                $stmt = $conn->prepare("UPDATE pengumuman SET deleted_at = NOW() WHERE id = ?");
                $stmt->bind_param("i", $id);
                if ($stmt->execute()) {
                    $success_msg = "Pengumuman berhasil dihapus.";
                } else {
                    $error_msg = "Gagal menghapus pengumuman.";
                }
                $stmt->close();
            }
        }
    }
}

// --- CATEGORY STATS ---
$stats = ['all' => 0, 'Info' => 0, 'Penting' => 0, 'Acara' => 0];
$res_stats = $conn->query("SELECT jenis, COUNT(id) AS cnt FROM pengumuman WHERE deleted_at IS NULL GROUP BY jenis");
if ($res_stats) {
    while ($st = $res_stats->fetch_assoc()) {
        $cnt = (int)$st['cnt'];
        $stats['all'] += $cnt;
        $k = strtolower(trim($st['jenis'] ?? 'info'));
        if ($k === 'penting') {
            $stats['Penting'] += $cnt;
        } elseif ($k === 'acara') {
            $stats['Acara'] += $cnt;
        } else {
            $stats['Info'] += $cnt;
        }
    }
}

// --- FILTER & PAGINATION SETTINGS ---
$limit_per_page = 10;
$page = max(1, isset($_GET['page']) ? (int)$_GET['page'] : 1);
$offset = ($page - 1) * $limit_per_page;

$search = trim($_GET['search'] ?? '');
$kategori_filter = trim($_GET['kategori'] ?? 'all');
if (!in_array($kategori_filter, ['all', 'Info', 'Penting', 'Acara'], true)) {
    $kategori_filter = 'all';
}

$where_clause = "deleted_at IS NULL";
$bind_types = "";
$bind_params = [];

if ($kategori_filter !== 'all') {
    if ($kategori_filter === 'Info') {
        $where_clause .= " AND (LOWER(jenis) NOT IN ('penting', 'acara') OR jenis IS NULL)";
    } else {
        $where_clause .= " AND LOWER(jenis) = ?";
        $bind_types .= "s";
        $bind_params[] = strtolower($kategori_filter);
    }
}

if ($search !== '') {
    $where_clause .= " AND (judul LIKE ? OR isi LIKE ? OR jenis LIKE ?)";
    $like_search = "%$search%";
    $bind_types .= "sss";
    $bind_params[] = $like_search;
    $bind_params[] = $like_search;
    $bind_params[] = $like_search;
}

$sql_count = "SELECT COUNT(id) as total FROM pengumuman WHERE $where_clause";
$stmt_count = $conn->prepare($sql_count);
if ($bind_types !== '') {
    $stmt_count->bind_param($bind_types, ...$bind_params);
}
$stmt_count->execute();
$total_row = $stmt_count->get_result()->fetch_assoc();
$total_announcements = (int)($total_row['total'] ?? 0);
$total_pages = max(1, (int)ceil($total_announcements / $limit_per_page));
$stmt_count->close();

$sql_fetch = "SELECT id, judul, isi, jenis, created_at, gambar FROM pengumuman WHERE $where_clause ORDER BY created_at DESC LIMIT ? OFFSET ?";
$stmt_fetch = $conn->prepare($sql_fetch);
$fetch_types = $bind_types . "ii";
$fetch_params = array_merge($bind_params, [$limit_per_page, $offset]);
$stmt_fetch->bind_param($fetch_types, ...$fetch_params);
$stmt_fetch->execute();
$announcements = $stmt_fetch->get_result()->fetch_all(MYSQLI_ASSOC);
$stmt_fetch->close();

$current_page_basename = basename($_SERVER['PHP_SELF']);

function buildFilterUrl(string $base, array $overrides = []): string
{
    $params = [
        'kategori' => $_GET['kategori'] ?? 'all',
        'search' => $_GET['search'] ?? '',
        'page' => $_GET['page'] ?? 1,
    ];
    foreach ($overrides as $k => $v) {
        $params[$k] = $v;
    }
    if (($params['kategori'] ?? 'all') === 'all') {
        unset($params['kategori']);
    }
    if (trim((string)($params['search'] ?? '')) === '') {
        unset($params['search']);
    }
    if ((int)($params['page'] ?? 1) <= 1) {
        unset($params['page']);
    }
    $qs = http_build_query($params);
    return $base . ($qs !== '' ? '?' . $qs : '');
}
?>
<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Kelola Pengumuman - Gravitti Tech</title>
    <link href="https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:ital,wght@0,400..800;1,400..700&display=swap" rel="stylesheet">
    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.0/dist/css/bootstrap.min.css" rel="stylesheet">
    <script src="https://kit.fontawesome.com/a97d5963a4.js" crossorigin="anonymous"></script>
    <link rel="stylesheet" href="../assets/css/main-styles.css">
    <link rel="stylesheet" href="../assets/css/sidebar.css">
    <script src="https://cdn.jsdelivr.net/npm/sweetalert2@11"></script>

    <style>
        :root {
            --header-gradient: linear-gradient(135deg, #0f172a 0%, #1e1b4b 55%, #0369a1 100%);
            --card-radius-lg: 22px;
            --surface-border: rgba(226, 232, 240, 0.95);
            --ink-primary: #0f172a;
            --ink-muted: #64748b;
            --accent-blue: #2563eb;
            --accent-blue-soft: #eff6ff;
        }

        body {
            font-family: 'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, sans-serif !important;
            background: #f1f5f9 !important;
            color: var(--ink-primary);
        }

        .main-content-wrapper {
            background: #f1f5f9;
            background-image:
                radial-gradient(at 0% 0%, rgba(59, 130, 246, 0.08) 0px, transparent 50%),
                radial-gradient(at 100% 100%, rgba(99, 102, 241, 0.08) 0px, transparent 50%);
            min-height: 100vh;
        }

        .page-specific-header {
            background: var(--header-gradient) !important;
            color: #ffffff;
            padding: 2.1rem 0 4.4rem 0 !important;
            margin-bottom: -48px !important;
            box-shadow: 0 15px 35px rgba(15, 23, 42, 0.22) !important;
            border-bottom: 1px solid rgba(255, 255, 255, 0.08);
        }

        .btn-hero-create {
            background: #ffffff;
            color: #0f172a;
            border: 1px solid rgba(255, 255, 255, 0.85);
            border-radius: 12px;
            font-weight: 700;
            font-size: 0.875rem;
            padding: 0.625rem 1.15rem;
            display: inline-flex;
            align-items: center;
            gap: 0.5rem;
            box-shadow: 0 8px 20px rgba(15, 23, 42, 0.2);
            transition: transform 0.16s ease, box-shadow 0.16s ease, background 0.16s ease;
        }

        .btn-hero-create:hover {
            background: #f8fafc;
            color: #1d4ed8;
            transform: translateY(-1px);
            box-shadow: 0 12px 24px rgba(15, 23, 42, 0.28);
        }

        /* Stat Widgets matching denda.php */
        .stat-widget-grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(210px, 1fr));
            gap: 1rem;
            margin-bottom: 1.35rem;
        }

        .stat-widget-card {
            background: rgba(255, 255, 255, 0.96);
            backdrop-filter: blur(16px);
            border: 1px solid var(--surface-border);
            border-radius: 18px;
            padding: 1.1rem 1.3rem;
            display: flex;
            align-items: center;
            justify-content: space-between;
            box-shadow: 0 8px 24px rgba(15, 23, 42, 0.04);
            transition: transform 0.18s ease, box-shadow 0.18s ease;
        }

        .stat-widget-card:hover {
            transform: translateY(-2px);
            box-shadow: 0 12px 28px rgba(15, 23, 42, 0.07);
        }

        .widget-val {
            font-weight: 800;
            font-size: 1.55rem;
            color: var(--ink-primary);
            line-height: 1.1;
            margin-bottom: 3px;
        }

        .widget-lbl {
            font-size: 0.74rem;
            font-weight: 700;
            color: var(--ink-muted);
            text-transform: uppercase;
            letter-spacing: 0.55px;
        }

        .widget-icon-box {
            width: 44px;
            height: 44px;
            border-radius: 12px;
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 1.15rem;
            color: #ffffff;
            flex-shrink: 0;
        }

        .widget-icon-box.slate { background: linear-gradient(135deg, #334155 0%, #0f172a 100%); }
        .widget-icon-box.rose { background: linear-gradient(135deg, #f43f5e 0%, #be123c 100%); }
        .widget-icon-box.amber { background: linear-gradient(135deg, #f59e0b 0%, #b45309 100%); }
        .widget-icon-box.blue { background: linear-gradient(135deg, #3b82f6 0%, #1d4ed8 100%); }

        /* Main Table Card */
        .card-main {
            background: rgba(255, 255, 255, 0.98);
            border-radius: var(--card-radius-lg);
            border: 1px solid var(--surface-border);
            box-shadow: 0 10px 30px rgba(15, 23, 42, 0.05);
            overflow: hidden;
            margin-bottom: 2rem;
        }

        .toolbar-header {
            padding: 1.15rem 1.35rem;
            background: #ffffff;
            border-bottom: 1px solid #e2e8f0;
            display: flex;
            flex-wrap: wrap;
            justify-content: space-between;
            align-items: center;
            gap: 0.9rem;
        }

        .filter-pills {
            display: inline-flex;
            flex-wrap: wrap;
            gap: 0.4rem;
            background: #f1f5f9;
            padding: 0.28rem;
            border-radius: 12px;
        }

        .filter-pill {
            text-decoration: none;
            font-size: 0.8rem;
            font-weight: 700;
            color: #475569;
            padding: 0.4rem 0.8rem;
            border-radius: 9px;
            transition: all 0.15s ease;
        }

        .filter-pill:hover {
            color: #0f172a;
            background: rgba(255, 255, 255, 0.65);
        }

        .filter-pill.active {
            background: #ffffff;
            color: #0f172a;
            box-shadow: 0 2px 8px rgba(15, 23, 42, 0.08);
        }

        .search-box {
            display: flex;
            align-items: center;
            gap: 0.45rem;
        }

        .search-input-wrap {
            position: relative;
            display: flex;
            align-items: center;
        }

        .search-input-wrap i {
            position: absolute;
            left: 12px;
            color: #94a3b8;
            font-size: 0.85rem;
            pointer-events: none;
        }

        .search-input-wrap input {
            padding: 0.46rem 0.85rem 0.46rem 2.15rem;
            border-radius: 10px;
            border: 1px solid #cbd5e1;
            background: #f8fafc;
            font-size: 0.85rem;
            min-width: 220px;
            transition: border-color 0.15s ease, background 0.15s ease, box-shadow 0.15s ease;
        }

        .search-input-wrap input:focus {
            outline: none;
            background: #ffffff;
            border-color: var(--accent-blue);
            box-shadow: 0 0 0 3px rgba(37, 99, 235, 0.14);
        }

        /* Responsive Table with @container */
        .ann-table-wrapper {
            overflow: auto;
            max-inline-size: 100%;
            container-type: inline-size;
        }

        .ann-table-wrapper:focus-visible {
            outline: 2px solid var(--accent-blue);
            outline-offset: -2px;
        }

        .ann-table {
            width: 100%;
            border-collapse: separate;
            border-spacing: 0;
            font-size: 0.875rem;
        }

        .ann-table thead {
            position: sticky;
            inset-block-start: 0;
            z-index: 2;
            background: #f8fafc;
        }

        .ann-table thead th {
            padding: 0.9rem 1rem;
            font-size: 0.73rem;
            font-weight: 800;
            text-transform: uppercase;
            letter-spacing: 0.5px;
            color: #475569;
            border-bottom: 1px solid #e2e8f0;
            white-space: nowrap;
        }

        .ann-table tbody td {
            padding: 0.95rem 1rem;
            vertical-align: middle;
            border-bottom: 1px solid #f1f5f9;
        }

        .ann-table tbody tr:hover td {
            background: #f8fafc;
        }

        .ann-thumb-btn {
            padding: 0;
            border: 1px solid #e2e8f0;
            border-radius: 10px;
            overflow: hidden;
            width: 56px;
            height: 44px;
            background: #f8fafc;
            display: inline-flex;
            align-items: center;
            justify-content: center;
            cursor: zoom-in;
            transition: transform 0.15s ease, border-color 0.15s ease;
        }

        .ann-thumb-btn:hover {
            transform: scale(1.04);
            border-color: var(--accent-blue);
        }

        .ann-thumb-btn img {
            width: 100%;
            height: 100%;
            object-fit: cover;
        }

        .ann-thumb-empty {
            width: 56px;
            height: 44px;
            border-radius: 10px;
            border: 1px dashed #cbd5e1;
            background: #f8fafc;
            color: #94a3b8;
            display: inline-flex;
            align-items: center;
            justify-content: center;
            font-size: 1rem;
        }

        .ann-title-cell {
            font-weight: 700;
            color: #0f172a;
            line-height: 1.35;
            max-width: 260px;
        }

        .ann-excerpt {
            color: #64748b;
            font-size: 0.83rem;
            line-height: 1.45;
            display: -webkit-box;
            -webkit-line-clamp: 2;
            -webkit-box-orient: vertical;
            overflow: hidden;
            max-width: 340px;
        }

        .cat-badge {
            display: inline-flex;
            align-items: center;
            gap: 0.35rem;
            font-size: 0.75rem;
            font-weight: 700;
            padding: 0.3rem 0.68rem;
            border-radius: 999px;
            white-space: nowrap;
        }

        .cat-badge .dot {
            width: 6px;
            height: 6px;
            border-radius: 50%;
            background: currentColor;
        }

        .cat-badge.penting { background: #fef2f2; color: #b91c1c; border: 1px solid #fecaca; }
        .cat-badge.acara { background: #fffbeb; color: #b45309; border: 1px solid #fde68a; }
        .cat-badge.info { background: #eff6ff; color: #1d4ed8; border: 1px solid #bfdbfe; }

        .row-actions {
            display: inline-flex;
            align-items: center;
            gap: 0.38rem;
        }

        .btn-row-icon {
            width: 34px;
            height: 34px;
            border-radius: 9px;
            display: inline-flex;
            align-items: center;
            justify-content: center;
            border: 1px solid #e2e8f0;
            background: #ffffff;
            color: #475569;
            font-size: 0.82rem;
            transition: all 0.15s ease;
        }

        .btn-row-icon:hover { background: #f8fafc; color: #0f172a; border-color: #cbd5e1; }
        .btn-row-icon.edit:hover { background: #eff6ff; color: #1d4ed8; border-color: #93c5fd; }
        .btn-row-icon.delete:hover { background: #fef2f2; color: #dc2626; border-color: #fca5a5; }

        @container (width < 760px) {
            .ann-table, .ann-table thead, .ann-table tbody, .ann-table tr, .ann-table th, .ann-table td {
                display: block;
            }
            .ann-table thead {
                display: none;
            }
            .ann-table tbody tr {
                margin: 0.85rem;
                padding: 0.85rem 1rem;
                border: 1px solid #e2e8f0;
                border-radius: 14px;
                background: #ffffff;
            }
            .ann-table tbody td {
                border-bottom: none;
                padding: 0.35rem 0;
            }
            .ann-table tbody td[data-label]::before {
                content: attr(data-label) ": ";
                font-size: 0.72rem;
                font-weight: 700;
                text-transform: uppercase;
                color: #64748b;
                margin-inline-end: 0.35rem;
            }
            .ann-title-cell, .ann-excerpt { max-width: 100%; }
        }

        /* =========================================================
           Native <dialog> Composer Modal (Modern Web Guidance)
           ========================================================= */
        dialog.ann-dialog {
            border: 1px solid #e2e8f0;
            border-radius: 22px;
            padding: 0;
            width: min(1020px, calc(100vw - 24px));
            max-width: 1020px;
            max-height: min(90vh, 860px);
            margin: auto;
            background: #ffffff;
            color: var(--ink-primary);
            box-shadow: 0 28px 70px rgba(15, 23, 42, 0.28), 0 0 0 1px rgba(15, 23, 42, 0.04);
            overflow: hidden;
        }

        dialog.ann-dialog[open] {
            display: flex;
            flex-direction: column;
            animation: annDialogIn 0.2s cubic-bezier(0.16, 1, 0.3, 1);
        }

        @keyframes annDialogIn {
            from { opacity: 0; transform: translateY(10px) scale(0.985); }
            to { opacity: 1; transform: translateY(0) scale(1); }
        }

        dialog.ann-dialog:modal {
            overscroll-behavior: contain;
        }

        dialog.ann-dialog::backdrop {
            background: rgba(15, 23, 42, 0.56);
            backdrop-filter: blur(5px);
            overflow: hidden;
            overscroll-behavior: contain;
        }

        .ann-dialog-header {
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: 1rem;
            padding: 1.1rem 1.5rem;
            background: #ffffff;
            border-bottom: 1px solid #e2e8f0;
            flex-shrink: 0;
        }

        .ann-dialog-title-group {
            display: flex;
            align-items: center;
            gap: 0.85rem;
        }

        .ann-dialog-icon {
            width: 40px;
            height: 40px;
            border-radius: 12px;
            background: #eff6ff;
            color: #1d4ed8;
            border: 1px solid #dbeafe;
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 1rem;
            flex-shrink: 0;
        }

        .ann-dialog-title {
            margin: 0;
            font-size: 1.05rem;
            font-weight: 800;
            color: #0f172a;
            letter-spacing: -0.01em;
        }

        .ann-dialog-subtitle {
            margin: 2px 0 0;
            font-size: 0.78rem;
            color: #64748b;
        }

        .ann-close-btn {
            width: 36px;
            height: 36px;
            border-radius: 10px;
            border: 1px solid #e2e8f0;
            background: #f8fafc;
            color: #475569;
            display: inline-flex;
            align-items: center;
            justify-content: center;
            cursor: pointer;
            transition: all 0.15s ease;
        }

        .ann-close-btn:hover {
            background: #f1f5f9;
            color: #0f172a;
        }

        .ann-dialog form {
            display: flex;
            flex-direction: column;
            min-height: 0;
            flex: 1;
        }

        .ann-dialog-body {
            display: grid;
            grid-template-columns: minmax(0, 1.35fr) minmax(300px, 0.95fr);
            overflow-y: auto;
            min-height: 0;
            flex: 1;
        }

        @media (max-width: 900px) {
            .ann-dialog-body {
                grid-template-columns: 1fr;
            }
        }

        .ann-editor-pane {
            padding: 1.35rem 1.5rem;
            display: flex;
            flex-direction: column;
            gap: 1.15rem;
        }

        .ann-preview-pane {
            padding: 1.35rem 1.4rem;
            background: #f8fafc;
            border-inline-start: 1px solid #e2e8f0;
            display: flex;
            flex-direction: column;
            gap: 0.85rem;
        }

        @media (max-width: 900px) {
            .ann-preview-pane {
                border-inline-start: none;
                border-top: 1px solid #e2e8f0;
            }
        }

        .field-group {
            display: flex;
            flex-direction: column;
            gap: 0.4rem;
        }

        .field-label-row {
            display: flex;
            justify-content: space-between;
            align-items: center;
            gap: 0.5rem;
        }

        .field-label {
            font-size: 0.8rem;
            font-weight: 700;
            color: #334155;
            margin: 0;
        }

        .field-counter {
            font-size: 0.74rem;
            font-weight: 600;
            color: #94a3b8;
            font-variant-numeric: tabular-nums;
        }

        .ann-input,
        .ann-textarea {
            font: inherit;
            font-size: max(1rem, 0.92rem);
            color: #0f172a;
            background: #ffffff;
            border: 1.5px solid #cbd5e1;
            border-radius: 12px;
            padding: 0.65rem 0.85rem;
            transition: border-color 0.15s ease, box-shadow 0.15s ease, background 0.15s ease;
            width: 100%;
        }

        .ann-textarea {
            min-height: 150px;
            resize: vertical;
            line-height: 1.55;
        }

        .ann-input:focus,
        .ann-textarea:focus {
            outline: none;
            border-color: var(--accent-blue);
            box-shadow: 0 0 0 3.5px rgba(37, 99, 235, 0.14);
        }

        :is(.ann-input, .ann-textarea):is(:user-invalid, .user-invalid-fallback) {
            border-color: #dc2626;
            background: #fef2f2;
        }

        .field-error {
            display: none;
            font-size: 0.78rem;
            font-weight: 600;
            color: #b91c1c;
            align-items: center;
            gap: 0.35rem;
        }

        :is(.ann-input, .ann-textarea):is(:user-invalid, .user-invalid-fallback) + .field-error {
            display: flex;
        }

        /* Segmented Category Radio Cards (2-5 exclusive options rule) */
        .cat-fieldset {
            border: 0;
            margin: 0;
            padding: 0;
        }

        .cat-fieldset legend {
            font-size: 0.8rem;
            font-weight: 700;
            color: #334155;
            margin-bottom: 0.45rem;
            padding: 0;
            float: none;
        }

        .cat-cards-grid {
            display: grid;
            grid-template-columns: repeat(3, 1fr);
            gap: 0.55rem;
        }

        @media (max-width: 540px) {
            .cat-cards-grid { grid-template-columns: 1fr; }
        }

        .cat-card-option {
            position: relative;
        }

        .cat-card-label {
            display: flex;
            align-items: center;
            gap: 0.6rem;
            padding: 0.65rem 0.75rem;
            border: 1.5px solid #e2e8f0;
            border-radius: 12px;
            background: #f8fafc;
            cursor: pointer;
            transition: all 0.15s ease;
            min-height: 48px;
            margin: 0;
        }

        .cat-card-label:hover {
            background: #ffffff;
            border-color: #94a3b8;
        }

        .cat-card-ico {
            width: 30px;
            height: 30px;
            border-radius: 8px;
            display: inline-flex;
            align-items: center;
            justify-content: center;
            font-size: 0.82rem;
            flex-shrink: 0;
        }

        .cat-card-ico.info { background: #dbeafe; color: #1d4ed8; }
        .cat-card-ico.penting { background: #fee2e2; color: #b91c1c; }
        .cat-card-ico.acara { background: #fef3c7; color: #b45309; }

        .cat-card-title {
            font-size: 0.8rem;
            font-weight: 700;
            color: #0f172a;
            line-height: 1.2;
        }

        .cat-card-desc {
            font-size: 0.7rem;
            color: #64748b;
            line-height: 1.2;
        }

        .cat-card-radio:checked + .cat-card-label {
            background: #ffffff;
            border-color: var(--accent-blue);
            box-shadow: 0 0 0 3px rgba(37, 99, 235, 0.12);
        }

        .cat-card-radio[value="Penting"]:checked + .cat-card-label {
            border-color: #dc2626;
            box-shadow: 0 0 0 3px rgba(220, 38, 38, 0.12);
        }

        .cat-card-radio[value="Acara"]:checked + .cat-card-label {
            border-color: #d97706;
            box-shadow: 0 0 0 3px rgba(217, 119, 6, 0.14);
        }

        .cat-card-radio:focus-visible + .cat-card-label {
            outline: 2px solid #0f172a;
            outline-offset: 2px;
        }

        /* Emoji & Sticker Board */
        .picker-btn-toggle {
            font-size: 0.75rem;
            font-weight: 700;
            color: #334155;
            background: #f8fafc;
            border: 1px solid #cbd5e1;
            border-radius: 9px;
            padding: 0.3rem 0.65rem;
            display: inline-flex;
            align-items: center;
            gap: 0.35rem;
            cursor: pointer;
            transition: all 0.15s ease;
        }

        .picker-btn-toggle:hover,
        .picker-btn-toggle[aria-expanded="true"] {
            background: #eff6ff;
            border-color: #93c5fd;
            color: #1d4ed8;
        }

        .board-container {
            border: 1px solid #e2e8f0;
            background: #f8fafc;
            border-radius: 14px;
            padding: 0.65rem;
            margin-top: 0.45rem;
        }

        .board-tabs {
            display: flex;
            gap: 0.4rem;
            margin-bottom: 0.55rem;
            border-bottom: 1px solid #e2e8f0;
            padding-bottom: 0.45rem;
        }

        .board-tab-link {
            font-size: 0.75rem;
            font-weight: 700;
            color: #64748b;
            padding: 0.32rem 0.7rem;
            border-radius: 8px;
            border: none;
            background: transparent;
            cursor: pointer;
        }

        .board-tab-link.active {
            background: #0f172a;
            color: #ffffff;
        }

        .board-content-pane {
            max-height: 155px;
            overflow-y: auto;
            display: grid;
            gap: 4px;
        }

        .emoji-grid {
            grid-template-columns: repeat(auto-fill, minmax(34px, 1fr));
            font-size: 1.2rem;
            user-select: none;
        }

        .emoji-item {
            text-align: center;
            cursor: pointer;
            padding: 4px;
            border-radius: 7px;
            border: 0;
            background: transparent;
        }

        .emoji-item:hover { background: #e2e8f0; }

        .sticker-grid {
            grid-template-columns: repeat(auto-fill, minmax(64px, 1fr));
            gap: 8px;
        }

        .sticker-item {
            cursor: pointer;
            border-radius: 10px;
            border: 1px solid #e2e8f0;
            background: #ffffff;
            padding: 6px;
            display: flex;
            align-items: center;
            justify-content: center;
            transition: transform 0.15s ease, border-color 0.15s ease;
        }

        .sticker-item:hover {
            border-color: var(--accent-blue);
            transform: scale(1.05);
        }

        .sticker-item img {
            width: 42px;
            height: 42px;
            object-fit: contain;
        }

        /* Drag & Drop Upload Dropzone */
        .upload-dropzone {
            position: relative;
            border: 1.5px dashed #cbd5e1;
            border-radius: 14px;
            background: #f8fafc;
            padding: 0.9rem 1rem;
            display: flex;
            align-items: center;
            gap: 0.85rem;
            cursor: pointer;
            transition: border-color 0.15s ease, background 0.15s ease;
        }

        .upload-dropzone:hover,
        .upload-dropzone.is-dragover {
            border-color: var(--accent-blue);
            background: #eff6ff;
        }

        .upload-dropzone-icon {
            width: 42px;
            height: 42px;
            border-radius: 11px;
            background: #ffffff;
            border: 1px solid #e2e8f0;
            color: #2563eb;
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 1rem;
            flex-shrink: 0;
        }

        .upload-preview-card {
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: 0.75rem;
            padding: 0.65rem 0.8rem;
            border: 1px solid #e2e8f0;
            border-radius: 12px;
            background: #f8fafc;
        }

        .upload-preview-thumb {
            width: 54px;
            height: 42px;
            border-radius: 8px;
            object-fit: cover;
            border: 1px solid #cbd5e1;
            flex-shrink: 0;
        }

        /* Live Preview Card */
        .preview-header-tag {
            display: flex;
            align-items: center;
            justify-content: space-between;
            font-size: 0.74rem;
            font-weight: 700;
            text-transform: uppercase;
            letter-spacing: 0.55px;
            color: #64748b;
        }

        .preview-card {
            background: #ffffff;
            border: 1px solid #e2e8f0;
            border-radius: 16px;
            overflow: hidden;
            box-shadow: 0 10px 25px rgba(15, 23, 42, 0.06);
        }

        .preview-cover {
            width: 100%;
            max-height: 165px;
            object-fit: cover;
            display: block;
            border-bottom: 1px solid #f1f5f9;
        }

        .preview-card-body {
            padding: 1rem 1.1rem;
        }

        .preview-title {
            font-size: 0.96rem;
            font-weight: 800;
            color: #0f172a;
            margin: 0.55rem 0 0.45rem;
            line-height: 1.35;
            word-break: break-word;
        }

        .preview-content {
            font-size: 0.82rem;
            color: #475569;
            line-height: 1.55;
            white-space: pre-line;
            word-break: break-word;
            max-height: 220px;
            overflow-y: auto;
        }

        .preview-content img {
            max-height: 44px;
            width: auto;
            vertical-align: middle;
            margin: 2px 3px;
            border-radius: 6px;
        }

        .ann-dialog-footer {
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: 0.75rem;
            padding: 0.95rem 1.5rem;
            background: #f8fafc;
            border-top: 1px solid #e2e8f0;
            flex-shrink: 0;
        }

        .btn-cancel-clean {
            padding: 0.56rem 1.05rem;
            border-radius: 10px;
            border: 1px solid #cbd5e1;
            background: #ffffff;
            color: #334155;
            font-weight: 700;
            font-size: 0.86rem;
            cursor: pointer;
        }

        .btn-cancel-clean:hover { background: #f1f5f9; }

        .btn-submit-clean {
            padding: 0.58rem 1.3rem;
            border-radius: 10px;
            border: 0;
            background: linear-gradient(135deg, #2563eb 0%, #1d4ed8 100%);
            color: #ffffff;
            font-weight: 700;
            font-size: 0.86rem;
            display: inline-flex;
            align-items: center;
            gap: 0.45rem;
            box-shadow: 0 6px 16px rgba(37, 99, 235, 0.25);
            cursor: pointer;
            transition: transform 0.14s ease, box-shadow 0.14s ease;
        }

        .btn-submit-clean:hover:not(:disabled) {
            transform: translateY(-1px);
            box-shadow: 0 10px 22px rgba(37, 99, 235, 0.32);
        }

        .btn-submit-clean:disabled {
            opacity: 0.7;
            cursor: not-allowed;
        }

        /* Lightbox Dialog */
        dialog.lightbox-dialog {
            border: 0;
            background: transparent;
            padding: 0;
            margin: auto;
            max-width: min(92vw, 880px);
            max-height: 88vh;
            overflow: visible;
        }

        dialog.lightbox-dialog::backdrop {
            background: rgba(15, 23, 42, 0.78);
            backdrop-filter: blur(4px);
        }

        .lightbox-img {
            max-width: 100%;
            max-height: 82vh;
            border-radius: 16px;
            box-shadow: 0 24px 60px rgba(0, 0, 0, 0.45);
            display: block;
        }

        .visually-hidden-a11y {
            position: absolute !important;
            clip-path: inset(50%) !important;
            overflow: hidden !important;
            width: 1px !important;
            height: 1px !important;
            margin: -1px !important;
            padding: 0 !important;
            border: 0 !important;
            white-space: nowrap !important;
        }
    </style>
</head>
<body>
    <?php include 'nav/sidebar.php'; ?>

    <div class="main-content-wrapper p-0">
        <div class="header-banner page-specific-header no-print">
            <div class="container-fluid px-lg-4 d-flex flex-column flex-md-row justify-content-between align-items-md-center gap-3">
                <div>
                    <h1 class="fw-bold text-white fs-3 mb-1"><i class="fa-solid fa-bullhorn me-2"></i>Kelola Pengumuman</h1>
                    <p class="small opacity-75 mb-0">Publikasikan informasi resmi, agenda acara, dan instruksi penting untuk seluruh karyawan.</p>
                </div>
                <div>
                    <button type="button" class="btn-hero-create" onclick="openCreateModal()">
                        <i class="fa-solid fa-plus text-primary"></i>
                        <span>Buat Pengumuman Baru</span>
                    </button>
                </div>
            </div>
        </div>

        <div class="dashboard-content">
            <div class="container-fluid px-lg-4">

                <!-- Summary Metrics -->
                <div class="stat-widget-grid">
                    <div class="stat-widget-card">
                        <div>
                            <div class="widget-val"><?php echo $stats['all']; ?></div>
                            <div class="widget-lbl">Total Pengumuman</div>
                        </div>
                        <div class="widget-icon-box slate"><i class="fa-solid fa-layer-group"></i></div>
                    </div>
                    <div class="stat-widget-card">
                        <div>
                            <div class="widget-val"><?php echo $stats['Penting']; ?></div>
                            <div class="widget-lbl">Kategori Penting</div>
                        </div>
                        <div class="widget-icon-box rose"><i class="fa-solid fa-circle-exclamation"></i></div>
                    </div>
                    <div class="stat-widget-card">
                        <div>
                            <div class="widget-val"><?php echo $stats['Acara']; ?></div>
                            <div class="widget-lbl">Acara / Event</div>
                        </div>
                        <div class="widget-icon-box amber"><i class="fa-solid fa-calendar-check"></i></div>
                    </div>
                    <div class="stat-widget-card">
                        <div>
                            <div class="widget-val"><?php echo $stats['Info']; ?></div>
                            <div class="widget-lbl">Informasi Umum</div>
                        </div>
                        <div class="widget-icon-box blue"><i class="fa-solid fa-circle-info"></i></div>
                    </div>
                </div>

                <!-- Main List Card -->
                <div class="card-main">
                    <div class="toolbar-header">
                        <div class="d-flex flex-wrap align-items-center gap-3">
                            <h2 id="ann-table-heading" class="h6 fw-bold text-dark m-0">
                                <i class="fa-solid fa-list me-2 text-primary"></i>Daftar Pengumuman
                            </h2>
                            <div class="filter-pills" role="navigation" aria-label="Filter kategori">
                                <a class="filter-pill <?php echo $kategori_filter === 'all' ? 'active' : ''; ?>" href="<?php echo htmlspecialchars(buildFilterUrl($current_page_basename, ['kategori' => 'all', 'page' => 1])); ?>">Semua</a>
                                <a class="filter-pill <?php echo $kategori_filter === 'Penting' ? 'active' : ''; ?>" href="<?php echo htmlspecialchars(buildFilterUrl($current_page_basename, ['kategori' => 'Penting', 'page' => 1])); ?>">Penting</a>
                                <a class="filter-pill <?php echo $kategori_filter === 'Acara' ? 'active' : ''; ?>" href="<?php echo htmlspecialchars(buildFilterUrl($current_page_basename, ['kategori' => 'Acara', 'page' => 1])); ?>">Acara</a>
                                <a class="filter-pill <?php echo $kategori_filter === 'Info' ? 'active' : ''; ?>" href="<?php echo htmlspecialchars(buildFilterUrl($current_page_basename, ['kategori' => 'Info', 'page' => 1])); ?>">Informasi</a>
                            </div>
                        </div>

                        <search>
                            <form method="GET" action="<?php echo htmlspecialchars($current_page_basename); ?>" class="search-box">
                                <?php if ($kategori_filter !== 'all'): ?>
                                    <input type="hidden" name="kategori" value="<?php echo htmlspecialchars($kategori_filter); ?>">
                                <?php endif; ?>
                                <div class="search-input-wrap">
                                    <i class="fa-solid fa-magnifying-glass"></i>
                                    <input type="search" name="search" aria-label="Cari judul atau isi pengumuman" placeholder="Cari judul atau isi..." value="<?php echo htmlspecialchars($search); ?>">
                                </div>
                                <button type="submit" class="btn btn-primary btn-sm rounded-3 px-3 fw-bold">Cari</button>
                                <?php if ($search !== '' || $kategori_filter !== 'all'): ?>
                                    <a href="<?php echo htmlspecialchars($current_page_basename); ?>" class="btn btn-outline-secondary btn-sm rounded-3 px-2.5">Reset</a>
                                <?php endif; ?>
                            </form>
                        </search>
                    </div>

                    <div class="card-body p-0">
                        <?php if (empty($announcements)): ?>
                            <div class="text-center py-5 px-3">
                                <div class="mb-2 text-muted fs-2"><i class="fa-regular fa-newspaper"></i></div>
                                <h3 class="h6 fw-bold text-dark mb-1">Belum ada pengumuman yang cocok</h3>
                                <p class="small text-muted mb-3">Buat pengumuman baru atau ubah kata kunci pencarian / filter kategori.</p>
                                <button type="button" class="btn btn-primary btn-sm rounded-3 px-3 fw-bold" onclick="openCreateModal()">
                                    <i class="fa-solid fa-plus me-1"></i>Buat Pengumuman Pertama
                                </button>
                            </div>
                        <?php else: ?>
                            <div tabindex="0" role="region" aria-labelledby="ann-table-heading" class="ann-table-wrapper">
                                <table class="ann-table">
                                    <thead>
                                        <tr>
                                            <th class="ps-4" width="56">No.</th>
                                            <th width="82">Cover</th>
                                            <th>Judul Pengumuman</th>
                                            <th>Ringkasan Isi</th>
                                            <th width="130">Kategori</th>
                                            <th width="155">Tanggal Rilis</th>
                                            <th class="text-center" width="120">Aksi</th>
                                        </tr>
                                    </thead>
                                    <tbody>
                                        <?php $no = $offset + 1; foreach ($announcements as $item):
                                            $kat = strtolower(trim($item['jenis'] ?? 'info'));
                                            $badgeClass = $kat === 'penting' ? 'penting' : ($kat === 'acara' ? 'acara' : 'info');
                                            $badgeLabel = $kat === 'penting' ? 'Penting' : ($kat === 'acara' ? 'Acara' : 'Informasi');
                                            $hasImg = !empty($item['gambar']) && file_exists($target_dir . $item['gambar']);
                                            $imgSrc = $hasImg ? '../uploads/pengumuman/' . $item['gambar'] : '';
                                            $plainExcerpt = trim(preg_replace('/\s+/', ' ', strip_tags($item['isi'])));
                                            $excerptText = function_exists('mb_strimwidth') ? mb_strimwidth($plainExcerpt, 0, 110, '...') : substr($plainExcerpt, 0, 110);
                                        ?>
                                            <tr>
                                                <td class="ps-4 text-secondary fw-semibold" data-label="No"><?php echo $no++; ?></td>
                                                <td data-label="Cover">
                                                    <?php if ($hasImg): ?>
                                                        <button type="button" class="ann-thumb-btn" onclick="openLightbox('<?php echo htmlspecialchars($imgSrc, ENT_QUOTES); ?>')" title="Perbesar gambar">
                                                            <img src="<?php echo htmlspecialchars($imgSrc); ?>" alt="Lampiran pengumuman">
                                                        </button>
                                                    <?php else: ?>
                                                        <span class="ann-thumb-empty" aria-hidden="true"><i class="fa-regular fa-image"></i></span>
                                                    <?php endif; ?>
                                                </td>
                                                <td data-label="Judul">
                                                    <div class="ann-title-cell"><?php echo htmlspecialchars($item['judul']); ?></div>
                                                </td>
                                                <td data-label="Ringkasan">
                                                    <div class="ann-excerpt"><?php echo htmlspecialchars($excerptText); ?></div>
                                                </td>
                                                <td data-label="Kategori">
                                                    <span class="cat-badge <?php echo $badgeClass; ?>"><span class="dot"></span><?php echo $badgeLabel; ?></span>
                                                </td>
                                                <td class="text-secondary small" data-label="Tanggal Rilis">
                                                    <div class="fw-semibold text-dark"><?php echo date('d M Y', strtotime($item['created_at'])); ?></div>
                                                    <div class="text-muted" style="font-size: 0.74rem;"><?php echo date('H:i', strtotime($item['created_at'])); ?> WIB</div>
                                                </td>
                                                <td class="text-center" data-label="Aksi">
                                                    <div class="row-actions">
                                                        <button type="button" class="btn-row-icon edit" onclick="openEditModal(<?php echo htmlspecialchars(json_encode($item), ENT_QUOTES); ?>)" title="Edit pengumuman" aria-label="Edit <?php echo htmlspecialchars($item['judul']); ?>">
                                                            <i class="fa-solid fa-pen-to-square"></i>
                                                        </button>
                                                        <button type="button" class="btn-row-icon delete" onclick="confirmDelete(<?php echo (int)$item['id']; ?>)" title="Hapus pengumuman" aria-label="Hapus <?php echo htmlspecialchars($item['judul']); ?>">
                                                            <i class="fa-solid fa-trash"></i>
                                                        </button>
                                                    </div>
                                                </td>
                                            </tr>
                                        <?php endforeach; ?>
                                    </tbody>
                                </table>
                            </div>
                        <?php endif; ?>
                    </div>
                </div>

                <!-- Pagination -->
                <?php if ($total_pages > 1): ?>
                    <nav aria-label="Navigasi halaman pengumuman" class="mt-3">
                        <ul class="pagination justify-content-center">
                            <li class="page-item <?php echo ($page <= 1) ? 'disabled' : ''; ?>">
                                <a class="page-link" href="<?php echo htmlspecialchars(buildFilterUrl($current_page_basename, ['page' => max(1, $page - 1)])); ?>">Sebelumnya</a>
                            </li>
                            <?php for ($i = 1; $i <= $total_pages; $i++): ?>
                                <li class="page-item <?php echo ($i === $page) ? 'active' : ''; ?>">
                                    <a class="page-link" href="<?php echo htmlspecialchars(buildFilterUrl($current_page_basename, ['page' => $i])); ?>"><?php echo $i; ?></a>
                                </li>
                            <?php endfor; ?>
                            <li class="page-item <?php echo ($page >= $total_pages) ? 'disabled' : ''; ?>">
                                <a class="page-link" href="<?php echo htmlspecialchars(buildFilterUrl($current_page_basename, ['page' => min($total_pages, $page + 1)])); ?>">Berikutnya</a>
                            </li>
                        </ul>
                    </nav>
                <?php endif; ?>

            </div>
        </div>
    </div>

    <!-- Native <dialog> Composer Modal (Modern Web Guidance) -->
    <dialog id="announcementDialog" class="ann-dialog" aria-labelledby="announcementModalLabel" closedby="any">
        <div class="ann-dialog-header">
            <div class="ann-dialog-title-group">
                <div class="ann-dialog-icon" id="dialogHeaderIcon"><i class="fa-solid fa-bullhorn"></i></div>
                <div>
                    <h1 id="announcementModalLabel" class="ann-dialog-title">Buat Pengumuman Baru</h1>
                    <p id="announcementModalSubtitle" class="ann-dialog-subtitle">Pengumuman akan tampil langsung di beranda aplikasi karyawan.</p>
                </div>
            </div>
            <button type="button" id="dialogCloseBtn" class="ann-close-btn" aria-label="Tutup dialog" title="Tutup (Esc)">
                <i class="fa-solid fa-xmark"></i>
            </button>
        </div>

        <form id="announcementForm" method="POST" action="<?php echo htmlspecialchars($current_page_basename); ?>" enctype="multipart/form-data">
            <input type="hidden" name="csrf_token" value="<?php echo htmlspecialchars($csrf_token); ?>">
            <input type="hidden" name="action" id="formAction" value="create">
            <input type="hidden" name="id" id="formId" value="">
            <input type="hidden" name="remove_gambar" id="formRemoveGambar" value="0">

            <div class="ann-dialog-body">
                <!-- Left Column: Editor Controls -->
                <div class="ann-editor-pane">
                    <fieldset class="cat-fieldset">
                        <legend>Kategori Pengumuman</legend>
                        <div class="cat-cards-grid">
                            <div class="cat-card-option">
                                <input type="radio" class="cat-card-radio visually-hidden-a11y" name="jenis" id="jenisInfo" value="Info" checked>
                                <label class="cat-card-label" for="jenisInfo">
                                    <span class="cat-card-ico info"><i class="fa-solid fa-circle-info"></i></span>
                                    <span>
                                        <span class="cat-card-title d-block">Informasi</span>
                                        <span class="cat-card-desc d-block">Kabar rutin</span>
                                    </span>
                                </label>
                            </div>
                            <div class="cat-card-option">
                                <input type="radio" class="cat-card-radio visually-hidden-a11y" name="jenis" id="jenisPenting" value="Penting">
                                <label class="cat-card-label" for="jenisPenting">
                                    <span class="cat-card-ico penting"><i class="fa-solid fa-triangle-exclamation"></i></span>
                                    <span>
                                        <span class="cat-card-title d-block">Penting</span>
                                        <span class="cat-card-desc d-block">Prioritas tinggi</span>
                                    </span>
                                </label>
                            </div>
                            <div class="cat-card-option">
                                <input type="radio" class="cat-card-radio visually-hidden-a11y" name="jenis" id="jenisAcara" value="Acara">
                                <label class="cat-card-label" for="jenisAcara">
                                    <span class="cat-card-ico acara"><i class="fa-solid fa-calendar-day"></i></span>
                                    <span>
                                        <span class="cat-card-title d-block">Acara</span>
                                        <span class="cat-card-desc d-block">Agenda / event</span>
                                    </span>
                                </label>
                            </div>
                        </div>
                    </fieldset>

                    <div class="field-group">
                        <div class="field-label-row">
                            <label class="field-label" for="formJudul">Judul Pengumuman <span aria-hidden="true" class="text-danger">*</span></label>
                            <span id="judulCounter" class="field-counter">0 / 120</span>
                        </div>
                        <input
                            type="text"
                            class="ann-input"
                            name="judul"
                            id="formJudul"
                            maxlength="120"
                            placeholder="Contoh: Jadwal Penyesuaian Jam Kerja Libur Nasional"
                            required
                            autofocus
                            data-error="judul-error"
                        >
                        <div id="judul-error" class="field-error">
                            <i class="fa-solid fa-circle-exclamation" aria-hidden="true"></i>
                            <span>Judul pengumuman wajib diisi.</span>
                        </div>
                    </div>

                    <div class="field-group">
                        <div class="field-label-row">
                            <label class="field-label" for="formIsi">Isi Pengumuman <span aria-hidden="true" class="text-danger">*</span></label>
                            <div class="d-flex align-items-center gap-2">
                                <span id="isiCounter" class="field-counter">0 karakter</span>
                                <button
                                    type="button"
                                    id="toggleBoardBtn"
                                    class="picker-btn-toggle"
                                    aria-expanded="false"
                                    aria-controls="emojiStickerBoard"
                                >
                                    <i class="fa-regular fa-face-smile text-warning"></i>
                                    <span>Emoji &amp; Stiker</span>
                                </button>
                            </div>
                        </div>

                        <textarea
                            class="ann-textarea"
                            name="isi"
                            id="formIsi"
                            rows="6"
                            placeholder="Tulis detail pesan, tanggal berlaku, atau instruksi untuk karyawan..."
                            required
                            data-error="isi-error"
                        ></textarea>
                        <div id="isi-error" class="field-error">
                            <i class="fa-solid fa-circle-exclamation" aria-hidden="true"></i>
                            <span>Isi pengumuman tidak boleh kosong.</span>
                        </div>

                        <div id="emojiStickerBoard" class="board-container d-none">
                            <div class="board-tabs">
                                <button type="button" class="board-tab-link active" data-tab="emojis">
                                    <i class="fa-regular fa-face-grin-stars me-1 text-warning"></i>Emoji
                                </button>
                                <button type="button" class="board-tab-link" data-tab="stickers">
                                    <i class="fa-solid fa-bolt me-1 text-danger"></i>Stiker Animasi (GIF)
                                </button>
                            </div>
                            <div id="paneEmojis" class="board-content-pane emoji-grid"></div>
                            <div id="paneStickers" class="board-content-pane sticker-grid d-none"></div>
                        </div>
                    </div>

                    <div class="field-group">
                        <label class="field-label" for="formGambar">Lampiran Gambar <span class="text-muted fw-normal">(Opsional)</span></label>
                        <div id="uploadDropzone" class="upload-dropzone" tabindex="0" role="button" aria-label="Pilih atau tarik gambar lampiran">
                            <div class="upload-dropzone-icon"><i class="fa-solid fa-cloud-arrow-up"></i></div>
                            <div class="min-w-0 flex-grow-1">
                                <div class="fw-bold text-dark" style="font-size: 0.84rem;">Klik untuk memilih gambar atau seret file ke sini</div>
                                <div class="text-muted" style="font-size: 0.74rem;">Mendukung JPG, PNG, WEBP, atau GIF · Maksimal 5 MB · Ideal 800×600px</div>
                            </div>
                            <input type="file" name="gambar" id="formGambar" accept="image/jpeg,image/png,image/webp,image/gif" class="visually-hidden-a11y">
                        </div>

                        <div id="uploadPreviewCard" class="upload-preview-card d-none">
                            <div class="d-flex align-items-center gap-2 min-w-0">
                                <img id="uploadPreviewThumb" class="upload-preview-thumb" src="" alt="Preview lampiran">
                                <div class="min-w-0">
                                    <div id="uploadFileName" class="fw-bold text-dark text-truncate" style="font-size: 0.8rem;">lampiran.jpg</div>
                                    <div id="uploadFileMeta" class="text-muted" style="font-size: 0.72rem;">Siap diunggah</div>
                                </div>
                            </div>
                            <div class="d-flex align-items-center gap-1 flex-shrink-0">
                                <button type="button" id="changeImgBtn" class="btn btn-sm btn-outline-primary rounded-3 py-1 px-2" style="font-size: 0.74rem;">Ganti</button>
                                <button type="button" id="removeImgBtn" class="btn btn-sm btn-outline-danger rounded-3 py-1 px-2" style="font-size: 0.74rem;">Hapus</button>
                            </div>
                        </div>
                    </div>
                </div>

                <!-- Right Column: Live Employee Preview -->
                <div class="ann-preview-pane">
                    <div class="preview-header-tag">
                        <span><i class="fa-regular fa-eye me-1"></i>Pratinjau Karyawan</span>
                        <span class="text-primary">Real-time</span>
                    </div>

                    <article class="preview-card" aria-label="Pratinjau tampilan pengumuman">
                        <img id="livePreviewCover" class="preview-cover d-none" src="" alt="Preview cover pengumuman">
                        <div class="preview-card-body">
                            <div class="d-flex align-items-center justify-content-between gap-2">
                                <span id="livePreviewBadge" class="cat-badge info"><span class="dot"></span>Informasi</span>
                                <span class="text-muted" style="font-size: 0.72rem;">Hari ini · Baru</span>
                            </div>
                            <h2 id="livePreviewTitle" class="preview-title">Judul pengumuman akan tampil di sini...</h2>
                            <div id="livePreviewBody" class="preview-content text-muted">Ketik isi pengumuman di sebelah kiri untuk melihat pratinjau langsung sebelum diterbitkan.</div>
                        </div>
                    </article>

                    <div class="rounded-3 p-3 bg-white border border-slate-200 small text-muted" style="font-size: 0.76rem; line-height: 1.5;">
                        <div class="fw-bold text-dark mb-1"><i class="fa-solid fa-shield-check text-success me-1"></i>Tips Pengumuman Efektif</div>
                        Gunakan kategori <strong>Penting</strong> hanya untuk instruksi mendesak, dan sertakan tanggal/jam berlaku secara jelas pada paragraf pertama.
                    </div>
                </div>
            </div>

            <div class="ann-dialog-footer">
                <div class="small text-muted d-none d-sm-block" style="font-size: 0.76rem;">
                    Tekan <kbd class="px-1.5 py-0.5 bg-white border rounded text-dark">Esc</kbd> untuk menutup
                </div>
                <div class="d-flex align-items-center gap-2 ms-auto">
                    <button type="button" id="cancelModalBtn" class="btn-cancel-clean">Batal</button>
                    <button type="submit" id="submitBtn" class="btn-submit-clean">
                        <i class="fa-solid fa-paper-plane"></i>
                        <span id="submitBtnText">Terbitkan</span>
                    </button>
                </div>
            </div>
        </form>
    </dialog>

    <!-- Lightbox Dialog for Cover Images -->
    <dialog id="imageLightboxDialog" class="lightbox-dialog" aria-label="Pratinjau gambar pengumuman" closedby="any">
        <div class="position-relative">
            <button type="button" id="lightboxCloseBtn" class="btn btn-light btn-sm rounded-circle position-absolute top-0 end-0 m-2 shadow" aria-label="Tutup gambar" style="width:34px;height:34px;">
                <i class="fa-solid fa-xmark"></i>
            </button>
            <img id="lightboxImage" class="lightbox-img" src="" alt="Gambar lampiran pengumuman">
        </div>
    </dialog>

    <!-- Delete Form -->
    <form id="deleteForm" method="POST" action="<?php echo htmlspecialchars($current_page_basename); ?>" class="d-none">
        <input type="hidden" name="csrf_token" value="<?php echo htmlspecialchars($csrf_token); ?>">
        <input type="hidden" name="action" value="delete">
        <input type="hidden" name="id" id="deleteId" value="">
    </form>

    <script src="https://code.jquery.com/jquery-3.7.0.min.js"></script>
    <script src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.0/dist/js/bootstrap.bundle.min.js"></script>

    <script>
        (function () {
            // Flash feedback
            <?php if ($success_msg !== ''): ?>
            Swal.fire({
                icon: 'success',
                title: 'Berhasil!',
                text: <?php echo json_encode($success_msg); ?>,
                timer: 1900,
                showConfirmButton: false
            });
            <?php endif; ?>
            <?php if ($error_msg !== ''): ?>
            Swal.fire({
                icon: 'error',
                title: 'Gagal!',
                text: <?php echo json_encode($error_msg); ?>
            });
            <?php endif; ?>

            const dialog = document.getElementById('announcementDialog');
            const lightbox = document.getElementById('imageLightboxDialog');
            const form = document.getElementById('announcementForm');
            const judulInput = document.getElementById('formJudul');
            const isiInput = document.getElementById('formIsi');
            const fileInput = document.getElementById('formGambar');
            const dropzone = document.getElementById('uploadDropzone');
            const previewCard = document.getElementById('uploadPreviewCard');
            const previewThumb = document.getElementById('uploadPreviewThumb');
            const uploadFileName = document.getElementById('uploadFileName');
            const uploadFileMeta = document.getElementById('uploadFileMeta');
            const liveCover = document.getElementById('livePreviewCover');
            const liveBadge = document.getElementById('livePreviewBadge');
            const liveTitle = document.getElementById('livePreviewTitle');
            const liveBody = document.getElementById('livePreviewBody');
            const submitBtn = document.getElementById('submitBtn');
            const submitBtnText = document.getElementById('submitBtnText');
            const board = document.getElementById('emojiStickerBoard');
            const toggleBoardBtn = document.getElementById('toggleBoardBtn');

            let isDirty = false;
            let currentObjectUrl = null;
            let initialSnapshot = '';

            // Progressive enhancement fallback for closedby="any" (Safari etc.)
            if (!('closedBy' in HTMLDialogElement.prototype)) {
                const isOutside = (e, dlg) => {
                    const r = dlg.getBoundingClientRect();
                    return e.clientX < r.left || e.clientX > r.right || e.clientY < r.top || e.clientY > r.bottom;
                };
                [dialog, lightbox].forEach((dlg) => {
                    let pressedOut = false;
                    dlg.addEventListener('pointerdown', (e) => { pressedOut = isOutside(e, dlg); });
                    dlg.addEventListener('pointerup', (e) => {
                        if (pressedOut && isOutside(e, dlg)) {
                            if (dlg === dialog) requestSafeClose();
                            else dlg.close();
                        }
                    });
                });
            }

            // Consistent ARIA validation + fallback for :user-invalid
            const supportsUserInvalid = CSS.supports('selector(:user-invalid)');
            const announcer = document.createElement('div');
            announcer.setAttribute('aria-live', 'polite');
            announcer.classList.add('visually-hidden-a11y');
            document.body.append(announcer);

            const linkError = (el, shown) => {
                const errId = el.dataset.error;
                if (!errId) return;
                const ids = (el.getAttribute('aria-describedby') || '').split(/\s+/).filter((id) => id && id !== errId);
                if (shown) ids.push(errId);
                if (ids.length) el.setAttribute('aria-describedby', ids.join(' '));
                else el.removeAttribute('aria-describedby');
            };

            const dirtyMap = new WeakMap();
            const syncFieldAria = (el, shouldAnnounce = false) => {
                if (!el.matches?.('input, textarea')) return;
                let invalid = false;
                if (supportsUserInvalid) {
                    invalid = el.matches(':user-invalid');
                } else {
                    const st = dirtyMap.get(el);
                    invalid = Boolean(st?.hasBlurred && !el.validity.valid);
                    el.classList.toggle('user-invalid-fallback', invalid);
                }
                el.setAttribute('aria-invalid', invalid ? 'true' : 'false');
                linkError(el, invalid);
                if (invalid && shouldAnnounce) {
                    const errEl = document.getElementById(el.dataset.error || '');
                    if (errEl) announcer.textContent = errEl.textContent.trim();
                }
            };

            [judulInput, isiInput].forEach((el) => {
                el.setAttribute('aria-invalid', 'false');
                el.addEventListener('blur', () => {
                    dirtyMap.set(el, { hasBlurred: true });
                    syncFieldAria(el, true);
                });
                el.addEventListener('input', () => {
                    if (el.hasAttribute('aria-invalid')) syncFieldAria(el, false);
                });
                el.addEventListener('invalid', () => {
                    dirtyMap.set(el, { hasBlurred: true });
                    syncFieldAria(el, false);
                });
            });

            function getSnapshot() {
                const selectedJenis = form.querySelector('input[name="jenis"]:checked')?.value || 'Info';
                return JSON.stringify([selectedJenis, judulInput.value, isiInput.value, document.getElementById('formRemoveGambar').value, fileInput.files?.length || 0]);
            }

            function resetValidationUI() {
                [judulInput, isiInput].forEach((el) => {
                    dirtyMap.delete(el);
                    el.classList.remove('user-invalid-fallback');
                    el.setAttribute('aria-invalid', 'false');
                    linkError(el, false);
                });
            }

            function setCoverPreview(src, label, meta) {
                if (src) {
                    previewThumb.src = src;
                    uploadFileName.textContent = label || 'Gambar pengumuman';
                    uploadFileMeta.textContent = meta || 'Terlampir';
                    dropzone.classList.add('d-none');
                    previewCard.classList.remove('d-none');
                    liveCover.src = src;
                    liveCover.classList.remove('d-none');
                } else {
                    if (currentObjectUrl) {
                        URL.revokeObjectURL(currentObjectUrl);
                        currentObjectUrl = null;
                    }
                    previewThumb.src = '';
                    dropzone.classList.remove('d-none');
                    previewCard.classList.add('d-none');
                    liveCover.src = '';
                    liveCover.classList.add('d-none');
                }
            }

            function renderSafePreviewHtml(rawText) {
                if (!rawText.trim()) return null;
                // Escape HTML first, then re-hydrate only trusted Giphy sticker tags inserted by the picker
                const div = document.createElement('div');
                div.textContent = rawText;
                let escaped = div.innerHTML;
                escaped = escaped.replace(
                    /&lt;img\s+src=&quot;(https:\/\/media\.giphy\.com\/media\/[A-Za-z0-9_-]+\/giphy\.gif)&quot;[^&]*&gt;/g,
                    '<img src="$1" alt="Stiker" loading="lazy">'
                );
                return escaped;
            }

            function updateLivePreview() {
                const selectedJenis = form.querySelector('input[name="jenis"]:checked')?.value || 'Info';
                const kat = selectedJenis.toLowerCase();
                liveBadge.className = 'cat-badge ' + (kat === 'penting' ? 'penting' : (kat === 'acara' ? 'acara' : 'info'));
                liveBadge.innerHTML = '<span class="dot"></span>' + (kat === 'penting' ? 'Penting' : (kat === 'acara' ? 'Acara' : 'Informasi'));

                const titleVal = judulInput.value.trim();
                liveTitle.textContent = titleVal || 'Judul pengumuman akan tampil di sini...';
                liveTitle.classList.toggle('text-muted', !titleVal);

                const safeBody = renderSafePreviewHtml(isiInput.value);
                if (safeBody) {
                    liveBody.innerHTML = safeBody;
                    liveBody.classList.remove('text-muted');
                } else {
                    liveBody.textContent = 'Ketik isi pengumuman di sebelah kiri untuk melihat pratinjau langsung sebelum diterbitkan.';
                    liveBody.classList.add('text-muted');
                }

                document.getElementById('judulCounter').textContent = `${judulInput.value.length} / 120`;
                document.getElementById('isiCounter').textContent = `${isiInput.value.length} karakter`;
                isDirty = getSnapshot() !== initialSnapshot;
            }

            form.querySelectorAll('input[name="jenis"]').forEach((r) => r.addEventListener('change', updateLivePreview));
            judulInput.addEventListener('input', updateLivePreview);
            isiInput.addEventListener('input', updateLivePreview);

            function handleSelectedFile(file) {
                if (!file) return;
                if (!file.type.startsWith('image/')) {
                    Swal.fire({ icon: 'warning', title: 'Format tidak valid', text: 'Pilih file gambar (JPG, PNG, WEBP, atau GIF).' });
                    fileInput.value = '';
                    return;
                }
                if (file.size > 5 * 1024 * 1024) {
                    Swal.fire({ icon: 'warning', title: 'File terlalu besar', text: 'Ukuran gambar maksimal 5 MB.' });
                    fileInput.value = '';
                    return;
                }
                if (currentObjectUrl) URL.revokeObjectURL(currentObjectUrl);
                currentObjectUrl = URL.createObjectURL(file);
                document.getElementById('formRemoveGambar').value = '0';
                const sizeText = file.size >= 1024 * 1024
                    ? (file.size / (1024 * 1024)).toFixed(2) + ' MB'
                    : Math.max(1, Math.round(file.size / 1024)) + ' KB';
                setCoverPreview(currentObjectUrl, file.name, sizeText + ' · Gambar baru siap diunggah');
                isDirty = true;
            }

            dropzone.addEventListener('click', () => fileInput.click());
            dropzone.addEventListener('keydown', (e) => {
                if (e.key === 'Enter' || e.key === ' ') {
                    e.preventDefault();
                    fileInput.click();
                }
            });
            dropzone.addEventListener('dragover', (e) => {
                e.preventDefault();
                dropzone.classList.add('is-dragover');
            });
            dropzone.addEventListener('dragleave', () => dropzone.classList.remove('is-dragover'));
            dropzone.addEventListener('drop', (e) => {
                e.preventDefault();
                dropzone.classList.remove('is-dragover');
                if (e.dataTransfer?.files?.length) {
                    const dt = new DataTransfer();
                    dt.items.add(e.dataTransfer.files[0]);
                    fileInput.files = dt.files;
                    handleSelectedFile(e.dataTransfer.files[0]);
                }
            });
            fileInput.addEventListener('change', () => {
                if (fileInput.files?.length) handleSelectedFile(fileInput.files[0]);
            });
            document.getElementById('changeImgBtn').addEventListener('click', () => fileInput.click());
            document.getElementById('removeImgBtn').addEventListener('click', () => {
                fileInput.value = '';
                document.getElementById('formRemoveGambar').value = '1';
                setCoverPreview('', '', '');
                isDirty = true;
            });

            function requestSafeClose() {
                if (!isDirty) {
                    dialog.close();
                    return;
                }
                if (confirm('Tutup editor? Perubahan yang belum disimpan akan hilang.')) {
                    dialog.close();
                }
            }

            dialog.addEventListener('cancel', (e) => {
                if (isDirty) {
                    e.preventDefault();
                    requestSafeClose();
                }
            });

            dialog.addEventListener('close', () => {
                dialog.returnValue = '';
                submitBtn.disabled = false;
                board.classList.add('d-none');
                toggleBoardBtn.setAttribute('aria-expanded', 'false');
            });

            document.getElementById('dialogCloseBtn').addEventListener('click', requestSafeClose);
            document.getElementById('cancelModalBtn').addEventListener('click', requestSafeClose);
            document.getElementById('lightboxCloseBtn').addEventListener('click', () => lightbox.close());

            form.addEventListener('submit', (e) => {
                if (!form.checkValidity()) {
                    e.preventDefault();
                    [judulInput, isiInput].forEach((el) => {
                        dirtyMap.set(el, { hasBlurred: true });
                        syncFieldAria(el, false);
                    });
                    const firstInvalid = form.querySelector(':invalid');
                    firstInvalid?.focus();
                    return;
                }
                submitBtn.disabled = true;
                submitBtnText.textContent = document.getElementById('formAction').value === 'edit' ? 'Menyimpan...' : 'Menerbitkan...';
            });

            // Expose public modal triggers for table buttons
            window.openCreateModal = function () {
                form.reset();
                resetValidationUI();
                document.getElementById('formAction').value = 'create';
                document.getElementById('formId').value = '';
                document.getElementById('formRemoveGambar').value = '0';
                document.getElementById('jenisInfo').checked = true;
                document.getElementById('announcementModalLabel').textContent = 'Buat Pengumuman Baru';
                document.getElementById('announcementModalSubtitle').textContent = 'Pengumuman akan tampil langsung di beranda aplikasi karyawan.';
                document.getElementById('dialogHeaderIcon').innerHTML = '<i class="fa-solid fa-bullhorn"></i>';
                submitBtnText.textContent = 'Terbitkan';
                setCoverPreview('', '', '');
                initialSnapshot = getSnapshot();
                updateLivePreview();
                dialog.showModal();
            };

            window.openEditModal = function (item) {
                form.reset();
                resetValidationUI();
                document.getElementById('formAction').value = 'edit';
                document.getElementById('formId').value = item.id;
                document.getElementById('formRemoveGambar').value = '0';

                const kat = (item.jenis || 'Info').toLowerCase();
                if (kat === 'penting') document.getElementById('jenisPenting').checked = true;
                else if (kat === 'acara') document.getElementById('jenisAcara').checked = true;
                else document.getElementById('jenisInfo').checked = true;

                judulInput.value = item.judul || '';
                isiInput.value = item.isi || '';

                if (item.gambar) {
                    setCoverPreview('../uploads/pengumuman/' + item.gambar, item.gambar, 'Lampiran tersimpan');
                } else {
                    setCoverPreview('', '', '');
                }

                document.getElementById('announcementModalLabel').textContent = 'Edit Pengumuman';
                document.getElementById('announcementModalSubtitle').textContent = 'Perbarui isi atau lampiran tanpa mengubah riwayat rilis.';
                document.getElementById('dialogHeaderIcon').innerHTML = '<i class="fa-solid fa-pen-to-square"></i>';
                submitBtnText.textContent = 'Simpan Perubahan';
                initialSnapshot = getSnapshot();
                updateLivePreview();
                dialog.showModal();
            };

            window.openLightbox = function (src) {
                document.getElementById('lightboxImage').src = src;
                lightbox.showModal();
            };

            window.confirmDelete = function (id) {
                Swal.fire({
                    title: 'Hapus Pengumuman?',
                    text: 'Karyawan tidak akan dapat melihat pengumuman ini lagi.',
                    icon: 'warning',
                    showCancelButton: true,
                    confirmButtonColor: '#dc2626',
                    cancelButtonColor: '#64748b',
                    confirmButtonText: 'Ya, Hapus',
                    cancelButtonText: 'Batal'
                }).then((result) => {
                    if (result.isConfirmed) {
                        document.getElementById('deleteId').value = id;
                        document.getElementById('deleteForm').submit();
                    }
                });
            };

            // Emoji & Sticker Picker
            const emojisList = [
                '📢','🔔','📌','📍','📅','⏰','✅','⚠️','❗','💡','✨','🎉','🎊','🏆','🚀','🎯',
                '👍','👏','🙏','🤝','💪','😊','🙂','🥳','😎','🤔','📄','📝','💼','🏢','💻','🎁'
            ];
            const stickersList = [
                { name: 'Megaphone', url: 'https://media.giphy.com/media/VbnUQpnihPSIgIXNVv/giphy.gif' },
                { name: 'Fire / Semangat', url: 'https://media.giphy.com/media/l0IybQ67MfjacTI52/giphy.gif' },
                { name: 'Congrats Popper', url: 'https://media.giphy.com/media/26tP21a9ZCZBY3jG0/giphy.gif' },
                { name: 'Congrats Sparkle', url: 'https://media.giphy.com/media/3o7qE1YN7aBOFPRw8E/giphy.gif' },
                { name: 'Rocket Launch', url: 'https://media.giphy.com/media/tXL4FHPSnVJ0A/giphy.gif' },
                { name: 'Bullseye Target', url: 'https://media.giphy.com/media/3o7TKSjRrfIPjei1fG/giphy.gif' },
                { name: 'Siren Warning', url: 'https://media.giphy.com/media/l3q2zVr6cu95nF6O4/giphy.gif' },
                { name: 'Trophy Victory', url: 'https://media.giphy.com/media/xT0xezQGU5xCDSK316/giphy.gif' }
            ];

            const paneEmojis = document.getElementById('paneEmojis');
            const paneStickers = document.getElementById('paneStickers');

            emojisList.forEach((emoji) => {
                const btn = document.createElement('button');
                btn.type = 'button';
                btn.className = 'emoji-item';
                btn.textContent = emoji;
                btn.addEventListener('click', () => insertToEditor(emoji, false));
                paneEmojis.appendChild(btn);
            });

            stickersList.forEach((stk) => {
                const btn = document.createElement('button');
                btn.type = 'button';
                btn.className = 'sticker-item';
                btn.title = stk.name;
                btn.innerHTML = `<img src="${stk.url}" alt="${stk.name}" loading="lazy">`;
                btn.addEventListener('click', () => insertToEditor(stk.url, true));
                paneStickers.appendChild(btn);
            });

            toggleBoardBtn.addEventListener('click', () => {
                const willShow = board.classList.contains('d-none');
                board.classList.toggle('d-none');
                toggleBoardBtn.setAttribute('aria-expanded', String(willShow));
            });

            board.querySelectorAll('.board-tab-link').forEach((tabBtn) => {
                tabBtn.addEventListener('click', () => {
                    board.querySelectorAll('.board-tab-link').forEach((b) => b.classList.remove('active'));
                    tabBtn.classList.add('active');
                    const isEmojis = tabBtn.dataset.tab === 'emojis';
                    paneEmojis.classList.toggle('d-none', !isEmojis);
                    paneStickers.classList.toggle('d-none', isEmojis);
                });
            });

            function insertToEditor(val, isSticker) {
                const text = isSticker
                    ? `<img src="${val}" style="width: 80px; height: 80px; display: inline-block; vertical-align: middle;" />`
                    : val;
                const start = isiInput.selectionStart ?? isiInput.value.length;
                const end = isiInput.selectionEnd ?? isiInput.value.length;
                isiInput.value = isiInput.value.slice(0, start) + text + isiInput.value.slice(end);
                isiInput.focus();
                isiInput.selectionStart = isiInput.selectionEnd = start + text.length;
                updateLivePreview();
            }
        })();
    </script>
</body>
</html>
