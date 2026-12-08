<?php
// Input absen pulang yang tidak terdeteksi - Excel Iyoan Chandra Winata Kon (NIK 560) - Desember 2026
// Pemakaian : php update_absen_excel_des2026.php
// Ubah jam  : php update_absen_excel_des2026.php --01=16:10 --05=13:05 --07=16:08
// Aman diulang: hanya menyentuh scan pulang (>= 12:00) di 3 tanggal ini, absen masuk tidak diubah.
error_reporting(E_ALL);
ini_set('display_errors', 1);
include 'conn.php';

$is_cli = (php_sapi_name() === 'cli');

$res_kar = $conn->query("SELECT nip, nik, nama, pin_absen FROM karyawan WHERE nik = '560' LIMIT 1");
if (!$res_kar || $res_kar->num_rows === 0) {
    exit("[ERROR] Karyawan NIK 560 tidak ditemukan.\n");
}
$kar = $res_kar->fetch_assoc();
$nip = $kar['nip'];
$nik = $kar['nik'];
$nama = $kar['nama'];
$pin = $kar['pin_absen'];

$lokasi = 'Presensi Manual / Kendala Jaringan';
$koordinat = '-6.130189784035325,106.75142085117402';

// Jam pulang default (S1 selesai 16:00, Sabtu selesai 13:00)
$targets = [
    '2026-12-01' => '16:05:21',
    '2026-12-05' => '13:04:37',
    '2026-12-07' => '16:03:48',
];

// Override jam dari CLI (--01=HH:MM) atau URL (?d01=HH:MM)
$opts = $is_cli ? getopt('', ['01::', '05::', '07::']) : [];
foreach (array_keys($targets) as $ymd) {
    $dd = substr($ymd, 8, 2);
    $ov = $opts[$dd] ?? ($_GET['d' . $dd] ?? '');
    if ($ov !== '' && preg_match('/^\d{2}:\d{2}(:\d{2})?$/', $ov)) {
        $targets[$ymd] = strlen($ov) === 5 ? $ov . ':00' : $ov;
    }
}

$hasil = [];
$conn->begin_transaction();
try {
    foreach ($targets as $ymd => $jam_default) {
        $dmy = date('d-m-Y', strtotime($ymd));

        // Pulihkan jam asli jika ada absen pulang yang tertahan di absen_manual (mis. status Pending)
        $jam = $jam_default;
        $sumber = 'diisi manual';
        $id_manual = null;
        $res_m = $conn->query("SELECT id, tgl_absen, verif FROM absen_manual
                               WHERE (nip = '$nip' OR nip = '$nik' OR pin = '$pin')
                                 AND DATE(tgl_absen) = '$ymd'
                                 AND (LOWER(tipe_absen) = 'pulang' OR TIME(tgl_absen) >= '12:00:00')
                               ORDER BY tgl_absen DESC LIMIT 1");
        if ($res_m && $rm = $res_m->fetch_assoc()) {
            $id_manual = (int)$rm['id'];
            $jam_manual = date('H:i:s', strtotime($rm['tgl_absen']));
            $ada_override = isset($opts[substr($ymd, 8, 2)]) || !empty($_GET['d' . substr($ymd, 8, 2)]);
            if (!$ada_override && $jam_manual >= '12:00:00') {
                $jam = $jam_manual;
                $sumber = "dipulihkan dari absen_manual (status: {$rm['verif']})";
            }
        }

        // Hapus scan pulang lama (>= 12:00) di tabel absen agar tidak dobel, lalu insert pulang baru
        $conn->query("DELETE FROM absen WHERE (nip = '$nik' OR nip = '$nip' OR pin = '$pin')
                      AND DATE(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) = '$ymd'
                      AND TIME(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) >= '12:00:00'");

        $tgl_scan = "$dmy $jam";
        $st = $conn->prepare("INSERT INTO absen (tgl_scan, tanggal, jam, pin, nip, nama) VALUES (?, ?, ?, ?, ?, ?)");
        $st->bind_param("ssssss", $tgl_scan, $ymd, $jam, $pin, $nik, $nama);
        $st->execute();
        $st->close();

        // Sinkron absen_manual: update baris pulang yang ada (foto tetap), atau buat baru
        $tgl_manual = "$ymd $jam";
        if ($id_manual) {
            $st = $conn->prepare("UPDATE absen_manual SET tgl_absen = ?, tipe_absen = 'pulang', verif = 'Yes' WHERE id = ?");
            $st->bind_param("si", $tgl_manual, $id_manual);
        } else {
            $st = $conn->prepare("INSERT INTO absen_manual (tgl_absen, tipe_absen, image, pin, nip, nama, lokasi_absen, lokasi_koordinat, verif) VALUES (?, 'pulang', '', ?, ?, ?, ?, ?, 'Yes')");
            $st->bind_param("ssssss", $tgl_manual, $pin, $nip, $nama, $lokasi, $koordinat);
        }
        $st->execute();
        $st->close();

        $hasil[] = [$ymd, $jam, $sumber];
    }
    $conn->commit();
} catch (Exception $e) {
    $conn->rollback();
    exit("[GAGAL] " . $e->getMessage() . "\n");
}

$out = "[BERHASIL] Absen pulang $nama (NIK $nik) sudah diinput:\n";
foreach ($hasil as [$ymd, $jam, $sumber]) {
    $out .= " - " . date('D, d/m/Y', strtotime($ymd)) . " : Pulang $jam WIB ($sumber)\n";
}
echo $is_cli ? $out : nl2br(htmlspecialchars($out));
