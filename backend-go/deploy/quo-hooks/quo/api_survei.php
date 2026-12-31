<?php
/**
 * quo/api_survei.php
 * Endpoint REST/Multipart untuk Aplikasi Teknisi & Web Quotation (quo.id-giti.com):
 * 1) GET  ?action=catalog[&q=...]       -> Ambil data master barang live dari quo.id-giti.com
 * 2) GET  ?action=get_detail&kode=...   -> Ambil detail hasil survei berdasarkan kode kegiatan jadwal
 * 3) POST action=submit_mobile          -> Simpan / perbarui Form Survei Teknisi beserta foto titik kamera
 */

header('Content-Type: application/json; charset=utf-8');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, Authorization, X-Requested-With');
header('Cache-Control: no-store, no-cache, must-revalidate, max-age=0');

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') {
    http_response_code(200);
    echo json_encode(['success' => true]);
    exit;
}

ob_start();
require_once __DIR__ . '/includes/db.php';
$includeNoise = ob_get_clean();
if (!isset($conn) || !($conn instanceof mysqli) || $conn->connect_error) {
    http_response_code(500);
    echo json_encode([
        'success' => false,
        'message' => 'Koneksi database Quotation gagal.',
    ]);
    exit;
}

$conn->set_charset('utf8mb4');
require_once __DIR__ . '/includes/survei_schema.php';
ensureSurveiTeknisiSchema($conn);

function surveiBaseHostUrl(): string
{
    $https = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off')
        || (($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '') === 'https')
        || (($_SERVER['SERVER_PORT'] ?? '') == 443);
    $scheme = $https ? 'https' : 'http';
    $host = $_SERVER['HTTP_HOST'] ?? 'quo.id-giti.com';
    return $scheme . '://' . $host;
}

function surveiSaveUploadedFoto(string $fieldName, string $safePrefix): ?string
{
    if (!isset($_FILES[$fieldName]) || $_FILES[$fieldName]['error'] !== UPLOAD_ERR_OK) {
        return null;
    }
    $tmp = $_FILES[$fieldName]['tmp_name'] ?? '';
    if ($tmp === '' || !is_uploaded_file($tmp)) {
        return null;
    }
    $origName = $_FILES[$fieldName]['name'] ?? 'foto.jpg';
    $ext = strtolower(pathinfo($origName, PATHINFO_EXTENSION));
    $allowed = ['jpg', 'jpeg', 'png', 'webp', 'heic', 'heif'];
    if (!in_array($ext, $allowed, true)) {
        $ext = 'jpg';
    }

    $uploadDir = __DIR__ . '/assets/uploads/survei';
    if (!is_dir($uploadDir)) {
        @mkdir($uploadDir, 0755, true);
    }

    $filename = $safePrefix . '_' . date('Ymd_His') . '_' . bin2hex(random_bytes(3)) . '.' . $ext;
    $dest = $uploadDir . '/' . $filename;
    if (!move_uploaded_file($tmp, $dest)) {
        return null;
    }
    @chmod($dest, 0644);
    return $filename;
}

$action = trim((string)($_GET['action'] ?? $_POST['action'] ?? ''));

// ─── 1. LIVE PRODUCT CATALOG FROM QUO.ID-GITI.COM ────────────────────
if ($action === 'catalog') {
    $q = trim((string)($_GET['q'] ?? ''));
    $baseUrl = surveiBaseHostUrl();

    if ($q !== '') {
        $like = '%' . $q . '%';
        $stmt = $conn->prepare(
            "SELECT id, code, kategori, `desc`, price, satuan, image
             FROM barang
             WHERE deleted_at IS NULL
               AND (kategori LIKE ? OR code LIKE ? OR `desc` LIKE ?)
             ORDER BY kategori ASC
             LIMIT 250"
        );
        $stmt->bind_param('sss', $like, $like, $like);
        $stmt->execute();
        $res = $stmt->get_result();
    } else {
        $res = $conn->query(
            "SELECT id, code, kategori, `desc`, price, satuan, image
             FROM barang
             WHERE deleted_at IS NULL
             ORDER BY kategori ASC"
        );
    }

    $items = [];
    if ($res) {
        while ($row = $res->fetch_assoc()) {
            $name = trim((string)($row['kategori'] ?? ''));
            if ($name === '') {
                continue;
            }
            $desc = trim((string)($row['desc'] ?? ''));
            $code = trim((string)($row['code'] ?? ''));
            $unit = trim((string)($row['satuan'] ?? 'UNIT')) ?: 'UNIT';
            $img = trim((string)($row['image'] ?? ''));
            $camUnits = surveiEstimateCameraUnitsPerItem($name, $desc);

            $items[] = [
                'id'           => intval($row['id']),
                'code'         => $code,
                'name'         => $name,
                'desc'         => $desc,
                'unit'         => $unit,
                'price'        => floatval($row['price'] ?? 0),
                'camera_units' => $camUnits,
                'image_url'    => $img !== '' ? ($baseUrl . '/quo/assets/uploads/barang/' . rawurlencode($img)) : '',
            ];
        }
    }
    if (isset($stmt) && $stmt instanceof mysqli_stmt) {
        $stmt->close();
    }

    echo json_encode([
        'success' => true,
        'count'   => count($items),
        'items'   => $items,
    ], JSON_UNESCAPED_UNICODE);
    exit;
}

