<?php
// Menggunakan file header dan footer yang Anda tentukan
include '../../includes/db.php';
require_once '../../includes/survei_schema.php';
ensureSurveiTeknisiSchema($conn);
include '../../includes/header-create.php';

if (!isset($_SESSION['user_id'])) {
    header('Location: ../../login.php');
    exit();
}

$surveyId = isset($_GET['survey_id']) ? (int)$_GET['survey_id'] : 0;
$prefillSurvei = null;
$prefillItems = [];
$prefillFotos = [];
$prefillCustomerId = 0;
$prefillCustomerText = '';
$prefillNotes = '';

if ($surveyId > 0) {
    $stSv = $conn->prepare("SELECT * FROM survei_teknisi WHERE id = ? LIMIT 1");
    $stSv->bind_param('i', $surveyId);
    $stSv->execute();
    $prefillSurvei = $stSv->get_result()->fetch_assoc();
    $stSv->close();

    if ($prefillSurvei) {
        // Resolve or auto-create customer in quo.customer so Aulia can immediately save quotation
        $svName = trim((string)$prefillSurvei['nama_customer']);
        $svPhone = trim((string)$prefillSurvei['telp_customer']);
        $svAddr = trim((string)($prefillSurvei['alamat_customer'] ?? ''));
        $phoneDigits = preg_replace('/[^0-9]/', '', $svPhone);
        $phoneTail = strlen($phoneDigits) >= 8 ? substr($phoneDigits, -8) : '';

        if ($svName !== '') {
            if ($phoneTail !== '') {
                $likePhone = '%' . $phoneTail;
                $stFindC = $conn->prepare(
                    "SELECT id, name, phone_number, store_name
                     FROM customer
                     WHERE deleted_at IS NULL
                       AND (LOWER(TRIM(name)) = LOWER(?) OR REPLACE(REPLACE(REPLACE(phone_number,'-',''),' ',''),'+','') LIKE ?)
                     ORDER BY (CASE WHEN LOWER(TRIM(name)) = LOWER(?) THEN 0 ELSE 1 END) ASC, id DESC
                     LIMIT 1"
                );
                $stFindC->bind_param('sss', $svName, $likePhone, $svName);
            } else {
                $stFindC = $conn->prepare(
                    "SELECT id, name, phone_number, store_name
                     FROM customer
                     WHERE deleted_at IS NULL AND LOWER(TRIM(name)) = LOWER(?)
                     ORDER BY id DESC LIMIT 1"
                );
                $stFindC->bind_param('s', $svName);
            }
            if ($stFindC) {
                $stFindC->execute();
                if ($cRow = $stFindC->get_result()->fetch_assoc()) {
                    $prefillCustomerId = (int)$cRow['id'];
                    $prefillCustomerText = $cRow['name'];
                    if (!empty($cRow['store_name'])) {
                        $prefillCustomerText .= ' - ' . $cRow['store_name'];
                    }
                    if (!empty($cRow['phone_number'])) {
                        $prefillCustomerText .= ' (' . $cRow['phone_number'] . ')';
                    }
                }
                $stFindC->close();
            }

            if ($prefillCustomerId <= 0) {
                $autoKet = 'Auto-sync dari Survei Teknisi #' . $prefillSurvei['kode_kegiatan'];
                $emptyStr = '';
                $stInsC = $conn->prepare("INSERT INTO customer (name, store_name, ket, address, email, phone_number) VALUES (?, ?, ?, ?, ?, ?)");
                if ($stInsC) {
                    $stInsC->bind_param('ssssss', $svName, $emptyStr, $autoKet, $svAddr, $emptyStr, $svPhone);
                    if ($stInsC->execute()) {
                        $prefillCustomerId = (int)$stInsC->insert_id;
                        $prefillCustomerText = $svName . ($svPhone !== '' ? " ($svPhone)" : '');
                    }
                    $stInsC->close();
                }
            }
        }

        $stIt = $conn->prepare(
            "SELECT si.*,
                    COALESCE(b.kategori, si.nama_barang) AS resolved_name,
                    COALESCE(b.`desc`, si.deskripsi_barang) AS resolved_desc,
                    COALESCE(b.price, si.harga_satuan) AS resolved_price
             FROM survei_teknisi_items si
             LEFT JOIN barang b ON si.barang_id = b.id AND b.deleted_at IS NULL
             WHERE si.survei_id = ?
             ORDER BY si.urutan ASC, si.id ASC"
        );
        $stIt->bind_param('i', $surveyId);
        $stIt->execute();
        $resIt = $stIt->get_result();
        while ($itRow = $resIt->fetch_assoc()) {
            $prefillItems[] = $itRow;
        }
        $stIt->close();

        $stFt = $conn->prepare("SELECT * FROM survei_teknisi_fotos WHERE survei_id = ? ORDER BY urutan ASC, id ASC");
        $stFt->bind_param('i', $surveyId);
        $stFt->execute();
        $resFt = $stFt->get_result();
        while ($ftRow = $resFt->fetch_assoc()) {
            $prefillFotos[] = $ftRow;
        }
        $stFt->close();

        $noteLines = [];
        $noteLines[] = 'Ref. Survei #' . $prefillSurvei['kode_kegiatan']
            . ' (' . $prefillSurvei['jenis_bangunan']
            . ', ' . $prefillSurvei['lebar_bangunan'] . ' x ' . $prefillSurvei['tinggi_bangunan']
            . ', ' . $prefillSurvei['detail_lantai']
            . ', HDD ' . $prefillSurvei['hdd'] . ')';
        if (!empty($prefillSurvei['catatan_khusus'])) {
            $noteLines[] = 'Catatan Survei: ' . trim((string)$prefillSurvei['catatan_khusus']);
        }
        $prefillNotes = implode("\n", $noteLines);
    }
}
?>

