<?php
session_start();

if (!isset($_SESSION['nip']) || !in_array($_SESSION['role'], ['admin', 'superadmin'])) {
    header('Location: index.php');
    exit();
}

include '../conn.php';
include_once __DIR__ . '/../attendance_penalty_helper.php';

$karyawan_list = [];
$resKar = $conn->query("SELECT nip, nik, nama, gaji_pokok, tanggal_masuk FROM karyawan WHERE status_karyawan = 'aktif' AND deleted_at IS NULL AND nip NOT IN ('001', '70326') ORDER BY nama ASC");
if ($resKar) {
    while ($rk = $resKar->fetch_assoc()) {
        $karyawan_list[] = $rk;
    }
    $resKar->close();
}

$bulanNames = [
    1 => 'Januari', 2 => 'Februari', 3 => 'Maret', 4 => 'April',
    5 => 'Mei', 6 => 'Juni', 7 => 'Juli', 8 => 'Agustus',
    9 => 'September', 10 => 'Oktober', 11 => 'November', 12 => 'Desember'
];

$presets = [
    'jan_telat' => [
        'label' => '1. Jan Cuti 3 + Telat 480m (Bos)',
        'eligible' => 1,
        'rows' => [
            1 => ['cuti' => 3, 'telat' => 480, 'pulang_jam' => 0, 'lupa_in' => 0, 'lupa_out' => 0],
            2 => ['cuti' => 4, 'telat' => 0,   'pulang_jam' => 0, 'lupa_in' => 0, 'lupa_out' => 0],
        ],
    ],
    'pulang_cepat' => [
        'label' => '2. Carry-Over + Pulang Jam 12.00',
        'eligible' => 1,
        'rows' => [
            1 => ['cuti' => 0, 'telat' => 600, 'pulang_jam' => 0, 'lupa_in' => 0, 'lupa_out' => 0],
            2 => ['cuti' => 0, 'telat' => 60,  'pulang_jam' => 5, 'lupa_in' => 0, 'lupa_out' => 0],
        ],
    ],
    'free300' => [
        'label' => '3. 15 Hr Habis -> Free 300m',
        'eligible' => 1,
        'rows' => [
            1 => ['cuti' => 3, 'telat' => 0,   'pulang_jam' => 0, 'lupa_in' => 0, 'lupa_out' => 0],
            2 => ['cuti' => 4, 'telat' => 0,   'pulang_jam' => 0, 'lupa_in' => 0, 'lupa_out' => 0],
            3 => ['cuti' => 5, 'telat' => 0,   'pulang_jam' => 0, 'lupa_in' => 0, 'lupa_out' => 0],
            4 => ['cuti' => 3, 'telat' => 0,   'pulang_jam' => 0, 'lupa_in' => 0, 'lupa_out' => 0],
            5 => ['cuti' => 0, 'telat' => 200, 'pulang_jam' => 0, 'lupa_in' => 0, 'lupa_out' => 0],
            6 => ['cuti' => 0, 'telat' => 580, 'pulang_jam' => 0, 'lupa_in' => 0, 'lupa_out' => 0],
        ],
    ],
    'karyawan_baru' => [
        'label' => '4. Karyawan Baru (< 6 Bln)',
        'eligible' => 0,
        'rows' => [
            1 => ['cuti' => 0, 'telat' => 480, 'pulang_jam' => 0, 'lupa_in' => 1, 'lupa_out' => 1],
        ],
    ],
];

$presetKey = $_REQUEST['preset'] ?? ($_SERVER['REQUEST_METHOD'] === 'POST' ? '' : 'jan_telat');
$selectedNip = trim((string)($_REQUEST['karyawan_nip'] ?? ''));
$gajiPokok = isset($_REQUEST['gaji_pokok']) ? max(0, (float)$_REQUEST['gaji_pokok']) : 5000000;
$eligibleSixMonths = isset($_REQUEST['eligible']) ? ((int)$_REQUEST['eligible'] === 1) : true;
$globalJatah = isset($_REQUEST['global_jatah']) ? max(0, (int)$_REQUEST['global_jatah']) : 12;