// ─── 2. GET SURVEY DETAIL BY KODE KEGIATAN ───────────────────────────
if ($action === 'get_detail') {
    $kode = trim((string)($_GET['kode'] ?? ''));
    if ($kode === '') {
        http_response_code(400);
        echo json_encode(['success' => false, 'message' => 'Kode kegiatan wajib diisi.']);
        exit;
    }

    $stmt = $conn->prepare(
        "SELECT s.*, q.quotation_code, q.status AS quotation_status
         FROM survei_teknisi s
         LEFT JOIN quotations q ON s.quotation_id = q.id AND q.deleted_at IS NULL
         WHERE s.kode_kegiatan = ?
         LIMIT 1"
    );
    $stmt->bind_param('s', $kode);
    $stmt->execute();
    $survei = $stmt->get_result()->fetch_assoc();
    $stmt->close();

    if (!$survei) {
        echo json_encode([
            'success'    => true,
            'has_survei' => false,
            'survei'     => null,
            'items'      => [],
            'fotos'      => [],
        ]);
        exit;
    }

    $surveiId = intval($survei['id']);
    $baseUrl = surveiBaseHostUrl();

    $items = [];
    $stItems = $conn->prepare("SELECT * FROM survei_teknisi_items WHERE survei_id = ? ORDER BY urutan ASC, id ASC");
    $stItems->bind_param('i', $surveiId);
    $stItems->execute();
    $resIt = $stItems->get_result();
    while ($it = $resIt->fetch_assoc()) {
        $items[] = [
            'id'               => intval($it['id']),
            'urutan'           => intval($it['urutan']),
            'barang_id'        => $it['barang_id'] !== null ? intval($it['barang_id']) : null,
            'kode_barang'      => (string)$it['kode_barang'],
            'nama_barang'      => (string)$it['nama_barang'],
            'deskripsi_barang' => (string)($it['deskripsi_barang'] ?? ''),
            'satuan'           => (string)($it['satuan'] ?: 'UNIT'),
            'harga_satuan'     => floatval($it['harga_satuan']),
            'jumlah'           => intval($it['jumlah']),
            'camera_units'     => intval($it['camera_units']),
        ];
    }
    $stItems->close();

    $fotos = [];
    $stFoto = $conn->prepare("SELECT * FROM survei_teknisi_fotos WHERE survei_id = ? ORDER BY urutan ASC, id ASC");
    $stFoto->bind_param('i', $surveiId);
    $stFoto->execute();
    $resFt = $stFoto->get_result();
    while ($ft = $resFt->fetch_assoc()) {
        $file = (string)$ft['foto_file'];
        $fotos[] = [
            'id'               => intval($ft['id']),
            'urutan'           => intval($ft['urutan']),
            'foto_file'        => $file,
            'foto_url'         => $baseUrl . '/quo/assets/uploads/survei/' . rawurlencode($file),
            'keterangan_titik' => (string)($ft['keterangan_titik'] ?? ''),
        ];
    }
    $stFoto->close();

    $survei['id'] = $surveiId;
    $survei['kegiatan_id'] = intval($survei['kegiatan_id']);
    $survei['jadwal_customer_id'] = intval($survei['jadwal_customer_id']);
    $survei['teknisi_id'] = intval($survei['teknisi_id']);
    $survei['jumlah_kamera'] = intval($survei['jumlah_kamera']);
    $survei['jumlah_foto'] = count($fotos);
    $survei['quotation_id'] = $survei['quotation_id'] !== null ? intval($survei['quotation_id']) : null;

    echo json_encode([
        'success'    => true,
        'has_survei' => true,
        'survei'     => $survei,
        'items'      => $items,
        'fotos'      => $fotos,
    ], JSON_UNESCAPED_UNICODE);
    exit;
}

