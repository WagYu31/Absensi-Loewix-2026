<?php
/**
 * Shared Attendance Penalty & Leave Conversion Helper
 *
 * Kebijakan mulai periode absensi 1 Januari 2027 (tahun >= 2027):
 * - Tidak ada lagi denda Rupiah otomatis untuk keterlambatan maupun lupa absen.
 * - Tidak ada kuota gratis keterlambatan (menit ke-1 langsung dihitung).
 * - 1 hari cuti = 480 menit keterlambatan.
 * - Sisa menit keterlambatan (< 480 menit) TIDAK hangus, dibawa otomatis ke bulan berikutnya.
 * - Lupa absen masuk (tidak absen masuk) = potong 1 hari cuti.
 * - Lupa absen pulang (tidak absen pulang) = TIDAK memotong cuti tahunan.
 * - Jika jatah cuti tahunan (12 hari) habis, kelebihan hari cuti memotong gaji proporsional
 *   (Gaji Pokok + Tunjangan Jabatan + TMK) / 25 per hari melalui perhitungan Denda Cuti.
 * - Periode <= Desember 2026 tetap menggunakan aturan denda Rupiah lama.
 */

if (!defined('ATTENDANCE_LEAVE_CUTOFF_YEAR')) {
    define('ATTENDANCE_LEAVE_CUTOFF_YEAR', 2027);
}
if (!defined('MINUTES_PER_LEAVE_DAY')) {
    define('MINUTES_PER_LEAVE_DAY', 480);
}

if (!function_exists('isAttendanceLeaveRuleActive')) {
    function isAttendanceLeaveRuleActive($tahun, $bulan = 1): bool
    {
        return ((int)$tahun) >= ATTENDANCE_LEAVE_CUTOFF_YEAR;
    }
}

if (!function_exists('getLeavePenaltyWorkdaysDivisor')) {
    function getLeavePenaltyWorkdaysDivisor(int $tahun): int
    {
        return isAttendanceLeaveRuleActive($tahun) ? 25 : 26;
    }
}

if (!function_exists('isAttendancePenaltyBypassEmployee')) {
    function isAttendancePenaltyBypassEmployee(array $emp): bool
    {
        $nip = strtoupper(trim((string)($emp['nip'] ?? '')));
        $nik = trim((string)($emp['nik'] ?? ''));
        $shift = strtoupper(trim((string)($emp['shifting'] ?? '')));
        if ($nip === 'TEST001' || $shift === 'TEST' || $nip === '001' || $nip === '70326' || $nik === '114') {
            return true;
        }
        return false;
    }
}

if (!function_exists('resolveExpectedCheckInTimestamp')) {
    function resolveExpectedCheckInTimestamp(string $dateStr, string $shiftCode): int
    {
        $dayNameEng = date('l', strtotime($dateStr));
        $effectiveShift = trim($shiftCode);
        if ($dayNameEng === 'Saturday') {
            if ($effectiveShift === 'T') {
                $effectiveShift = 'TW';
            } elseif ($effectiveShift === 'P8') {
                $effectiveShift = 'P8W';
            } else {
                $effectiveShift = 'W';
            }
        }

        switch ($effectiveShift) {
            case 'P':
                $timeStr = '07:00:00';
                break;
            case 'P8':
            case 'P8W':
                $timeStr = '08:00:00';
                break;
            case 'M':
            case 'W':
                $timeStr = '08:30:00';
                break;
            case 'N':
                $timeStr = '09:00:00';
                break;
            case 'S':
                $timeStr = '09:30:00';
                break;
            case 'T':
            case 'TW':
                $timeStr = '09:10:00';
                break;
            default:
                $timeStr = '09:00:00';
                break;
        }

        return strtotime($dateStr . ' ' . $timeStr);
    }
}

