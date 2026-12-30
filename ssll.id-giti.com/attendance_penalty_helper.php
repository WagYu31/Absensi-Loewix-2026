<?php
/**
 * Shared Attendance Penalty & Leave Conversion Helper
 *
 * Kebijakan mulai periode absensi 1 Januari 2027 (tahun >= 2027):
 * - Tidak ada lagi denda Rupiah otomatis untuk keterlambatan maupun lupa absen.
 * - Tidak ada kuota gratis telat bulanan (menit ke-1 langsung dihitung).
 * - Jatah cuti tahunan 12 hari + 3 hari free = Total 15 hari bebas potongan gaji.
 * - 1 hari cuti = 480 menit keterlambatan; sisa menit (< 480m) dibawa ke bulan berikutnya.
 * - Lupa absen masuk (tidak absen masuk) = potong 1 hari cuti.
 * - Lupa absen pulang (tidak absen pulang) = TIDAK memotong cuti tahunan.
 * - Setelah jatah cuti 15 hari habis (sisa 0), aktif bonus FREE 300 menit keterlambatan
 *   sebelum kelebihan berikutnya dipotong gaji proporsional Gaji Pokok / 25 per hari.
 * - Periode <= Desember 2026 tetap menggunakan aturan denda Rupiah lama & pembagi / 26.
 */

if (!defined('ATTENDANCE_LEAVE_CUTOFF_YEAR')) {
    define('ATTENDANCE_LEAVE_CUTOFF_YEAR', 2027);
}
if (!defined('MINUTES_PER_LEAVE_DAY')) {
    define('MINUTES_PER_LEAVE_DAY', 480);
}
if (!defined('ANNUAL_BONUS_FREE_DAYS_2027')) {
    define('ANNUAL_BONUS_FREE_DAYS_2027', 3);
}
if (!defined('POST_EXHAUSTION_FREE_LATE_MINUTES')) {
    define('POST_EXHAUSTION_FREE_LATE_MINUTES', 300);
}
if (!defined('LEAVE_REQUEST_MONTHLY_BUFFER_2027')) {
    define('LEAVE_REQUEST_MONTHLY_BUFFER_2027', 2);
}
if (!defined('LEAVE_REQUEST_MONTHLY_MAX_CAP_2027')) {
    define('LEAVE_REQUEST_MONTHLY_MAX_CAP_2027', 6);
}

if (!function_exists('isAttendanceLeaveRuleActive')) {
    function isAttendanceLeaveRuleActive($tahun, $bulan = 1): bool
    {
        return ((int)$tahun) >= ATTENDANCE_LEAVE_CUTOFF_YEAR;
    }
}

if (!function_exists('getMonthlyLeaveRequestCap')) {
    /**
     * Batas maksimal pengambilan cuti PER BULAN mulai 2027:
     * Bln 1 = 3 hr, Bln 2 = 4 hr, Bln 3 = 5 hr, Bln 4..12 = 6 hr/bln (maks $effectiveQuota).
     */
    function getMonthlyLeaveRequestCap(int $effectiveQuota, int $tahun, int $bulan): int
    {
        if ($effectiveQuota <= 0) {
            return 0;
        }
        if (!isAttendanceLeaveRuleActive($tahun, $bulan) || $bulan < 1) {
            return $effectiveQuota;
        }
        return min($effectiveQuota, min(LEAVE_REQUEST_MONTHLY_MAX_CAP_2027, $bulan + LEAVE_REQUEST_MONTHLY_BUFFER_2027));
    }
}

if (!function_exists('getLastSaturdayDateOfMonth')) {
    function getLastSaturdayDateOfMonth(int $tahun, int $bulan): string
    {
        $dt = new DateTime(sprintf('%04d-%02d-01', $tahun, $bulan));
        $dt->modify('last day of this month');
        while ((int)$dt->format('N') !== 6) {
            $dt->modify('-1 day');
        }
        return $dt->format('Y-m-d');
    }
}

if (!function_exists('getPayrollCycleCutoffDate')) {
    /**
     * Cut-off tutup buku absensi & cuti = H-3 sebelum Sabtu terakhir (jatuh pada hari Rabu).
     */
    function getPayrollCycleCutoffDate(int $tahun, int $bulan): string
    {
        $dt = new DateTime(getLastSaturdayDateOfMonth($tahun, $bulan));
        $dt->modify('-3 days');
        return $dt->format('Y-m-d');
    }
}

if (!function_exists('formatCycleDateShortId')) {
    function formatCycleDateShortId(string $ymd): string
    {
        $months = [1=>'Jan',2=>'Feb',3=>'Mar',4=>'Apr',5=>'Mei',6=>'Jun',7=>'Jul',8=>'Agu',9=>'Sep',10=>'Okt',11=>'Nov',12=>'Des'];
        $ts = strtotime($ymd);
        if (!$ts) {
            return $ymd;
        }
        return date('d', $ts) . ' ' . ($months[(int)date('n', $ts)] ?? date('M', $ts)) . ' ' . date('Y', $ts);
    }
}