if ($selectedNip !== '' && $_SERVER['REQUEST_METHOD'] !== 'POST') {
    foreach ($karyawan_list as $kRow) {
        if ($kRow['nip'] === $selectedNip) {
            $gajiPokok = (float)($kRow['gaji_pokok'] ?? 5000000);
            if (!empty($kRow['tanggal_masuk']) && $kRow['tanggal_masuk'] !== '0000-00-00') {
                $eligibleSixMonths = (new DateTime($kRow['tanggal_masuk']))->modify('+6 months') <= new DateTime('2027-01-31');
            }
            break;
        }
    }
}

$monthlyInputs = [];
for ($m = 1; $m <= 12; $m++) {
    $monthlyInputs[$m] = ['cuti' => 0, 'telat' => 0, 'pulang_jam' => 0, 'lupa_in' => 0, 'lupa_out' => 0];
}

if (isset($presets[$presetKey])) {
    $eligibleSixMonths = ((int)$presets[$presetKey]['eligible'] === 1);
    foreach ($presets[$presetKey]['rows'] as $pm => $pr) {
        $monthlyInputs[$pm] = $pr;
    }
} elseif ($_SERVER['REQUEST_METHOD'] === 'POST') {
    for ($m = 1; $m <= 12; $m++) {
        $monthlyInputs[$m] = [
            'cuti'       => max(0, (int)($_POST['cuti'][$m] ?? 0)),
            'telat'      => max(0, (int)($_POST['telat'][$m] ?? 0)),
            'pulang_jam' => max(0, (float)($_POST['pulang_jam'][$m] ?? 0)),
            'lupa_in'    => max(0, (int)($_POST['lupa_in'][$m] ?? 0)),
            'lupa_out'   => max(0, (int)($_POST['lupa_out'][$m] ?? 0)),
        ];
    }
}

// Jalankan mesin produksi simulateYearlyLeaveAndPenaltyTimeline secara read-only untuk bulan 1..12 tahun 2027
$simEmp = [
    'nip'           => 'SIMULASI_2027',
    'nik'           => 'SIM',
    'shifting'      => 'N',
    'tanggal_masuk' => $eligibleSixMonths ? '2025-01-01' : '2026-11-01',
];
$absenByMonth = [];
$paidLeaveByMonth = [];
for ($m = 1; $m <= 12; $m++) {
    $ymKey = sprintf('2027-%02d', $m);
    $row = $monthlyInputs[$m];
    $totalMenitTelatDanPulang = (int)$row['telat'] + (int)round(((float)$row['pulang_jam']) * 60);
    $paidLeaveByMonth[$ymKey] = $row['cuti'];
    $absenByMonth[$ymKey] = [
        '__sim_override' => [
            'menit_terlambat'    => $totalMenitTelatDanPulang,
            'tidak_absen_masuk'  => $row['lupa_in'],
            'tidak_absen_pulang' => $row['lupa_out'],
            'lupa_absen'         => $row['lupa_in'] + $row['lupa_out'],
            'lupa_absen_potong'  => $row['lupa_in'],
            'hadir'              => 25,
            'cuti'               => $row['cuti'],
            'alfa'               => 0,
        ],
    ];
}

