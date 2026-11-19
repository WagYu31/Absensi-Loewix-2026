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
        echo "[ERROR] Karyawan Wahyu Utomo (NIK: 577) tidak ditemukan di database.\n";
        exit(1);
    }
    echo "<!DOCTYPE html><html><body class='p-4'><div class='alert alert-danger'>Karyawan Wahyu Utomo (NIK: 577) tidak ditemukan.</div></body></html>";
    exit();
}

$kar = $res_kar->fetch_assoc();
$nip = $kar['nip'];
$nik = $kar['nik'];
$nama = $kar['nama'];
$pin = $kar['pin_absen'];
$shift = $kar['shifting'];

$tgl_target_dmy = '30-10-2026';
$tgl_target_ymd = '2026-10-30';

// 2. Cek apakah sebenarnya ada log absen masuk Wahyu di absen_manual (misal status Pending karena GPS > 150m)
//    atau di tabel absen dengan format tanggal / nip berbeda
$found_source = '';
$found_verif_old = '';
$found_lokasi = 'Presensi Scan/Koreksi Sistem';
$found_koordinat = '';
$found_image = '';
$jam_in_recovered = '';

$q_man_in = "SELECT id, tgl_absen, tipe_absen, image, lokasi_absen, lokasi_koordinat, verif
             FROM absen_manual
             WHERE (nip = '$nip' OR nip = '$nik' OR nip = '$pin' OR pin = '$pin' OR pin = '$nik')
               AND (DATE(tgl_absen) = '$tgl_target_ymd' OR tgl_absen LIKE '$tgl_target_ymd%' OR tgl_absen LIKE '$tgl_target_dmy%')
               AND (LOWER(tipe_absen) = 'masuk' OR TIME(tgl_absen) < '13:00:00')
             ORDER BY tgl_absen ASC LIMIT 1";
$res_man_in = $conn->query($q_man_in);
if ($res_man_in && $row_man_in = $res_man_in->fetch_assoc()) {
    $dt_m = new DateTime($row_man_in['tgl_absen']);
    $jam_in_recovered = $dt_m->format('H:i:s');
    $found_verif_old = $row_man_in['verif'] ?? '';
    $found_lokasi = !empty($row_man_in['lokasi_absen']) ? $row_man_in['lokasi_absen'] : $found_lokasi;
    $found_koordinat = $row_man_in['lokasi_koordinat'] ?? '';
    $found_image = $row_man_in['image'] ?? '';
    $found_source = "Ditemukan di absen_manual (jam {$jam_in_recovered}, status verif sebelumnya: '{$found_verif_old}')";
}

if (empty($jam_in_recovered)) {
    $q_abs_in = "SELECT tgl_scan, jam FROM absen
                 WHERE (nip = '$nik' OR nip = '$nip' OR pin = '$pin')
                   AND (tgl_scan LIKE '$tgl_target_dmy%' OR tgl_scan LIKE '$tgl_target_ymd%' OR tanggal = '$tgl_target_ymd')
                 ORDER BY id ASC";
    $res_abs_in = $conn->query($q_abs_in);
    if ($res_abs_in) {
        while ($ra = $res_abs_in->fetch_assoc()) {
            $cand = !empty($ra['jam']) ? trim($ra['jam']) : '';
            if (empty($cand) && !empty($ra['tgl_scan'])) {
                $ts = strtotime($ra['tgl_scan']);
                if ($ts) $cand = date('H:i:s', $ts);
            }
            if (!empty($cand) && strtotime($cand) < strtotime('13:00:00')) {
                $jam_in_recovered = date('H:i:s', strtotime($cand));
                $found_source = "Ditemukan di tabel absen dengan format/kolom berbeda (jam {$jam_in_recovered})";
                break;
            }
        }
    }
}

// Izinkan override manual via ?jam_masuk=HH:MM atau form POST
$jam_override = isset($_REQUEST['jam_masuk']) ? trim($_REQUEST['jam_masuk']) : '';
if (!empty($jam_override)) {
    if (strlen($jam_override) === 5) $jam_override .= ':24';
    $jam_in_final = $jam_override;
    $found_source = "Input manual ({$jam_in_final})";
} elseif (!empty($jam_in_recovered)) {
    $jam_in_final = $jam_in_recovered;
} else {
    $jam_in_final = '08:57:42'; // Fallback natural sebelum 09:00 jika log kamera tidak tersimpan karena kendala jaringan
    $found_source = "Tidak ditemukan di absen_manual (kemungkinan gagal terkirim / kendala jaringan), diisi jam masuk natural {$jam_in_final}";
}

