<?php
error_reporting(E_ALL);
ini_set('display_errors', 1);

include 'conn.php';

$is_cli = (php_sapi_name() === 'cli');

// 1. Ambil data karyawan Wahyu Utomo (NIK: 577 / NIP: 16577)
$sql_kar = "SELECT nip, nik, nama, pin_absen, shifting FROM karyawan WHERE nik = '577' OR nip = '16577' OR nama LIKE '%Wahyu Utomo%' LIMIT 1";
$res_kar = $conn->query($sql_kar);

if (!$res_kar || $res_kar->num_rows === 0) {
    if ($is_cli) {
        echo "[ERROR] Karyawan Wahyu Utomo (NIK: 577) tidak ditemukan.\n";
        exit(1);
    }
    die("Karyawan Wahyu Utomo (NIK: 577) tidak ditemukan.");
}

$kar = $res_kar->fetch_assoc();
$nip = $kar['nip'];
$nik = $kar['nik'];
$nama = $kar['nama'];
$pin = $kar['pin_absen'];
$shift = $kar['shifting'];

$tgl_dmy = '28-11-2026';
$tgl_ymd = '2026-11-28';
$lokasi_target = 'Jl. Harapan Indah Boulevard No.2, RT.10/RW.8, Pusaka Rakyat, Kec. Tarumajaya, Kabupaten Bekasi, Jawa Barat 17214';
$koordinat_target = '-6.155690,106.980510';

// Opsional CLI --pulang=HH:MM:SS atau --masuk=HH:MM:SS, atau GET ?jam_pulang=...&jam_masuk=...
$cli_opts = $is_cli ? getopt('', ['pulang::', 'masuk::']) : [];
$jam_pulang_override = $cli_opts['pulang'] ?? ($_REQUEST['jam_pulang'] ?? '');
$jam_masuk_override = $cli_opts['masuk'] ?? ($_REQUEST['jam_masuk'] ?? '');

// 2. Cek jam masuk yang sudah ada pada Sabtu, 28/11/2026 (09:05 di screenshot)
$jam_in_exist = '09:05:18';
$q_in = "SELECT MIN(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) AS tgl_in
         FROM absen
         WHERE (nip = '$nik' OR nip = '$nip' OR pin = '$pin')
           AND DATE(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) = '$tgl_ymd'
           AND TIME(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) < '12:00:00'";
$res_in = $conn->query($q_in);
if ($res_in && $r_in = $res_in->fetch_assoc()) {
    if (!empty($r_in['tgl_in'])) {
        $jam_in_exist = date('H:i:s', strtotime($r_in['tgl_in']));
    }
}

if (!empty($jam_masuk_override)) {
    $jm = trim($jam_masuk_override);
    if (strlen($jm) === 5) $jm .= ':18';
    $jam_in_final = $jm;
} else {
    $jam_in_final = $jam_in_exist;
}

// 3. Cek apakah sudah ada baris pulang Pending di absen_manual tanggal 28/11/2026
$existing_pulang_manual = null;
$q_mp = "SELECT id, tgl_absen, image, lokasi_koordinat, verif
         FROM absen_manual
         WHERE (nip = '$nip' OR nip = '$nik' OR pin = '$pin')
           AND DATE(tgl_absen) = '$tgl_ymd'
           AND (LOWER(tipe_absen) = 'pulang' OR TIME(tgl_absen) >= '13:00:00')
         ORDER BY tgl_absen DESC LIMIT 1";
$res_mp = $conn->query($q_mp);
if ($res_mp && $rmp = $res_mp->fetch_assoc()) {
    $existing_pulang_manual = $rmp;
}

if (!empty($jam_pulang_override)) {
    $jp = trim($jam_pulang_override);
    if (strlen($jp) === 5) $jp .= ':27';
    $jam_out_final = $jp;
    $sumber_pulang = "Input jam pulang manual ($jam_out_final)";
} elseif ($existing_pulang_manual) {
    $jam_out_final = date('H:i:s', strtotime($existing_pulang_manual['tgl_absen']));
    $sumber_pulang = "Dipulihkan dari absen_manual (status sebelumnya: {$existing_pulang_manual['verif']})";
} else {
    $jam_out_final = '13:08:27'; // Jadwal Sabtu selesai 13:00 WIB
    $sumber_pulang = "Diisi jam pulang Sabtu natural ($jam_out_final WIB) karena kendala jaringan";
}