$tarifProRateHarian = $gajiPokok / getLeavePenaltyWorkdaysDivisor(2027);
$simResults = [];
$totalHariProRate = 0;
$totalRupiahProRate = 0.0;
for ($m = 1; $m <= 12; $m++) {
    $res = simulateYearlyLeaveAndPenaltyTimeline(
        $simEmp,
        2027,
        $m,
        [2027 => $globalJatah],
        $absenByMonth,
        [],
        [],
        $paidLeaveByMonth,
        [],
        '2027-12-31'
    );
    $hariDenda = (int)($res['hari_denda_bulan'] ?? 0);
    $rpDenda = $hariDenda * $tarifProRateHarian;
    $res['rupiah_denda_bulan'] = $rpDenda;
    $simResults[$m] = $res;
    $totalHariProRate += $hariDenda;
    $totalRupiahProRate += $rpDenda;
}
$lastDec = $simResults[12] ?? [];
?>
<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Demo &amp; Simulasi Aturan Absensi 2027 - Gravitti Tech</title>
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link href="https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:ital,wght@0,300..800;1,300..800&display=swap" rel="stylesheet">
    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.0/dist/css/bootstrap.min.css" rel="stylesheet">
    <script src="https://kit.fontawesome.com/a97d5963a4.js" crossorigin="anonymous"></script>
    <link rel="stylesheet" href="../assets/css/main-styles.css">
    <link rel="stylesheet" href="../assets/css/sidebar.css">
    <style>
        body {
            font-family: 'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, sans-serif !important;
            background: #f1f5f9 !important;
            color: #0f172a;
        }
        .page-specific-header {
            background: linear-gradient(135deg, #0f172a 0%, #1e3a8a 55%, #0284c7 100%) !important;
            color: #fff;
            padding: 2rem 0 4rem 0 !important;
            margin-bottom: -44px !important;
        }
        .page-specific-header h1 {
            font-weight: 800 !important;
            font-size: 1.55rem !important;
            color: #fff !important;
        }
        .kpi-grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
            gap: 1rem;
            margin-bottom: 1.25rem;
        }
        .kpi-box {
            background: #fff;
            border: 1px solid #e2e8f0;
            border-radius: 18px;
            padding: 1rem 1.2rem;
            box-shadow: 0 6px 18px rgba(15, 23, 42, 0.04);
        }
        .kpi-lbl { font-size: 0.72rem; font-weight: 700; text-transform: uppercase; color: #64748b; letter-spacing: 0.4px; }
        .kpi-val { font-size: 1.35rem; font-weight: 800; color: #0f172a; margin-top: 2px; }
        .card-sim {
            background: #fff;
            border: 1px solid #e2e8f0;
            border-radius: 20px;
            box-shadow: 0 8px 24px rgba(15, 23, 42, 0.04);
            overflow: hidden;
        }
        .sim-input { max-width: 82px; text-align: center; font-weight: 600; font-size: 0.85rem; }
        .table-sim th { background: #f8fafc; font-size: 0.73rem; text-transform: uppercase; letter-spacing: 0.4px; color: #334155; }
        .table-sim td { vertical-align: middle; font-size: 0.84rem; }
    </style>
</head>
<body>
    <?php include 'nav/sidebar.php'; ?>
    <div class="main-content-wrapper p-0">
        <div class="header-banner page-specific-header no-print">
            <div class="container-fluid px-lg-4 d-flex flex-wrap justify-content-between align-items-center gap-2">
                <div>
                    <span class="badge bg-info text-dark fw-bold mb-1">MODE DEMO / READ-ONLY (TIDAK MENGUBAH DATABASE)</span>
                    <h1><i class="fa-solid fa-flask-vial me-2"></i>Simulator Aturan Absensi &amp; Cuti 2027</h1>
                    <p class="small opacity-80 mb-0">Uji coba langsung logika mesin produksi (Batas 3&rarr;4&rarr;5&rarr;6/bln, 15 hr, 480m, Free 300m, Pro-rate Gaji Pokok / 25).</p>
                </div>
                <a href="denda.php" class="btn btn-light btn-sm rounded-3 fw-bold px-3">
                    <i class="fa-solid fa-arrow-left me-1"></i>Kembali ke Kelola Denda
                </a>
            </div>
        </div>

        <div class="dashboard-content">
            <div class="container-fluid px-lg-4">
                <div class="kpi-grid">
                    <div class="kpi-box">
                        <div class="kpi-lbl">Jatah Tahunan Efektif</div>
                        <div class="kpi-val text-primary"><?php echo (int)($lastDec['jatah_efektif'] ?? 0); ?> Hari</div>
                        <div class="small text-muted">Sisa akhir tahun: <strong><?php echo (int)($lastDec['sisa_cuti_tahun'] ?? 0); ?> hr</strong></div>
                    </div>
                    <div class="kpi-box">
                        <div class="kpi-lbl">Tarif Pro-rate Harian</div>
                        <div class="kpi-val">Rp <?php echo number_format($tarifProRateHarian, 0, ',', '.'); ?></div>
                        <div class="small text-muted">Rumus: Gaji Pokok / 25 hari</div>
                    </div>
                    <div class="kpi-box">
                        <div class="kpi-lbl">Total Kena Pro-rate (1 Thn)</div>
                        <div class="kpi-val text-danger"><?php echo $totalHariProRate; ?> Hari</div>
                        <div class="small text-muted">Rp <?php echo number_format($totalRupiahProRate, 0, ',', '.'); ?></div>
                    </div>
                    <div class="kpi-box">
                        <div class="kpi-lbl">Sisa Menit (Ke Bln Dpn) &amp; Free</div>
                        <div class="kpi-val text-success"><?php echo (int)($lastDec['carry_out_menit'] ?? 0); ?> mnt</div>
                        <div class="small text-muted">
                            <?php if (!empty($lastDec['free300_aktif'])): ?>
                                Free 300m AKTIF (sisa <?php echo (int)$lastDec['free300_sisa']; ?>m)
                            <?php else: ?>
                                Free 300m belum aktif (15 hr belum habis)
                            <?php endif; ?>
                        </div>
                    </div>
                </div>

                <!-- Preset & Parameter -->
                <div class="card-sim p-3 p-lg-4 mb-3">
                    <div class="d-flex flex-wrap gap-2 mb-3 align-items-center">
                        <span class="small fw-bold text-secondary me-1"><i class="fa-solid fa-bolt me-1 text-warning"></i>Skenario Cepat:</span>
                        <?php foreach ($presets as $pk => $pv): ?>
                            <a href="?preset=<?php echo urlencode($pk); ?>&amp;gaji_pokok=<?php echo (int)$gajiPokok; ?>"
                               class="btn btn-sm <?php echo ($presetKey === $pk) ? 'btn-primary' : 'btn-outline-primary'; ?> rounded-pill fw-semibold">
                                <?php echo htmlspecialchars($pv['label']); ?>
                            </a>
                        <?php endforeach; ?>
                    </div>

                    <form method="POST" action="simulasi_aturan_2027.php">
                        <div class="row g-3 align-items-end mb-3">
                            <div class="col-md-4">
                                <label class="form-label small fw-bold text-secondary">Ambil Contoh Gaji dari Karyawan (Opsional)</label>
                                <select class="form-select form-select-sm rounded-3" id="karSample" onchange="applyEmployeeSample(this)">
                                    <option value="">-- Custom / Input Manual --</option>
                                    <?php foreach ($karyawan_list as $kRow): ?>
                                        <option value="<?php echo htmlspecialchars($kRow['nip']); ?>"
                                                data-gaji="<?php echo (float)($kRow['gaji_pokok'] ?? 0); ?>"
                                                data-eligible="<?php echo (!empty($kRow['tanggal_masuk']) && $kRow['tanggal_masuk'] !== '0000-00-00' && (new DateTime($kRow['tanggal_masuk']))->modify('+6 months') <= new DateTime('2027-01-31')) ? '1' : '0'; ?>"
                                                <?php if ($selectedNip === $kRow['nip']) echo 'selected'; ?>>
                                            <?php echo htmlspecialchars($kRow['nama'] . ' (' . $kRow['nik'] . ') — Rp ' . number_format((float)($kRow['gaji_pokok'] ?? 0), 0, ',', '.')); ?>
                                        </option>
                                    <?php endforeach; ?>
                                </select>
                            </div>
                            <div class="col-md-3">
                                <label class="form-label small fw-bold text-secondary">Gaji Pokok Simulasi (Rp)</label>
                                <input type="number" class="form-control form-control-sm rounded-3 fw-bold" id="inputGajiPokok" name="gaji_pokok" value="<?php echo (int)$gajiPokok; ?>" min="0" step="50000">
                            </div>
                            <div class="col-md-3">
                                <label class="form-label small fw-bold text-secondary">Status Masa Kerja</label>
                                <select class="form-select form-select-sm rounded-3" id="inputEligible" name="eligible">
                                    <option value="1" <?php if ($eligibleSixMonths) echo 'selected'; ?>>&ge; 6 Bulan (12 + 3 = 15 hari)</option>
                                    <option value="0" <?php if (!$eligibleSixMonths) echo 'selected'; ?>>&lt; 6 Bulan (Jatah 0 hari)</option>
                                </select>
                            </div>
                            <div class="col-md-2">
                                <input type="hidden" name="global_jatah" value="<?php echo $globalJatah; ?>">
                                <button type="submit" class="btn btn-primary btn-sm w-100 rounded-3 fw-bold py-2">
                                    <i class="fa-solid fa-play me-1"></i>Hitung Simulasi
                                </button>
                            </div>
                        </div>

                        <div class="table-responsive">
                            <table class="table table-bordered table-hover table-sim mb-0">
                                <thead class="text-center">
                                    <tr>
                                        <th>Bulan 2027</th>
                                        <th>Batas Bln</th>
                                        <th>Cuti (hr)</th>
                                        <th>Telat (mnt)</th>
                                        <th>Izin Pulang Cepat</th>
                                        <th>Lupa Masuk (x)</th>
                                        <th>Lupa Plg (x)</th>
                                        <th>Masuk Kuota Bln</th>
                                        <th>Sisa Kuota Thn</th>
                                        <th>Sisa Menit (Ke Bln Dpn)</th>
                                        <th>Free 300m</th>
                                        <th>Pro-rate (Gapok / 25)</th>
                                    </tr>
                                </thead>
                                <tbody>
                                    <?php for ($m = 1; $m <= 12; $m++):
                                        $inp = $monthlyInputs[$m];
                                        $r = $simResults[$m];
                                        $hariDenda = (int)($r['hari_denda_bulan'] ?? 0);
                                        $rpDenda = (float)($r['rupiah_denda_bulan'] ?? 0);
                                    ?>
                                    <tr class="<?php echo ($hariDenda > 0) ? 'table-danger' : ''; ?>">
                                        <td class="fw-bold"><?php echo $bulanNames[$m]; ?></td>
                                        <td class="text-center"><span class="badge bg-primary-subtle text-primary fw-bold"><?php echo (int)($r['batas_cuti_bulanan'] ?? 0); ?> hr</span></td>
                                        <td class="text-center"><input type="number" min="0" name="cuti[<?php echo $m; ?>]" value="<?php echo (int)$inp['cuti']; ?>" class="form-control form-control-sm sim-input mx-auto"></td>
                                        <td class="text-center"><input type="number" min="0" name="telat[<?php echo $m; ?>]" value="<?php echo (int)$inp['telat']; ?>" class="form-control form-control-sm sim-input mx-auto"></td>
                                        <td class="text-center">
                                            <?php
                                            $pjVal = (string)(float)$inp['pulang_jam'];
                                            $pulangOpts = [
                                                '0'   => '- Tidak ada -',
                                                '0.5' => '17.30 (30m)',
                                                '1'   => '17.00 (1j / 60m)',
                                                '2'   => '16.00 (2j / 120m)',
                                                '3'   => '15.00 (3j / 180m)',
                                                '4'   => '14.00 (4j / 240m)',
                                                '5'   => '12.00 / 13.00 (5j / 300m)',
                                                '6'   => '11.00 (6j / 360m)',
                                                '7'   => '10.00 (7j / 420m)',
                                                '8'   => '09.00 (8j / 480m)',
                                            ];
                                            ?>
                                            <select name="pulang_jam[<?php echo $m; ?>]" class="form-select form-select-sm rounded-3" style="min-width:155px;font-size:0.78rem;font-weight:600;">
                                                <?php foreach ($pulangOpts as $ov => $ol): ?>
                                                    <option value="<?php echo $ov; ?>" <?php if ((float)$pjVal === (float)$ov) echo 'selected'; ?>><?php echo $ol; ?></option>
                                                <?php endforeach; ?>
                                            </select>
                                        </td>
                                        <td class="text-center"><input type="number" min="0" name="lupa_in[<?php echo $m; ?>]" value="<?php echo (int)$inp['lupa_in']; ?>" class="form-control form-control-sm sim-input mx-auto"></td>
                                        <td class="text-center"><input type="number" min="0" name="lupa_out[<?php echo $m; ?>]" value="<?php echo (int)$inp['lupa_out']; ?>" class="form-control form-control-sm sim-input mx-auto"></td>
                                        <td class="text-center fw-semibold"><?php echo (int)($r['terpakai_cuti_bulanan'] ?? 0); ?> / <?php echo (int)($r['batas_cuti_bulanan'] ?? 0); ?> hr</td>
                                        <td class="text-center fw-bold"><?php echo (int)($r['sisa_cuti_tahun'] ?? 0); ?> hr</td>
                                        <td class="text-center text-muted"><?php echo (int)($r['carry_out_menit'] ?? 0); ?> mnt</td>
                                        <td class="text-center">
                                            <?php if (!empty($r['free300_aktif'])): ?>
                                                <span class="badge bg-success-subtle text-success">Aktif (sisa <?php echo (int)$r['free300_sisa']; ?>m)</span>
                                            <?php else: ?>
                                                <span class="text-muted small">-</span>
                                            <?php endif; ?>
                                        </td>
                                        <td class="text-end fw-bold <?php echo ($hariDenda > 0) ? 'text-danger' : 'text-success'; ?>">
                                            <?php if ($hariDenda > 0): ?>
                                                <?php echo $hariDenda; ?> hr &bull; Rp <?php echo number_format($rpDenda, 0, ',', '.'); ?>
                                            <?php else: ?>
                                                Rp 0
                                            <?php endif; ?>
                                        </td>
                                    </tr>
                                    <?php endfor; ?>
                                </tbody>
                            </table>
                        </div>
                        <div class="small text-muted mt-2">
                            <i class="fa-solid fa-circle-info me-1 text-primary"></i>
                            Tips: Pilih langsung jam pulang pada kolom <strong>Izin Pulang Cepat</strong> (misal <em>12.00 / 13.00 (5j / 300m)</em> sudah memperhitungkan 1 jam istirahat) — lalu klik <strong>Hitung Simulasi</strong>. Sisa menit di bawah 480 mnt otomatis dibawa ke bulan berikutnya (kolom <em>Sisa Menit (Ke Bln Dpn)</em>).
                        </div>
                    </form>
                </div>
            </div>
        </div>
    </div>

    <script>
        function applyEmployeeSample(sel) {
            const opt = sel.options[sel.selectedIndex];
            if (!opt || !opt.value) return;
            const gaji = parseFloat(opt.dataset.gaji || '0');
            const elig = opt.dataset.eligible || '1';
            if (gaji > 0) document.getElementById('inputGajiPokok').value = Math.round(gaji);
            document.getElementById('inputEligible').value = elig;
        }
    </script>
</body>
</html>