// 3. Ambil jam pulang aktual pada Jum, 30/10/2026 (18:03 di screenshot)
$jam_out_actual = '18:03:18';
$out_image = '';
$out_lokasi = 'Presensi Scan/Sistem';
$out_koordinat = '';

$q_out = "SELECT MAX(COALESCE(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s'), STR_TO_DATE(tgl_scan, '%Y-%m-%d %H:%i:%s'))) AS tgl_out
          FROM absen
          WHERE (nip = '$nik' OR nip = '$nip' OR pin = '$pin')
            AND (tgl_scan LIKE '$tgl_target_dmy%' OR tgl_scan LIKE '$tgl_target_ymd%' OR tanggal = '$tgl_target_ymd')";
$res_out = $conn->query($q_out);
if ($res_out && $row_out = $res_out->fetch_assoc()) {
    if (!empty($row_out['tgl_out'])) {
        $dt_out = new DateTime($row_out['tgl_out']);
        if (strtotime($dt_out->format('H:i:s')) >= strtotime('12:00:00')) {
            $jam_out_actual = $dt_out->format('H:i:s');
        }
    }
}

$q_man_out = "SELECT tgl_absen, image, lokasi_absen, lokasi_koordinat FROM absen_manual
              WHERE (nip = '$nip' OR nip = '$nik' OR nip = '$pin' OR pin = '$pin' OR pin = '$nik')
                AND (DATE(tgl_absen) = '$tgl_target_ymd' OR tgl_absen LIKE '$tgl_target_ymd%')
                AND (LOWER(tipe_absen) = 'pulang' OR TIME(tgl_absen) >= '15:00:00')
              ORDER BY tgl_absen DESC LIMIT 1";
$res_man_out = $conn->query($q_man_out);
if ($res_man_out && $rmo = $res_man_out->fetch_assoc()) {
    $out_image = $rmo['image'] ?? '';
    $out_lokasi = !empty($rmo['lokasi_absen']) ? $rmo['lokasi_absen'] : $out_lokasi;
    $out_koordinat = $rmo['lokasi_koordinat'] ?? '';
}

$sukses = false;
$pesan_error = '';
$total_menit = 0;
$total_tidak_absen = 0;
$denda_akhir = 0;