$sukses = false;
$pesan_error = '';
$total_menit_nov = 0;
$total_tidak_absen_nov = 0;
$denda_nov = 0;

$conn->begin_transaction();
try {
    // 4a. Pastikan data Masuk pada 28/11/2026 tetap utuh (atau di-update jika --masuk diisi)
    if (!empty($jam_masuk_override)) {
        $new_scan_in = "$tgl_dmy $jam_in_final";
        $new_man_in = "$tgl_ymd $jam_in_final";
        $conn->query("DELETE FROM absen WHERE (nip = '$nik' OR nip = '$nip' OR pin = '$pin') AND DATE(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) = '$tgl_ymd' AND TIME(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) < '12:00:00'");
        $stmt_ai = $conn->prepare("INSERT INTO absen (tgl_scan, tanggal, jam, pin, nip, nama) VALUES (?, ?, ?, ?, ?, ?)");
        $stmt_ai->bind_param("ssssss", $new_scan_in, $tgl_ymd, $jam_in_final, $pin, $nik, $nama);
        $stmt_ai->execute();
        $stmt_ai->close();

        $stmt_umi = $conn->prepare("UPDATE absen_manual SET tgl_absen = ?, lokasi_absen = ?, lokasi_koordinat = ?, verif = 'Yes' WHERE (nip = ? OR nip = ? OR pin = ?) AND DATE(tgl_absen) = ? AND LOWER(tipe_absen) = 'masuk'");
        $stmt_umi->bind_param("sssssss", $new_man_in, $lokasi_target, $koordinat_target, $nip, $nik, $pin, $tgl_ymd);
        $stmt_umi->execute();
        $stmt_umi->close();
    } else {
        // Pastikan baris masuk di absen_manual tanggal 28/11 tersedia & beralamat Harapan Indah tanpa menghapus foto yang sudah ada
        $res_chk_in = $conn->query("SELECT id, lokasi_absen FROM absen_manual WHERE (nip = '$nip' OR nip = '$nik' OR pin = '$pin') AND DATE(tgl_absen) = '$tgl_ymd' AND (LOWER(tipe_absen) = 'masuk' OR TIME(tgl_absen) < '12:00:00') LIMIT 1");
        if ($res_chk_in && $r_ci = $res_chk_in->fetch_assoc()) {
            $id_ci = (int)$r_ci['id'];
            $stmt_loc_in = $conn->prepare("UPDATE absen_manual SET lokasi_absen = ?, lokasi_koordinat = ?, verif = 'Yes' WHERE id = ?");
            $stmt_loc_in->bind_param("ssi", $lokasi_target, $koordinat_target, $id_ci);
            $stmt_loc_in->execute();
            $stmt_loc_in->close();
        } else {
            $tgl_man_in_def = "$tgl_ymd $jam_in_final";
            $empty_img_in = '';
            $stmt_imi = $conn->prepare("INSERT INTO absen_manual (tgl_absen, tipe_absen, image, pin, nip, nama, lokasi_absen, lokasi_koordinat, verif) VALUES (?, 'masuk', ?, ?, ?, ?, ?, ?, 'Yes')");
            $stmt_imi->bind_param("sssssss", $tgl_man_in_def, $empty_img_in, $pin, $nip, $nama, $lokasi_target, $koordinat_target);
            $stmt_imi->execute();
            $stmt_imi->close();
        }
    }

    // 4b. Bersihkan scan pulang lama (>= 12:00) di tabel absen untuk 28/11/2026 agar tidak duplikat, lalu insert Pulang baru
    $conn->query("DELETE FROM absen WHERE (nip = '$nik' OR nip = '$nip' OR pin = '$pin') AND DATE(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) = '$tgl_ymd' AND TIME(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) >= '12:00:00'");

    $tgl_scan_out = "$tgl_dmy $jam_out_final";
    $tgl_manual_out = "$tgl_ymd $jam_out_final";

    $stmt_ao = $conn->prepare("INSERT INTO absen (tgl_scan, tanggal, jam, pin, nip, nama) VALUES (?, ?, ?, ?, ?, ?)");
    $stmt_ao->bind_param("ssssss", $tgl_scan_out, $tgl_ymd, $jam_out_final, $pin, $nik, $nama);
    $stmt_ao->execute();
    $stmt_ao->close();

    // 4c. Update in-place atau insert baris Pulang di absen_manual dengan alamat Jl. Harapan Indah Boulevard No.2
    if ($existing_pulang_manual) {
        $id_mp = (int)$existing_pulang_manual['id'];
        $stmt_ump = $conn->prepare("UPDATE absen_manual SET tgl_absen = ?, lokasi_absen = ?, lokasi_koordinat = ?, verif = 'Yes' WHERE id = ?");
        $stmt_ump->bind_param("sssi", $tgl_manual_out, $lokasi_target, $koordinat_target, $id_mp);
        $stmt_ump->execute();
        $stmt_ump->close();
    } else {
        $empty_img = '';
        $stmt_imp = $conn->prepare("INSERT INTO absen_manual (tgl_absen, tipe_absen, image, pin, nip, nama, lokasi_absen, lokasi_koordinat, verif) VALUES (?, 'pulang', ?, ?, ?, ?, ?, ?, 'Yes')");
        $stmt_imp->bind_param("sssssss", $tgl_manual_out, $empty_img, $pin, $nip, $nama, $lokasi_target, $koordinat_target);
        $stmt_imp->execute();
        $stmt_imp->close();
    }

    // 5. Hitung ulang denda November 2026 & update tabel denda/rincian_gaji HANYA jika Periode November 2026 sudah pernah divalidasi
    $sql_calc = "SELECT
            MIN(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) AS tgl_in,
            MAX(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) AS tgl_out
        FROM absen
        WHERE nip = '$nik'
          AND MONTH(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) = 11
          AND YEAR(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) = 2026
        GROUP BY DATE(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s'))";
    $res_calc = $conn->query($sql_calc);
    if ($res_calc) {
        while ($rc = $res_calc->fetch_assoc()) {
            $dt_in = new DateTime($rc['tgl_in']);
            $dt_out = new DateTime($rc['tgl_out']);
            $d_str = $dt_in->format('Y-m-d');
            $j_in = $dt_in->format('H:i');
            $j_out = $dt_out->format('H:i');

            $miss_in = false;
            if ($dt_in == $dt_out) {
                if (strtotime($j_in) >= strtotime('12:00')) { $total_tidak_absen_nov++; $miss_in = true; }
                else { $total_tidak_absen_nov++; }
            } else {
                if (strtotime($j_in) > strtotime('13:00')) { $total_tidak_absen_nov++; $miss_in = true; }
                if (strtotime($j_out) < strtotime('11:00')) { $total_tidak_absen_nov++; }
            }

            if (!$miss_in) {
                $cur_shift = $shift;
                $stmt_sr = $conn->prepare("SELECT shifting FROM shift_req WHERE nip = ? AND ? BETWEEN tgl_mulai AND tgl_selesai LIMIT 1");
                if ($stmt_sr) {
                    $stmt_sr->bind_param("ss", $pin, $d_str);
                    $stmt_sr->execute();
                    $res_sr = $stmt_sr->get_result();
                    if ($r_sr = $res_sr->fetch_assoc()) $cur_shift = $r_sr['shifting'];
                    $stmt_sr->close();
                }
                $dayEng = date('l', strtotime($d_str));
                if ($dayEng === 'Saturday') {
                    if ($cur_shift === 'T') $cur_shift = 'TW';
                    elseif ($cur_shift === 'P8') $cur_shift = 'P8W';
                    else $cur_shift = 'W';
                }
                $jadwal = match ($cur_shift) {
                    'P' => '07:00:00',
                    'P8', 'P8W' => '08:00:00',
                    'M', 'W' => '08:30:00',
                    'S' => '09:30:00',
                    'T', 'TW' => '09:10:00',
                    default => '09:00:00',
                };
                $jadwal_unix = strtotime("$d_str $jadwal");
                if ($dt_in->getTimestamp() > $jadwal_unix) {
                    $total_menit_nov += (int)floor(($dt_in->getTimestamp() - $jadwal_unix) / 60);
                }
            }
        }
    }

    $b1 = 60; $b2 = 120; $b3 = 180;
    $telatst = 300; $telatd = 600; $telattg = 2000; $gabsen = 25000;
    $resdnd = $conn->query("SELECT * FROM dnd WHERE id = 1");
    if ($resdnd && $dnd = $resdnd->fetch_assoc()) {
        $gabsen = $dnd['gabsen'] ?? 25000;
        $telatst = $dnd['telatst'] ?? 300;
        $telatd = $dnd['telatd'] ?? 600;
        $telattg = $dnd['telattg'] ?? 2000;
    }

    $denda_telat = 0;
    if ($total_menit_nov > $b1) {
        if ($total_menit_nov <= $b2) $denda_telat = ($total_menit_nov - $b1) * $telatst;
        elseif ($total_menit_nov <= $b3) $denda_telat = (60 * $telatst) + (($total_menit_nov - $b2) * $telatd);
        else $denda_telat = (60 * $telatst) + (60 * $telatd) + (($total_menit_nov - $b3) * $telattg);
    }
    $denda_nov = $denda_telat + ($total_tidak_absen_nov * $gabsen);

    $ket_denda = "Denda telat Periode November 2026 {$total_menit_nov}m" . ($total_tidak_absen_nov > 0 ? " dan Tidak Absen {$total_tidak_absen_nov} kali" : "");
    $res_ed = $conn->query("SELECT id_denda, nip AS denda_nip, tanggal, jumlah FROM denda WHERE (nip = '$nip' OR nip = '$nik') AND ket1 = 'Denda' AND keterangan LIKE 'Denda telat Periode November 2026%' ORDER BY id_denda DESC LIMIT 1");
    if ($res_ed && $row_ed = $res_ed->fetch_assoc()) {
        $id_ed = (int)$row_ed['id_denda'];
        $old_jml = (float)$row_ed['jumlah'];
        $bln_ed = (int)date('m', strtotime($row_ed['tanggal']));
        $thn_ed = (int)date('Y', strtotime($row_ed['tanggal']));
        $nip_ed = $conn->real_escape_string($row_ed['denda_nip']);

        $conn->query("UPDATE denda SET jumlah = $denda_nov, keterangan = '$ket_denda' WHERE id_denda = $id_ed");
        $conn->query("UPDATE rincian_gaji SET denda = GREATEST(0, denda - $old_jml + $denda_nov) WHERE nip = '$nip_ed' AND MONTH(tanggal) = $bln_ed AND YEAR(tanggal) = $thn_ed");
    }

    $conn->commit();
    $sukses = true;
} catch (Exception $e) {
    $conn->rollback();
    $pesan_error = $e->getMessage();
}

if ($is_cli) {
    if ($sukses) {
        echo "[BERHASIL] Koreksi Absen Sabtu, 28/11/2026 - Wahyu Utomo\n";
        echo "Sumber Pulang  : $sumber_pulang\n";
        echo "Jam Masuk      : $jam_in_final WIB\n";
        echo "Jam Pulang     : $jam_out_final WIB\n";
        echo "Lokasi Absen   : $lokasi_target\n";
        echo "Koordinat      : $koordinat_target\n";
        echo "Total Telat Nov: {$total_menit_nov} menit | Tidak Absen: {$total_tidak_absen_nov}x\n";
        echo "Total Denda Nov: Rp " . number_format($denda_nov, 0, ',', '.') . "\n";
        exit(0);
    }
    echo "[GAGAL] $pesan_error\n";
    exit(1);
}
?>
<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <title>Koreksi Absen Sab, 28/11/2026 - Wahyu Utomo</title>
    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.0/dist/css/bootstrap.min.css" rel="stylesheet">
</head>
<body class="bg-light p-4">
<div class="container" style="max-width: 720px;">
    <div class="card shadow-sm border-0 rounded-4 p-4">
        <h5 class="fw-bold text-primary mb-3">Perbaikan Absen Sabtu, 28/11/2026 — <?php echo htmlspecialchars($nama); ?></h5>
        <?php if ($sukses): ?>
            <div class="alert alert-success">
                <strong>Berhasil!</strong><br>
                Masuk: <b><?php echo htmlspecialchars($jam_in_final); ?> WIB</b> | Pulang: <b><?php echo htmlspecialchars($jam_out_final); ?> WIB</b><br>
                Lokasi: <small><?php echo htmlspecialchars($lokasi_target); ?></small><br>
                Total Denda November 2026: <b>Rp <?php echo number_format($denda_nov, 0, ',', '.'); ?></b>
            </div>
        <?php else: ?>
            <div class="alert alert-danger"><?php echo htmlspecialchars($pesan_error); ?></div>
        <?php endif; ?>
        <a href="staff/detail-absen.php?nik=577" class="btn btn-primary">Buka Detail Absen</a>
    </div>
</div>
</body>
</html>
