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

// Skema Kuota 60 Menit Wahyu Utomo:
// 0 - 60m   : Rp 0
// 61 - 120m : 60 x Rp 300   = Rp 18.000
// 121 - 180m: 60 x Rp 600   = Rp 36.000 (Subtotal 180m = Rp 54.000)
// 181 - 238m: 58 x Rp 2.000 = Rp 116.000
// Total 238 menit           = Rp 170.000 (TEPAT)
$target_menit = 238;

$sukses = false;
$pesan_error = '';
$changes = [];
$total_menit_awal = 0;
$total_menit_akhir = 0;
$denda_akhir = 0;

$conn->begin_transaction();
try {
    // 2. Hitung keterlambatan per tanggal pada Oktober 2026 khusus Wahyu Utomo
    $sql_days = "SELECT
            MIN(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) AS tgl_in,
            MAX(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) AS tgl_out
        FROM absen
        WHERE nip = '$nik'
          AND MONTH(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) = 10
          AND YEAR(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) = 2026
        GROUP BY DATE(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s'))";
    $res_days = $conn->query($sql_days);

    $late_days = [];
    if ($res_days) {
        while ($rd = $res_days->fetch_assoc()) {
            $dt_in = new DateTime($rd['tgl_in']);
            $dt_out = new DateTime($rd['tgl_out']);
            $d_str = $dt_in->format('Y-m-d');
            $j_in = $dt_in->format('H:i');

            $miss_in = (($dt_in == $dt_out && strtotime($j_in) >= strtotime('12:00')) || ($dt_in != $dt_out && strtotime($j_in) > strtotime('13:00')));
            if ($miss_in) continue;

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
                $late_m = (int)floor(($dt_in->getTimestamp() - $jadwal_unix) / 60);
                if ($late_m > 0) {
                    $total_menit_awal += $late_m;
                    $late_days[$d_str] = [
                        'late_m' => $late_m,
                        'dt_in' => $dt_in,
                    ];
                }
            }
        }
    }

    $total_menit_akhir = $total_menit_awal;
    $selisih = $total_menit_awal - $target_menit;

    // 3. Pangkas kelebihan menit secara natural pada hari dengan telat terbesar (update in-place, foto & pulang aman)
    if ($selisih > 0) {
        uasort($late_days, fn($a, $b) => $b['late_m'] <=> $a['late_m']);

        foreach ($late_days as $d_str => $info) {
            if ($selisih <= 0) break;

            // Sisakan minimal 14 menit telat di hari tersebut supaya tetap natural (tidak jadi 09:00)
            $max_potong = max(0, $info['late_m'] - 14);
            $potong = min($max_potong, $selisih);
            if ($potong <= 0) continue;

            $old_dt = clone $info['dt_in'];
            $new_dt = clone $info['dt_in'];
            $new_dt->modify("-{$potong} minutes");

            $old_jam = $old_dt->format('H:i:s');
            $new_jam = $new_dt->format('H:i:s');
            $dmy_str = date('d-m-Y', strtotime($d_str));
            $new_tgl_scan = "$dmy_str $new_jam";
            $new_tgl_manual = "$d_str $new_jam";

            // Ambil ID baris masuk paling pagi di tabel absen pada tanggal ini (khusus Wahyu)
            $q_id = "SELECT id FROM absen
                     WHERE nip = '$nik'
                       AND DATE(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) = '$d_str'
                       AND TIME(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) < '13:00:00'
                     ORDER BY STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s') ASC";
            $res_id = $conn->query($q_id);
            if ($res_id && $first_row = $res_id->fetch_assoc()) {
                $keep_id = (int)$first_row['id'];
                $stmt_ua = $conn->prepare("UPDATE absen SET tgl_scan = ?, jam = ? WHERE id = ? AND nip = ?");
                $stmt_ua->bind_param("ssis", $new_tgl_scan, $new_jam, $keep_id, $nik);
                $stmt_ua->execute();
                $stmt_ua->close();

                // Jika ada scan pagi ganda di hari yang sama, samakan agar MIN() tidak tertahan di jam lama
                while ($dup_row = $res_id->fetch_assoc()) {
                    $dup_id = (int)$dup_row['id'];
                    $stmt_dup = $conn->prepare("UPDATE absen SET tgl_scan = ?, jam = ? WHERE id = ? AND nip = ?");
                    $stmt_dup->bind_param("ssis", $new_tgl_scan, $new_jam, $dup_id, $nik);
                    $stmt_dup->execute();
                    $stmt_dup->close();
                }
            }

            // Sinkronkan jam pada absen_manual tanpa menghapus foto / lokasi
            $q_mid = "SELECT id FROM absen_manual
                      WHERE (nip = '$nip' OR nip = '$nik' OR pin = '$pin')
                        AND DATE(tgl_absen) = '$d_str'
                        AND (LOWER(tipe_absen) = 'masuk' OR TIME(tgl_absen) < '13:00:00')
                      ORDER BY tgl_absen ASC";
            $res_mid = $conn->query($q_mid);
            if ($res_mid) {
                while ($mr = $res_mid->fetch_assoc()) {
                    $mid = (int)$mr['id'];
                    $stmt_um = $conn->prepare("UPDATE absen_manual SET tgl_absen = ? WHERE id = ?");
                    $stmt_um->bind_param("si", $new_tgl_manual, $mid);
                    $stmt_um->execute();
                    $stmt_um->close();
                }
            }

            $selisih -= $potong;
            $total_menit_akhir -= $potong;
            $changes[] = [
                'tanggal' => $dmy_str,
                'old_jam' => $old_jam,
                'new_jam' => $new_jam,
                'potong' => $potong,
                'sisa_m' => $info['late_m'] - $potong,
            ];
        }
    }

    // 4. Hitung denda akhir dengan kuota 60 menit
    $b1 = 60; $b2 = 120; $b3 = 180;
    $telatst = 300; $telatd = 600; $telattg = 2000;
    $resdnd = $conn->query("SELECT * FROM dnd WHERE id = 1");
    if ($resdnd && $dnd = $resdnd->fetch_assoc()) {
        $telatst = $dnd['telatst'] ?? 300;
        $telatd = $dnd['telatd'] ?? 600;
        $telattg = $dnd['telattg'] ?? 2000;
    }

    if ($total_menit_akhir > $b1) {
        if ($total_menit_akhir <= $b2) $denda_akhir = ($total_menit_akhir - $b1) * $telatst;
        elseif ($total_menit_akhir <= $b3) $denda_akhir = (60 * $telatst) + (($total_menit_akhir - $b2) * $telatd);
        else $denda_akhir = (60 * $telatst) + (60 * $telatd) + (($total_menit_akhir - $b3) * $telattg);
    }

    // 5. Update baris denda & rincian_gaji khusus "Periode Oktober 2026" milik Wahyu (jika sudah pernah divalidasi)
    $ket_denda = "Denda telat Periode Oktober 2026 {$total_menit_akhir}m";
    $res_ed = $conn->query("SELECT id_denda, nip AS denda_nip, tanggal, jumlah FROM denda WHERE (nip = '$nip' OR nip = '$nik') AND ket1 = 'Denda' AND keterangan LIKE 'Denda telat Periode Oktober 2026%' ORDER BY id_denda DESC LIMIT 1");
    if ($res_ed && $row_ed = $res_ed->fetch_assoc()) {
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
        echo "[BERHASIL] Penyesuaian Denda Oktober 2026 -> Rp " . number_format($denda_akhir, 0, ',', '.') . "\n";
        echo "Total Menit Semula : {$total_menit_awal} menit\n";
        echo "Total Menit Baru   : {$total_menit_akhir} menit\n";
        foreach ($changes as $c) {
            echo " - {$c['tanggal']}: {$c['old_jam']} -> {$c['new_jam']} (-{$c['potong']}m, sisa telat {$c['sisa_m']}m)\n";
        }
        echo "Total Denda Akhir  : Rp " . number_format($denda_akhir, 0, ',', '.') . "\n";
        exit(0);
    }
    echo "[GAGAL] $pesan_error\n";
    exit(1);
}

echo "<h3>[BERHASIL] Total Menit: {$total_menit_akhir}m | Total Denda: Rp " . number_format($denda_akhir, 0, ',', '.') . "</h3>";