if (!function_exists('getPayrollCycleWindow')) {
    /**
     * Mengembalikan rentang tanggal siklus absensi & cuti untuk periode ($tahun, $bulan):
     * - <= 2026: 1 s/d akhir bulan kalender.
     * - >= 2027:
     *   * Bulan 1 (Januari): 1 Jan YYYY s/d Rabu H-3 sebelum Sabtu gajian Januari.
     *     (Khusus 23..31 Des tahun sebelumnya tetap memakai sisa kuota tahun sebelumnya & bila ada pro-rate ikut tertagih di Jan berikutnya).
     *   * Bulan 2..12: Kamis (H-2 bulan lalu) s/d Rabu (H-3 sebelum Sabtu gajian bulan ini).
     */
    function getPayrollCycleWindow(int $tahun, int $bulan): array
    {
        $payday = getLastSaturdayDateOfMonth($tahun, $bulan);
        if (!isAttendanceLeaveRuleActive($tahun, $bulan)) {
            $start = sprintf('%04d-%02d-01', $tahun, $bulan);
            $end = date('Y-m-t', mktime(0, 0, 0, $bulan, 1, $tahun));
            return [
                'start' => $start,
                'end' => $end,
                'payday' => $payday,
                'label' => formatCycleDateShortId($start) . ' – ' . formatCycleDateShortId($end),
            ];
        }

        $end = getPayrollCycleCutoffDate($tahun, $bulan);
        if ($bulan <= 1) {
            $start = sprintf('%04d-01-01', $tahun);
        } else {
            $prevCut = new DateTime(getPayrollCycleCutoffDate($tahun, $bulan - 1));
            $prevCut->modify('+1 day');
            $start = $prevCut->format('Y-m-d');
        }

        return [
            'start' => $start,
            'end' => $end,
            'payday' => $payday,
            'label' => formatCycleDateShortId($start) . ' – ' . formatCycleDateShortId($end),
        ];
    }
}

if (!function_exists('getLeavePenaltyWorkdaysDivisor')) {
    function getLeavePenaltyWorkdaysDivisor(int $tahun): int
    {
        return isAttendanceLeaveRuleActive($tahun) ? 25 : 26;
    }
}

if (!function_exists('getEffectiveAnnualLeaveQuota')) {
    /**
     * Untuk tahun >= 2027 (karyawan masa kerja >= 6 bulan):
     * 12 cuti tahunan + 3 hari free = 15 hari.
     * Jika admin di kelola_jatah_cuti mengisi <= 12 (misal 12) maka otomatis +3 = 15;
     * jika admin sudah mengisi >= 15 (misal 15) tidak didobel.
     */
    function getEffectiveAnnualLeaveQuota(int $globalJatah, int $tahun, bool $eligibleSixMonths): int
    {
        if (!$eligibleSixMonths) {
            return 0;
        }
        if (!isAttendanceLeaveRuleActive($tahun)) {
            return $globalJatah;
        }
        if ($globalJatah <= 0) {
            return 12 + ANNUAL_BONUS_FREE_DAYS_2027; // 15
        }
        if ($globalJatah <= 12) {
            return $globalJatah + ANNUAL_BONUS_FREE_DAYS_2027;
        }
        return $globalJatah;
    }
}

