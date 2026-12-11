<?php
session_start();

if (!isset($_SESSION['nip']) || !in_array($_SESSION['role'] ?? '', ['admin', 'superadmin'])) {
    header('Location: ../index.php');
    exit();
}

include '../conn.php';
require_once __DIR__ . '/face_schema.php';
ensure_face_schema($conn);

// Cek status Face Recognition Engine (127.0.0.1:8091)
$engineHealth = face_service_request('/health', null, 2);
$engineOnline = !empty($engineHealth['ok']);

// Ambil seluruh karyawan aktif beserta status profil wajahnya
$employees = [];
$pendingProfiles = [];
$cntTotal = 0;
$cntTrial = 0;
$cntStrict = 0;
$cntApproved = 0;
$cntPending = 0;

$sqlEmp = "
    SELECT k.nip, k.nik, k.nama, k.jabatan, k.pas_photo,
           COALESCE(k.face_verif_mode, 'off') AS face_verif_mode,
           fp.status AS face_status,
           fp.photo_front, fp.photo_left, fp.photo_right,
           fp.enrolled_by, fp.reject_reason, fp.reviewed_by,
           fp.updated_at AS face_updated_at
    FROM karyawan k
    LEFT JOIN face_profiles fp ON fp.nip = k.nip
    WHERE k.status_karyawan = 'aktif' AND k.deleted_at IS NULL
    ORDER BY
        CASE COALESCE(k.face_verif_mode, 'off')
            WHEN 'strict' THEN 1
            WHEN 'trial' THEN 2
            ELSE 3
        END ASC,
        k.nama ASC
";
$resEmp = $conn->query($sqlEmp);
if ($resEmp) {
    while ($row = $resEmp->fetch_assoc()) {
        $cntTotal++;
        $mode = strtolower($row['face_verif_mode'] ?: 'off');
        $fStatus = strtolower($row['face_status'] ?: 'unregistered');
        if ($mode === 'trial') $cntTrial++;
        if ($mode === 'strict') $cntStrict++;
        if ($fStatus === 'approved') $cntApproved++;
        if ($fStatus === 'pending') {
            $cntPending++;
            $pendingProfiles[] = $row;
        }
        $row['face_verif_mode'] = $mode;
        $row['face_status'] = $fStatus;
        $employees[] = $row;
    }
}

// Ambil 50 log absensi terakhir yang memiliki data verifikasi wajah
$faceLogs = [];
$sqlLog = "
    SELECT am.id, am.tgl_absen, am.tipe_absen, am.image, am.nip, am.nama,
           am.verif, am.face_score, am.face_cosine, am.face_status, am.liveness_passed,
           k.nik
    FROM absen_manual am
    LEFT JOIN karyawan k ON (am.nip = k.nip OR am.nip = k.nik)
    WHERE am.face_status IS NOT NULL AND am.face_status <> ''
    ORDER BY am.tgl_absen DESC
    LIMIT 60
";
$resLog = @$conn->query($sqlLog);
if ($resLog) {
    while ($lr = $resLog->fetch_assoc()) {
        $faceLogs[] = $lr;
    }
}

