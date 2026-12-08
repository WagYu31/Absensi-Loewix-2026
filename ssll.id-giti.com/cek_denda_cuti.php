<?php
// Cek Denda Cuti (READ-ONLY) — logika sama persis dengan staff/penggajian.php
// Pemakaian: php cek_denda_cuti.php [bulan_gaji] [tahun_gaji] [nik_opsional]
// Contoh   : php cek_denda_cuti.php 12 2026        -> slip gaji Desember 2026 (denda dari cuti November 2026)
//            php cek_denda_cuti.php 12 2026 244    -> hanya karyawan NIK 244
if (php_sapi_name() !== 'cli') {
    http_response_code(403);
    exit('Hanya bisa dijalankan dari terminal.');
}

include __DIR__ . '/conn.php';

$bulan_gaji = str_pad($argv[1] ?? date('m'), 2, '0', STR_PAD_LEFT);
$tahun_gaji = $argv[2] ?? date('Y');
$filter_nik = $argv[3] ?? '';

$periode_gaji_dt  = new DateTime("$tahun_gaji-$bulan_gaji-01");
$periode_denda_dt = (clone $periode_gaji_dt)->modify('-1 month');
$tahun_denda      = $periode_denda_dt->format('Y');
$end_denda_dt     = new DateTime($periode_denda_dt->format('Y-m-t'));
$year_start_str   = "$tahun_denda-01-01";
$month_start_str  = $periode_denda_dt->format('Y-m-01');
$month_end_str    = $end_denda_dt->format('Y-m-d');

// Jatah cuti & hari libur
$jatah_global = 0;
$st = $conn->prepare("SELECT jumlah FROM jatah_cuti_tahunan WHERE tahun = ? LIMIT 1");
$st->bind_param("s", $tahun_denda);
$st->execute();
if ($r = $st->get_result()->fetch_assoc()) $jatah_global = (int)$r['jumlah'];
$st->close();

$holidays = [];
$st = $conn->prepare("SELECT tanggal_merah FROM kalender_kerja WHERE libur = 'yes' AND YEAR(tanggal_merah) = ?");
$st->bind_param("s", $tahun_denda);
$st->execute();
$res = $st->get_result();
while ($r = $res->fetch_assoc()) if (!empty($r['tanggal_merah'])) $holidays[$r['tanggal_merah']] = true;
$st->close();

function hariKerja($a, $b, $holidays) {
    if (empty($a) || empty($b) || $a == '0000-00-00' || $b == '0000-00-00') return 0;
    $s = new DateTime($a); $e = new DateTime($b);
    if ($s > $e) return 0;
    $e->modify('+1 day');
    $n = 0;
    foreach (new DatePeriod($s, new DateInterval('P1D'), $e) as $d) {
        if ($d->format('N') != 7 && !isset($holidays[$d->format('Y-m-d')])) $n++;
    }
    return $n;
}

function cutiMap($conn, $from, $to) {
    $map = [];
    $st = $conn->prepare("SELECT nip, tgl_mulai, tgl_selesai FROM cuti WHERE verif = 'Disetujui' AND potong_gaji = 1 AND deleted_at IS NULL AND tgl_selesai >= ? AND tgl_mulai <= ?");
    $st->bind_param("ss", $from, $to);
    $st->execute();
    $res = $st->get_result();
    while ($r = $res->fetch_assoc()) $map[$r['nip']][] = $r;
    $st->close();
    return $map;
}
$cuti_ytd = cutiMap($conn, $year_start_str, $month_end_str);
$cuti_bln = cutiMap($conn, $month_start_str, $month_end_str);

// Gaji & tunjangan jabatan dari rincian_gaji periode gaji (sama dengan slip gaji)
$rg_map = [];
$st = $conn->prepare("SELECT nip, gaji, tunjangan_jabatan FROM rincian_gaji WHERE MONTH(tanggal) = ? AND YEAR(tanggal) = ?");
$st->bind_param("ss", $bulan_gaji, $tahun_gaji);
$st->execute();
$res = $st->get_result();
while ($r = $res->fetch_assoc()) $rg_map[$r['nip']] = $r;
$st->close();

function tunjanganMasaKerja($tgl_masuk) {
    $masuk = (!empty($tgl_masuk) && $tgl_masuk !== '0000-00-00') ? $tgl_masuk : date('Y-m-d');
    $d = date_diff(date_create($masuk), date_create(date('Y-m-d')));
    $bln = $d->y * 12 + $d->m;
    if ($bln < 12) return 0;
    if ($bln < 24) return 100000;
    if ($bln < 36) return 200000;
    if ($bln < 48) return 300000;
    if ($bln < 60) return 400000;
    if ($bln < 120) return 500000;
    if ($bln < 180) return 1000000;
    return 1500000;
}

