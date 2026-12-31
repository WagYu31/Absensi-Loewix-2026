<?php
include '../../includes/db.php';
require_once '../../includes/survei_schema.php';
ensureSurveiTeknisiSchema($conn);
include '../../includes/header.php';

if (!isset($_SESSION['user_id'])) {
    header('Location: ../../login.php');
    exit();
}

$sql = "SELECT s.*,
               q.quotation_code,
               q.status AS quotation_status,
               q.grand_total AS quotation_total,
               u.name AS quoted_by_name
        FROM survei_teknisi s
        LEFT JOIN quotations q ON s.quotation_id = q.id AND q.deleted_at IS NULL
        LEFT JOIN users u ON s.quoted_by_user_id = u.id
        ORDER BY (CASE WHEN s.status_penawaran = 'pending' OR q.id IS NULL THEN 0 ELSE 1 END) ASC,
                 s.updated_at DESC";
$resSurvei = $conn->query($sql);

$surveys = [];
$surveiIds = [];
$totalSurvei = 0;
$pendingCount = 0;
$quotedCount = 0;

if ($resSurvei) {
    while ($r = $resSurvei->fetch_assoc()) {
        $sid = intval($r['id']);
        $isQuoted = ($r['status_penawaran'] === 'quoted' && !empty($r['quotation_id']) && !empty($r['quotation_status']));
        $r['_is_quoted'] = $isQuoted;
        $r['items'] = [];
        $r['fotos'] = [];
        $surveys[$sid] = $r;
        $surveiIds[] = $sid;
        $totalSurvei++;
        if ($isQuoted) {
            $quotedCount++;
        } else {
            $pendingCount++;
        }
    }
}

if (!empty($surveiIds)) {
    $idList = implode(',', array_map('intval', $surveiIds));
    $resItems = $conn->query("SELECT * FROM survei_teknisi_items WHERE survei_id IN ($idList) ORDER BY urutan ASC, id ASC");
    if ($resItems) {
        while ($it = $resItems->fetch_assoc()) {
            $sid = intval($it['survei_id']);
            if (isset($surveys[$sid])) {
                $surveys[$sid]['items'][] = $it;
            }
        }
    }

    $resFotos = $conn->query("SELECT * FROM survei_teknisi_fotos WHERE survei_id IN ($idList) ORDER BY urutan ASC, id ASC");
    if ($resFotos) {
        while ($ft = $resFotos->fetch_assoc()) {
            $sid = intval($ft['survei_id']);
            if (isset($surveys[$sid])) {
                $surveys[$sid]['fotos'][] = $ft;
            }
        }
    }
}
?>