if (!function_exists('evaluateMonthAttendanceFromPreloaded')) {
    function evaluateMonthAttendanceFromPreloaded(
        array $emp,
        int $bulan,
        int $tahun,
        array $attendanceByDate,
        array $holidaysByDate,
        array $approvedLeaveDates,
        array $shiftReqRanges,
        string $todayStr
    ): array {
        if (isAttendancePenaltyBypassEmployee($emp)) {
            return [
                'menit_terlambat' => 0,
                'tidak_absen_masuk' => 0,
                'tidak_absen_pulang' => 0,
                'lupa_absen' => 0,
                'lupa_absen_potong' => 0,
                'hadir' => count($attendanceByDate),
                'cuti' => 0,
                'alfa' => 0,
            ];
        }

        $bulanStr = sprintf('%02d', $bulan);
        $tahunStr = sprintf('%04d', $tahun);
        $daysInMonth = (int)date('t', mktime(0, 0, 0, $bulan, 1, $tahun));
        $defaultShift = trim((string)($emp['shifting'] ?? 'N'));

        $totalMenitTelat = 0;
        $tidakAbsenMasuk = 0;
        $tidakAbsenPulang = 0;
        $totalHadir = 0;
        $totalCuti = 0;
        $totalAlfa = 0;

        for ($d = 1; $d <= $daysInMonth; $d++) {
            $dateStr = $tahunStr . '-' . $bulanStr . '-' . str_pad((string)$d, 2, '0', STR_PAD_LEFT);
            if ($dateStr > $todayStr) {
                break;
            }

            $isSunday = (date('l', strtotime($dateStr)) === 'Sunday');
            $isHoliday = isset($holidaysByDate[$dateStr]);
            $isWorkDay = !$isSunday && !$isHoliday;

            if (isset($attendanceByDate[$dateStr])) {
                $totalHadir++;
                $rowA = $attendanceByDate[$dateStr];
                $tglInStr = $rowA['tgl_in'] ?? '';
                $tglOutStr = $rowA['tgl_out'] ?? '';
                if ($tglInStr === '') {
                    continue;
                }
                $inTs = strtotime($tglInStr);
                $outTs = ($tglOutStr !== '') ? strtotime($tglOutStr) : $inTs;
                $jamInStr = date('H:i', $inTs);
                $jamOutStr = date('H:i', $outTs);

                $isErrorMasuk = false;
                if ($outTs === $inTs) {
                    if (strtotime($jamInStr) >= strtotime('12:00')) {
                        if ($dateStr !== $todayStr) {
                            $tidakAbsenMasuk++;
                        }
                        $isErrorMasuk = true;
                    } else {
                        if ($dateStr !== $todayStr) {
                            $tidakAbsenPulang++;
                        }
                    }
                } else {
                    if (strtotime($jamInStr) > strtotime('13:00')) {
                        if ($dateStr !== $todayStr) {
                            $tidakAbsenMasuk++;
                        }
                        $isErrorMasuk = true;
                    }
                    if (strtotime($jamOutStr) < strtotime('11:00')) {
                        if ($dateStr !== $todayStr) {
                            $tidakAbsenPulang++;
                        }
                    }
                }

                if (!$isErrorMasuk) {
                    $effShift = $defaultShift;
                    foreach ($shiftReqRanges as $sr) {
                        if ($dateStr >= $sr['tgl_mulai'] && $dateStr <= $sr['tgl_selesai']) {
                            $effShift = $sr['shifting'];
                            break;
                        }
                    }
                    $expectedTs = resolveExpectedCheckInTimestamp($dateStr, $effShift);
                    if ($inTs > $expectedTs) {
                        $totalMenitTelat += (int)floor(($inTs - $expectedTs) / 60);
                    }
                }
            } else {
                if ($isWorkDay && $dateStr !== $todayStr) {
                    if (isset($approvedLeaveDates[$dateStr])) {
                        $totalCuti++;
                    } else {
                        $totalAlfa++;
                    }
                }
            }
        }

        return [
            'menit_terlambat' => $totalMenitTelat,
            'tidak_absen_masuk' => $tidakAbsenMasuk,
            'tidak_absen_pulang' => $tidakAbsenPulang,
            'lupa_absen' => $tidakAbsenMasuk + $tidakAbsenPulang,
            'lupa_absen_potong' => $tidakAbsenMasuk,
            'hadir' => $totalHadir,
            'cuti' => $totalCuti,
            'alfa' => $totalAlfa,
        ];
    }
}