// ─── 3. SUBMIT / UPDATE SURVEY FROM MOBILE APP ───────────────────────
if ($action === 'submit_mobile' && ($_SERVER['REQUEST_METHOD'] ?? '') === 'POST') {
    $kode = trim((string)($_POST['kode_kegiatan'] ?? $_POST['kode'] ?? ''));
    $kegiatanId = intval($_POST['kegiatan_id'] ?? 0);
    $jadwalCustomerId = intval($_POST['jadwal_customer_id'] ?? $_POST['customer_id'] ?? 0);
    $teknisiId = intval($_POST['teknisi_id'] ?? 0);
    $namaTeknisi = trim((string)($_POST['nama_teknisi'] ?? ''));

    // Section 1: Detail Customer
    $namaCustomer = trim((string)($_POST['nama_customer'] ?? ''));
    $telpCustomer = trim((string)($_POST['telp_customer'] ?? ''));
    $alamatCustomer = trim((string)($_POST['alamat_customer'] ?? ''));

    // Section 2: Detail Bangunan
    $jenisBangunan = trim((string)($_POST['jenis_bangunan'] ?? ''));
    $lebarBangunan = trim((string)($_POST['lebar_bangunan'] ?? ''));
    $tinggiBangunan = trim((string)($_POST['tinggi_bangunan'] ?? ''));
    $detailLantai = trim((string)($_POST['detail_lantai'] ?? ''));
    $hdd = trim((string)($_POST['hdd'] ?? ''));

    // Section 4: Catatan Khusus
    $catatanKhusus = trim((string)($_POST['catatan_khusus'] ?? ''));

    if ($kode === '') {
        http_response_code(400);
        echo json_encode(['success' => false, 'message' => 'Kode kegiatan survei tidak valid.']);
        exit;
    }
    if ($namaCustomer === '') {
        http_response_code(400);
        echo json_encode(['success' => false, 'message' => 'Nama customer wajib diisi.']);
        exit;
    }
    if ($jenisBangunan === '' || $lebarBangunan === '' || $tinggiBangunan === '' || $detailLantai === '' || $hdd === '') {
        http_response_code(400);
        echo json_encode([
            'success' => false,
            'message' => 'Detail bangunan (Jenis Bangunan, Lebar, Tinggi, Jumlah Lantai, dan HDD) wajib dilengkapi.',
        ]);
        exit;
    }

    // Section 3: Detail Kebutuhan (barang dari quo.id-giti.com)
    $rawItems = json_decode((string)($_POST['items_json'] ?? '[]'), true);
    if (!is_array($rawItems) || count($rawItems) === 0) {
        http_response_code(400);
        echo json_encode([
            'success' => false,
            'message' => 'Detail kebutuhan barang wajib dipilih minimal 1 barang dari katalog Quotation.',
        ]);
        exit;
    }

    $normalizedItems = [];
    $detectedCameras = 0;

    $stmtBarang = $conn->prepare("SELECT id, code, kategori, `desc`, price, satuan FROM barang WHERE id = ? LIMIT 1");
    foreach ($rawItems as $idx => $rawIt) {
        if (!is_array($rawIt)) {
            continue;
        }
        $barangId = isset($rawIt['barang_id']) && intval($rawIt['barang_id']) > 0 ? intval($rawIt['barang_id']) : null;
        $qty = max(1, intval($rawIt['jumlah'] ?? $rawIt['qty'] ?? 1));
        $namaBarang = trim((string)($rawIt['nama_barang'] ?? $rawIt['name'] ?? ''));
        $kodeBarang = trim((string)($rawIt['kode_barang'] ?? $rawIt['code'] ?? ''));
        $descBarang = trim((string)($rawIt['deskripsi_barang'] ?? $rawIt['desc'] ?? ''));
        $satuan = trim((string)($rawIt['satuan'] ?? $rawIt['unit'] ?? 'UNIT')) ?: 'UNIT';
        $harga = floatval($rawIt['harga_satuan'] ?? $rawIt['price'] ?? 0);

        if ($barangId !== null && $stmtBarang) {
            $stmtBarang->bind_param('i', $barangId);
            $stmtBarang->execute();
            if ($bRow = $stmtBarang->get_result()->fetch_assoc()) {
                $namaBarang = trim((string)($bRow['kategori'] ?? $namaBarang)) ?: $namaBarang;
                $kodeBarang = trim((string)($bRow['code'] ?? $kodeBarang));
                $descBarang = trim((string)($bRow['desc'] ?? $descBarang));
                $satuan = trim((string)($bRow['satuan'] ?? $satuan)) ?: 'UNIT';
                $harga = floatval($bRow['price'] ?? $harga);
            }
        }

        if ($namaBarang === '') {
            continue;
        }

        $camPerUnit = surveiEstimateCameraUnitsPerItem($namaBarang, $descBarang);
        $lineCameras = $camPerUnit * $qty;
        $detectedCameras += $lineCameras;

        $normalizedItems[] = [
            'urutan'           => count($normalizedItems) + 1,
            'barang_id'        => $barangId,
            'kode_barang'      => $kodeBarang,
            'nama_barang'      => $namaBarang,
            'deskripsi_barang' => $descBarang,
            'satuan'           => $satuan,
            'harga_satuan'     => $harga,
            'jumlah'           => $qty,
            'camera_units'     => $lineCameras,
        ];
    }
    if ($stmtBarang) {
        $stmtBarang->close();
    }

    if (count($normalizedItems) === 0) {
        http_response_code(400);
        echo json_encode(['success' => false, 'message' => 'Daftar kebutuhan barang tidak valid.']);
        exit;
    }

    $manualKamera = max(0, intval($_POST['jumlah_kamera'] ?? 0));
    $targetKamera = max($detectedCameras, $manualKamera);
    $minRequiredFotos = max(1, $targetKamera);

    // Section 5: Dokumentasi / Foto Titik Kamera
    $fotoCount = max(0, intval($_POST['foto_count'] ?? 0));
    $safeKode = preg_replace('/[^a-zA-Z0-9]/', '', $kode) ?: 'SRV';
    $savedFotos = [];

    for ($i = 0; $i < $fotoCount; $i++) {
        $ketTitik = trim((string)($_POST["ket_titik_$i"] ?? ''));
        $existingFoto = basename(trim((string)($_POST["existing_foto_titik_$i"] ?? '')));
        $uploadedFoto = surveiSaveUploadedFoto("foto_titik_$i", 'srv_' . $safeKode . '_t' . ($i + 1));
        $finalFoto = $uploadedFoto ?: $existingFoto;
        if ($finalFoto !== '') {
            $savedFotos[] = [
                'urutan'           => count($savedFotos) + 1,
                'foto_file'        => $finalFoto,
                'keterangan_titik' => $ketTitik,
            ];
        }
    }

    if (count($savedFotos) < $minRequiredFotos) {
        http_response_code(400);
        $msg = $targetKamera > 0
            ? "Dokumentasi foto belum memenuhi syarat! Terdapat {$targetKamera} titik kamera pada kebutuhan survei, sehingga wajib mengupload minimal {$targetKamera} foto titik pemasangan (saat ini baru " . count($savedFotos) . " foto)."
            : "Wajib mengupload minimal 1 foto dokumentasi lokasi survei.";
        echo json_encode([
            'success'             => false,
            'message'             => $msg,
            'required_foto_count' => $minRequiredFotos,
            'current_foto_count'  => count($savedFotos),
        ], JSON_UNESCAPED_UNICODE);
        exit;
    }

    $conn->begin_transaction();
    try {
        $stChk = $conn->prepare("SELECT id FROM survei_teknisi WHERE kode_kegiatan = ? LIMIT 1");
        $stChk->bind_param('s', $kode);
        $stChk->execute();
        $existing = $stChk->get_result()->fetch_assoc();
        $stChk->close();

        $totalFotoCount = count($savedFotos);

        if ($existing) {
            $surveiId = intval($existing['id']);
            $stUp = $conn->prepare(
                "UPDATE survei_teknisi
                 SET kegiatan_id = ?, jadwal_customer_id = ?, teknisi_id = ?, nama_teknisi = ?,
                     nama_customer = ?, telp_customer = ?, alamat_customer = ?,
                     jenis_bangunan = ?, lebar_bangunan = ?, tinggi_bangunan = ?, detail_lantai = ?,
                     hdd = ?, catatan_khusus = ?, jumlah_kamera = ?, jumlah_foto = ?, updated_at = NOW()
                 WHERE id = ?"
            );
            $stUp->bind_param(
                'iiissssssssssiii',
                $kegiatanId,
                $jadwalCustomerId,
                $teknisiId,
                $namaTeknisi,
                $namaCustomer,
                $telpCustomer,
                $alamatCustomer,
                $jenisBangunan,
                $lebarBangunan,
                $tinggiBangunan,
                $detailLantai,
                $hdd,
                $catatanKhusus,
                $targetKamera,
                $totalFotoCount,
                $surveiId
            );
            if (!$stUp->execute()) {
                throw new RuntimeException('Gagal memperbarui survei: ' . $stUp->error);
            }
            $stUp->close();
        } else {
            $stIns = $conn->prepare(
                "INSERT INTO survei_teknisi
                 (kode_kegiatan, kegiatan_id, jadwal_customer_id, teknisi_id, nama_teknisi,
                  nama_customer, telp_customer, alamat_customer,
                  jenis_bangunan, lebar_bangunan, tinggi_bangunan, detail_lantai,
                  hdd, catatan_khusus, jumlah_kamera, jumlah_foto, status_penawaran)
                 VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'pending')"
            );
            $stIns->bind_param(
                'siiissssssssssii',
                $kode,
                $kegiatanId,
                $jadwalCustomerId,
                $teknisiId,
                $namaTeknisi,
                $namaCustomer,
                $telpCustomer,
                $alamatCustomer,
                $jenisBangunan,
                $lebarBangunan,
                $tinggiBangunan,
                $detailLantai,
                $hdd,
                $catatanKhusus,
                $targetKamera,
                $totalFotoCount
            );
            if (!$stIns->execute()) {
                throw new RuntimeException('Gagal menyimpan survei: ' . $stIns->error);
            }
            $surveiId = intval($stIns->insert_id);
            $stIns->close();
        }

        $stDelIt = $conn->prepare("DELETE FROM survei_teknisi_items WHERE survei_id = ?");
        $stDelIt->bind_param('i', $surveiId);
        $stDelIt->execute();
        $stDelIt->close();

        $stAddIt = $conn->prepare(
            "INSERT INTO survei_teknisi_items
             (survei_id, urutan, barang_id, kode_barang, nama_barang, deskripsi_barang, satuan, harga_satuan, jumlah, camera_units)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)"
        );
        foreach ($normalizedItems as $it) {
            $stAddIt->bind_param(
                'iiissssdii',
                $surveiId,
                $it['urutan'],
                $it['barang_id'],
                $it['kode_barang'],
                $it['nama_barang'],
                $it['deskripsi_barang'],
                $it['satuan'],
                $it['harga_satuan'],
                $it['jumlah'],
                $it['camera_units']
            );
            if (!$stAddIt->execute()) {
                throw new RuntimeException('Gagal menyimpan item kebutuhan survei: ' . $stAddIt->error);
            }
        }
        $stAddIt->close();

        $stDelFt = $conn->prepare("DELETE FROM survei_teknisi_fotos WHERE survei_id = ?");
        $stDelFt->bind_param('i', $surveiId);
        $stDelFt->execute();
        $stDelFt->close();

        $stAddFt = $conn->prepare(
            "INSERT INTO survei_teknisi_fotos (survei_id, urutan, foto_file, keterangan_titik)
             VALUES (?, ?, ?, ?)"
        );
        foreach ($savedFotos as $ft) {
            $stAddFt->bind_param('iiss', $surveiId, $ft['urutan'], $ft['foto_file'], $ft['keterangan_titik']);
            if (!$stAddFt->execute()) {
                throw new RuntimeException('Gagal menyimpan foto titik survei: ' . $stAddFt->error);
            }
        }
        $stAddFt->close();

        $conn->commit();

        echo json_encode([
            'success'       => true,
            'message'       => 'Hasil survei teknisi berhasil disimpan dan diteruskan ke Quotation (quo.id-giti.com).',
            'survei_id'     => $surveiId,
            'jumlah_item'   => count($normalizedItems),
            'jumlah_kamera' => $targetKamera,
            'jumlah_foto'   => $totalFotoCount,
        ], JSON_UNESCAPED_UNICODE);
        exit;
    } catch (Throwable $e) {
        $conn->rollback();
        http_response_code(500);
        echo json_encode([
            'success' => false,
            'message' => $e->getMessage(),
        ], JSON_UNESCAPED_UNICODE);
        exit;
    }
}

http_response_code(400);
echo json_encode([
    'success' => false,
    'message' => 'Parameter action tidak dikenali.',
]);