$sql = "SELECT nip, nik, nama, gaji_pokok, tunjangan, tanggal_masuk FROM karyawan WHERE status_karyawan = 'aktif' AND deleted_at IS NULL AND nip NOT IN ('001','70326')";
if ($filter_nik !== '') {
    $f = $conn->real_escape_string($filter_nik);
    $sql .= " AND (nik = '$f' OR nip = '$f')";
}
$sql .= " ORDER BY nama ASC";
$karyawan = $conn->query($sql)->fetch_all(MYSQLI_ASSOC);

$rp = fn($n) => 'Rp ' . number_format($n, 0, ',', '.');
$bln = ['01'=>'Januari','02'=>'Februari','03'=>'Maret','04'=>'April','05'=>'Mei','06'=>'Juni','07'=>'Juli','08'=>'Agustus','09'=>'September','10'=>'Oktober','11'=>'November','12'=>'Desember'];

echo "\n=== CEK DENDA CUTI — Slip Gaji {$bln[$bulan_gaji]} $tahun_gaji (cuti bulan {$bln[$periode_denda_dt->format('m')]} $tahun_denda) ===\n";
echo "Jatah cuti tahunan $tahun_denda: $jatah_global hari | Rumus: (Gaji Pokok + Tunj. Jabatan + Masa Kerja) / 26 x hari lebih\n\n";
printf("%-5s %-28s %5s %6s %6s %5s %6s %14s %14s %14s\n", 'NIK', 'Nama', 'Jatah', 'YTD', 'BlnIni', 'Sisa', 'Lebih', 'Gaji+Tunj', 'Per Hari', 'Denda Cuti');
echo str_repeat('-', 125) . "\n";

$total = 0; $jml = 0;
foreach ($karyawan as $k) {
    $nip = $k['nip'];
    $jatah = 0;
    if (!empty($k['tanggal_masuk']) && $k['tanggal_masuk'] != '0000-00-00') {
        if ((new DateTime($k['tanggal_masuk']))->modify('+6 months') <= $end_denda_dt) $jatah = $jatah_global;
    }

    $ytd = 0;
    foreach ($cuti_ytd[$nip] ?? [] as $c) {
        $ytd += hariKerja(max($c['tgl_mulai'], $year_start_str), min($c['tgl_selesai'], $month_end_str), $holidays);
    }
    $bulan_ini = 0;
    foreach ($cuti_bln[$nip] ?? [] as $c) {
        $bulan_ini += hariKerja(max($c['tgl_mulai'], $month_start_str), min($c['tgl_selesai'], $month_end_str), $holidays);
    }

    $sisa_sebelum = $jatah - ($ytd - $bulan_ini);
    $lebih = ($sisa_sebelum < $bulan_ini) ? $bulan_ini - max(0, $sisa_sebelum) : 0;

    $rg = $rg_map[$nip] ?? null;
    $gaji_dasar = ($rg && (float)$rg['gaji'] != 0) ? (float)$rg['gaji'] : (float)$k['gaji_pokok'];
    $tunj_jab = ($rg && (float)$rg['tunjangan_jabatan'] != 0) ? (float)$rg['tunjangan_jabatan'] : 0;
    $gaji_tunj = $gaji_dasar + $tunj_jab + tunjanganMasaKerja($k['tanggal_masuk']);
    $per_hari = $gaji_tunj / 26;
    $denda = $per_hari * $lebih;

    if ($filter_nik === '' && $ytd == 0) continue; // sembunyikan yang belum pernah cuti potong
    if ($denda > 0) { $total += $denda; $jml++; }

    printf("%-5s %-28s %5d %6d %6d %5d %6d %14s %14s %14s%s\n",
        $k['nik'], mb_strimwidth($k['nama'], 0, 28, '…'), $jatah, $ytd, $bulan_ini, $jatah - $ytd, $lebih,
        $rp($gaji_tunj), $rp($per_hari), $rp($denda), $denda > 0 ? '  <== KENA POTONG' : '');
}

echo str_repeat('-', 125) . "\n";
echo "Karyawan kena denda cuti: $jml orang | Total denda cuti: " . $rp($total) . "\n";
echo "Catatan: YTD = cuti berstatus Potong s/d akhir bulan cuti. Sisa minus tapi Lebih = 0 berarti kelebihannya sudah dipotong di slip bulan sebelumnya.\n\n";