<div class="container-fluid mt-4 px-4" id="create-quotation-page">
    <!-- Page Header -->
    <div class="gv-page-header">
        <div class="gv-page-header-left">
            <h1 class="gv-page-title">
                <i class="bi bi-file-earmark-plus"></i>
                <?php echo $prefillSurvei ? ('Buat Penawaran dari Survei #' . htmlspecialchars($prefillSurvei['kode_kegiatan'])) : 'Buat Penawaran Baru'; ?>
            </h1>
            <p class="gv-page-subtitle">
                <?php echo $prefillSurvei
                    ? ('Kebutuhan barang & customer dari hasil survei teknisi ' . htmlspecialchars($prefillSurvei['nama_teknisi'] ?: '') . ' sudah terisi otomatis')
                    : 'Isi detail penawaran dan tambahkan barang untuk customer Anda'; ?>
            </p>
        </div>
        <a href="<?php echo $prefillSurvei ? '../survei/index.php' : '../../dashboard.php'; ?>" class="gv-btn-back">
            <i class="bi bi-arrow-left"></i> Kembali
        </a>
    </div>

    <?php if ($prefillSurvei): ?>
    <div class="gv-form-card mb-4" style="border:1.5px solid #fcd34d;">
        <div class="gv-form-card-header d-flex justify-content-between align-items-center" style="background:linear-gradient(135deg,#fffbeb,#fef3c7);color:#78350f;">
            <span><i class="bi bi-clipboard2-check-fill me-1"></i> Referensi Hasil Survei Teknisi (#<?php echo htmlspecialchars($prefillSurvei['kode_kegiatan']); ?>)</span>
            <span style="font-size:12px;font-weight:700;">Teknisi: <?php echo htmlspecialchars($prefillSurvei['nama_teknisi'] ?: ('#' . $prefillSurvei['teknisi_id'])); ?></span>
        </div>
        <div class="gv-form-card-body">
            <div class="row g-3 mb-2">
                <div class="col-md-2 col-6">
                    <small class="text-muted d-block fw-bold text-uppercase" style="font-size:10.5px;">Customer</small>
                    <strong style="font-size:13px;"><?php echo htmlspecialchars($prefillSurvei['nama_customer']); ?></strong>
                </div>
                <div class="col-md-2 col-6">
                    <small class="text-muted d-block fw-bold text-uppercase" style="font-size:10.5px;">Jenis Bangunan</small>
                    <strong style="font-size:13px;"><?php echo htmlspecialchars($prefillSurvei['jenis_bangunan']); ?></strong>
                </div>
                <div class="col-md-3 col-6">
                    <small class="text-muted d-block fw-bold text-uppercase" style="font-size:10.5px;">Ukuran (Lebar × Tinggi)</small>
                    <strong style="font-size:13px;"><?php echo htmlspecialchars($prefillSurvei['lebar_bangunan']); ?> × <?php echo htmlspecialchars($prefillSurvei['tinggi_bangunan']); ?></strong>
                </div>
                <div class="col-md-2 col-6">
                    <small class="text-muted d-block fw-bold text-uppercase" style="font-size:10.5px;">Jumlah Lantai</small>
                    <strong style="font-size:13px;"><?php echo htmlspecialchars($prefillSurvei['detail_lantai']); ?></strong>
                </div>
                <div class="col-md-3 col-12">
                    <small class="text-muted d-block fw-bold text-uppercase" style="font-size:10.5px;">HDD &amp; Titik Kamera</small>
                    <strong style="font-size:13px;">HDD <?php echo htmlspecialchars($prefillSurvei['hdd']); ?> • <?php echo count($prefillFotos); ?> Foto Titik</strong>
                </div>
            </div>
            <?php if (!empty($prefillSurvei['catatan_khusus'])): ?>
            <div style="padding:10px 14px;border-radius:10px;background:#fffbeb;border:1px solid #fde68a;color:#78350f;font-size:12.5px;margin-top:8px;">
                <strong><i class="bi bi-tools me-1"></i>Catatan Khusus Instalasi:</strong>
                <?php echo nl2br(htmlspecialchars($prefillSurvei['catatan_khusus'])); ?>
            </div>
            <?php endif; ?>
            <?php if (!empty($prefillFotos)): ?>
            <div style="display:flex;gap:10px;overflow-x:auto;padding-top:12px;">
                <?php foreach ($prefillFotos as $fIdx => $ft): ?>
                    <?php
                    $fUrl = '../../assets/uploads/survei/' . rawurlencode($ft['foto_file']);
                    $fCap = trim((string)($ft['keterangan_titik'] ?? ''));
                    ?>
                    <a href="<?php echo htmlspecialchars($fUrl); ?>" target="_blank" style="text-decoration:none;flex:0 0 132px;border:1px solid #e2e8f0;border-radius:10px;overflow:hidden;background:#f8fafc;">
                        <img src="<?php echo htmlspecialchars($fUrl); ?>" alt="Titik <?php echo $fIdx + 1; ?>" loading="lazy" style="width:132px;height:86px;object-fit:cover;display:block;">
                        <div style="padding:5px 8px;font-size:10.5px;font-weight:700;color:#1e293b;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">
                            #<?php echo $fIdx + 1; ?> <?php echo htmlspecialchars($fCap !== '' ? $fCap : 'Titik Kamera'); ?>
                        </div>
                    </a>
                <?php endforeach; ?>
            </div>
            <?php endif; ?>
        </div>
    </div>
    <?php endif; ?>

    <form id="quotation-form" onsubmit="return false;">
        <div class="row g-4">
            <div class="col-xl-9 col-lg-12">
                <!-- Customer & Issuer Section -->
                <div class="gv-form-card">
                    <div class="gv-form-card-header">
                        <i class="bi bi-person-vcard"></i> Informasi Penawaran
                    </div>
                    <div class="gv-form-card-body">
                        <div class="row g-3">
                            <div class="col-md-6">
                                <label for="customer" class="gv-form-label">Pilih Customer <span class="text-danger">*</span></label>
                                <select id="customer" name="customer_id" class="form-select" required>
                                    <?php if ($prefillCustomerId > 0): ?>
                                        <option value="<?php echo $prefillCustomerId; ?>" selected><?php echo htmlspecialchars($prefillCustomerText); ?></option>
                                    <?php endif; ?>
                                </select>
                            </div>
                            <div class="col-md-6">
                                <label for="issuer" class="gv-form-label">Diterbitkan oleh <span class="text-danger">*</span></label>
                                <select id="issuer" name="issuer" class="form-select" required>
                                    <option value="Loewix">Loewix (Tanpa PPN)</option>
                                    <option value="CV">CV (Dengan PPN 11%)</option>
                                </select>
                            </div>
                        </div>
                    </div>
                </div>

                <input type="hidden" id="quotation_id" name="quotation_id" value="">
                <input type="hidden" id="survey_id" name="survey_id" value="<?php echo $prefillSurvei ? (int)$prefillSurvei['id'] : ''; ?>">

                <!-- Items Section -->
                <div class="gv-form-card">
                    <div class="gv-form-card-header d-flex justify-content-between align-items-center">
                        <span><i class="bi bi-box-seam"></i> Daftar Barang</span>
                        <button type="button" class="gv-btn-add-item" data-bs-toggle="modal" data-bs-target="#addItemModal">
                            <i class="bi bi-plus-circle"></i> Tambah Barang
                        </button>
                    </div>
                    <div class="gv-form-card-body p-0">
                        <div class="table-responsive">
                            <table class="table table-bordered gv-items-table" id="quotation-items-table">
                                <colgroup><col style="width: 30px;"><col style="width: 40px;"><col style="width: auto;"><col style="width: 60px;"><col style="width: 130px;"><col style="width: 160px;"><col style="width: 140px;"><col style="width: 46px;"></colgroup>
                                <thead>
                                    <tr>
                                        <th class="text-center" style="width:30px;"></th>
                                        <th class="text-center">No</th>
                                        <th>Nama Barang</th>
                                        <th class="text-center">Qty</th>
                                        <th class="text-end">Harga Satuan</th>
                                        <th class="text-center">Diskon</th>
                                        <th class="text-end">Total</th>
                                        <th class="text-center">Aksi</th>
                                    </tr>
                                </thead>
                                <tbody>
                                    <?php foreach ($prefillItems as $idx => $pItem): ?>
                                    <tr data-item-id="<?php echo htmlspecialchars((string)($pItem['barang_id'] ?? '')); ?>">
                                        <td class="text-center drag-handle" style="cursor: grab; vertical-align: middle;"><i class="bi bi-grip-vertical" style="font-size: 16px; color: #94a3b8;"></i></td>
                                        <td class="text-center row-number"><?php echo $idx + 1; ?></td>
                                        <td>
                                            <input type="text" class="form-control form-control-sm item-name" value="<?php echo htmlspecialchars((string)$pItem['resolved_name']); ?>">
                                            <textarea class="form-control form-control-sm mt-1 item-desc" style="font-size:10px;" disabled><?php echo htmlspecialchars((string)($pItem['resolved_desc'] ?? '')); ?></textarea>
                                        </td>
                                        <td class="text-center"><input type="number" class="form-control form-control-sm quantity text-center" value="<?php echo max(1, (int)$pItem['jumlah']); ?>" min="1"></td>
                                        <td class="text-center"><input type="number" class="form-control form-control-sm price text-center" value="<?php echo (float)$pItem['resolved_price']; ?>" min="0"></td>
                                        <td>
                                            <div class="input-group input-group-sm">
                                                <input type="number" class="form-control discount-value text-center" value="0" min="0">
                                                <select class="form-select discount-type" style="flex-grow:0; width:44px;">
                                                    <option value="AMOUNT">Rp</option>
                                                    <option value="PERCENT">%</option>
                                                </select>
                                            </div>
                                        </td>
                                        <td class="text-center row-total fw-bold"></td>
                                        <td class="text-center"><button type="button" class="btn btn-danger btn-sm remove-item-btn">X</button></td>
                                    </tr>
                                    <?php endforeach; ?>
                                </tbody>
                            </table>
                        </div>
                    </div>
                </div>
            </div>

            <div class="col-xl-3 col-lg-12">
                <div class="gv-summary-card sticky-top" id="summary-card" style="top: 80px;">
                    <div class="gv-summary-header">
                        <i class="bi bi-receipt-cutoff"></i> Ringkasan Penawaran
                    </div>
                    <div class="gv-summary-body">
                        <div class="mb-3">
                            <label for="notes" class="gv-form-label">Catatan Penawaran</label>
                            <textarea id="notes" name="notes" class="form-control gv-textarea" rows="3" placeholder="Contoh: Harga berlaku selama 14 hari"><?php echo htmlspecialchars($prefillNotes); ?></textarea>
                        </div>

                        <div class="gv-summary-divider"></div>

                        <div class="gv-summary-row">
                            <span class="gv-summary-label">Subtotal</span>
                            <span class="gv-summary-value" id="summary-subtotal">Rp 0</span>
                        </div>

                        <div class="gv-summary-row">
                            <span class="gv-summary-label">Diskon Tambahan</span>
                        </div>
                        <div class="gv-discount-input">
                            <select class="form-select gv-discount-select" id="overall-discount-type">
                                <option value="AMOUNT">Rp</option>
                                <option value="PERCENT">%</option>
                            </select>
                            <input type="number" id="overall-discount-value" class="form-control gv-discount-value" value="0" min="0">
                        </div>

                        <div class="gv-summary-row mt-3">
                            <span class="gv-summary-label">PPN (11%)</span>
                            <span class="gv-summary-value" id="summary-ppn">Rp 0</span>
                        </div>

                        <div class="gv-summary-divider"></div>

                        <div class="gv-grand-total-row">
                            <span class="gv-grand-total-label">Grand Total</span>
                            <span class="gv-grand-total-value" id="summary-grandtotal">Rp 0</span>
                        </div>

                        <div class="gv-summary-divider"></div>

                        <div class="gv-action-buttons">
                            <button type="button" id="save-draft-btn" class="gv-btn-draft">
                                <i class="bi bi-file-earmark-arrow-down"></i> Simpan sebagai DRAFT
                            </button>
                            <button type="button" id="save-final-btn" class="gv-btn-finalize">
                                <i class="bi bi-check-circle"></i> Simpan & Finalisasi
                            </button>
                        </div>
                    </div>
                </div>
            </div>
        </div>
    </form>
</div>

<div class="modal fade" id="addItemModal" tabindex="-1">
  <div class="modal-dialog modal-lg">
    <div class="modal-content" style="border-radius: 16px; overflow: hidden; border: none;">
      <div class="modal-header" style="background: #fafbfc; border-bottom: 1px solid rgba(0,0,0,0.06); padding: 16px 24px;">
        <h5 class="modal-title" style="font-family: 'Plus Jakarta Sans', sans-serif; font-weight: 700; font-size: 15px; display: flex; align-items: center; gap: 8px;"><i class="bi bi-search" style="color: var(--gv-primary);"></i> Pilih Barang</h5>
        <button type="button" class="btn-close" data-bs-dismiss="modal"></button>
      </div>
      <div class="modal-body" style="padding: 24px;">
        <select id="item-selector" class="form-select" style="width: 100%;"></select>
      </div>
      <div class="modal-footer" style="border-top: 1px solid rgba(0,0,0,0.06); padding: 16px 24px; gap: 8px;">
        <button type="button" class="gv-btn-draft" data-bs-dismiss="modal" style="width: auto; padding: 10px 20px;">Batal</button>
        <button type="button" class="gv-btn-finalize" id="add-item-btn" style="width: auto; padding: 10px 20px;"><i class="bi bi-plus-circle"></i> Tambahkan ke Penawaran</button>
      </div>
    </div>
  </div>
</div>

<?php 
// Menggunakan file footer yang Anda tentukan
include '../../includes/footer-create.php'; 
?>

<script>
$(document).ready(function() {
    // Inisialisasi Select2 untuk Customer
    $('#customer').select2({
        theme: 'bootstrap-5',
        placeholder: 'Ketik untuk mencari customer...',
        minimumInputLength: 2,
        ajax: {
            url: '/quo/pages/quotation/ajax_search_customer.php',
            dataType: 'json',
            delay: 250,
            data: function (params) { return { term: params.term }; },
            processResults: function (data) { return { results: data.results }; },
            cache: true
        }
    });

    // Inisialisasi Select2 untuk Barang di dalam Modal
    $('#item-selector').select2({
        theme: 'bootstrap-5',
        placeholder: 'Ketik kode, nama, atau deskripsi barang...',
        minimumInputLength: 2,
        dropdownParent: $('#addItemModal'), 
        ajax: {
            url: '/quo/pages/quotation/ajax_search_item.php',
            dataType: 'json',
            delay: 250,
            data: function (params) { return { term: params.term }; },
            processResults: function (data) {
                return {
                    results: $.map(data.results, function (item) {
                        return {
                            text: item.text, id: item.id, price: item.price,
                            name: item.name, desc: item.desc, unit: item.unit
                        }
                    })
                };
            },
            cache: true
        }
    });
    
    // --- INI ADALAH PERBAIKAN FINAL ---
    $('#item-selector').on('select2:select', function (e) {
        var data = e.params.data;
        // Cari elemen <option> yang sedang dipilih di dalam <select>
        var selectedOption = $(this).find('option:selected');
        
        // Tempelkan semua data (harga, nama, dll) ke atribut data-*
        // dari elemen <option> tersebut.
        selectedOption.data('price', data.price);
        selectedOption.data('name', data.name);
        selectedOption.data('desc', data.desc);
        selectedOption.data('unit', data.unit);
    });
});
</script>