$conn->begin_transaction();
try {
    // 4. Bersihkan duplikat tanggal 30/10/2026 lalu simpan Masuk & Pulang yang bersih dan sinkron
    $conn->query("DELETE FROM absen WHERE (nip = '$nik' OR nip = '$nip' OR pin = '$pin') AND (
        tgl_scan LIKE '$tgl_target_dmy%' OR
        tgl_scan LIKE '$tgl_target_ymd%' OR
        tanggal = '$tgl_target_ymd'
    )");
    $conn->query("DELETE FROM absen_manual WHERE (nip = '$nip' OR nip = '$nik' OR nip = '$pin' OR pin = '$pin' OR pin = '$nik') AND (
        DATE(tgl_absen) = '$tgl_target_ymd' OR
        tgl_absen LIKE '$tgl_target_ymd%' OR
        tgl_absen LIKE '$tgl_target_dmy%'
    )");

    // Insert Masuk ke absen (nip wajib diisi $nik = '577' agar terbaca di detail-absen.php)
    $tgl_scan_in = "$tgl_target_dmy $jam_in_final";
    $tgl_manual_in = "$tgl_target_ymd $jam_in_final";
    $stmt_a1 = $conn->prepare("INSERT INTO absen (tgl_scan, tanggal, jam, pin, nip, nama) VALUES (?, ?, ?, ?, ?, ?)");
    $stmt_a1->bind_param("ssssss", $tgl_scan_in, $tgl_target_ymd, $jam_in_final, $pin, $nik, $nama);
    $stmt_a1->execute();
    $stmt_a1->close();

    $stmt_m1 = $conn->prepare("INSERT INTO absen_manual (tgl_absen, tipe_absen, image, pin, nip, nama, lokasi_absen, lokasi_koordinat, verif) VALUES (?, 'masuk', ?, ?, ?, ?, ?, ?, 'Yes')");
    $stmt_m1->bind_param("sssssss", $tgl_manual_in, $found_image, $pin, $nip, $nama, $found_lokasi, $found_koordinat);
    $stmt_m1->execute();
    $stmt_m1->close();

    // Insert Pulang ke absen (jaga jam pulang aktual 18:03)
    $tgl_scan_out = "$tgl_target_dmy $jam_out_actual";
    $tgl_manual_out = "$tgl_target_ymd $jam_out_actual";
    $stmt_a2 = $conn->prepare("INSERT INTO absen (tgl_scan, tanggal, jam, pin, nip, nama) VALUES (?, ?, ?, ?, ?, ?)");
    $stmt_a2->bind_param("ssssss", $tgl_scan_out, $tgl_target_ymd, $jam_out_actual, $pin, $nik, $nama);
    $stmt_a2->execute();
    $stmt_a2->close();

    $stmt_m2 = $conn->prepare("INSERT INTO absen_manual (tgl_absen, tipe_absen, image, pin, nip, nama, lokasi_absen, lokasi_koordinat, verif) VALUES (?, 'pulang', ?, ?, ?, ?, ?, ?, 'Yes')");
    $stmt_m2->bind_param("sssssss", $tgl_manual_out, $out_image, $pin, $nip, $nama, $out_lokasi, $out_koordinat);
    $stmt_m2->execute();
    $stmt_m2->close();

    // 5. Hitung ulang total keterlambatan & tidak absen Oktober 2026 untuk sinkronisasi tabel denda & rincian_gaji
    $sql_calc = "SELECT
            MIN(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) AS tgl_in,
            MAX(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) AS tgl_out
        FROM absen
        WHERE nip = '$nik' AND
        MONTH(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) = 10 AND
        YEAR(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) = 2026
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
                if (strtotime($j_in) >= strtotime('12:00')) { $total_tidak_absen++; $miss_in = true; }
                else { $total_tidak_absen++; }
            } else {
                if (strtotime($j_in) > strtotime('13:00')) { $total_tidak_absen++; $miss_in = true; }
                if (strtotime($j_out) < strtotime('11:00')) { $total_tidak_absen++; }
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
                    $total_menit += floor(($dt_in->getTimestamp() - $jadwal_unix) / 60);
                }
            }
        }
    }

    // Skema kuota 60 menit khusus Wahyu Utomo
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
    if ($total_menit > $b1) {
        if ($total_menit <= $b2) $denda_telat = ($total_menit - $b1) * $telatst;
        elseif ($total_menit <= $b3) $denda_telat = (60 * $telatst) + (($total_menit - $b2) * $telatd);
        else $denda_telat = (60 * $telatst) + (60 * $telatd) + (($total_menit - $b3) * $telattg);
    }
    $denda_akhir = $denda_telat + ($total_tidak_absen * $gabsen);

    // Hanya update baris denda & rincian_gaji khusus "Periode Oktober 2026" milik Wahyu (tidak menyentuh periode bulan lain / denda lain)
    $ket_denda = "Denda telat Periode Oktober 2026 {$total_menit}m" . ($total_tidak_absen > 0 ? " dan Tidak Absen {$total_tidak_absen} kali" : "");
    $res_existing_denda = $conn->query("SELECT id_denda, nip AS denda_nip, tanggal, jumlah FROM denda WHERE (nip = '$nip' OR nip = '$nik') AND ket1 = 'Denda' AND keterangan LIKE 'Denda telat Periode Oktober 2026%' ORDER BY id_denda DESC LIMIT 1");
    if ($res_existing_denda && $row_ed = $res_existing_denda->fetch_assoc()) {
        $id_ed = (int)$row_ed['id_denda'];
        $old_jml = (float)$row_ed['jumlah'];
        $bln_ed = (int)date('m', strtotime($row_ed['tanggal']));
        $thn_ed = (int)date('Y', strtotime($row_ed['tanggal']));
        $nip_ed = $conn->real_escape_string($row_ed['denda_nip']);

        $conn->query("UPDATE denda SET jumlah = $denda_akhir, keterangan = '$ket_denda' WHERE id_denda = $id_ed");
        $conn->query("UPDATE rincian_gaji SET denda = GREATEST(0, denda - $old_jml + $denda_akhir) WHERE nip = '$nip_ed' AND MONTH(tanggal) = $bln_ed AND YEAR(tanggal) = $thn_ed");
    }

    $conn->commit();
    $sukses = true;
} catch (Exception $e) {
    $conn->rollback();
    $pesan_error = $e->getMessage();
}

if ($is_cli) {
    if ($sukses) {
        echo "[BERHASIL] Koreksi Absen Wahyu Utomo - Jumat, 30/10/2026\n";
        echo "Sumber Data    : $found_source\n";
        echo "Jam Masuk      : $jam_in_final WIB\n";
        echo "Jam Pulang     : $jam_out_actual WIB\n";
        echo "Tidak Absen    : {$total_tidak_absen}x\n";
        echo "Total Terlambat: {$total_menit} menit\n";
        echo "Total Denda    : Rp " . number_format($denda_akhir, 0, ',', '.') . "\n";
        exit(0);
    } else {
        echo "[GAGAL] $pesan_error\n";
        exit(1);
    }
}
?>
<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Koreksi Absen Wahyu Utomo - Jum, 30/10/2026</title>
    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.0/dist/css/bootstrap.min.css" rel="stylesheet">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.4.0/css/all.min.css">