if (!function_exists('ensurePotonganCutiAbsensiTable')) {
    function ensurePotonganCutiAbsensiTable(mysqli $conn): void
    {
        static $checked = false;
        if ($checked) {
            return;
        }
        $checked = true;
        $sql = "CREATE TABLE IF NOT EXISTS potongan_cuti_absensi (
            id INT AUTO_INCREMENT PRIMARY KEY,
            nip VARCHAR(50) NOT NULL,
            nik VARCHAR(50) NOT NULL DEFAULT '',
            tahun INT NOT NULL,
            bulan INT NOT NULL,
            menit_telat_bulan INT NOT NULL DEFAULT 0,
            carry_masuk_menit INT NOT NULL DEFAULT 0,
            total_menit_akumulasi INT NOT NULL DEFAULT 0,
            cuti_dari_telat INT NOT NULL DEFAULT 0,
            carry_keluar_menit INT NOT NULL DEFAULT 0,
            lupa_absen_count INT NOT NULL DEFAULT 0,
            total_potong_cuti_hari INT NOT NULL DEFAULT 0,
            updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
            UNIQUE KEY uq_nip_periode (nip, tahun, bulan)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4";
        @$conn->query($sql);
    }
}

if (!function_exists('upsertPotonganCutiAbsensi')) {
    function upsertPotonganCutiAbsensi(mysqli $conn, array $emp, int $tahun, int $bulan, array $summary): void
    {
        if (!isAttendanceLeaveRuleActive($tahun, $bulan)) {
            return;
        }
        ensurePotonganCutiAbsensiTable($conn);
        $nip = (string)($emp['nip'] ?? '');
        $nik = (string)($emp['nik'] ?? '');
        if ($nip === '') {
            return;
        }
        $menitTelat = (int)($summary['raw_telat_menit'] ?? 0);
        $carryIn = (int)($summary['carry_in_menit'] ?? 0);
        $totalAkum = (int)($summary['total_menit_terhitung'] ?? 0);
        $cutiTelat = (int)($summary['cuti_dari_telat'] ?? 0);
        $carryOut = (int)($summary['carry_out_menit'] ?? 0);
        $lupa = (int)($summary['lupa_absen_count'] ?? 0);
        $totalHari = (int)($summary['potong_cuti_bulan'] ?? 0);

        $stmt = $conn->prepare(
            "INSERT INTO potongan_cuti_absensi
                (nip, nik, tahun, bulan, menit_telat_bulan, carry_masuk_menit, total_menit_akumulasi, cuti_dari_telat, carry_keluar_menit, lupa_absen_count, total_potong_cuti_hari)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
             ON DUPLICATE KEY UPDATE
                nik = VALUES(nik),
                menit_telat_bulan = VALUES(menit_telat_bulan),
                carry_masuk_menit = VALUES(carry_masuk_menit),
                total_menit_akumulasi = VALUES(total_menit_akumulasi),
                cuti_dari_telat = VALUES(cuti_dari_telat),
                carry_keluar_menit = VALUES(carry_keluar_menit),
                lupa_absen_count = VALUES(lupa_absen_count),
                total_potong_cuti_hari = VALUES(total_potong_cuti_hari)"
        );
        if ($stmt) {
            $stmt->bind_param(
                'ssiiiiiiiii',
                $nip, $nik, $tahun, $bulan,
                $menitTelat, $carryIn, $totalAkum, $cutiTelat, $carryOut, $lupa, $totalHari
            );
            $stmt->execute();
            $stmt->close();
        }
    }
}