<style>
.survei-page-wrap { font-family: 'Plus Jakarta Sans', 'Inter', sans-serif; }
.survei-building-tags { display: flex; flex-wrap: wrap; gap: 6px; margin-top: 4px; }
.survei-tag {
    display: inline-flex; align-items: center; gap: 4px;
    padding: 3px 9px; border-radius: 999px; font-size: 11px; font-weight: 700;
    background: #f1f5f9; color: #334155; border: 1px solid #e2e8f0;
    font-variant-numeric: tabular-nums;
}
.survei-tag-hdd { background: #fef9c3; color: #854d0e; border-color: #fde047; }
.survei-tag-cam { background: #eff6ff; color: #1d4ed8; border-color: #bfdbfe; }
.survei-tag-foto { background: #ecfdf5; color: #047857; border-color: #a7f3d0; }
.survei-status-pending {
    display: inline-flex; align-items: center; gap: 5px;
    padding: 5px 11px; border-radius: 999px; font-size: 11px; font-weight: 800;
    background: #fffbeb; color: #b45309; border: 1px solid #fcd34d;
}
.survei-status-quoted {
    display: inline-flex; align-items: center; gap: 5px;
    padding: 5px 11px; border-radius: 999px; font-size: 11px; font-weight: 800;
    background: #ecfdf5; color: #047857; border: 1px solid #6ee7b7;
    text-decoration: none;
}
.survei-status-quoted:hover { background: #d1fae5; color: #065f46; }
.btn-buat-penawaran {
    display: inline-flex; align-items: center; gap: 6px;
    padding: 7px 14px; border-radius: 10px; font-size: 12px; font-weight: 800;
    background: linear-gradient(135deg, #facc15, #eab308); color: #0f172a;
    border: none; text-decoration: none; box-shadow: 0 3px 10px rgba(234, 179, 8, 0.28);
    transition: transform 0.15s ease, box-shadow 0.15s ease; white-space: nowrap;
}
.btn-buat-penawaran:hover {
    transform: translateY(-1px); color: #0f172a;
    box-shadow: 0 6px 16px rgba(234, 179, 8, 0.38);
}
.btn-detail-survei {
    display: inline-flex; align-items: center; gap: 5px;
    padding: 7px 12px; border-radius: 10px; font-size: 12px; font-weight: 700;
    background: var(--gv-surface, #fff); color: var(--gv-text, #1e293b);
    border: 1.5px solid var(--gv-border, #e2e8f0); cursor: pointer; white-space: nowrap;
}
.btn-detail-survei:hover { border-color: #eab308; }

/* Native <dialog> modal styling */
dialog.survei-dialog {
    width: min(920px, 94vw); max-height: 90vh; padding: 0;
    border: 1px solid var(--gv-border, #e2e8f0); border-radius: 18px;
    background: var(--gv-surface, #ffffff); color: var(--gv-text, #0f172a);
    box-shadow: 0 25px 50px -12px rgba(0, 0, 0, 0.35);
}
dialog.survei-dialog::backdrop {
    background: rgba(15, 23, 42, 0.62); backdrop-filter: blur(3px);
}
.survei-dlg-header {
    display: flex; justify-content: space-between; align-items: center;
    padding: 18px 24px; border-bottom: 1px solid var(--gv-border, #e2e8f0);
    position: sticky; top: 0; background: var(--gv-surface, #ffffff); z-index: 2;
}
.survei-dlg-body { padding: 20px 24px; overflow-y: auto; max-height: calc(90vh - 135px); }
.survei-dlg-footer {
    display: flex; justify-content: flex-end; gap: 10px;
    padding: 14px 24px; border-top: 1px solid var(--gv-border, #e2e8f0);
    background: var(--gv-surface, #ffffff);
}
.survei-spec-grid {
    display: grid; grid-template-columns: repeat(auto-fit, minmax(150px, 1fr));
    gap: 10px; margin-bottom: 16px;
}
.survei-spec-box {
    padding: 11px 14px; border-radius: 12px;
    background: var(--gv-table-row-alt, #f8fafc); border: 1px solid var(--gv-border, #e2e8f0);
}
.survei-spec-label { font-size: 10.5px; font-weight: 700; text-transform: uppercase; color: #64748b; letter-spacing: 0.04em; }
.survei-spec-val { font-size: 13.5px; font-weight: 800; color: var(--gv-text, #0f172a); margin-top: 2px; }
.survei-note-box {
    padding: 13px 16px; border-radius: 12px; background: #fffbeb;
    border: 1px solid #fde68a; color: #78350f; font-size: 13px; margin-bottom: 18px;
}
.survei-foto-grid {
    display: grid; grid-template-columns: repeat(auto-fill, minmax(155px, 1fr)); gap: 12px;
}
.survei-foto-card {
    border-radius: 12px; overflow: hidden; border: 1px solid var(--gv-border, #e2e8f0);
    background: var(--gv-table-row-alt, #f8fafc); cursor: zoom-in;
}
.survei-foto-card img { width: 100%; height: 125px; object-fit: cover; display: block; }
.survei-foto-cap { padding: 8px 10px; font-size: 11.5px; font-weight: 600; color: var(--gv-text, #1e293b); }

dialog.foto-zoom-dialog {
    padding: 0; border: none; border-radius: 14px; background: transparent;
    max-width: 94vw; max-height: 92vh;
}
dialog.foto-zoom-dialog::backdrop { background: rgba(0, 0, 0, 0.85); }

[data-theme="dark"] .survei-tag { background: #0f172a; color: #cbd5e1; border-color: #334155; }
[data-theme="dark"] .survei-tag-hdd { background: #422006; color: #fde047; border-color: #854d0e; }
[data-theme="dark"] .survei-tag-cam { background: #172554; color: #93c5fd; border-color: #1e40af; }
[data-theme="dark"] .survei-tag-foto { background: #064e3b; color: #6ee7b7; border-color: #047857; }
[data-theme="dark"] .survei-note-box { background: #422006; border-color: #854d0e; color: #fef3c7; }
</style>

<div class="container-fluid mt-4 px-4 survei-page-wrap">
    <!-- Hero Header -->
    <div class="dashboard-hero">
        <div class="hero-content">
            <div class="hero-text">
                <h1 class="hero-title"><i class="bi bi-clipboard2-check-fill me-2"></i>Hasil Survei Teknisi</h1>
                <p class="hero-subtitle">Data kebutuhan barang, spesifikasi bangunan, dan foto titik pemasangan langsung dari Aplikasi Teknisi untuk pembuatan penawaran.</p>
            </div>
            <a href="../../dashboard.php" class="btn btn-hero-create">
                <i class="bi bi-arrow-left"></i> Dashboard Penawaran
            </a>
        </div>
    </div>

    <!-- Stats -->
    <div class="dashboard-stats" style="grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));">
        <div class="stat-card stat-total">
            <div class="stat-icon"><i class="bi bi-clipboard-data-fill"></i></div>
            <div class="stat-info">
                <span class="stat-number"><?php echo $totalSurvei; ?></span>
                <span class="stat-label">Total Hasil Survei</span>
            </div>
        </div>
        <div class="stat-card stat-draft">
            <div class="stat-icon"><i class="bi bi-hourglass-split"></i></div>
            <div class="stat-info">
                <span class="stat-number"><?php echo $pendingCount; ?></span>
                <span class="stat-label">Menunggu Penawaran</span>
            </div>
        </div>
        <div class="stat-card stat-approved">
            <div class="stat-icon"><i class="bi bi-file-earmark-check-fill"></i></div>
            <div class="stat-info">
                <span class="stat-number"><?php echo $quotedCount; ?></span>
                <span class="stat-label">Sudah Dibuat Penawaran</span>
            </div>
        </div>
    </div>

    <!-- Search & Filter -->
    <div class="dashboard-toolbar">
        <div class="toolbar-search">
            <span class="search-prefix-icon"><i class="bi bi-search"></i></span>
            <input type="text" id="surveiSearchInput" class="toolbar-search-input" placeholder="Cari customer, kode kegiatan, teknisi, atau jenis bangunan...">
        </div>
        <div class="toolbar-filters">
            <button type="button" class="filter-pill active" data-filter="ALL">Semua (<?php echo $totalSurvei; ?>)</button>
            <button type="button" class="filter-pill" data-filter="PENDING">Menunggu Penawaran (<?php echo $pendingCount; ?>)</button>
            <button type="button" class="filter-pill" data-filter="QUOTED">Sudah Dibuat Penawaran (<?php echo $quotedCount; ?>)</button>
        </div>
    </div>

    <!-- Table -->
    <div class="dashboard-table-card">
        <div class="table-responsive">
            <table class="table table-hover align-middle dashboard-table mb-0">
                <thead>
                    <tr>
                        <th>Kode &amp; Teknisi</th>
                        <th>Detail Customer</th>
                        <th>Detail Bangunan &amp; HDD</th>
                        <th>Kebutuhan &amp; Dokumentasi</th>
                        <th>Status Penawaran</th>
                        <th class="text-center">Aksi</th>
                    </tr>
                </thead>
                <tbody id="survei-table-body">
                    <?php if (!empty($surveys)): foreach ($surveys as $sid => $s): ?>
                        <?php
                        $isQuoted = $s['_is_quoted'];
                        $filterKey = $isQuoted ? 'QUOTED' : 'PENDING';
                        $itemCount = count($s['items']);
                        $fotoCount = count($s['fotos']);
                        $camCount = intval($s['jumlah_kamera']);
                        $phoneDigits = preg_replace('/[^0-9]/', '', (string)$s['telp_customer']);
                        $waPhone = $phoneDigits;
                        if (strpos($waPhone, '0') === 0) {
                            $waPhone = '62' . substr($waPhone, 1);
                        }
                        ?>
                        <tr class="main-row" data-status="<?php echo $filterKey; ?>">
                            <td>
                                <div class="fw-bold" style="font-size: 13px; color: var(--gv-text);">
                                    #<?php echo htmlspecialchars($s['kode_kegiatan']); ?>
                                </div>
                                <div style="font-size: 11.5px; color: var(--gv-text-secondary);">
                                    <i class="bi bi-person-badge me-1"></i><?php echo htmlspecialchars($s['nama_teknisi'] ?: ('Teknisi #' . $s['teknisi_id'])); ?>
                                </div>
                                <div style="font-size: 11px; color: var(--gv-text-muted); font-variant-numeric: tabular-nums;">
                                    <?php echo date('d M Y, H:i', strtotime($s['updated_at'])); ?> WIB
                                </div>
                            </td>
                            <td>
                                <div class="fw-bold" style="font-size: 13.5px; color: var(--gv-text);">
                                    <?php echo htmlspecialchars($s['nama_customer']); ?>
                                </div>
                                <?php if (!empty($s['telp_customer'])): ?>
                                    <div style="font-size: 11.5px;">
                                        <a href="https://wa.me/<?php echo htmlspecialchars($waPhone); ?>" target="_blank" style="color: #059669; text-decoration: none; font-weight: 600;">
                                            <i class="bi bi-whatsapp me-1"></i><?php echo htmlspecialchars($s['telp_customer']); ?>
                                        </a>
                                    </div>
                                <?php endif; ?>
                                <?php if (!empty($s['alamat_customer'])): ?>
                                    <div style="font-size: 11px; color: var(--gv-text-muted); max-width: 240px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis;" title="<?php echo htmlspecialchars($s['alamat_customer']); ?>">
                                        <?php echo htmlspecialchars($s['alamat_customer']); ?>
                                    </div>
                                <?php endif; ?>
                            </td>
                            <td>
                                <div class="fw-bold" style="font-size: 12.5px; color: var(--gv-text);">
                                    <?php echo htmlspecialchars($s['jenis_bangunan']); ?>
                                </div>
                                <div class="survei-building-tags">
                                    <span class="survei-tag">L: <?php echo htmlspecialchars($s['lebar_bangunan']); ?> × T: <?php echo htmlspecialchars($s['tinggi_bangunan']); ?></span>
                                    <span class="survei-tag"><?php echo htmlspecialchars($s['detail_lantai']); ?></span>
                                    <span class="survei-tag survei-tag-hdd"><i class="bi bi-device-hdd-fill"></i> HDD <?php echo htmlspecialchars($s['hdd']); ?></span>
                                </div>
                            </td>
                            <td>
                                <div class="survei-building-tags">
                                    <span class="survei-tag"><i class="bi bi-box-seam"></i> <?php echo $itemCount; ?> Barang</span>
                                    <?php if ($camCount > 0): ?>
                                        <span class="survei-tag survei-tag-cam"><i class="bi bi-camera-video-fill"></i> <?php echo $camCount; ?> Kamera</span>
                                    <?php endif; ?>
                                    <span class="survei-tag survei-tag-foto"><i class="bi bi-images"></i> <?php echo $fotoCount; ?> Foto Titik</span>
                                </div>
                                <?php if (!empty($s['catatan_khusus'])): ?>
                                    <div style="font-size: 11px; color: var(--gv-text-secondary); margin-top: 5px; max-width: 250px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis;" title="<?php echo htmlspecialchars($s['catatan_khusus']); ?>">
                                        <i class="bi bi-tools me-1"></i><?php echo htmlspecialchars($s['catatan_khusus']); ?>
                                    </div>
                                <?php endif; ?>
                            </td>
                            <td>
                                <?php if ($isQuoted): ?>
                                    <a href="../quotation/edit.php?id=<?php echo intval($s['quotation_id']); ?>" class="survei-status-quoted" title="Buka Penawaran">
                                        <i class="bi bi-check-circle-fill"></i>
                                        <?php echo htmlspecialchars($s['quotation_code'] ?: ('DRAFT-' . $s['quotation_id'])); ?>
                                    </a>
                                    <?php if (!empty($s['quoted_by_name'])): ?>
                                        <div style="font-size: 10.5px; color: var(--gv-text-muted); margin-top: 3px;">
                                            oleh <?php echo htmlspecialchars($s['quoted_by_name']); ?>
                                        </div>
                                    <?php endif; ?>
                                <?php else: ?>
                                    <span class="survei-status-pending">
                                        <i class="bi bi-clock-fill"></i> Belum Dibuat Penawaran
                                    </span>
                                <?php endif; ?>
                            </td>
                            <td class="text-center">
                                <div class="d-inline-flex align-items-center gap-2">
                                    <button type="button" class="btn-detail-survei" onclick="openSurveiDialog(<?php echo $sid; ?>)">
                                        <i class="bi bi-eye-fill"></i> Detail &amp; Foto
                                    </button>
                                    <a href="../quotation/create.php?survey_id=<?php echo $sid; ?>" class="btn-buat-penawaran">
                                        <i class="bi bi-file-earmark-plus-fill"></i>
                                        <?php echo $isQuoted ? 'Buat Ulang' : 'Buat Penawaran'; ?>
                                    </a>
                                </div>
                            </td>
                        </tr>
                    <?php endforeach; else: ?>
                        <tr>
                            <td colspan="6" class="text-center text-muted py-5">
                                <div class="empty-icon"><i class="bi bi-clipboard2-x" style="font-size: 2rem;"></i></div>
                                <p class="empty-text mt-2 mb-0">Belum ada data Hasil Survei Teknisi yang masuk.</p>
                            </td>
                        </tr>
                    <?php endif; ?>
                </tbody>
            </table>
        </div>
    </div>
</div>

<?php foreach ($surveys as $sid => $s): ?>
<dialog id="survei-dialog-<?php echo $sid; ?>" class="survei-dialog" aria-labelledby="survei-dlg-title-<?php echo $sid; ?>">
    <div class="survei-dlg-header">
        <div>
            <h5 id="survei-dlg-title-<?php echo $sid; ?>" class="mb-0 fw-bold" style="font-size: 16px;">
                Hasil Survei #<?php echo htmlspecialchars($s['kode_kegiatan']); ?> — <?php echo htmlspecialchars($s['nama_customer']); ?>
            </h5>
            <small style="color: #64748b;">
                Diinput oleh <strong><?php echo htmlspecialchars($s['nama_teknisi'] ?: ('Teknisi #' . $s['teknisi_id'])); ?></strong>
                pada <?php echo date('d M Y, H:i', strtotime($s['updated_at'])); ?> WIB
            </small>
        </div>
        <button type="button" class="btn-close" aria-label="Tutup" onclick="document.getElementById('survei-dialog-<?php echo $sid; ?>').close()"></button>
    </div>
    <div class="survei-dlg-body">
        <!-- 1 & 2. Detail Customer & Bangunan -->
        <h6 class="fw-bold mb-2" style="font-size: 13px;"><i class="bi bi-building me-1 text-warning"></i> 1 &amp; 2. Detail Customer &amp; Spesifikasi Bangunan</h6>
        <div class="survei-spec-grid">
            <div class="survei-spec-box">
                <div class="survei-spec-label">Nama Customer</div>
                <div class="survei-spec-val"><?php echo htmlspecialchars($s['nama_customer']); ?></div>
            </div>
            <div class="survei-spec-box">
                <div class="survei-spec-label">Jenis Bangunan</div>
                <div class="survei-spec-val"><?php echo htmlspecialchars($s['jenis_bangunan']); ?></div>
            </div>
            <div class="survei-spec-box">
                <div class="survei-spec-label">Lebar Bangunan</div>
                <div class="survei-spec-val"><?php echo htmlspecialchars($s['lebar_bangunan']); ?></div>
            </div>
            <div class="survei-spec-box">
                <div class="survei-spec-label">Tinggi Bangunan</div>
                <div class="survei-spec-val"><?php echo htmlspecialchars($s['tinggi_bangunan']); ?></div>
            </div>
            <div class="survei-spec-box">
                <div class="survei-spec-label">Detail Lantai</div>
                <div class="survei-spec-val"><?php echo htmlspecialchars($s['detail_lantai']); ?></div>
            </div>
            <div class="survei-spec-box">
                <div class="survei-spec-label">Kebutuhan HDD</div>
                <div class="survei-spec-val"><?php echo htmlspecialchars($s['hdd']); ?></div>
            </div>
        </div>

        <!-- 3. Detail Kebutuhan Barang -->
        <h6 class="fw-bold mb-2" style="font-size: 13px;"><i class="bi bi-box-seam me-1 text-primary"></i> 3. Detail Kebutuhan Barang (Katalog Quo)</h6>
        <div class="table-responsive mb-3">
            <table class="table table-sm table-bordered align-middle mb-0" style="font-size: 12.5px;">
                <thead class="table-light">
                    <tr>
                        <th class="text-center" style="width: 42px;">No</th>
                        <th>Kode</th>
                        <th>Nama Barang</th>
                        <th class="text-center" style="width: 90px;">Jumlah</th>
                        <th class="text-center" style="width: 85px;">Satuan</th>
                        <th class="text-end" style="width: 130px;">Harga Katalog</th>
                    </tr>
                </thead>
                <tbody>
                    <?php foreach ($s['items'] as $idx => $it): ?>
                    <tr>
                        <td class="text-center"><?php echo $idx + 1; ?></td>
                        <td><code><?php echo htmlspecialchars($it['kode_barang'] ?: '-'); ?></code></td>
                        <td class="fw-semibold"><?php echo htmlspecialchars($it['nama_barang']); ?></td>
                        <td class="text-center fw-bold"><?php echo intval($it['jumlah']); ?></td>
                        <td class="text-center"><?php echo htmlspecialchars($it['satuan']); ?></td>
                        <td class="text-end" style="font-variant-numeric: tabular-nums;">Rp <?php echo number_format((float)$it['harga_satuan'], 0, ',', '.'); ?></td>
                    </tr>
                    <?php endforeach; ?>
                </tbody>
            </table>
        </div>

        <!-- 4. Catatan Khusus -->
        <h6 class="fw-bold mb-2" style="font-size: 13px;"><i class="bi bi-tools me-1 text-danger"></i> 4. Catatan Khusus Instalasi</h6>
        <div class="survei-note-box">
            <?php echo !empty($s['catatan_khusus']) ? nl2br(htmlspecialchars($s['catatan_khusus'])) : '<em>Tidak ada catatan khusus instalasi.</em>'; ?>
        </div>

        <!-- 5. Dokumentasi / Foto Titik Kamera -->
        <h6 class="fw-bold mb-2" style="font-size: 13px;">
            <i class="bi bi-camera-fill me-1 text-success"></i>
            5. Dokumentasi / Foto Titik Pemasangan Kamera (<?php echo count($s['fotos']); ?> Foto<?php echo intval($s['jumlah_kamera']) > 0 ? ' • Target Minimal ' . intval($s['jumlah_kamera']) . ' Titik Kamera' : ''; ?>)
        </h6>
        <div class="survei-foto-grid">
            <?php foreach ($s['fotos'] as $fIdx => $ft): ?>
                <?php
                $imgRel = '../../assets/uploads/survei/' . rawurlencode($ft['foto_file']);
                $cap = trim((string)($ft['keterangan_titik'] ?? ''));
                $label = 'Titik #' . ($fIdx + 1) . ($cap !== '' ? ' — ' . $cap : '');
                ?>
                <div class="survei-foto-card" onclick="openFotoZoom('<?php echo htmlspecialchars($imgRel, ENT_QUOTES); ?>', '<?php echo htmlspecialchars($label, ENT_QUOTES); ?>')">
                    <img src="<?php echo htmlspecialchars($imgRel); ?>" alt="<?php echo htmlspecialchars($label); ?>" loading="lazy">
                    <div class="survei-foto-cap">
                        <span class="badge bg-dark me-1">Titik #<?php echo $fIdx + 1; ?></span>
                        <?php echo htmlspecialchars($cap !== '' ? $cap : 'Titik Kamera'); ?>
                    </div>
                </div>
            <?php endforeach; ?>
        </div>
    </div>
    <div class="survei-dlg-footer">
        <button type="button" class="btn-detail-survei" onclick="document.getElementById('survei-dialog-<?php echo $sid; ?>').close()">Tutup</button>
        <a href="../quotation/create.php?survey_id=<?php echo $sid; ?>" class="btn-buat-penawaran">
            <i class="bi bi-file-earmark-plus-fill"></i> Buat Penawaran dari Survei Ini
        </a>
    </div>
</dialog>
<?php endforeach; ?>

<dialog id="foto-zoom-dialog" class="foto-zoom-dialog" onclick="if(event.target===this)this.close()">
    <div style="position: relative; background: #0f172a; border-radius: 14px; overflow: hidden; padding: 10px;">
        <div class="d-flex justify-content-between align-items-center px-2 pb-2 text-white">
            <span id="foto-zoom-caption" class="fw-bold" style="font-size: 13px;"></span>
            <button type="button" class="btn btn-sm btn-light" onclick="document.getElementById('foto-zoom-dialog').close()">✕ Tutup</button>
        </div>
        <img id="foto-zoom-img" src="" alt="Preview Foto Titik" style="max-width: 88vw; max-height: 78vh; object-fit: contain; display: block; border-radius: 10px;">
    </div>
</dialog>

<script>
function openSurveiDialog(id) {
    const dlg = document.getElementById('survei-dialog-' + id);
    if (!dlg) return;
    if (!dlg.dataset.boundBackdrop) {
        dlg.addEventListener('click', function(e) {
            if (e.target === dlg) dlg.close();
        });
        dlg.dataset.boundBackdrop = '1';
    }
    dlg.showModal();
}

function openFotoZoom(src, caption) {
    const dlg = document.getElementById('foto-zoom-dialog');
    document.getElementById('foto-zoom-img').src = src;
    document.getElementById('foto-zoom-caption').textContent = caption;
    dlg.showModal();
}

document.addEventListener('DOMContentLoaded', function() {
    const searchInput = document.getElementById('surveiSearchInput');
    const filterButtons = document.querySelectorAll('.filter-pill');
    const rows = document.querySelectorAll('#survei-table-body tr.main-row');

    function applySurveiFilter() {
        const q = (searchInput.value || '').toLowerCase();
        const activeBtn = document.querySelector('.filter-pill.active');
        const filter = activeBtn ? activeBtn.getAttribute('data-filter') : 'ALL';

        rows.forEach(function(row) {
            const matchText = row.textContent.toLowerCase().includes(q);
            const st = row.getAttribute('data-status');
            const matchStatus = (filter === 'ALL' || st === filter);
            row.style.display = (matchText && matchStatus) ? '' : 'none';
        });
    }

    searchInput.addEventListener('input', applySurveiFilter);
    filterButtons.forEach(function(btn) {
        btn.addEventListener('click', function() {
            filterButtons.forEach(function(b) { b.classList.remove('active'); });
            this.classList.add('active');
            applySurveiFilter();
        });
    });
});
</script>

<?php include '../../includes/footer.php'; ?>
