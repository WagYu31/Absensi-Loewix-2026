<?php
// Tambah foto absen pulang Excel Iyoan Chandra Winata Kon (NIK 560 / NIP 29477) - Senin, 07 Desember 2026
// Pemakaian CLI : php update_foto_excel_7des2026.php
// Aman diulang  : hanya memperbarui kolom `image` pada baris absen pulang tanggal 2026-12-07.
error_reporting(E_ALL);
ini_set('display_errors', 1);
include 'conn.php';

$is_cli = (php_sapi_name() === 'cli');

$target_ymd = '2026-12-07';
$filename   = 'presensi_29477_20261207_160348.jpg';
$filepath   = __DIR__ . '/uploads/attendance/' . $filename;

if (!file_exists($filepath)) {
    $msg = "[ERROR] File foto tidak ditemukan: $filepath\nPastikan sudah menjalankan git pull origin main terlebih dahulu.\n";
    exit($is_cli ? $msg : nl2br(htmlspecialchars($msg)));
}
@chmod($filepath, 0644);

$res_kar = $conn->query("SELECT nip, nik, nama, pin_absen FROM karyawan WHERE nik = '560' OR nip = '29477' LIMIT 1");
if (!$res_kar || $res_kar->num_rows === 0) {
    $msg = "[ERROR] Karyawan Excel (NIK 560 / NIP 29477) tidak ditemukan.\n";
    exit($is_cli ? $msg : nl2br(htmlspecialchars($msg)));
}
$kar  = $res_kar->fetch_assoc();
$nip  = $kar['nip'];
$nik  = $kar['nik'];
$nama = $kar['nama'];
$pin  = $kar['pin_absen'];

$stmt_find = $conn->prepare(
    "SELECT id, tgl_absen, tipe_absen, image, verif
     FROM absen_manual
     WHERE (nip = ? OR nip = ? OR pin = ?)
       AND DATE(tgl_absen) = ?
       AND (LOWER(tipe_absen) = 'pulang' OR TIME(tgl_absen) >= '12:00:00')
     ORDER BY tgl_absen DESC
     LIMIT 1"
);
$stmt_find->bind_param("ssss", $nip, $nik, $pin, $target_ymd);
$stmt_find->execute();
$res_find = $stmt_find->get_result();
$row = $res_find ? $res_find->fetch_assoc() : null;
$stmt_find->close();

if (!$row) {
    $msg = "[ERROR] Data absen pulang $nama (NIK $nik) pada $target_ymd tidak ditemukan di tabel absen_manual.\n";
    exit($is_cli ? $msg : nl2br(htmlspecialchars($msg)));
}

$id_manual = (int)$row['id'];
$stmt_upd = $conn->prepare("UPDATE absen_manual SET image = ? WHERE id = ?");
$stmt_upd->bind_param("si", $filename, $id_manual);
if (!$stmt_upd->execute()) {
    $err = $stmt_upd->error;
    $stmt_upd->close();
    $msg = "[GAGAL] Tidak dapat memperbarui kolom image: $err\n";
    exit($is_cli ? $msg : nl2br(htmlspecialchars($msg)));
}
$stmt_upd->close();

$out  = "[BERHASIL] Foto absen pulang berhasil dipasang!\n";
$out .= " - Karyawan : $nama (NIK $nik / NIP $nip)\n";
$out .= " - Tanggal  : {$row['tgl_absen']} ({$row['tipe_absen']}, verif: {$row['verif']})\n";
$out .= " - ID Baris : #$id_manual\n";
$out .= " - Foto     : /uploads/attendance/$filename\n";

echo $is_cli ? $out : nl2br(htmlspecialchars($out));