if (!function_exists('isAttendancePenaltyBypassEmployee')) {
    function isAttendancePenaltyBypassEmployee(array $emp): bool
    {
        $nip = strtoupper(trim((string)($emp['nip'] ?? '')));
        $nik = trim((string)($emp['nik'] ?? ''));
        $shift = strtoupper(trim((string)($emp['shifting'] ?? '')));
        return ($nip === 'TEST001' || $nip === 'TEST002' || $nip === 'TEST003' || $shift === 'TEST' || $nip === '001' || $nip === '70326' || $nik === '114' || $nik === '999002' || $nik === '999003');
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

if (!function_exists('evaluateRangeAttendanceFromPreloaded')) {
    function evaluateRangeAttendanceFromPreloaded(
        array $emp,
        string $startDateStr,
        string $endDateStr,
        array $attendanceByDate,
        array $holidaysByDate,
        array $approvedLeaveDates,
        array $shiftReqRanges,
        string $todayStr
    ): array {
        if (isAttendancePenaltyBypassEmployee($emp)) {
            $cnt = 0;
            foreach ($attendanceByDate as $dk => $_v) {
                if ($dk >= $startDateStr && $dk <= $endDateStr) {
                    $cnt++;
                }
            }
            return [
                'menit_terlambat' => 0,
                'tidak_absen_masuk' => 0,
                'tidak_absen_pulang' => 0,
                'lupa_absen' => 0,
                'lupa_absen_potong' => 0,
                'hadir' => $cnt,
                'cuti' => 0,
                'alfa' => 0,
            ];
        }

        if ($startDateStr > $endDateStr) {
            return [
                'menit_terlambat' => 0,
                'tidak_absen_masuk' => 0,
                'tidak_absen_pulang' => 0,
                'lupa_absen' => 0,
                'lupa_absen_potong' => 0,
                'hadir' => 0,
                'cuti' => 0,
                'alfa' => 0,
            ];
        }

        $defaultShift = trim((string)($emp['shifting'] ?? 'N'));
        $totalMenitTelat = 0;
        $tidakAbsenMasuk = 0;
        $tidakAbsenPulang = 0;
        $totalHadir = 0;
        $totalCuti = 0;
        $totalAlfa = 0;

        $curDT = new DateTime($startDateStr);
        $endDT = new DateTime($endDateStr);
        while ($curDT <= $endDT) {
            $dateStr = $curDT->format('Y-m-d');
            if ($dateStr > $todayStr) {
                break;
            }

            $isSunday = ((int)$curDT->format('N') === 7);
            $isHoliday = isset($holidaysByDate[$dateStr]);
            $isWorkDay = !$isSunday && !$isHoliday;

            if (isset($attendanceByDate[$dateStr])) {
                $totalHadir++;
                $rowA = $attendanceByDate[$dateStr];
                $tglInStr = $rowA['tgl_in'] ?? '';
                $tglOutStr = $rowA['tgl_out'] ?? '';
                if ($tglInStr !== '') {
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
                        if (strtotime($jamInStr) > strtotime('13:00') && ($outTs - $inTs) < 3600) {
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

            $curDT->modify('+1 day');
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
        $startStr = sprintf('%04d-%02d-01', $tahun, $bulan);
        $endStr = date('Y-m-t', mktime(0, 0, 0, $bulan, 1, $tahun));
        return evaluateRangeAttendanceFromPreloaded(
            $emp, $startStr, $endStr, $attendanceByDate, $holidaysByDate, $approvedLeaveDates, $shiftReqRanges, $todayStr
        );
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

if (!function_exists('simulateYearlyLeaveAndPenaltyTimeline')) {
    /**
     * Simulasi kronologis dari Jan 2027 sampai ($targetYear, $targetMonth) untuk satu karyawan.
     * Menangani:
     * - Jatah efektif 15 hari (12 cuti + 3 free) jika masa kerja >= 6 bulan
     * - Pengajuan cuti disetujui (potong_gaji=1) + lupa absen masuk (1 hr/kejadian) + konversi telat 480m = 1 cuti
     * - Bonus FREE 300 menit aktif otomatis setelah jatah 15 hari habis
     * - Kelebihan hari setelah jatah + free 300m habis menjadi hari_denda_bulan (/ 25)
     */
    function simulateYearlyLeaveAndPenaltyTimeline(
        array $emp,
        int $targetYear,
        int $targetMonth,
        array $globalJatahByYear,
        array $absenByMonth,
        array $holidaysByDate,
        array $allApprovedLeaveDates,
        array $paidLeaveWorkdaysByMonth,
        array $shiftReqRanges,
        string $todayStr
    ): array {
        $carry = 0;
        $currYear = -1;
        $quotaRemaining = 0;
        $jatahEfektif = 0;
        $free300Remaining = POST_EXHAUSTION_FREE_LATE_MINUTES;
        $ytdCutiTelat = 0;
        $ytdCutiLupa = 0;
        $ytdPaidLeave = 0;
        $ytdOverflowAfterQuota = 0;
        $ytdProrateDays = 0;
        $ytdFree300Used = 0;
        $ytdOverflowDays = 0;
        $pendingPrevYearTailOverflow = 0;
        $allFlatAbsen = [];
        foreach ($absenByMonth as $_ym => $dMap) {
            if (is_array($dMap) && !isset($dMap['__sim_override'])) {
                foreach ($dMap as $dk => $dv) {
                    $allFlatAbsen[$dk] = $dv;
                }
            }
        }
        $targetSummary = null;

        $cursorY = ATTENDANCE_LEAVE_CUTOFF_YEAR;
        $cursorM = 1;
        while ($cursorY < $targetYear || ($cursorY === $targetYear && $cursorM <= $targetMonth)) {
            if ($cursorY !== $currYear) {
                $currYear = $cursorY;
                $carry = 0;
                $eligible = false;
                $tglMasukStr = trim((string)($emp['tanggal_masuk'] ?? ''));
                if ($tglMasukStr !== '' && $tglMasukStr !== '0000-00-00') {
                    try {
                        $plus6 = (new DateTime($tglMasukStr))->modify('+6 months');
                        // Cek kelayakan pada akhir bulan berjalan/tahun untuk konsistensi cuti
                        $monthEndDT = new DateTime(date('Y-m-t', mktime(0, 0, 0, ($cursorY === $targetYear ? $targetMonth : 12), 1, $cursorY)));
                        if ($plus6 <= $monthEndDT) {
                            $eligible = true;
                        }
                    } catch (Throwable $t) {
                        $eligible = false;
                    }
                }
                $globalJatah = (int)($globalJatahByYear[$cursorY] ?? 12);
                $jatahEfektif = getEffectiveAnnualLeaveQuota($globalJatah, $cursorY, $eligible);
                $quotaRemaining = $jatahEfektif;
                $free300Remaining = $eligible ? POST_EXHAUSTION_FREE_LATE_MINUTES : 0;
                $ytdCutiTelat = 0;
                $ytdCutiLupa = 0;
                $ytdPaidLeave = 0;
                $ytdOverflowAfterQuota = 0;
                $ytdProrateDays = 0;
                $ytdFree300Used = 0;
                $ytdOverflowDays = 0;
            }

            $ymKey = sprintf('%04d-%02d', $cursorY, $cursorM);
            $cycleWin = getPayrollCycleWindow($cursorY, $cursorM);
            $attMap = $absenByMonth[$ymKey] ?? [];
            if (isset($attMap['__sim_override']) && is_array($attMap['__sim_override'])) {
                $m = $attMap['__sim_override'];
            } else {
                $m = evaluateRangeAttendanceFromPreloaded(
                    $emp, $cycleWin['start'], $cycleWin['end'], $allFlatAbsen, $holidaysByDate, $allApprovedLeaveDates, $shiftReqRanges, $todayStr
                );
            }

            $paidLeaveMonth = 0;
            if (isset($paidLeaveWorkdaysByMonth['__by_date']) && is_array($paidLeaveWorkdaysByMonth['__by_date'])) {
                foreach ($paidLeaveWorkdaysByMonth['__by_date'] as $plDate => $plVal) {
                    if ($plDate >= $cycleWin['start'] && $plDate <= $cycleWin['end']) {
                        $paidLeaveMonth += (int)$plVal;
                    }
                }
            } else {
                $paidLeaveMonth = (int)($paidLeaveWorkdaysByMonth[$ymKey] ?? 0);
            }
            $lupaMasukMonth = (int)($m['lupa_absen_potong'] ?? $m['tidak_absen_masuk']);
            $carryIn = $carry;
            $rawTelat = (int)$m['menit_terlambat'];
            $totalMenit = $carryIn + $rawTelat;

            $hariDendaBulan = ($cursorM === 1) ? $pendingPrevYearTailOverflow : 0;
            if ($cursorM === 1) {
                $pendingPrevYearTailOverflow = 0;
            }

            // 1. Batas bulanan (Bln1=3, Bln2=4, Bln3=5, Bln4..12=6 hr/bln) berlaku gabungan untuk:
            //    pengajuan cuti + lupa absen masuk + konversi telat 480 menit.
            $monthlyCap = getMonthlyLeaveRequestCap($jatahEfektif, $cursorY, $cursorM);
            $monthUsedFromCap = 0;

            $availCapPaid = max(0, $monthlyCap - $monthUsedFromCap);
            $desiredWithinCap = min($paidLeaveMonth, $availCapPaid);
            $coveredPaid = min($quotaRemaining, $desiredWithinCap);
            $overQuotaPaid = $desiredWithinCap - $coveredPaid;
            $overCapPaid = $paidLeaveMonth - $desiredWithinCap;
            $proratePaidMonth = $overCapPaid + $overQuotaPaid;

            $quotaRemaining -= $coveredPaid;
            $monthUsedFromCap += $coveredPaid;
            $ytdOverflowAfterQuota += $overQuotaPaid;
            $hariDendaBulan += $proratePaidMonth;

            // 2. Lupa absen masuk juga memakai sisa batas bulanan & sisa kuota tahunan 15 hari
            if ($lupaMasukMonth > 0) {
                $availCapMiss = max(0, $monthlyCap - $monthUsedFromCap);
                $desiredMiss = min($lupaMasukMonth, $availCapMiss);
                $coveredMiss = min($quotaRemaining, $desiredMiss);
                $overQuotaMiss = $desiredMiss - $coveredMiss;
                $overCapMiss = $lupaMasukMonth - $desiredMiss;

                $quotaRemaining -= $coveredMiss;
                $monthUsedFromCap += $coveredMiss;
                $ytdOverflowAfterQuota += $overQuotaMiss;
                $hariDendaBulan += ($overCapMiss + $overQuotaMiss);
            }

            // 3. Konversi menit telat (480m = 1 cuti) selama kuota 15 hari & batas bulan masih ada
            $cutiTelat = 0;
            $remMenit = $totalMenit;
            while ($remMenit >= MINUTES_PER_LEAVE_DAY && $quotaRemaining > 0 && $monthUsedFromCap < $monthlyCap) {
                $remMenit -= MINUTES_PER_LEAVE_DAY;
                $quotaRemaining--;
                $monthUsedFromCap++;
                $cutiTelat++;
            }

            // 4. Penanganan sisa menit:
            //    - Jika jatah 15 hari SUDAH HABIS (quotaRemaining == 0): aktifkan FREE 300 menit, kelebihannya pro-rate.
            //    - Jika kuota tahunan masih ada (>0) tetapi batas bulan (3/4/5/6) SUDAH HABIS: tiap 480m langsung kena pro-rate.
            $free300Aktif = ($jatahEfektif > 0 && $quotaRemaining <= 0);
            $free300UsedMonth = 0;
            if ($quotaRemaining <= 0 && $remMenit > 0) {
                if ($free300Remaining > 0) {
                    $absorb = min($remMenit, $free300Remaining);
                    $free300Remaining -= $absorb;
                    $remMenit -= $absorb;
                    $free300UsedMonth = $absorb;
                }
                if ($remMenit >= MINUTES_PER_LEAVE_DAY) {
                    $extraLateDays = intdiv($remMenit, MINUTES_PER_LEAVE_DAY);
                    $remMenit = $remMenit % MINUTES_PER_LEAVE_DAY;
                    $cutiTelat += $extraLateDays;
                    $hariDendaBulan += $extraLateDays;
                    $ytdOverflowAfterQuota += $extraLateDays;
                }
            } elseif ($monthUsedFromCap >= $monthlyCap && $remMenit >= MINUTES_PER_LEAVE_DAY) {
                $extraLateDays = intdiv($remMenit, MINUTES_PER_LEAVE_DAY);
                $remMenit = $remMenit % MINUTES_PER_LEAVE_DAY;
                $cutiTelat += $extraLateDays;
                $hariDendaBulan += $extraLateDays;
            }

            $carryOut = $remMenit;
            $potongAbsensiBulan = $cutiTelat + $lupaMasukMonth;

            $ytdCutiTelat += $cutiTelat;
            $ytdCutiLupa += $lupaMasukMonth;
            $ytdPaidLeave += $paidLeaveMonth;
            $ytdFree300Used += $free300UsedMonth;
            $ytdOverflowDays += $hariDendaBulan;
            $ytdProrateDays += $hariDendaBulan;

            if ($cursorY === $targetYear && $cursorM === $targetMonth) {
                $ytdPotongAbsensi = $ytdCutiTelat + $ytdCutiLupa;
                $sisaTahun = $quotaRemaining - $ytdOverflowAfterQuota;
                $ytdQuotaTerpakai = $jatahEfektif - $sisaTahun;
                $sisaHakBulan = min($quotaRemaining, max(0, $monthlyCap - $monthUsedFromCap));
                $targetSummary = [
                    'is_new_rule' => true,
                    'jatah_efektif' => $jatahEfektif,
                    'batas_cuti_bulanan' => $monthlyCap,
                    'terpakai_cuti_bulanan' => $monthUsedFromCap,
                    'sisa_hak_cuti_bulan' => $sisaHakBulan,
                    'prorate_cuti_bulan' => $hariDendaBulan,
                    'ytd_prorate_cuti' => $ytdProrateDays,
                    'ytd_quota_terpakai' => $ytdQuotaTerpakai,
                    'raw_telat_menit' => $rawTelat,
                    'carry_in_menit' => $carryIn,
                    'total_menit_terhitung' => $totalMenit,
                    'cuti_dari_telat' => $cutiTelat,
                    'carry_out_menit' => $carryOut,
                    'lupa_absen_count' => $m['lupa_absen'],
                    'tidak_absen_masuk' => $m['tidak_absen_masuk'],
                    'tidak_absen_pulang' => $m['tidak_absen_pulang'],
                    'potong_cuti_lupa' => $lupaMasukMonth,
                    'potong_cuti_bulan' => $potongAbsensiBulan,
                    'ytd_cuti_telat' => $ytdCutiTelat,
                    'ytd_cuti_lupa' => $ytdCutiLupa,
                    'ytd_potong_cuti_absensi' => $ytdPotongAbsensi,
                    'ytd_paid_leave' => $ytdPaidLeave,
                    'ytd_total_terpakai' => $ytdQuotaTerpakai,
                    'sisa_cuti_tahun' => $sisaTahun,
                    'free300_aktif' => $free300Aktif,
                    'free300_terpakai_bulan' => $free300UsedMonth,
                    'free300_terpakai_ytd' => $ytdFree300Used,
                    'free300_sisa' => $free300Remaining,
                    'hari_denda_bulan' => $hariDendaBulan,
                    'ytd_hari_denda' => $ytdOverflowDays,
                    'hadir_bulan' => $m['hadir'],
                    'cuti_hari_bulan' => $m['cuti'],
                    'alfa_bulan' => $m['alfa'],
                    'periode_cut_off_mulai' => $cycleWin['start'],
                    'periode_cut_off_selesai' => $cycleWin['end'],
                    'periode_cut_off_label' => $cycleWin['label'],
                ];
            }

            $carry = $carryOut;

            // Sisa hari akhir tahun setelah cut-off H-3 Desember (mis. 23..31 Des YYYY):
            // tetap memakai sisa jatah cuti tahun YYYY, dan bila timbul pro-rate baru ditagihkan pada gajian Januari (YYYY+1).
            if ($cursorM === 12 && $cursorY < $targetYear) {
                $tailStartDT = (new DateTime($cycleWin['end']))->modify('+1 day');
                $tailStartStr = $tailStartDT->format('Y-m-d');
                $tailEndStr = sprintf('%04d-12-31', $cursorY);
                if ($tailStartStr <= $tailEndStr) {
                    $mTail = evaluateRangeAttendanceFromPreloaded(
                        $emp, $tailStartStr, $tailEndStr, $allFlatAbsen, $holidaysByDate, $allApprovedLeaveDates, $shiftReqRanges, $todayStr
                    );
                    $paidTail = 0;
                    if (isset($paidLeaveWorkdaysByMonth['__by_date']) && is_array($paidLeaveWorkdaysByMonth['__by_date'])) {
                        foreach ($paidLeaveWorkdaysByMonth['__by_date'] as $plDate => $plVal) {
                            if ($plDate >= $tailStartStr && $plDate <= $tailEndStr) {
                                $paidTail += (int)$plVal;
                            }
                        }
                    }
                    $tailOverflow = 0;
                    $availTailCap = max(0, $monthlyCap - $monthUsedFromCap);
                    $desTailPaid = min($paidTail, $availTailCap);
                    $covTailPaid = min($quotaRemaining, $desTailPaid);
                    $tailOverflow += ($paidTail - $desTailPaid) + ($desTailPaid - $covTailPaid);
                    $quotaRemaining -= $covTailPaid;
                    $monthUsedFromCap += $covTailPaid;

                    $lupaTail = (int)($mTail['lupa_absen_potong'] ?? $mTail['tidak_absen_masuk']);
                    if ($lupaTail > 0) {
                        $availTailMiss = max(0, $monthlyCap - $monthUsedFromCap);
                        $desTailMiss = min($lupaTail, $availTailMiss);
                        $covTailMiss = min($quotaRemaining, $desTailMiss);
                        $tailOverflow += ($lupaTail - $desTailMiss) + ($desTailMiss - $covTailMiss);
                        $quotaRemaining -= $covTailMiss;
                        $monthUsedFromCap += $covTailMiss;
                    }

                    $remTailMenit = $carry + (int)$mTail['menit_terlambat'];
                    while ($remTailMenit >= MINUTES_PER_LEAVE_DAY && $quotaRemaining > 0 && $monthUsedFromCap < $monthlyCap) {
                        $remTailMenit -= MINUTES_PER_LEAVE_DAY;
                        $quotaRemaining--;
                        $monthUsedFromCap++;
                    }
                    if ($quotaRemaining <= 0 && $remTailMenit > 0) {
                        if ($free300Remaining > 0) {
                            $absTail = min($remTailMenit, $free300Remaining);
                            $free300Remaining -= $absTail;
                            $remTailMenit -= $absTail;
                        }
                        if ($remTailMenit >= MINUTES_PER_LEAVE_DAY) {
                            $tailOverflow += intdiv($remTailMenit, MINUTES_PER_LEAVE_DAY);
                        }
                    } elseif ($monthUsedFromCap >= $monthlyCap && $remTailMenit >= MINUTES_PER_LEAVE_DAY) {
                        $tailOverflow += intdiv($remTailMenit, MINUTES_PER_LEAVE_DAY);
                    }
                    $pendingPrevYearTailOverflow = $tailOverflow;
                }
            }

            $cursorM++;
            if ($cursorM > 12) {
                $cursorM = 1;
                $cursorY++;
            }
        }

        return $targetSummary ?? [];
    }
}

if (!function_exists('computeAttendanceLeaveMapForAll')) {
    function computeAttendanceLeaveMapForAll(mysqli $conn, array $karyawanList, int $targetYear, int $targetMonth): array
    {
        $results = [];
        if (empty($karyawanList)) {
            return $results;
        }

        $todayStr = date('Y-m-d');
        $isNewRule = isAttendanceLeaveRuleActive($targetYear, $targetMonth);
        $rangeStartDate = $isNewRule
            ? ATTENDANCE_LEAVE_CUTOFF_YEAR . '-01-01'
            : sprintf('%04d-%02d-01', $targetYear, $targetMonth);
        $rangeEndDate = date('Y-m-t', mktime(0, 0, 0, $targetMonth, 1, $targetYear));

        // 0. Global jatah cuti per year
        $globalJatahByYear = [];
        $resQ = $conn->query("SELECT tahun, jumlah FROM jatah_cuti_tahunan");
        if ($resQ) {
            while ($rq = $resQ->fetch_assoc()) {
                $globalJatahByYear[(int)$rq['tahun']] = (int)$rq['jumlah'];
            }
            $resQ->close();
        }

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
        $paidLeaveByNipMonth = [];
        $stmtC = $conn->prepare("SELECT nip, tgl_mulai, tgl_selesai, COALESCE(potong_gaji, 0) AS potong_gaji FROM cuti WHERE verif LIKE 'Disetujui%' AND deleted_at IS NULL AND tgl_selesai >= ? AND tgl_mulai <= ?");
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
                        $potong = (int)$rC['potong_gaji'];
                        foreach (new DatePeriod($s, $interval, $e) as $dt) {
                            $dStr = $dt->format('Y-m-d');
                            $leavesByNip[$empNip][$dStr] = true;
                            if ($potong === 1 && $dt->format('N') != 7 && !isset($holidaysByDate[$dStr])) {
                                $ym = $dt->format('Y-m');
                                $paidLeaveByNipMonth[$empNip][$ym] = ($paidLeaveByNipMonth[$empNip][$ym] ?? 0) + 1;
                                $paidLeaveByNipMonth[$empNip]['__by_date'][$dStr] = 1;
                            }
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

        // 4. Absen scans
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

        foreach ($karyawanList as $emp) {
            $nip = (string)($emp['nip'] ?? '');
            $nik = (string)($emp['nik'] ?? '');
            $pin = (string)($emp['pin_absen'] ?? $nip);
            $shiftReqs = ($pin !== '' && $pin !== $nip)
                ? array_merge($shiftReqByPinOrNip[$pin] ?? [], $shiftReqByPinOrNip[$nip] ?? [])
                : ($shiftReqByPinOrNip[$nip] ?? []);
            $leaveDates = $leavesByNip[$nip] ?? [];

            if (!$isNewRule) {
                $ymKey = sprintf('%04d-%02d', $targetYear, $targetMonth);
                $attMap = $absenByNikMonth[$nik][$ymKey] ?? [];
                $m = evaluateMonthAttendanceFromPreloaded($emp, $targetMonth, $targetYear, $attMap, $holidaysByDate, $leaveDates, $shiftReqs, $todayStr);
                $results[$nip] = [
                    'is_new_rule' => false,
                    'jatah_efektif' => (int)($globalJatahByYear[$targetYear] ?? 0),
                    'raw_telat_menit' => $m['menit_terlambat'],
                    'carry_in_menit' => 0,
                    'total_menit_terhitung' => $m['menit_terlambat'],
                    'cuti_dari_telat' => 0,
                    'carry_out_menit' => 0,
                    'lupa_absen_count' => $m['lupa_absen'],
                    'tidak_absen_masuk' => $m['tidak_absen_masuk'],
                    'tidak_absen_pulang' => $m['tidak_absen_pulang'],
                    'potong_cuti_lupa' => 0,
                    'potong_cuti_bulan' => 0,
                    'ytd_cuti_telat' => 0,
                    'ytd_cuti_lupa' => 0,
                    'ytd_potong_cuti_absensi' => 0,
                    'ytd_paid_leave' => 0,
                    'ytd_total_terpakai' => 0,
                    'sisa_cuti_tahun' => 0,
                    'free300_aktif' => false,
                    'free300_terpakai_bulan' => 0,
                    'free300_terpakai_ytd' => 0,
                    'free300_sisa' => 0,
                    'hari_denda_bulan' => 0,
                    'ytd_hari_denda' => 0,
                    'hadir_bulan' => $m['hadir'],
                    'cuti_hari_bulan' => $m['cuti'],
                    'alfa_bulan' => $m['alfa'],
                ];
                continue;
            }

            $results[$nip] = simulateYearlyLeaveAndPenaltyTimeline(
                $emp,
                $targetYear,
                $targetMonth,
                $globalJatahByYear,
                $absenByNikMonth[$nik] ?? [],
                $holidaysByDate,
                $leaveDates,
                $paidLeaveByNipMonth[$nip] ?? [],
                $shiftReqs,
                $todayStr
            );
        }

        return $results;
    }
}

if (!function_exists('computeAttendanceLeaveForEmployee')) {
    function computeAttendanceLeaveForEmployee(mysqli $conn, array $emp, int $targetYear, int $targetMonth): array
    {
        if (empty($emp['nip'])) {
            return [];
        }
        // Pastikan tanggal_masuk tersedia jika belum ikut terselect
        if (!array_key_exists('tanggal_masuk', $emp)) {
            $stmtT = $conn->prepare("SELECT tanggal_masuk FROM karyawan WHERE nip = ? LIMIT 1");
            if ($stmtT) {
                $stmtT->bind_param('s', $emp['nip']);
                $stmtT->execute();
                if ($rT = $stmtT->get_result()->fetch_assoc()) {
                    $emp['tanggal_masuk'] = $rT['tanggal_masuk'];
                }
                $stmtT->close();
            }
        }
        $map = computeAttendanceLeaveMapForAll($conn, [$emp], $targetYear, $targetMonth);
        return $map[$emp['nip']] ?? [];
    }
}

if (!function_exists('computeLegacyExcessLeaveMapForMonth')) {
    /**
     * Menghitung pemakaian & kelebihan hari cuti aturan lama (<= Des 2026) untuk satu bulan absensi ($tahunAbsen, $bulanAbsen).
     */
    function computeLegacyExcessLeaveMapForMonth(mysqli $conn, array $karyawanList, int $tahunAbsen, int $bulanAbsen): array
    {
        $out = [];
        if (empty($karyawanList)) {
            return $out;
        }

        $globalJatah = 0;
        $stmtQ = $conn->prepare("SELECT jumlah FROM jatah_cuti_tahunan WHERE tahun = ? LIMIT 1");
        if ($stmtQ) {
            $tahunStr = (string)$tahunAbsen;
            $stmtQ->bind_param('s', $tahunStr);
            $stmtQ->execute();
            if ($rq = $stmtQ->get_result()->fetch_assoc()) {
                $globalJatah = (int)$rq['jumlah'];
            }
            $stmtQ->close();
        }

        $yearStart = sprintf('%04d-01-01', $tahunAbsen);
        $monthStart = sprintf('%04d-%02d-01', $tahunAbsen, $bulanAbsen);
        $monthEnd = date('Y-m-t', mktime(0, 0, 0, $bulanAbsen, 1, $tahunAbsen));
        $monthEndDT = new DateTime($monthEnd);

        $holidays = [];
        $stmtH = $conn->prepare("SELECT tanggal_merah FROM kalender_kerja WHERE libur = 'yes' AND YEAR(tanggal_merah) = ? AND deleted_at IS NULL");
        if ($stmtH) {
            $stmtH->bind_param('i', $tahunAbsen);
            $stmtH->execute();
            $resH = $stmtH->get_result();
            while ($rH = $resH->fetch_assoc()) {
                if (!empty($rH['tanggal_merah'])) {
                    $holidays[$rH['tanggal_merah']] = true;
                }
            }
            $stmtH->close();
        }

        $ytdByNip = [];
        $monthByNip = [];
        $stmtC = $conn->prepare(
            "SELECT nip, tgl_mulai, tgl_selesai
             FROM cuti
             WHERE verif = 'Disetujui' AND potong_gaji = 1 AND deleted_at IS NULL
               AND tgl_selesai >= ? AND tgl_mulai <= ?"
        );
        if ($stmtC) {
            $stmtC->bind_param('ss', $yearStart, $monthEnd);
            $stmtC->execute();
            $resC = $stmtC->get_result();
            $interval = new DateInterval('P1D');
            while ($rC = $resC->fetch_assoc()) {
                if (empty($rC['tgl_mulai']) || empty($rC['tgl_selesai']) || $rC['tgl_mulai'] === '0000-00-00') {
                    continue;
                }
                try {
                    $s = new DateTime(max($rC['tgl_mulai'], $yearStart));
                    $e = (new DateTime(min($rC['tgl_selesai'], $monthEnd)))->modify('+1 day');
                    if ($s < $e) {
                        $empNip = (string)$rC['nip'];
                        foreach (new DatePeriod($s, $interval, $e) as $dt) {
                            $dStr = $dt->format('Y-m-d');
                            if ($dt->format('N') != 7 && !isset($holidays[$dStr])) {
                                $ytdByNip[$empNip] = ($ytdByNip[$empNip] ?? 0) + 1;
                                if ($dStr >= $monthStart) {
                                    $monthByNip[$empNip] = ($monthByNip[$empNip] ?? 0) + 1;
                                }
                            }
                        }
                    }
                } catch (Throwable $t) {
                    continue;
                }
            }
            $stmtC->close();
        }

        foreach ($karyawanList as $emp) {
            $nip = (string)($emp['nip'] ?? '');
            if ($nip === '') {
                continue;
            }
            $jatah = 0;
            $tglMasuk = trim((string)($emp['tanggal_masuk'] ?? ''));
            if ($tglMasuk !== '' && $tglMasuk !== '0000-00-00') {
                try {
                    if ((new DateTime($tglMasuk))->modify('+6 months') <= $monthEndDT) {
                        $jatah = $globalJatah;
                    }
                } catch (Throwable $t) {
                    $jatah = 0;
                }
            }
            $ytd = (int)($ytdByNip[$nip] ?? 0);
            $bln = (int)($monthByNip[$nip] ?? 0);
            $sisaSebelum = $jatah - ($ytd - $bln);
            $hariDenda = ($sisaSebelum < $bln) ? ($bln - max(0, $sisaSebelum)) : 0;
            $out[$nip] = [
                'jatah' => $jatah,
                'terpakai_ytd' => $ytd,
                'terpakai_bulan' => $bln,
                'hari_denda' => $hariDenda,
            ];
        }

        return $out;
    }
}

if (!function_exists('computePayrollLeaveDeductionMap')) {
    /**
     * Menghitung potongan cuti/pro-rate untuk periode GAJIAN ($tahunGaji, $bulanGaji):
     * - <= Des 2026: pakai M-1 (aturan lama / 26).
     * - Jan 2027 (transisi): GABUNG kelebihan cuti Des 2026 (/ 26) + pro-rate berjalan Jan 2027 (Gapok / 25).
     * - >= Feb 2027: langsung potong bulan berjalan itu juga ($tahunGaji, $bulanGaji) dengan Gapok / 25.
     */
    function computePayrollLeaveDeductionMap(mysqli $conn, array $karyawanList, int $tahunGaji, int $bulanGaji): array
    {
        $results = [];
        if (empty($karyawanList)) {
            return $results;
        }

        if (!isAttendanceLeaveRuleActive($tahunGaji, $bulanGaji)) {
            $prevDT = (new DateTime(sprintf('%04d-%02d-01', $tahunGaji, $bulanGaji)))->modify('-1 month');
            $legMap = computeLegacyExcessLeaveMapForMonth($conn, $karyawanList, (int)$prevDT->format('Y'), (int)$prevDT->format('m'));
            foreach ($karyawanList as $emp) {
                $nip = (string)($emp['nip'] ?? '');
                if ($nip === '') {
                    continue;
                }
                $leg = $legMap[$nip] ?? ['jatah' => 0, 'terpakai_ytd' => 0, 'terpakai_bulan' => 0, 'hari_denda' => 0];
                $results[$nip] = [
                    'is_new_rule' => false,
                    'is_combined_jan2027' => false,
                    'legacy_hari_denda' => (int)$leg['hari_denda'],
                    'new_hari_denda' => 0,
                    'total_hari_denda' => (int)$leg['hari_denda'],
                    'jatah' => (int)$leg['jatah'],
                    'terpakai_ytd' => (int)$leg['terpakai_ytd'],
                    'terpakai_periode' => (int)$leg['terpakai_bulan'],
                    'potong_absensi_periode' => 0,
                    'carry_out_menit' => 0,
                    'free300_aktif' => false,
                    'free300_sisa' => 0,
                ];
            }
            return $results;
        }

        $isCombinedJan2027 = ($tahunGaji === ATTENDANCE_LEAVE_CUTOFF_YEAR && $bulanGaji === 1);
        $legacyDes2026Map = $isCombinedJan2027
            ? computeLegacyExcessLeaveMapForMonth($conn, $karyawanList, ATTENDANCE_LEAVE_CUTOFF_YEAR - 1, 12)
            : [];
        $currentNewMap = computeAttendanceLeaveMapForAll($conn, $karyawanList, $tahunGaji, $bulanGaji);

        foreach ($karyawanList as $emp) {
            $nip = (string)($emp['nip'] ?? '');
            if ($nip === '') {
                continue;
            }
            $legacyDays = (int)($legacyDes2026Map[$nip]['hari_denda'] ?? 0);
            $cur = $currentNewMap[$nip] ?? [];
            $newDays = (int)($cur['hari_denda_bulan'] ?? 0);
            $potAbs = (int)($cur['potong_cuti_bulan'] ?? 0);
            $cutiBln = (int)($cur['cuti_hari_bulan'] ?? 0);

            $results[$nip] = [
                'is_new_rule' => true,
                'is_combined_jan2027' => $isCombinedJan2027,
                'legacy_hari_denda' => $legacyDays,
                'new_hari_denda' => $newDays,
                'total_hari_denda' => $legacyDays + $newDays,
                'jatah' => (int)($cur['jatah_efektif'] ?? 0),
                'terpakai_ytd' => (int)($cur['ytd_total_terpakai'] ?? 0),
                'terpakai_periode' => $cutiBln + $potAbs,
                'potong_absensi_periode' => $potAbs,
                'carry_out_menit' => (int)($cur['carry_out_menit'] ?? 0),
                'free300_aktif' => !empty($cur['free300_aktif']),
                'free300_sisa' => (int)($cur['free300_sisa'] ?? 0),
            ];
        }

        return $results;
    }
}

if (!function_exists('calculatePayrollLeavePenaltyRupiah')) {
    function calculatePayrollLeavePenaltyRupiah(array $deductionInfo, float $gajiPokok, float $tunjJabatan, float $tmk): float
    {
        $legacyDays = (int)($deductionInfo['legacy_hari_denda'] ?? 0);
        $newDays = (int)($deductionInfo['new_hari_denda'] ?? 0);
        $total = 0.0;
        if ($legacyDays > 0) {
            $total += (($gajiPokok + $tunjJabatan + $tmk) / 26.0) * $legacyDays;
        }
        if ($newDays > 0) {
            $total += ($gajiPokok / 25.0) * $newDays;
        }
        return $total;
    }
}
?>