if (!function_exists('computeAttendanceLeaveMapForAll')) {
    /**
     * Menghitung konversi cuti & carry-over menit dari 2027-01 hingga ($targetYear, $targetMonth)
     * secara bulk untuk banyak karyawan sekaligus.
     *
     * Return map keyed by $emp['nip']:
     * - is_new_rule (bool)
     * - raw_telat_menit, carry_in_menit, total_menit_terhitung, cuti_dari_telat, carry_out_menit
     * - lupa_absen_count, tidak_absen_masuk, tidak_absen_pulang
     * - potong_cuti_bulan
     * - ytd_cuti_telat, ytd_cuti_lupa, ytd_potong_cuti_absensi (dalam $targetYear, bulan 1..$targetMonth)
     * - hadir_bulan, cuti_hari_bulan, alfa_bulan
     */
    function computeAttendanceLeaveMapForAll(mysqli $conn, array $karyawanList, int $targetYear, int $targetMonth): array
    {
        $results = [];
        if (empty($karyawanList)) {
            return $results;
        }

        $todayStr = date('Y-m-d');
        $targetYm = sprintf('%04d-%02d', $targetYear, $targetMonth);
        $currentYm = date('Y-m');
        $effectiveEndYm = ($targetYm > $currentYm && $targetYear >= (int)date('Y')) ? $targetYm : $targetYm;
        $rangeStartDate = isAttendanceLeaveRuleActive($targetYear, $targetMonth)
            ? ATTENDANCE_LEAVE_CUTOFF_YEAR . '-01-01'
            : sprintf('%04d-%02d-01', $targetYear, $targetMonth);
        $rangeEndDate = date('Y-m-t', mktime(0, 0, 0, $targetMonth, 1, $targetYear));

        // 1. Holidays
        $holidaysByDate = [];
        $stmtH = $conn->prepare("SELECT tanggal_merah FROM kalender_kerja WHERE libur = 'yes' AND tanggal_merah BETWEEN ? AND ? AND deleted_at IS NULL");
        if ($stmtH) {
            $stmtH->bind_param('ss', $rangeStartDate, $rangeEndDate);
            $stmtH->execute();
            $resH = $stmtH->get_result();
            while ($rH = $resH->fetch_assoc()) {
                if (!empty($rH['tanggal_merah'])) {
                    $holidaysByDate[$rH['tanggal_merah']] = true;
                }
            }
            $stmtH->close();
        }

        // 2. Approved leaves overlapping range
        $leavesByNip = [];
        $stmtC = $conn->prepare("SELECT nip, tgl_mulai, tgl_selesai FROM cuti WHERE verif LIKE 'Disetujui%' AND deleted_at IS NULL AND tgl_selesai >= ? AND tgl_mulai <= ?");
        if ($stmtC) {
            $stmtC->bind_param('ss', $rangeStartDate, $rangeEndDate);
            $stmtC->execute();
            $resC = $stmtC->get_result();
            $interval = new DateInterval('P1D');
            while ($rC = $resC->fetch_assoc()) {
                if (empty($rC['tgl_mulai']) || empty($rC['tgl_selesai']) || $rC['tgl_mulai'] === '0000-00-00') {
                    continue;
                }
                try {
                    $s = new DateTime(max($rC['tgl_mulai'], $rangeStartDate));
                    $e = (new DateTime(min($rC['tgl_selesai'], $rangeEndDate)))->modify('+1 day');
                    if ($s < $e) {
                        $empNip = $rC['nip'];
                        foreach (new DatePeriod($s, $interval, $e) as $dt) {
                            $leavesByNip[$empNip][$dt->format('Y-m-d')] = true;
                        }
                    }
                } catch (Throwable $t) {
                    continue;
                }
            }
            $stmtC->close();
        }

        // 3. Shift requests overlapping range
        $shiftReqByPinOrNip = [];
        $stmtS = $conn->prepare("SELECT nip, tgl_mulai, tgl_selesai, shifting FROM shift_req WHERE tgl_selesai >= ? AND tgl_mulai <= ? ORDER BY id DESC");
        if ($stmtS) {
            $stmtS->bind_param('ss', $rangeStartDate, $rangeEndDate);
            $stmtS->execute();
            $resS = $stmtS->get_result();
            while ($rS = $resS->fetch_assoc()) {
                $shiftReqByPinOrNip[$rS['nip']][] = $rS;
            }
            $stmtS->close();
        }

        // 4. Absen scans grouped per employee nik + date across range
        $absenByNikMonth = [];
        $stmtA = $conn->prepare(
            "SELECT nip AS nik_key,
                    DATE_FORMAT(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s'), '%Y-%m') AS ym_key,
                    DATE_FORMAT(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s'), '%Y-%m-%d') AS date_key,
                    MIN(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) AS tgl_in,
                    MAX(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) AS tgl_out
             FROM absen
             WHERE STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s') BETWEEN ? AND ?
             GROUP BY nip, date_key"
        );
        if ($stmtA) {
            $startDT = $rangeStartDate . ' 00:00:00';
            $endDT = $rangeEndDate . ' 23:59:59';
            $stmtA->bind_param('ss', $startDT, $endDT);
            $stmtA->execute();
            $resA = $stmtA->get_result();
            while ($rA = $resA->fetch_assoc()) {
                if (!empty($rA['date_key'])) {
                    $absenByNikMonth[$rA['nik_key']][$rA['ym_key']][$rA['date_key']] = [
                        'tgl_in' => $rA['tgl_in'],
                        'tgl_out' => $rA['tgl_out'],
                    ];
                }
            }
            $stmtA->close();
        }

        $isNewRule = isAttendanceLeaveRuleActive($targetYear, $targetMonth);

        foreach ($karyawanList as $emp) {
            $nip = (string)($emp['nip'] ?? '');
            $nik = (string)($emp['nik'] ?? '');
            $pin = (string)($emp['pin_absen'] ?? $nip);
            $shiftReqs = array_merge($shiftReqByPinOrNip[$pin] ?? [], $shiftReqByPinOrNip[$nip] ?? []);
            $leaveDates = $leavesByNip[$nip] ?? [];

            if (!$isNewRule) {
                $ymKey = sprintf('%04d-%02d', $targetYear, $targetMonth);
                $attMap = $absenByNikMonth[$nik][$ymKey] ?? [];
                $m = evaluateMonthAttendanceFromPreloaded($emp, $targetMonth, $targetYear, $attMap, $holidaysByDate, $leaveDates, $shiftReqs, $todayStr);
                $results[$nip] = [
                    'is_new_rule' => false,
                    'raw_telat_menit' => $m['menit_terlambat'],
                    'carry_in_menit' => 0,
                    'total_menit_terhitung' => $m['menit_terlambat'],
                    'cuti_dari_telat' => 0,
                    'carry_out_menit' => 0,
                    'lupa_absen_count' => $m['lupa_absen'],
                    'tidak_absen_masuk' => $m['tidak_absen_masuk'],
                    'tidak_absen_pulang' => $m['tidak_absen_pulang'],
                    'potong_cuti_bulan' => 0,
                    'ytd_cuti_telat' => 0,
                    'ytd_cuti_lupa' => 0,
                    'ytd_potong_cuti_absensi' => 0,
                    'hadir_bulan' => $m['hadir'],
                    'cuti_hari_bulan' => $m['cuti'],
                    'alfa_bulan' => $m['alfa'],
                ];
                continue;
            }

            $carry = 0;
            $ytdCutiTelat = 0;
            $ytdCutiLupa = 0;
            $targetSummary = null;

            $cursorY = ATTENDANCE_LEAVE_CUTOFF_YEAR;
            $cursorM = 1;
            while ($cursorY < $targetYear || ($cursorY === $targetYear && $cursorM <= $targetMonth)) {
                $ymKey = sprintf('%04d-%02d', $cursorY, $cursorM);
                $attMap = $absenByNikMonth[$nik][$ymKey] ?? [];
                $m = evaluateMonthAttendanceFromPreloaded($emp, $cursorM, $cursorY, $attMap, $holidaysByDate, $leaveDates, $shiftReqs, $todayStr);

                $totalMenit = $carry + $m['menit_terlambat'];
                $cutiTelat = intdiv($totalMenit, MINUTES_PER_LEAVE_DAY);
                $carryOut = $totalMenit % MINUTES_PER_LEAVE_DAY;
                $cutiLupa = (int)($m['lupa_absen_potong'] ?? $m['tidak_absen_masuk']);
                $potongBulan = $cutiTelat + $cutiLupa;

                if ($cursorY === $targetYear) {
                    $ytdCutiTelat += $cutiTelat;
                    $ytdCutiLupa += $cutiLupa;
                }

                if ($cursorY === $targetYear && $cursorM === $targetMonth) {
                    $targetSummary = [
                        'is_new_rule' => true,
                        'raw_telat_menit' => $m['menit_terlambat'],
                        'carry_in_menit' => $carry,
                        'total_menit_terhitung' => $totalMenit,
                        'cuti_dari_telat' => $cutiTelat,
                        'carry_out_menit' => $carryOut,
                        'lupa_absen_count' => $m['lupa_absen'],
                        'tidak_absen_masuk' => $m['tidak_absen_masuk'],
                        'tidak_absen_pulang' => $m['tidak_absen_pulang'],
                        'potong_cuti_bulan' => $potongBulan,
                        'ytd_cuti_telat' => $ytdCutiTelat,
                        'ytd_cuti_lupa' => $ytdCutiLupa,
                        'ytd_potong_cuti_absensi' => $ytdCutiTelat + $ytdCutiLupa,
                        'hadir_bulan' => $m['hadir'],
                        'cuti_hari_bulan' => $m['cuti'],
                        'alfa_bulan' => $m['alfa'],
                    ];
                }

                $carry = $carryOut;
                $cursorM++;
                if ($cursorM > 12) {
                    $cursorM = 1;
                    $cursorY++;
                }
            }

            $results[$nip] = $targetSummary ?? [
                'is_new_rule' => true,
                'raw_telat_menit' => 0,
                'carry_in_menit' => 0,
                'total_menit_terhitung' => 0,
                'cuti_dari_telat' => 0,
                'carry_out_menit' => 0,
                'lupa_absen_count' => 0,
                'tidak_absen_masuk' => 0,
                'tidak_absen_pulang' => 0,
                'potong_cuti_bulan' => 0,
                'ytd_cuti_telat' => 0,
                'ytd_cuti_lupa' => 0,
                'ytd_potong_cuti_absensi' => 0,
                'hadir_bulan' => 0,
                'cuti_hari_bulan' => 0,
                'alfa_bulan' => 0,
            ];
        }

        return $results;
    }
}

if (!function_exists('computeAttendanceLeaveForEmployee')) {
    function computeAttendanceLeaveForEmployee(mysqli $conn, array $emp, int $targetYear, int $targetMonth): array
    {
        if (!isAttendanceLeaveRuleActive($targetYear, $targetMonth)) {
            $map = computeAttendanceLeaveMapForAll($conn, [$emp], $targetYear, $targetMonth);
            return $map[$emp['nip']] ?? [];
        }

        $todayStr = date('Y-m-d');
        $rangeStartDate = ATTENDANCE_LEAVE_CUTOFF_YEAR . '-01-01';
        $rangeEndDate = date('Y-m-t', mktime(0, 0, 0, $targetMonth, 1, $targetYear));
        $nip = (string)($emp['nip'] ?? '');
        $nik = (string)($emp['nik'] ?? '');
        $pin = (string)($emp['pin_absen'] ?? $nip);

        $holidaysByDate = [];
        $stmtH = $conn->prepare("SELECT tanggal_merah FROM kalender_kerja WHERE libur = 'yes' AND tanggal_merah BETWEEN ? AND ? AND deleted_at IS NULL");
        if ($stmtH) {
            $stmtH->bind_param('ss', $rangeStartDate, $rangeEndDate);
            $stmtH->execute();
            $resH = $stmtH->get_result();
            while ($rH = $resH->fetch_assoc()) {
                if (!empty($rH['tanggal_merah'])) {
                    $holidaysByDate[$rH['tanggal_merah']] = true;
                }
            }
            $stmtH->close();
        }

        $leaveDates = [];
        $stmtC = $conn->prepare("SELECT tgl_mulai, tgl_selesai FROM cuti WHERE nip = ? AND verif LIKE 'Disetujui%' AND deleted_at IS NULL AND tgl_selesai >= ? AND tgl_mulai <= ?");
        if ($stmtC) {
            $stmtC->bind_param('sss', $nip, $rangeStartDate, $rangeEndDate);
            $stmtC->execute();
            $resC = $stmtC->get_result();
            $interval = new DateInterval('P1D');
            while ($rC = $resC->fetch_assoc()) {
                if (empty($rC['tgl_mulai']) || empty($rC['tgl_selesai']) || $rC['tgl_mulai'] === '0000-00-00') {
                    continue;
                }
                try {
                    $s = new DateTime(max($rC['tgl_mulai'], $rangeStartDate));
                    $e = (new DateTime(min($rC['tgl_selesai'], $rangeEndDate)))->modify('+1 day');
                    if ($s < $e) {
                        foreach (new DatePeriod($s, $interval, $e) as $dt) {
                            $leaveDates[$dt->format('Y-m-d')] = true;
                        }
                    }
                } catch (Throwable $t) {
                    continue;
                }
            }
            $stmtC->close();
        }

        $shiftReqs = [];
        $stmtS = $conn->prepare("SELECT tgl_mulai, tgl_selesai, shifting FROM shift_req WHERE (nip = ? OR nip = ?) AND tgl_selesai >= ? AND tgl_mulai <= ? ORDER BY id DESC");
        if ($stmtS) {
            $stmtS->bind_param('ssss', $pin, $nip, $rangeStartDate, $rangeEndDate);
            $stmtS->execute();
            $resS = $stmtS->get_result();
            while ($rS = $resS->fetch_assoc()) {
                $shiftReqs[] = $rS;
            }
            $stmtS->close();
        }

        $absenByMonth = [];
        $stmtA = $conn->prepare(
            "SELECT DATE_FORMAT(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s'), '%Y-%m') AS ym_key,
                    DATE_FORMAT(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s'), '%Y-%m-%d') AS date_key,
                    MIN(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) AS tgl_in,
                    MAX(STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s')) AS tgl_out
             FROM absen
             WHERE nip = ?
               AND STR_TO_DATE(tgl_scan, '%d-%m-%Y %H:%i:%s') BETWEEN ? AND ?
             GROUP BY date_key"
        );
        if ($stmtA) {
            $startDT = $rangeStartDate . ' 00:00:00';
            $endDT = $rangeEndDate . ' 23:59:59';
            $stmtA->bind_param('sss', $nik, $startDT, $endDT);
            $stmtA->execute();
            $resA = $stmtA->get_result();
            while ($rA = $resA->fetch_assoc()) {
                if (!empty($rA['date_key'])) {
                    $absenByMonth[$rA['ym_key']][$rA['date_key']] = [
                        'tgl_in' => $rA['tgl_in'],
                        'tgl_out' => $rA['tgl_out'],
                    ];
                }
            }
            $stmtA->close();
        }

        $carry = 0;
        $ytdCutiTelat = 0;
        $ytdCutiLupa = 0;
        $targetSummary = null;

        $cursorY = ATTENDANCE_LEAVE_CUTOFF_YEAR;
        $cursorM = 1;
        while ($cursorY < $targetYear || ($cursorY === $targetYear && $cursorM <= $targetMonth)) {
            $ymKey = sprintf('%04d-%02d', $cursorY, $cursorM);
            $attMap = $absenByMonth[$ymKey] ?? [];
            $m = evaluateMonthAttendanceFromPreloaded($emp, $cursorM, $cursorY, $attMap, $holidaysByDate, $leaveDates, $shiftReqs, $todayStr);

            $totalMenit = $carry + $m['menit_terlambat'];
            $cutiTelat = intdiv($totalMenit, MINUTES_PER_LEAVE_DAY);
            $carryOut = $totalMenit % MINUTES_PER_LEAVE_DAY;
            $cutiLupa = (int)($m['lupa_absen_potong'] ?? $m['tidak_absen_masuk']);
            $potongBulan = $cutiTelat + $cutiLupa;

            if ($cursorY === $targetYear) {
                $ytdCutiTelat += $cutiTelat;
                $ytdCutiLupa += $cutiLupa;
            }

            if ($cursorY === $targetYear && $cursorM === $targetMonth) {
                $targetSummary = [
                    'is_new_rule' => true,
                    'raw_telat_menit' => $m['menit_terlambat'],
                    'carry_in_menit' => $carry,
                    'total_menit_terhitung' => $totalMenit,
                    'cuti_dari_telat' => $cutiTelat,
                    'carry_out_menit' => $carryOut,
                    'lupa_absen_count' => $m['lupa_absen'],
                    'tidak_absen_masuk' => $m['tidak_absen_masuk'],
                    'tidak_absen_pulang' => $m['tidak_absen_pulang'],
                    'potong_cuti_bulan' => $potongBulan,
                    'ytd_cuti_telat' => $ytdCutiTelat,
                    'ytd_cuti_lupa' => $ytdCutiLupa,
                    'ytd_potong_cuti_absensi' => $ytdCutiTelat + $ytdCutiLupa,
                    'hadir_bulan' => $m['hadir'],
                    'cuti_hari_bulan' => $m['cuti'],
                    'alfa_bulan' => $m['alfa'],
                ];
            }

            $carry = $carryOut;
            $cursorM++;
            if ($cursorM > 12) {
                $cursorM = 1;
                $cursorY++;
            }
        }

        return $targetSummary ?? [];
    }
}
?>