$asset_version = time();
?>
<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Verifikasi Wajah & Uji Coba - Gravitti Tech</title>
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link href="https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:wght@400;500;600;700;800&display=swap" rel="stylesheet">
    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.0/dist/css/bootstrap.min.css" rel="stylesheet">
    <script src="https://kit.fontawesome.com/a97d5963a4.js" crossorigin="anonymous"></script>
    <link rel="stylesheet" href="../assets/css/main-styles.css?v=<?php echo $asset_version; ?>">
    <link rel="stylesheet" href="../assets/css/sidebar.css?v=<?php echo $asset_version; ?>">
    <style>
        body {
            font-family: 'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, sans-serif !important;
            background: #f1f5f9 !important;
        }
        .main-content-wrapper {
            background: #f1f5f9;
            background-image:
                radial-gradient(at 0% 0%, rgba(59, 130, 246, 0.12) 0px, transparent 50%),
                radial-gradient(at 100% 100%, rgba(16, 185, 129, 0.10) 0px, transparent 50%) !important;
            min-height: 100vh;
        }
        .page-hero {
            background: linear-gradient(135deg, #0f172a 0%, #1e1b4b 55%, #0f294a 100%);
            color: #fff;
            padding: 2.1rem 0 4.4rem 0;
            margin-bottom: -46px;
            box-shadow: 0 15px 35px rgba(15, 23, 42, 0.22);
        }
        .glass-card {
            background: rgba(255, 255, 255, 0.94);
            backdrop-filter: blur(16px);
            border-radius: 20px;
            border: 1px solid rgba(226, 232, 240, 0.9);
            box-shadow: 0 14px 32px -12px rgba(15, 23, 42, 0.08);
        }
        .kpi-card {
            background: #fff;
            border-radius: 18px;
            padding: 1.15rem 1.25rem;
            border: 1px solid #e2e8f0;
            box-shadow: 0 8px 20px -10px rgba(15, 23, 42, 0.08);
            transition: transform 0.18s ease;
        }
        .kpi-card:hover { transform: translateY(-2px); }
        .kpi-icon {
            width: 44px; height: 44px;
            border-radius: 13px;
            display: inline-flex; align-items: center; justify-content: center;
            font-size: 1.15rem;
        }
        .mode-pill-group {
            display: inline-flex;
            background: #f1f5f9;
            padding: 3px;
            border-radius: 12px;
            border: 1px solid #e2e8f0;
            gap: 2px;
        }
        .mode-btn {
            border: none;
            background: transparent;
            color: #64748b;
            font-size: 0.74rem;
            font-weight: 700;
            padding: 5px 11px;
            border-radius: 9px;
            cursor: pointer;
            transition: all 0.16s ease;
            white-space: nowrap;
        }
        .mode-btn:hover { color: #0f172a; }
        .mode-btn.active-off {
            background: #fff;
            color: #334155;
            box-shadow: 0 2px 6px rgba(15, 23, 42, 0.08);
        }
        .mode-btn.active-trial {
            background: linear-gradient(135deg, #f59e0b, #d97706);
            color: #fff;
            box-shadow: 0 3px 10px rgba(245, 158, 11, 0.32);
        }
        .mode-btn.active-strict {
            background: linear-gradient(135deg, #2563eb, #1d4ed8);
            color: #fff;
            box-shadow: 0 3px 10px rgba(37, 99, 235, 0.32);
        }
        .avatar-sm {
            width: 42px; height: 42px;
            border-radius: 50%;
            object-fit: cover;
            object-position: top;
            border: 2px solid #e2e8f0;
        }
        .face-thumb {
            width: 52px; height: 52px;
            border-radius: 12px;
            object-fit: cover;
            object-position: top;
            border: 1.5px solid #cbd5e1;
            cursor: pointer;
        }
        .enroll-preview-img {
            width: 100%; height: 155px;
            object-fit: cover;
            object-position: top;
            border-radius: 14px;
            border: 1.5px solid #e2e8f0;
            cursor: pointer;
        }
        .nav-pills-modern .nav-link {
            border-radius: 12px;
            font-weight: 700;
            font-size: 0.86rem;
            color: #475569;
            padding: 0.65rem 1.15rem;
        }
        .nav-pills-modern .nav-link.active {
            background: linear-gradient(135deg, #2563eb, #1d4ed8);
            color: #fff;
            box-shadow: 0 6px 16px rgba(37, 99, 235, 0.28);
        }
        .toast-float {
            position: fixed;
            bottom: 24px;
            right: 24px;
            z-index: 2050;
            min-width: 280px;
        }
    </style>
</head>
<body>
<?php include 'nav/sidebar.php'; ?>

<div class="main-content-wrapper p-0">
    <div class="page-hero">
        <div class="container-fluid px-lg-4 d-flex flex-column flex-md-row justify-content-between align-items-md-center gap-3">
            <div>
                <h1 class="fw-extrabold mb-1" style="font-size: 1.58rem; letter-spacing: -0.4px;">
                    <i class="fa-solid fa-face-viewfinder me-2 text-info"></i>Verifikasi Wajah & Uji Coba
                </h1>
                <p class="small mb-0 opacity-75">
                    Pilih karyawan peserta uji coba (OFF / Uji Coba / Wajib), setujui pendaftaran wajah, dan pantau skor kecocokan.
                </p>
            </div>
            <div class="d-flex flex-wrap align-items-center gap-2">
                <?php if ($engineOnline): ?>
                    <span class="badge rounded-pill px-3 py-2 fw-bold" style="background: rgba(16,185,129,0.2); border: 1px solid rgba(52,211,153,0.45); color: #6ee7b7;">
                        <i class="fa-solid fa-circle-check me-1"></i> Face AI Aktif (YuNet + SFace)
                    </span>
                <?php else: ?>
                    <span class="badge rounded-pill px-3 py-2 fw-bold" style="background: rgba(239,68,68,0.22); border: 1px solid rgba(248,113,113,0.5); color: #fca5a5;">
                        <i class="fa-solid fa-triangle-exclamation me-1"></i> Face AI Offline (127.0.0.1:8091)
                    </span>
                <?php endif; ?>
            </div>
        </div>
    </div>

    <div class="container-fluid px-lg-4 pb-5">
        <!-- KPI Summary Row -->
        <div class="row g-3 mb-4">
            <div class="col-6 col-lg-3">
                <div class="kpi-card d-flex align-items-center gap-3">
                    <div class="kpi-icon" style="background: #eff6ff; color: #2563eb;"><i class="fa-solid fa-users"></i></div>
                    <div>
                        <div class="small text-muted fw-semibold">Karyawan Aktif</div>
                        <div class="fs-4 fw-bold text-dark"><?php echo $cntTotal; ?></div>
                    </div>
                </div>
            </div>
            <div class="col-6 col-lg-3">
                <div class="kpi-card d-flex align-items-center gap-3">
                    <div class="kpi-icon" style="background: #fffbeb; color: #d97706;"><i class="fa-solid fa-flask"></i></div>
                    <div>
                        <div class="small text-muted fw-semibold">Mode Uji Coba</div>
                        <div class="fs-4 fw-bold text-warning" id="kpiTrial"><?php echo $cntTrial; ?></div>
                    </div>
                </div>
            </div>
            <div class="col-6 col-lg-3">
                <div class="kpi-card d-flex align-items-center gap-3">
                    <div class="kpi-icon" style="background: #eef2ff; color: #4f46e5;"><i class="fa-solid fa-shield-halved"></i></div>
                    <div>
                        <div class="small text-muted fw-semibold">Mode Wajib (Strict)</div>
                        <div class="fs-4 fw-bold text-primary" id="kpiStrict"><?php echo $cntStrict; ?></div>
                    </div>
                </div>
            </div>
            <div class="col-6 col-lg-3">
                <div class="kpi-card d-flex align-items-center gap-3">
                    <div class="kpi-icon" style="background: <?php echo $cntPending > 0 ? '#fef2f2' : '#ecfdf5'; ?>; color: <?php echo $cntPending > 0 ? '#dc2626' : '#059669'; ?>;">
                        <i class="fa-solid fa-user-check"></i>
                    </div>
                    <div>
                        <div class="small text-muted fw-semibold">Menunggu Approval</div>
                        <div class="fs-4 fw-bold <?php echo $cntPending > 0 ? 'text-danger' : 'text-success'; ?>">
                            <?php echo $cntPending; ?> <span class="fs-6 fw-normal text-muted">/ <?php echo $cntApproved; ?> aktif</span>
                        </div>
                    </div>
                </div>
            </div>
        </div>

        <!-- Penjelasan Singkat 3 Mode -->
        <div class="glass-card p-3 mb-4">
            <div class="row g-2 align-items-center small">
                <div class="col-md-4"><span class="badge bg-secondary me-1">OFF</span> Absen biasa tanpa scan/verifikasi wajah.</div>
                <div class="col-md-4"><span class="badge bg-warning text-dark me-1">Uji Coba</span> Wajah discan & skor dicatat di log, <strong>tidak memblokir</strong> absen.</div>
                <div class="col-md-4"><span class="badge bg-primary me-1">Wajib</span> Wajah wajib di-Approve HR + cocok + liveness saat absen.</div>
            </div>
        </div>

        <!-- Tabs Navigation -->
        <ul class="nav nav-pills nav-pills-modern mb-3 gap-2" role="tablist">
            <li class="nav-item">
                <button class="nav-link active" data-bs-toggle="pill" data-bs-target="#tabPeserta" type="button">
                    <i class="fa-solid fa-sliders me-1"></i> Peserta Uji Coba & Karyawan
                </button>
            </li>
            <li class="nav-item">
                <button class="nav-link" data-bs-toggle="pill" data-bs-target="#tabPending" type="button">
                    <i class="fa-solid fa-hourglass-half me-1"></i> Persetujuan Wajah
                    <?php if ($cntPending > 0): ?>
                        <span class="badge bg-danger rounded-pill ms-1"><?php echo $cntPending; ?></span>
                    <?php endif; ?>
                </button>
            </li>
            <li class="nav-item">
                <button class="nav-link" data-bs-toggle="pill" data-bs-target="#tabLogs" type="button">
                    <i class="fa-solid fa-chart-line me-1"></i> Log Skor Absensi (<?php echo count($faceLogs); ?>)
                </button>
            </li>
        </ul>

        <div class="tab-content">
            <!-- TAB 1: Kelola Peserta Uji Coba -->
            <div class="tab-pane fade show active" id="tabPeserta">
                <div class="glass-card p-3 p-md-4">
                    <div class="row g-2 align-items-center mb-3">
                        <div class="col-md-5">
                            <div class="input-group">
                                <span class="input-group-text bg-white border-end-0"><i class="fa-solid fa-magnifying-glass text-muted"></i></span>
                                <input type="text" id="searchEmp" class="form-control border-start-0" placeholder="Cari nama atau NIK karyawan..." oninput="filterEmpTable()">
                            </div>
                        </div>
                        <div class="col-md-3">
                            <select id="filterMode" class="form-select" onchange="filterEmpTable()">
                                <option value="all">Semua Mode</option>
                                <option value="trial">Hanya Uji Coba</option>
                                <option value="strict">Hanya Wajib (Strict)</option>
                                <option value="off">Hanya OFF</option>
                                <option value="approved">Wajah Terverifikasi</option>
                                <option value="unregistered">Belum Daftar Wajah</option>
                            </select>
                        </div>
                        <div class="col-md-4 text-md-end d-flex flex-wrap justify-content-md-end gap-2">
                            <button class="btn btn-sm btn-outline-warning fw-bold rounded-3" onclick="bulkSetMode('trial')">
                                <i class="fa-solid fa-flask me-1"></i>Uji Coba Semua
                            </button>
                            <button class="btn btn-sm btn-outline-secondary fw-bold rounded-3" onclick="bulkSetMode('off')">
                                <i class="fa-solid fa-power-off me-1"></i>OFF Semua
                            </button>
                        </div>
                    </div>

                    <div class="table-responsive">
                        <table class="table table-hover align-middle mb-0" style="font-size: 0.87rem;">
                            <thead class="table-light">
                                <tr>
                                    <th>Karyawan</th>
                                    <th>Status Wajah</th>
                                    <th>Mode Verifikasi (Rollout)</th>
                                    <th class="text-end">Aksi</th>
                                </tr>
                            </thead>
                            <tbody id="empTableBody">
                                <?php foreach ($employees as $emp):
                                    $nip = $emp['nip'];
                                    $mode = $emp['face_verif_mode'];
                                    $fStatus = $emp['face_status'];
                                    $initial = strtoupper(substr($emp['nama'] ?: 'K', 0, 1));
                                    $fallbackSvg = "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='42' height='42'><rect width='42' height='42' rx='21' fill='%231d4ed8'/><text x='50%' y='55%' dominant-baseline='middle' text-anchor='middle' fill='white' font-family='sans-serif' font-size='16' font-weight='bold'>{$initial}</text></svg>";
                                ?>
                                <tr class="emp-row"
                                    data-name="<?php echo htmlspecialchars(strtolower($emp['nama'] . ' ' . $emp['nik'] . ' ' . $nip)); ?>"
                                    data-mode="<?php echo htmlspecialchars($mode); ?>"
                                    data-fstatus="<?php echo htmlspecialchars($fStatus); ?>">
                                    <td>
                                        <div class="d-flex align-items-center gap-2">
                                            <img src="../uploads/<?php echo htmlspecialchars($emp['pas_photo'] ?: 'default.png'); ?>"
                                                 class="avatar-sm"
                                                 onerror="this.onerror=null;this.src='<?php echo $fallbackSvg; ?>';">
                                            <div>
                                                <div class="fw-bold text-dark"><?php echo htmlspecialchars($emp['nama']); ?></div>
                                                <div class="text-muted" style="font-size: 0.75rem;">
                                                    NIK: <?php echo htmlspecialchars($emp['nik']); ?> · <?php echo htmlspecialchars($emp['jabatan'] ?: '-'); ?>
                                                </div>
                                            </div>
                                        </div>
                                    </td>
                                    <td>
                                        <div class="d-flex align-items-center gap-2">
                                            <?php if (!empty($emp['photo_front'])): ?>
                                                <img src="/uploads/face_profiles/<?php echo htmlspecialchars($emp['photo_front']); ?>"
                                                     class="face-thumb"
                                                     onclick="openPreviewModal(this.src, '<?php echo htmlspecialchars(addslashes($emp['nama'])); ?>')"
                                                     title="Klik perbesar foto wajah terdaftar">
                                            <?php endif; ?>
                                            <div>
                                                <?php if ($fStatus === 'approved'): ?>
                                                    <span class="badge bg-success-subtle text-success border border-success-subtle rounded-pill px-2 py-1">
                                                        <i class="fa-solid fa-lock me-1"></i>Terverifikasi
                                                    </span>
                                                <?php elseif ($fStatus === 'pending'): ?>
                                                    <span class="badge bg-warning-subtle text-warning-emphasis border border-warning-subtle rounded-pill px-2 py-1">
                                                        <i class="fa-solid fa-clock me-1"></i>Menunggu Approval
                                                    </span>
                                                <?php elseif ($fStatus === 'rejected'): ?>
                                                    <span class="badge bg-danger-subtle text-danger border border-danger-subtle rounded-pill px-2 py-1">
                                                        <i class="fa-solid fa-xmark me-1"></i>Ditolak
                                                    </span>
                                                <?php else: ?>
                                                    <span class="badge bg-light text-muted border rounded-pill px-2 py-1">Belum Daftar</span>
                                                <?php endif; ?>
                                                <?php if (!empty($emp['enrolled_by'])): ?>
                                                    <div class="text-muted mt-1" style="font-size: 0.7rem;">
                                                        Via <?php echo $emp['enrolled_by'] === 'admin' ? 'Admin' : 'HP User'; ?>
                                                    </div>
                                                <?php endif; ?>
                                            </div>
                                        </div>
                                    </td>
                                    <td>
                                        <div class="mode-pill-group" id="mode-group-<?php echo htmlspecialchars($nip); ?>">
                                            <button type="button" class="mode-btn <?php echo $mode === 'off' ? 'active-off' : ''; ?>"
                                                    onclick="setEmployeeMode('<?php echo htmlspecialchars($nip); ?>', 'off', this)">OFF</button>
                                            <button type="button" class="mode-btn <?php echo $mode === 'trial' ? 'active-trial' : ''; ?>"
                                                    onclick="setEmployeeMode('<?php echo htmlspecialchars($nip); ?>', 'trial', this)">Uji Coba</button>
                                            <button type="button" class="mode-btn <?php echo $mode === 'strict' ? 'active-strict' : ''; ?>"
                                                    onclick="setEmployeeMode('<?php echo htmlspecialchars($nip); ?>', 'strict', this)">Wajib</button>
                                        </div>
                                    </td>
                                    <td class="text-end text-nowrap">
                                        <button type="button" class="btn btn-sm btn-outline-primary rounded-3 fw-semibold"
                                                onclick="openAdminEnrollModal('<?php echo htmlspecialchars($nip); ?>', '<?php echo htmlspecialchars(addslashes($emp['nama'])); ?>')"
                                                title="Daftarkan / ganti foto wajah dari perangkat Admin">
                                            <i class="fa-solid fa-camera me-1"></i>Daftar Admin
                                        </button>
                                        <?php if ($fStatus !== 'unregistered'): ?>
                                            <button type="button" class="btn btn-sm btn-outline-danger rounded-3 fw-semibold ms-1"
                                                    onclick="resetFace('<?php echo htmlspecialchars($nip); ?>', '<?php echo htmlspecialchars(addslashes($emp['nama'])); ?>')"
                                                    title="Reset agar karyawan bisa daftar ulang wajah dari HP">
                                                <i class="fa-solid fa-rotate-left"></i>
                                            </button>
                                        <?php endif; ?>
                                    </td>
                                </tr>
                                <?php endforeach; ?>
                            </tbody>
                        </table>
                    </div>
                </div>
            </div>

            <!-- TAB 2: Antrean Persetujuan Wajah -->
            <div class="tab-pane fade" id="tabPending">
                <?php if (empty($pendingProfiles)): ?>
                    <div class="glass-card p-5 text-center text-muted">
                        <i class="fa-solid fa-circle-check fa-3x text-success mb-3 opacity-50"></i>
                        <h6 class="fw-bold text-dark">Tidak Ada Pendaftaran Wajah Menunggu Persetujuan</h6>
                        <p class="small mb-0">Pendaftaran wajah baru dari HP karyawan uji coba akan otomatis muncul di sini.</p>
                    </div>
                <?php else: ?>
                    <div class="row g-3">
                        <?php foreach ($pendingProfiles as $pp): ?>
                        <div class="col-lg-6">
                            <div class="glass-card p-4">
                                <div class="d-flex justify-content-between align-items-center mb-3">
                                    <div>
                                        <h6 class="fw-bold text-dark mb-0"><?php echo htmlspecialchars($pp['nama']); ?></h6>
                                        <small class="text-muted">NIK: <?php echo htmlspecialchars($pp['nik']); ?> · Didaftarkan: <?php echo htmlspecialchars($pp['face_updated_at']); ?></small>
                                    </div>
                                    <span class="badge bg-warning text-dark rounded-pill px-3 py-1">Menunggu Approval</span>
                                </div>
                                <div class="row g-2 mb-3">
                                    <div class="col-3">
                                        <div class="small fw-bold text-muted mb-1 text-center">Pas Foto</div>
                                        <img src="../uploads/<?php echo htmlspecialchars($pp['pas_photo'] ?: 'default.png'); ?>"
                                             class="enroll-preview-img"
                                             onclick="openPreviewModal(this.src, 'Pas Foto - <?php echo htmlspecialchars(addslashes($pp['nama'])); ?>')">
                                    </div>
                                    <div class="col-3">
                                        <div class="small fw-bold text-primary mb-1 text-center">Depan</div>
                                        <img src="/uploads/face_profiles/<?php echo htmlspecialchars($pp['photo_front']); ?>"
                                             class="enroll-preview-img"
                                             onclick="openPreviewModal(this.src, 'Depan - <?php echo htmlspecialchars(addslashes($pp['nama'])); ?>')">
                                    </div>
                                    <div class="col-3">
                                        <div class="small fw-bold text-secondary mb-1 text-center">Kiri</div>
                                        <?php if (!empty($pp['photo_left'])): ?>
                                            <img src="/uploads/face_profiles/<?php echo htmlspecialchars($pp['photo_left']); ?>"
                                                 class="enroll-preview-img"
                                                 onclick="openPreviewModal(this.src, 'Kiri - <?php echo htmlspecialchars(addslashes($pp['nama'])); ?>')">
                                        <?php else: ?>
                                            <div class="enroll-preview-img d-flex align-items-center justify-content-center bg-light text-muted small">-</div>
                                        <?php endif; ?>
                                    </div>
                                    <div class="col-3">
                                        <div class="small fw-bold text-secondary mb-1 text-center">Kanan</div>
                                        <?php if (!empty($pp['photo_right'])): ?>
                                            <img src="/uploads/face_profiles/<?php echo htmlspecialchars($pp['photo_right']); ?>"
                                                 class="enroll-preview-img"
                                                 onclick="openPreviewModal(this.src, 'Kanan - <?php echo htmlspecialchars(addslashes($pp['nama'])); ?>')">
                                        <?php else: ?>
                                            <div class="enroll-preview-img d-flex align-items-center justify-content-center bg-light text-muted small">-</div>
                                        <?php endif; ?>
                                    </div>
                                </div>
                                <div class="d-flex gap-2">
                                    <button class="btn btn-success flex-fill fw-bold rounded-3" onclick="approveFace('<?php echo htmlspecialchars($pp['nip']); ?>')">
                                        <i class="fa-solid fa-check me-1"></i>Approve & Kunci Wajah
                                    </button>
                                    <button class="btn btn-outline-danger flex-fill fw-bold rounded-3" onclick="rejectFace('<?php echo htmlspecialchars($pp['nip']); ?>')">
                                        <i class="fa-solid fa-xmark me-1"></i>Tolak
                                    </button>
                                </div>
                            </div>
                        </div>
                        <?php endforeach; ?>
                    </div>
                <?php endif; ?>
            </div>

            <!-- TAB 3: Log Skor Verifikasi Absensi -->
            <div class="tab-pane fade" id="tabLogs">
                <div class="glass-card p-3 p-md-4">
                    <?php if (empty($faceLogs)): ?>
                        <div class="text-center py-5 text-muted">
                            <i class="fa-solid fa-chart-simple fa-2x mb-2 opacity-50"></i>
                            <div class="fw-bold text-dark">Belum Ada Log Skor Verifikasi Wajah</div>
                            <p class="small mb-0">Aktifkan mode <strong>Uji Coba</strong> atau <strong>Wajib</strong> pada beberapa karyawan, lalu hasil skor tiap absen akan muncul di sini.</p>
                        </div>
                    <?php else: ?>
                        <div class="table-responsive">
                            <table class="table table-hover align-middle mb-0" style="font-size: 0.85rem;">
                                <thead class="table-light">
                                    <tr>
                                        <th>Waktu</th>
                                        <th>Karyawan</th>
                                        <th>Tipe</th>
                                        <th>Foto Absen</th>
                                        <th>Skor Kemiripan</th>
                                        <th>Status & Liveness</th>
                                    </tr>
                                </thead>
                                <tbody>
                                    <?php foreach ($faceLogs as $lg):
                                        $st = $lg['face_status'];
                                        $score = $lg['face_score'];
                                        $isGood = in_array($st, ['matched', 'trial_matched'], true);
                                        $isBad = in_array($st, ['mismatch', 'trial_mismatch'], true);
                                        $badgeClass = $isGood ? 'bg-success' : ($isBad ? 'bg-danger' : 'bg-warning text-dark');
                                    ?>
                                    <tr>
                                        <td class="text-nowrap fw-semibold"><?php echo date('d/m/Y H:i', strtotime($lg['tgl_absen'])); ?></td>
                                        <td>
                                            <div class="fw-bold text-dark"><?php echo htmlspecialchars($lg['nama']); ?></div>
                                            <small class="text-muted">NIK: <?php echo htmlspecialchars($lg['nik'] ?: $lg['nip']); ?></small>
                                        </td>
                                        <td><span class="badge <?php echo strtolower($lg['tipe_absen']) === 'masuk' ? 'bg-primary-subtle text-primary' : 'bg-success-subtle text-success'; ?>"><?php echo strtoupper($lg['tipe_absen']); ?></span></td>
                                        <td>
                                            <?php if (!empty($lg['image'])): ?>
                                                <img src="/uploads/attendance/<?php echo htmlspecialchars(ltrim($lg['image'], '/')); ?>"
                                                     class="face-thumb"
                                                     onclick="openPreviewModal(this.src, '<?php echo htmlspecialchars(addslashes($lg['nama'])); ?>')">
                                            <?php else: ?>
                                                -
                                            <?php endif; ?>
                                        </td>
                                        <td>
                                            <?php if ($score !== null): ?>
                                                <span class="fw-extrabold fs-6 <?php echo $isGood ? 'text-success' : 'text-danger'; ?>">
                                                    <?php echo number_format((float)$score, 1); ?>%
                                                </span>
                                                <?php if ($lg['face_cosine'] !== null): ?>
                                                    <div class="text-muted" style="font-size: 0.7rem;">cos: <?php echo $lg['face_cosine']; ?></div>
                                                <?php endif; ?>
                                            <?php else: ?>
                                                <span class="text-muted">-</span>
                                            <?php endif; ?>
                                        </td>
                                        <td>
                                            <span class="badge <?php echo $badgeClass; ?> rounded-pill"><?php echo htmlspecialchars($st); ?></span>
                                            <?php if ((int)$lg['liveness_passed'] === 1): ?>
                                                <span class="badge bg-info-subtle text-info-emphasis border border-info-subtle rounded-pill ms-1">
                                                    <i class="fa-solid fa-eye me-1"></i>Liveness OK
                                                </span>
                                            <?php endif; ?>
                                        </td>
                                    </tr>
                                    <?php endforeach; ?>
                                </tbody>
                            </table>
                        </div>
                    <?php endif; ?>
                </div>
            </div>
        </div>
    </div>
</div>

<!-- Modal Upload Wajah Manual oleh Admin -->
<div class="modal fade" id="adminEnrollModal" tabindex="-1" aria-hidden="true">
    <div class="modal-dialog modal-dialog-centered">
        <div class="modal-content border-0 shadow-lg rounded-4">
            <div class="modal-header bg-light rounded-top-4">
                <h6 class="modal-title fw-bold"><i class="fa-solid fa-camera text-primary me-2"></i>Daftarkan Wajah via Admin</h6>
                <button type="button" class="btn-close" data-bs-dismiss="modal"></button>
            </div>
            <form id="adminEnrollForm" enctype="multipart/form-data">
                <div class="modal-body">
                    <input type="hidden" name="action" value="admin_enroll">
                    <input type="hidden" name="nip" id="enrollNipInput">
                    <p class="small text-muted mb-3">
                        Karyawan: <strong id="enrollNameLabel" class="text-dark"></strong><br>
                        Unggah foto wajah menghadap depan yang terang & jelas. Pendaftaran oleh Admin akan langsung berstatus <strong>Approved</strong>.
                    </p>
                    <div class="mb-3">
                        <label class="form-label fw-bold small">Pilih Foto Wajah (JPG / PNG)</label>
                        <input type="file" name="photo" id="enrollPhotoInput" accept="image/jpeg,image/png" class="form-control" required onchange="previewUpload(this)">
                    </div>
                    <div class="text-center d-none" id="enrollPreviewBox">
                        <img id="enrollPreviewImg" style="max-height: 220px; border-radius: 14px; border: 1.5px solid #cbd5e1;">
                    </div>
                </div>
                <div class="modal-footer bg-light rounded-bottom-4">
                    <button type="button" class="btn btn-secondary btn-sm rounded-3" data-bs-dismiss="modal">Batal</button>
                    <button type="submit" class="btn btn-primary btn-sm fw-bold rounded-3" id="enrollSubmitBtn">
                        <i class="fa-solid fa-floppy-disk me-1"></i>Simpan & Aktifkan Wajah
                    </button>
                </div>
            </form>
        </div>
    </div>
</div>

<!-- Preview Modal -->
<div class="modal fade" id="previewModal" tabindex="-1" aria-hidden="true">
    <div class="modal-dialog modal-dialog-centered">
        <div class="modal-content border-0 bg-transparent shadow-none text-center">
            <div class="text-white fw-bold mb-2" id="previewTitle"></div>
            <img id="previewImg" src="" style="max-height: 78vh; max-width: 92vw; border-radius: 18px; box-shadow: 0 20px 50px rgba(0,0,0,0.5);">
        </div>
    </div>
</div>

<!-- Floating Toast -->
<div class="toast-float" id="toastContainer"></div>

<script src="https://code.jquery.com/jquery-3.7.0.min.js"></script>
<script src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.0/dist/js/bootstrap.bundle.min.js"></script>
<script>
function showToast(msg, ok = true) {
    const id = 't_' + Date.now();
    const bg = ok ? 'bg-success' : 'bg-danger';
    $('#toastContainer').append(`
        <div id="${id}" class="alert ${bg} text-white fw-semibold shadow-lg rounded-4 py-2 px-3 mb-2 d-flex align-items-center gap-2" style="font-size:0.84rem;">
            <i class="fa-solid ${ok ? 'fa-circle-check' : 'fa-circle-exclamation'}"></i>
            <span>${msg}</span>
        </div>
    `);
    setTimeout(() => { $('#' + id).fadeOut(300, function(){ $(this).remove(); }); }, 3200);
}

function filterEmpTable() {
    const q = $('#searchEmp').val().toLowerCase().trim();
    const fm = $('#filterMode').val();
    $('.emp-row').each(function() {
        const name = $(this).data('name') || '';
        const mode = $(this).data('mode') || 'off';
        const fstatus = $(this).data('fstatus') || 'unregistered';
        let matchMode = true;
        if (fm === 'trial' || fm === 'strict' || fm === 'off') matchMode = (mode === fm);
        else if (fm === 'approved' || fm === 'unregistered') matchMode = (fstatus === fm);
        $(this).toggle(name.includes(q) && matchMode);
    });
}

function setEmployeeMode(nip, mode, btn) {
    const group = $('#mode-group-' + nip);
    group.find('button').prop('disabled', true);
    $.post('api_face_verif.php', { action: 'set_mode', nip: nip, mode: mode }, function(res) {
        group.find('button').prop('disabled', false);
        if (res.success) {
            group.find('button').removeClass('active-off active-trial active-strict');
            $(btn).addClass('active-' + mode);
            group.closest('tr').attr('data-mode', mode).data('mode', mode);
            recalcKPIs();
            showToast(res.message, true);
        } else {
            showToast(res.message || 'Gagal mengubah mode.', false);
        }
    }, 'json').fail(function() {
        group.find('button').prop('disabled', false);
        showToast('Gagal terhubung ke server.', false);
    });
}

function recalcKPIs() {
    let t = 0, s = 0;
    $('.emp-row').each(function() {
        const m = $(this).data('mode');
        if (m === 'trial') t++;
        if (m === 'strict') s++;
    });
    $('#kpiTrial').text(t);
    $('#kpiStrict').text(s);
}

function bulkSetMode(mode) {
    const label = mode === 'trial' ? 'Uji Coba (Catat Skor)' : (mode === 'strict' ? 'Wajib (Strict)' : 'OFF (Normal)');
    if (!confirm(`Terapkan mode "${label}" ke SELURUH karyawan aktif?`)) return;
    $.post('api_face_verif.php', { action: 'bulk_mode', mode: mode }, function(res) {
        if (res.success) {
            showToast(res.message, true);
            setTimeout(() => location.reload(), 700);
        } else {
            showToast(res.message || 'Gagal memperbarui massal.', false);
        }
    }, 'json');
}

function approveFace(nip) {
    if (!confirm('Approve dan kunci data wajah karyawan ini?')) return;
    $.post('api_face_verif.php', { action: 'approve', nip: nip }, function(res) {
        if (res.success) {
            showToast(res.message, true);
            setTimeout(() => location.reload(), 650);
        } else {
            showToast(res.message, false);
        }
    }, 'json');
}

function rejectFace(nip) {
    const reason = prompt('Masukkan alasan penolakan (contoh: Foto terlalu gelap / wajah tidak sesuai):', 'Foto kurang jelas, silakan daftar ulang di tempat terang');
    if (reason === null) return;
    $.post('api_face_verif.php', { action: 'reject', nip: nip, reason: reason }, function(res) {
        if (res.success) {
            showToast(res.message, true);
            setTimeout(() => location.reload(), 650);
        } else {
            showToast(res.message, false);
        }
    }, 'json');
}

function resetFace(nip, nama) {
    if (!confirm(`Reset data wajah ${nama}? Karyawan perlu mendaftarkan ulang wajahnya.`)) return;
    $.post('api_face_verif.php', { action: 'reset', nip: nip }, function(res) {
        if (res.success) {
            showToast(res.message, true);
            setTimeout(() => location.reload(), 650);
        } else {
            showToast(res.message, false);
        }
    }, 'json');
}

function openAdminEnrollModal(nip, nama) {
    $('#enrollNipInput').val(nip);
    $('#enrollNameLabel').text(nama);
    $('#enrollPhotoInput').val('');
    $('#enrollPreviewBox').addClass('d-none');
    new bootstrap.Modal(document.getElementById('adminEnrollModal')).show();
}

function previewUpload(input) {
    if (input.files && input.files[0]) {
        const reader = new FileReader();
        reader.onload = e => {
            $('#enrollPreviewImg').attr('src', e.target.result);
            $('#enrollPreviewBox').removeClass('d-none');
        };
        reader.readAsDataURL(input.files[0]);
    }
}

$('#adminEnrollForm').on('submit', function(e) {
    e.preventDefault();
    const btn = $('#enrollSubmitBtn');
    btn.prop('disabled', true).html('<span class="spinner-border spinner-border-sm me-1"></span>Memproses AI...');
    const fd = new FormData(this);
    $.ajax({
        url: 'api_face_verif.php',
        type: 'POST',
        data: fd,
        processData: false,
        contentType: false,
        dataType: 'json',
        success: function(res) {
            btn.prop('disabled', false).html('<i class="fa-solid fa-floppy-disk me-1"></i>Simpan & Aktifkan Wajah');
            if (res.success) {
                showToast(res.message, true);
                setTimeout(() => location.reload(), 800);
            } else {
                showToast(res.message || 'Gagal mendaftarkan wajah.', false);
            }
        },
        error: function() {
            btn.prop('disabled', false).html('<i class="fa-solid fa-floppy-disk me-1"></i>Simpan & Aktifkan Wajah');
            showToast('Terjadi kesalahan saat mengunggah foto.', false);
        }
    });
});

function openPreviewModal(src, title) {
    $('#previewTitle').text(title || '');
    $('#previewImg').attr('src', src);
    new bootstrap.Modal(document.getElementById('previewModal')).show();
}
</script>
</body>
</html>
<?php if (isset($conn) && $conn instanceof mysqli) $conn->close(); ?>