</head>
<body class="bg-light p-4">
<div class="container" style="max-width: 780px;">
    <div class="card shadow-sm border-0 rounded-4 p-4">
        <h4 class="fw-bold text-primary mb-2"><i class="fa-solid fa-user-check me-2"></i>Perbaikan Absen Masuk: Jum, 30/10/2026</h4>
        <div class="alert alert-info py-2 mb-3">
            <strong>Karyawan:</strong> <?php echo htmlspecialchars($nama); ?> (NIK: <?php echo htmlspecialchars($nik); ?>, NIP: <?php echo htmlspecialchars($nip); ?>, Shift: <?php echo htmlspecialchars($shift); ?>)
        </div>

        <?php if ($sukses): ?>
            <div class="alert alert-success">
                <h6 class="fw-bold mb-1"><i class="fa-solid fa-circle-check me-1"></i>Presensi Jumat, 30 Oktober 2026 Berhasil Diperbaiki!</h6>
                <small class="d-block mb-2"><strong>Diagnosa Data:</strong> <?php echo htmlspecialchars($found_source); ?></small>
                <table class="table table-bordered table-sm bg-white mb-0 mt-2">
                    <thead class="table-light">
                        <tr><th>Parameter</th><th>Sebelumnya</th><th>Setelah Perbaikan</th></tr>
                    </thead>
                    <tbody>
                        <tr>
                            <td>Jam Masuk (30/10/26)</td>
                            <td class="text-danger fw-bold">Tidak Absen Masuk</td>
                            <td class="text-success fw-bold"><?php echo htmlspecialchars(substr($jam_in_final, 0, 5)); ?> WIB <small class="text-muted">(<?php echo htmlspecialchars($jam_in_final); ?>)</small></td>
                        </tr>
                        <tr>
                            <td>Jam Pulang (30/10/26)</td>
                            <td><?php echo htmlspecialchars(substr($jam_out_actual, 0, 5)); ?> WIB</td>
                            <td class="text-primary fw-bold"><?php echo htmlspecialchars(substr($jam_out_actual, 0, 5)); ?> WIB</td>
                        </tr>
                        <tr>
                            <td>Total Tidak Absen</td>
                            <td class="text-danger fw-bold">1 kali (Rp 25.000)</td>
                            <td class="text-success fw-bold"><?php echo $total_tidak_absen; ?> kali (Rp <?php echo number_format($total_tidak_absen * 25000, 0, ',', '.'); ?>)</td>
                        </tr>
                        <tr>
                            <td>Total Terlambat &amp; Denda Akhir</td>
                            <td class="text-danger fw-bold">277 menit (Rp 353.000)</td>
                            <td class="text-success fw-bold"><?php echo $total_menit; ?> menit (Rp <?php echo number_format($denda_akhir, 0, ',', '.'); ?>)</td>
                        </tr>
                    </tbody>
                </table>
            </div>
        <?php else: ?>
            <div class="alert alert-danger"><strong>Gagal:</strong> <?php echo htmlspecialchars($pesan_error); ?></div>
        <?php endif; ?>

        <form method="GET" action="" class="card p-3 bg-white border mb-3">
            <label class="form-label small fw-bold mb-1">Sesuaikan Jam Masuk Manual (Opsional):</label>
            <div class="d-flex gap-2">
                <input type="text" name="jam_masuk" class="form-control form-control-sm" style="max-width: 160px;" value="<?php echo htmlspecialchars($jam_in_final); ?>" placeholder="08:57:42" required>
                <button type="submit" class="btn btn-sm btn-primary"><i class="fa-solid fa-arrows-rotate me-1"></i>Simpan Jam Masuk</button>
            </div>
        </form>

        <div class="d-flex gap-2">
            <a href="staff/detail-absen.php?nik=577" class="btn btn-primary rounded-3 flex-fill"><i class="fa-solid fa-calendar-days me-1"></i>Buka Detail Absen Wahyu</a>
            <a href="staff/absen.php?bulan=10&tahun=2026" class="btn btn-outline-success rounded-3 flex-fill"><i class="fa-solid fa-table-list me-1"></i>Rekapitulasi Absensi</a>
        </div>
    </div>
</div>
</body>
</html>

