#!/usr/bin/env bash
set -euo pipefail

WEBROOT="/www/wwwroot/ssll.id-giti.com"
REPO_DEPLOY_DIR="${WEBROOT}/backend-go/deploy"
TARGET_DIR="${WEBROOT}/api-go"
BIN_SRC="${REPO_DEPLOY_DIR}/absensi-api-linux-amd64"
BIN_DST="${TARGET_DIR}/absensi-api-linux-amd64"
ENV_FILE="${TARGET_DIR}/.env"
SERVICE_SRC="${REPO_DEPLOY_DIR}/absensi-api.service"
SERVICE_DST="/etc/systemd/system/absensi-api.service"
CONN_PHP="${WEBROOT}/conn.php"

if [[ "${EUID}" -ne 0 ]]; then
  echo "Harap jalankan dengan sudo: sudo bash backend-go/deploy/install_aapanel.sh"
  exit 1
fi

if [[ ! -f "${BIN_SRC}" ]]; then
  echo "ERROR: Binary ${BIN_SRC} tidak ditemukan. Pastikan sudah git pull origin main."
  exit 1
fi

echo "==> 1. Menyiapkan folder ${TARGET_DIR}..."
mkdir -p "${TARGET_DIR}"
mkdir -p "${WEBROOT}/uploads/attendance"
mkdir -p "${WEBROOT}/uploads/bukti_cuti"
mkdir -p "${WEBROOT}/uploads/face_profiles"
mkdir -p "${WEBROOT}/downloads/android"

# Sinkronkan file PHP Verifikasi Wajah & Aturan Cuti/Payroll dari subfolder git ssll.id-giti.com ke webroot aktif jika ada
SUB_WEB="${WEBROOT}/ssll.id-giti.com"
if [[ -d "${SUB_WEB}/staff" ]]; then
  echo "==> 1b. Menyinkronkan file Web Admin, Verifikasi Wajah & Cuti/Payroll ke webroot aktif..."
  SYNC_PHP_FILES=(
    "index.php"
    "login.php"
    "logout.php"
    "sw.js"
    "attendance_penalty_helper.php"
    "app-android.php"
    "downloads/android/.htaccess"
    "staff/face_schema.php"
    "staff/api_face_verif.php"
    "staff/verifikasi-wajah.php"
    "staff/nav/sidebar.php"
    "staff/data-absensi.php"
    "staff/terlambat-db.php"
    "staff/validasi-absen.php"
    "staff/detail-absen.php"
    "staff/denda.php"
    "staff/process_cuti.php"
    "staff/rekap_cuti.php"
    "staff/slip-gaji.php"
    "staff/penggajian.php"
    "staff/pengumuman.php"
    "staff/absen.php"
    "staff/grafik-kinerja.php"
    "staff/peringkat-kinerja.php"
    "staff/simulasi_aturan_2027.php"
    "karyawan/get-kar-login-data.php"
    "karyawan/home.php"
    "karyawan/absensi.php"
    "karyawan/process_attendance.php"
    "karyawan/cuti.php"
    "karyawan/pengajuan-cuti.php"
    "karyawan/data.php"
    "karyawan/grafik-kinerja.php"
    "karyawan/peringkat-kinerja.php"
    "karyawan/riwayat-gaji.php"
    "karyawan/absen.php"
  )
  for rel in "${SYNC_PHP_FILES[@]}"; do
    if [[ -f "${SUB_WEB}/${rel}" ]]; then
      cp -f "${SUB_WEB}/${rel}" "${WEBROOT}/${rel}"
      if id -u www >/dev/null 2>&1; then
        chown www:www "${WEBROOT}/${rel}"
      fi
    fi
  done
  if [[ -d "${SUB_WEB}/ios" ]]; then
    mkdir -p "${WEBROOT}/ios/assets"
    cp -rf "${SUB_WEB}/ios/." "${WEBROOT}/ios/"
    if id -u www >/dev/null 2>&1; then
      chown -R www:www "${WEBROOT}/ios"
    fi
  fi
  if [[ -f "${SUB_WEB}/downloads/android/version.json" ]]; then
    cp -f "${SUB_WEB}/downloads/android/version.json" "${WEBROOT}/downloads/android/version.json"
    if id -u www >/dev/null 2>&1; then
      chown www:www "${WEBROOT}/downloads/android/version.json"
    fi
  fi
fi

# Unduh otomatis APK Android terbaru dari GitHub Releases bila ada URL di version.json
ANDROID_META="${WEBROOT}/downloads/android/version.json"
if [[ -f "${ANDROID_META}" ]] && command -v php >/dev/null 2>&1 && command -v curl >/dev/null 2>&1; then
  APK_FILE=$(php -r '$d=json_decode(file_get_contents($argv[1]),true); echo basename((string)($d["apk_file"] ?? ""));' "${ANDROID_META}" || true)
  APK_URL=$(php -r '$d=json_decode(file_get_contents($argv[1]),true); echo (string)($d["download_source_url"] ?? "");' "${ANDROID_META}" || true)
  APK_SHA=$(php -r '$d=json_decode(file_get_contents($argv[1]),true); echo strtolower(trim((string)($d["sha256"] ?? "")));' "${ANDROID_META}" || true)
  if [[ -n "${APK_FILE}" && -n "${APK_URL}" ]]; then
    TARGET_APK="${WEBROOT}/downloads/android/${APK_FILE}"
    NEED_DL=1
    if [[ -f "${TARGET_APK}" && -n "${APK_SHA}" ]]; then
      CUR_SHA=$(sha256sum "${TARGET_APK}" | awk '{print tolower($1)}')
      if [[ "${CUR_SHA}" == "${APK_SHA}" ]]; then
        NEED_DL=0
      fi
    elif [[ -f "${TARGET_APK}" && -z "${APK_SHA}" ]]; then
      NEED_DL=0
    fi
    if [[ "${NEED_DL}" -eq 1 ]]; then
      echo "==> 1b2. Mengunduh ${APK_FILE} dari GitHub Releases..."
      TMP_APK="${TARGET_APK}.tmp"
      if curl -fL --retry 3 --connect-timeout 15 -o "${TMP_APK}" "${APK_URL}"; then
        SHA_OK=1
        if [[ -n "${APK_SHA}" ]]; then
          DL_SHA=$(sha256sum "${TMP_APK}" | awk '{print tolower($1)}')
          if [[ "${DL_SHA}" != "${APK_SHA}" ]]; then
            echo "PERINGATAN: SHA-256 APK hasil unduhan tidak cocok, dibatalkan."
            rm -f "${TMP_APK}"
            SHA_OK=0
          fi
        fi
        if [[ "${SHA_OK}" -eq 1 ]]; then
          mv -f "${TMP_APK}" "${TARGET_APK}"
          if id -u www >/dev/null 2>&1; then
            chown www:www "${TARGET_APK}"
          fi
          find "${WEBROOT}/downloads/android" -maxdepth 1 -type f -name '*.apk' ! -name "${APK_FILE}" -delete
          echo "    OK: ${APK_FILE} terpasang di ${WEBROOT}/downloads/android/"
        fi
      else
        rm -f "${TMP_APK}"
        echo "PERINGATAN: Gagal mengunduh APK dari GitHub Releases (cek koneksi server)."
      fi
    else
      echo "==> 1b2. APK ${APK_FILE} sudah up-to-date."
    fi
  fi
fi

# Pastikan data master 2027 (Jatah Cuti 2027 & Hari Libur Nasional 2027) tersedia secara idempoten
if [[ -f "${CONN_PHP}" ]] && command -v php >/dev/null 2>&1; then
  echo "==> 1d. Memastikan Jatah Cuti 2027 & Kalender Libur Nasional 2027 tersedia..."
  php -r '
    $connPath = $argv[1];
    include $connPath;
    if (!isset($conn) || !($conn instanceof mysqli)) { exit(0); }

    $resJ = $conn->query("SELECT id FROM jatah_cuti_tahunan WHERE tahun = '\''2027'\'' LIMIT 1");
    if ($resJ && $resJ->num_rows === 0) {
      $conn->query("INSERT INTO jatah_cuti_tahunan (tahun, jumlah) VALUES ('\''2027'\'', 12)");
      echo "    + jatah_cuti_tahunan 2027 = 12 (efektif 12+3 = 15 hari)\n";
    }

    $holidays2027 = [
      ["2027-01-01", "Tahun Baru Masehi 2027"],
      ["2027-01-05", "Isra Mikraj Nabi Muhammad SAW 1448 H"],
      ["2027-02-06", "Tahun Baru Imlek 2578 Kongzili"],
      ["2027-03-08", "Hari Suci Nyepi (Tahun Baru Saka 1949)"],
      ["2027-03-10", "Hari Raya Idul Fitri 1448 H"],
      ["2027-03-11", "Hari Raya Idul Fitri 1448 H"],
      ["2027-03-26", "Wafat Yesus Kristus"],
      ["2027-03-28", "Kebangkitan Yesus Kristus (Paskah)"],
      ["2027-05-01", "Hari Buruh Internasional"],
      ["2027-05-06", "Kenaikan Yesus Kristus"],
      ["2027-05-17", "Hari Raya Idul Adha 1448 H"],
      ["2027-05-20", "Hari Raya Waisak 2571 BE"],
      ["2027-06-01", "Hari Lahir Pancasila"],
      ["2027-06-06", "Tahun Baru Islam 1449 H"],
      ["2027-08-15", "Maulid Nabi Muhammad SAW 1449 H"],
      ["2027-08-17", "Hari Kemerdekaan Republik Indonesia"],
      ["2027-12-25", "Kelahiran Yesus Kristus (Natal)"],
    ];
    $stmtChk = $conn->prepare("SELECT id FROM kalender_kerja WHERE tanggal_merah = ? LIMIT 1");
    $stmtIns = $conn->prepare("INSERT INTO kalender_kerja (tanggal_merah, libur, keterangan) VALUES (?, '\''yes'\'', ?)");
    $added = 0;
    if ($stmtChk && $stmtIns) {
      foreach ($holidays2027 as $h) {
        $stmtChk->bind_param("s", $h[0]);
        $stmtChk->execute();
        if ($stmtChk->get_result()->num_rows === 0) {
          $stmtIns->bind_param("ss", $h[0], $h[1]);
          $stmtIns->execute();
          $added++;
        }
      }
    }
    echo "    + kalender_kerja 2027: " . $added . " hari libur nasional baru ditambahkan.\n";

    // Pastikan akun Karyawan Testing Aplikasi Absensi (Shift TEST 24 Jam, bebas denda) selalu siap
    $aNip = "TEST001";
    $aNik = "999001";
    $aNama = "Karyawan Testing";
    $aUser = "testkaryawan";
    $aHash = password_hash("test123456", PASSWORD_DEFAULT);
    $resKarA = $conn->query("SELECT nip FROM karyawan WHERE nip = '\''TEST001'\'' OR nik = '\''999001'\'' LIMIT 1");
    if ($resKarA && $resKarA->num_rows > 0) {
      $conn->query("UPDATE karyawan SET nip = '\''TEST001'\'', nik = '\''999001'\'', nama = '\''Karyawan Testing'\'', status_karyawan = '\''aktif'\'', pin_absen = '\''TEST001'\'', jabatan = '\''Staff Testing'\'', shifting = '\''TEST'\'', deleted_at = NULL WHERE nip = '\''TEST001'\'' OR nik = '\''999001'\'' LIMIT 1");
    } else {
      $stKA = $conn->prepare("INSERT INTO karyawan (nip, nik, nama, status_karyawan, pin_absen, jabatan, shifting, tanggal_masuk) VALUES (?, ?, ?, '\''aktif'\'', ?, '\''Staff Testing'\'', '\''TEST'\'', CURDATE())");
      if ($stKA) {
        $stKA->bind_param("ssss", $aNip, $aNik, $aNama, $aNip);
        $stKA->execute();
        $stKA->close();
      }
    }
    $resUA = $conn->query("SELECT nip FROM users WHERE username = '\''testkaryawan'\'' OR nip = '\''TEST001'\'' LIMIT 1");
    if ($resUA && $resUA->num_rows === 0) {
      $stUA = $conn->prepare("INSERT INTO users (nip, username, password, role) VALUES (?, ?, ?, '\''karyawan'\'')");
      if ($stUA) {
        $stUA->bind_param("sss", $aNip, $aUser, $aHash);
        $stUA->execute();
        $stUA->close();
      }
    }
    $conn->query("DELETE FROM shift_req WHERE nip = '\''TEST001'\''");
    $conn->query("INSERT INTO shift_req (nip, tgl_mulai, tgl_selesai, shifting) VALUES ('\''TEST001'\'', '\''2026-01-01'\'', '\''2027-12-31'\'', '\''TEST'\'')");
    echo "    + Akun Absensi Karyawan Testing siap (Username: testkaryawan, NIP: TEST001, Shift: TEST 24 Jam)\n";

    // Pastikan akun Teknisi Testing tersedia di database Absensi (Shift M seperti teknisi asli agar kuncian Opsi A teruji nyata, namun tetap dikecualikan dari denda)
    $tNip = "TEST002";
    $tNik = "999002";
    $tNama = "Teknisi Testing";
    $tUser = "teknisitesting";
    $tHash = password_hash("test123456", PASSWORD_DEFAULT);
    $resKarT = $conn->query("SELECT nip FROM karyawan WHERE nip = '\''TEST002'\'' OR nik = '\''999002'\'' LIMIT 1");
    if ($resKarT && $resKarT->num_rows > 0) {
      $conn->query("UPDATE karyawan SET nip = '\''TEST002'\'', nik = '\''999002'\'', nama = '\''Teknisi Testing'\'', status_karyawan = '\''aktif'\'', pin_absen = '\''TEST002'\'', jabatan = '\''Teknisi Testing'\'', shifting = '\''M'\'', deleted_at = NULL WHERE nip = '\''TEST002'\'' OR nik = '\''999002'\'' LIMIT 1");
    } else {
      $stK = $conn->prepare("INSERT INTO karyawan (nip, nik, nama, status_karyawan, pin_absen, jabatan, shifting, tanggal_masuk) VALUES (?, ?, ?, '\''aktif'\'', ?, '\''Teknisi Testing'\'', '\''M'\'', CURDATE())");
      if ($stK) {
        $stK->bind_param("ssss", $tNip, $tNik, $tNama, $tNip);
        $stK->execute();
        $stK->close();
      }
    }
    $resU = $conn->query("SELECT nip FROM users WHERE username = '\''teknisitesting'\'' OR nip = '\''TEST002'\'' LIMIT 1");
    if ($resU && $resU->num_rows === 0) {
      $stU = $conn->prepare("INSERT INTO users (nip, username, password, role) VALUES (?, ?, ?, '\''karyawan'\'')");
      if ($stU) {
        $stU->bind_param("sss", $tNip, $tUser, $tHash);
        $stU->execute();
        $stU->close();
      }
    }
    $conn->query("DELETE FROM shift_req WHERE nip = '\''TEST002'\''");
    echo "    + Akun Absensi Teknisi Testing siap (NIP: TEST002, NIK: 999002, Shift: M 08:30-17:30)\n";

    // Pastikan akun Sales Testing tersedia di database Absensi (Shift M seperti sales asli, dikecualikan dari denda)
    $sNip = "TEST003";
    $sNik = "999003";
    $sNama = "Sales Testing";
    $sUser = "salestesting";
    $sHash = password_hash("test123456", PASSWORD_DEFAULT);
    $resKarS = $conn->query("SELECT nip FROM karyawan WHERE nip = '\''TEST003'\'' OR nik = '\''999003'\'' LIMIT 1");
    if ($resKarS && $resKarS->num_rows > 0) {
      $conn->query("UPDATE karyawan SET nip = '\''TEST003'\'', nik = '\''999003'\'', nama = '\''Sales Testing'\'', status_karyawan = '\''aktif'\'', pin_absen = '\''TEST003'\'', jabatan = '\''Sales Testing'\'', shifting = '\''M'\'', deleted_at = NULL WHERE nip = '\''TEST003'\'' OR nik = '\''999003'\'' LIMIT 1");
    } else {
      $stKS = $conn->prepare("INSERT INTO karyawan (nip, nik, nama, status_karyawan, pin_absen, jabatan, shifting, tanggal_masuk) VALUES (?, ?, ?, '\''aktif'\'', ?, '\''Sales Testing'\'', '\''M'\'', CURDATE())");
      if ($stKS) {
        $stKS->bind_param("ssss", $sNip, $sNik, $sNama, $sNip);
        $stKS->execute();
        $stKS->close();
      }
    }
    $resUS = $conn->query("SELECT nip FROM users WHERE username = '\''salestesting'\'' OR nip = '\''TEST003'\'' LIMIT 1");
    if ($resUS && $resUS->num_rows === 0) {
      $stUS = $conn->prepare("INSERT INTO users (nip, username, password, role) VALUES (?, ?, ?, '\''karyawan'\'')");
      if ($stUS) {
        $stUS->bind_param("sss", $sNip, $sUser, $sHash);
        $stUS->execute();
        $stUS->close();
      }
    }
    $conn->query("DELETE FROM shift_req WHERE nip = '\''TEST003'\''");
    echo "    + Akun Absensi Sales Testing siap (NIP: TEST003, NIK: 999003, Shift: M 08:30-17:30)\n";
  ' "${CONN_PHP}" || echo "PERINGATAN: Gagal menyemai data master 2027 (cek secara manual di Kelola Jatah Cuti / Kalender Kerja)."
fi

# Install / update Face Recognition Service (YuNet + SFace pada 127.0.0.1:8091)
if [[ -f "${WEBROOT}/face-service/install_aapanel.sh" ]]; then
  echo "==> 1c. Memasang / memperbarui Face Recognition Service (YuNet + SFace)..."
  bash "${WEBROOT}/face-service/install_aapanel.sh"
fi

echo "==> 2. Memasang binary Go API..."
systemctl stop absensi-api 2>/dev/null || true
cp -f "${BIN_SRC}" "${BIN_DST}"
chmod 755 "${BIN_DST}"

if [[ ! -f "${ENV_FILE}" ]]; then
  echo "==> 3. Membuat ${ENV_FILE} otomatis dari conn.php + JWT secret acak..."
  DB_USER="u836263092_ssll"
  DB_PASS=""
  DB_NAME="u836263092_ssll"

  if [[ -f "${CONN_PHP}" ]]; then
    DB_USER=$(sed -n 's/^\$user[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' "${CONN_PHP}" | head -n1 || echo "u836263092_ssll")
    DB_PASS=$(sed -n 's/^\$password[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' "${CONN_PHP}" | head -n1 || true)
    DB_NAME=$(sed -n 's/^\$database[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' "${CONN_PHP}" | head -n1 || echo "u836263092_ssll")
  fi

  JWT_SECRET=$(openssl rand -hex 32)

  cat > "${ENV_FILE}" <<EOF
APP_ADDR=127.0.0.1:8080
PUBLIC_BASE_URL=https://ssll.id-giti.com
DB_HOST=127.0.0.1
DB_PORT=3306
DB_USER=${DB_USER}
DB_PASS=${DB_PASS}
DB_NAME=${DB_NAME}
JWT_SECRET=${JWT_SECRET}
JWT_EXPIRY_HOURS=720
UPLOAD_ATTENDANCE_DIR=${WEBROOT}/uploads/attendance
UPLOAD_ROOT_DIR=${WEBROOT}/uploads
OFFICE_LAT=-6.130189784035325
OFFICE_LON=106.75142085117402
OFFICE_RADIUS_METERS=150
EOF
  chmod 600 "${ENV_FILE}"
else
  echo "==> 3. File ${ENV_FILE} sudah ada (dipertahankan agar JWT_SECRET tidak berubah)."
fi

if id -u www >/dev/null 2>&1; then
  chown -R www:www "${TARGET_DIR}"
  chown -R www:www "${WEBROOT}/uploads/attendance"
  chown -R www:www "${WEBROOT}/uploads/bukti_cuti"
  chown -R www:www "${WEBROOT}/uploads/face_profiles"
fi

FIELD_SECRET_FILE="${TARGET_DIR}/.field_sync_secret"
if [[ ! -f "${FIELD_SECRET_FILE}" ]]; then
  openssl rand -hex 32 > "${FIELD_SECRET_FILE}"
fi
chmod 640 "${FIELD_SECRET_FILE}"
if id -u www >/dev/null 2>&1; then
  chown www:www "${FIELD_SECRET_FILE}"
fi

# Salin secret & hook PelaksanaanController ke API Teknisi secara otomatis (tanpa terkendala SSH key repo teknisi)
TEKNISI_ROOT="/www/wwwroot/teknisi-api-github.id-giti.com"
if [[ -f "${TEKNISI_ROOT}/.env" && -f "${ENV_FILE}" ]] && command -v php >/dev/null 2>&1; then
  php -r '
    $tekEnv = $argv[1];
    $apiEnv = $argv[2];
    $m = [];
    foreach (file($tekEnv, FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES) as $line) {
      $t = trim($line);
      if ($t === "" || $t[0] === "#" || strpos($t, "=") === false) continue;
      [$k, $v] = explode("=", $t, 2);
      $m[trim($k)] = trim(trim($v), "\"'\''");
    }
    if (empty($m["DB_DATABASE"]) || empty($m["DB_USERNAME"])) exit(0);
    $updates = [
      "FIELD_DB_HOST" => $m["DB_HOST"] ?? "127.0.0.1",
      "FIELD_DB_PORT" => $m["DB_PORT"] ?? "3306",
      "FIELD_DB_USER" => $m["DB_USERNAME"],
      "FIELD_DB_PASS" => $m["DB_PASSWORD"] ?? "",
      "FIELD_DB_NAME" => $m["DB_DATABASE"],
    ];
    $lines = file($apiEnv, FILE_IGNORE_NEW_LINES);
    $out = [];
    foreach ($lines as $ln) {
      $skip = false;
      foreach ($updates as $uk => $_uv) {
        if (preg_match("/^\\s*" . preg_quote($uk, "/") . "\\s*=/", $ln)) {
          $skip = true;
          break;
        }
      }
      if (!$skip) $out[] = $ln;
    }
    foreach ($updates as $uk => $uv) {
      $out[] = $uk . "=" . $uv;
    }
    file_put_contents($apiEnv, implode("\n", $out) . "\n");
  ' "${TEKNISI_ROOT}/.env" "${ENV_FILE}"
  chmod 600 "${ENV_FILE}"
  if id -u www >/dev/null 2>&1; then
    chown www:www "${ENV_FILE}"
  fi
fi
TEKNISI_STORAGE_APP="${TEKNISI_ROOT}/storage/app"
if [[ -d "${TEKNISI_STORAGE_APP}" ]]; then
  cp -f "${FIELD_SECRET_FILE}" "${TEKNISI_STORAGE_APP}/.absensi_field_sync_secret"
  chmod 640 "${TEKNISI_STORAGE_APP}/.absensi_field_sync_secret"
  if id -u www >/dev/null 2>&1; then
    chown www:www "${TEKNISI_STORAGE_APP}/.absensi_field_sync_secret"
  fi
fi

TEKNISI_CTRL_SRC="${REPO_DEPLOY_DIR}/teknisi-hooks/PelaksanaanController.php"
TEKNISI_CTRL_DST="${TEKNISI_ROOT}/app/Http/Controllers/AppTeknisi/Pelaksanaan/PelaksanaanController.php"
if [[ -f "${TEKNISI_CTRL_SRC}" && -f "${TEKNISI_CTRL_DST}" ]]; then
  echo "==> 3b. Memasang hook Auto-Absensi Teknisi (aktif otomatis 2027-01-01)..."
  if [[ -d "${TEKNISI_STORAGE_APP}" && ! -f "${TEKNISI_STORAGE_APP}/PelaksanaanController.php.pre2027.bak" ]]; then
    cp -f "${TEKNISI_CTRL_DST}" "${TEKNISI_STORAGE_APP}/PelaksanaanController.php.pre2027.bak"
  fi
  HOOK_OK=1
  if command -v php >/dev/null 2>&1; then
    php -l "${TEKNISI_CTRL_SRC}" >/dev/null || HOOK_OK=0
  fi
  if [[ "${HOOK_OK}" -eq 1 ]]; then
    cp -f "${TEKNISI_CTRL_SRC}" "${TEKNISI_CTRL_DST}.tmp"
    chmod 644 "${TEKNISI_CTRL_DST}.tmp"
    if id -u www >/dev/null 2>&1; then
      chown www:www "${TEKNISI_CTRL_DST}.tmp"
    fi
    mv -f "${TEKNISI_CTRL_DST}.tmp" "${TEKNISI_CTRL_DST}"
    echo "    OK: PelaksanaanController.php terpasang di ${TEKNISI_ROOT}"
  else
    echo "PERINGATAN: Validasi sintaks PHP gagal, PelaksanaanController.php tidak diubah."
  fi
fi

SALES_HOOK_SRC_DIR="${REPO_DEPLOY_DIR}/sales-hooks"
SALES_PUB_DST_DIR="${TEKNISI_ROOT}/public"
if [[ -d "${SALES_HOOK_SRC_DIR}" && -d "${SALES_PUB_DST_DIR}" ]]; then
  echo "==> 3b2. Memasang hook Auto-Absensi Mobile Sales (aktif otomatis 2027-01-01)..."
  SALES_HOOK_FILES=(
    "api_field_cuti.php"
    "api_field_slip_gaji.php"
    "api_sales_absensi_helper.php"
    "api_sales_clockin.php"
    "api_sales_clockout.php"
    "api_sales_update_report.php"
  )
  SALES_HOOK_OK=1
  if command -v php >/dev/null 2>&1; then
    for sf in "${SALES_HOOK_FILES[@]}"; do
      php -l "${SALES_HOOK_SRC_DIR}/${sf}" >/dev/null || SALES_HOOK_OK=0
    done
  fi
  if [[ "${SALES_HOOK_OK}" -eq 1 ]]; then
    for sf in "${SALES_HOOK_FILES[@]}"; do
      if [[ -d "${TEKNISI_STORAGE_APP}" && -f "${SALES_PUB_DST_DIR}/${sf}" && ! -f "${TEKNISI_STORAGE_APP}/${sf}.pre2027.bak" ]]; then
        cp -f "${SALES_PUB_DST_DIR}/${sf}" "${TEKNISI_STORAGE_APP}/${sf}.pre2027.bak"
      fi
      cp -f "${SALES_HOOK_SRC_DIR}/${sf}" "${SALES_PUB_DST_DIR}/${sf}.tmp"
      chmod 644 "${SALES_PUB_DST_DIR}/${sf}.tmp"
      if id -u www >/dev/null 2>&1; then
        chown www:www "${SALES_PUB_DST_DIR}/${sf}.tmp"
      fi
      mv -f "${SALES_PUB_DST_DIR}/${sf}.tmp" "${SALES_PUB_DST_DIR}/${sf}"
    done
    echo "    OK: Hook API Sales & Field Gateway (cuti, slip_gaji, clockin, clockout, update_report) terpasang di ${SALES_PUB_DST_DIR}"
  else
    echo "PERINGATAN: Validasi sintaks PHP hook Sales gagal, file tidak diubah."
  fi
fi

if [[ -f "${TEKNISI_ROOT}/vendor/autoload.php" && -f "${TEKNISI_ROOT}/bootstrap/app.php" ]] && command -v php >/dev/null 2>&1; then
  echo "==> 3c. Memastikan akun Teknisi Testing tersedia di Aplikasi Teknisi..."
  php -r '
    $root = $argv[1];
    require $root . "/vendor/autoload.php";
    $app = require_once $root . "/bootstrap/app.php";
    $kernel = $app->make(Illuminate\Contracts\Console\Kernel::class);
    $kernel->bootstrap();

    $tekData = [
      "nama" => "Teknisi Testing",
      "telp" => "081200009902",
      "ktp"  => "9999000099990002",
    ];
    if (Illuminate\Support\Facades\Schema::hasColumn("teknisi", "jabatan")) {
      $tekData["jabatan"] = "Teknisi Testing";
    }
    $tek = App\Models\Teknisi\Teknisi::updateOrCreate(["nik" => "999002"], $tekData);

    $existingUser = App\Models\AppTeknisi\AppTeknisi::where("username", "teknisitesting")->first();
    if (!$existingUser) {
      App\Models\AppTeknisi\AppTeknisi::create([
        "teknisi_id" => $tek->id,
        "nama"       => "Teknisi Testing",
        "username"   => "teknisitesting",
        "password"   => Illuminate\Support\Facades\Hash::make("test123456"),
      ]);
    } else {
      $existingUser->update([
        "teknisi_id" => $tek->id,
        "nama"       => "Teknisi Testing",
      ]);
    }
    echo "    + Akun App Teknisi siap: Nama=\"Teknisi Testing\", Username=teknisitesting, NIK=999002 (ID=" . $tek->id . ")\n";

    if (Illuminate\Support\Facades\Schema::hasTable("sales") && Illuminate\Support\Facades\Schema::hasTable("user_sales")) {
      $nowTs = date("Y-m-d H:i:s");
      $salesData = [
        "nama" => "Sales Testing",
      ];
      if (Illuminate\Support\Facades\Schema::hasColumn("sales", "telp")) {
        $salesData["telp"] = "081200009903";
      }
      if (Illuminate\Support\Facades\Schema::hasColumn("sales", "no_wa")) {
        $salesData["no_wa"] = "081200009903";
      }
      if (Illuminate\Support\Facades\Schema::hasColumn("sales", "jabatan")) {
        $salesData["jabatan"] = "Sales Testing";
      }
      if (Illuminate\Support\Facades\Schema::hasColumn("sales", "ktp")) {
        $salesData["ktp"] = "9999000099990003";
      }
      if (Illuminate\Support\Facades\Schema::hasColumn("sales", "nip")) {
        $salesData["nip"] = "999003";
      }
      if (Illuminate\Support\Facades\Schema::hasColumn("sales", "deleted_at")) {
        $salesData["deleted_at"] = null;
      }
      $existingSales = Illuminate\Support\Facades\DB::table("sales")
        ->where("nik", "999003")
        ->orWhere("nama", "Sales Testing")
        ->first();
      if ($existingSales) {
        $salesData["nik"] = "999003";
        if (Illuminate\Support\Facades\Schema::hasColumn("sales", "updated_at")) {
          $salesData["updated_at"] = $nowTs;
        }
        Illuminate\Support\Facades\DB::table("sales")->where("id", $existingSales->id)->update($salesData);
        $salesId = (int)$existingSales->id;
      } else {
        $salesData["nik"] = "999003";
        if (Illuminate\Support\Facades\Schema::hasColumn("sales", "created_at")) {
          $salesData["created_at"] = $nowTs;
        }
        if (Illuminate\Support\Facades\Schema::hasColumn("sales", "updated_at")) {
          $salesData["updated_at"] = $nowTs;
        }
        $salesId = (int)Illuminate\Support\Facades\DB::table("sales")->insertGetId($salesData);
      }

      $usData = [
        "sales_id" => $salesId,
        "password" => Illuminate\Support\Facades\Hash::make("test123456"),
      ];
      if (Illuminate\Support\Facades\Schema::hasColumn("user_sales", "username")) {
        $usData["username"] = "salestesting";
      }
      if (Illuminate\Support\Facades\Schema::hasColumn("user_sales", "nama")) {
        $usData["nama"] = "Sales Testing";
      }
      if (Illuminate\Support\Facades\Schema::hasColumn("user_sales", "deleted_at")) {
        $usData["deleted_at"] = null;
      }
      $existingUs = Illuminate\Support\Facades\DB::table("user_sales")->where("sales_id", $salesId)->first();
      if ($existingUs) {
        if (Illuminate\Support\Facades\Schema::hasColumn("user_sales", "updated_at")) {
          $usData["updated_at"] = $nowTs;
        }
        Illuminate\Support\Facades\DB::table("user_sales")->where("id", $existingUs->id)->update($usData);
      } else {
        if (Illuminate\Support\Facades\Schema::hasColumn("user_sales", "created_at")) {
          $usData["created_at"] = $nowTs;
        }
        if (Illuminate\Support\Facades\Schema::hasColumn("user_sales", "updated_at")) {
          $usData["updated_at"] = $nowTs;
        }
        Illuminate\Support\Facades\DB::table("user_sales")->insert($usData);
      }
      echo "    + Akun App Sales siap: Nama=\"Sales Testing\", NIK=999003 (ID=" . $salesId . ")\n";
    }
  ' "${TEKNISI_ROOT}" || echo "PERINGATAN: Gagal membuat akun Teknisi Testing di DB Teknisi."
fi

JADWAL_STAFF="/www/wwwroot/jadwal.id-giti.com/staff"
if [[ -d "${JADWAL_STAFF}" ]] && command -v curl >/dev/null 2>&1; then
  echo "==> 3d. Menyiapkan update OTA APK Teknisi v4.0.42 di ${JADWAL_STAFF}..."
  mkdir -p "${JADWAL_STAFF}/download" "${JADWAL_STAFF}/apk"
  TEK_APK_URL="https://github.com/WagYu31/Absensi-Loewix-2026/releases/download/teknisi-v4.0.42/teknisi-v4.0.42.apk"
  TEK_APK_SHA="e7dceccc641c04dd73b3ea8342927afdf9505cda742d0368cbac41dfb7953c74"
  TEK_APK_DST="${JADWAL_STAFF}/download/teknisi-v4.0.42.apk"
  NEED_TEK_DL=1
  if [[ -f "${TEK_APK_DST}" ]]; then
    CUR_TEK_SHA=$(sha256sum "${TEK_APK_DST}" | awk '{print tolower($1)}')
    if [[ "${CUR_TEK_SHA}" == "${TEK_APK_SHA}" ]]; then
      NEED_TEK_DL=0
    fi
  fi
  TEK_APK_READY=0
  if [[ "${NEED_TEK_DL}" -eq 0 ]]; then
    TEK_APK_READY=1
    echo "    + APK teknisi-v4.0.42.apk sudah up-to-date."
  else
    echo "    + Mengunduh teknisi-v4.0.42.apk dari GitHub Releases..."
    if curl -fL --retry 3 --connect-timeout 15 -o "${TEK_APK_DST}.tmp" "${TEK_APK_URL}"; then
      DL_TEK_SHA=$(sha256sum "${TEK_APK_DST}.tmp" | awk '{print tolower($1)}')
      if [[ "${DL_TEK_SHA}" == "${TEK_APK_SHA}" ]]; then
        mv -f "${TEK_APK_DST}.tmp" "${TEK_APK_DST}"
        TEK_APK_READY=1
      else
        echo "PERINGATAN: SHA-256 teknisi-v4.0.42.apk tidak cocok, unduhan dibatalkan."
        rm -f "${TEK_APK_DST}.tmp"
      fi
    else
      rm -f "${TEK_APK_DST}.tmp"
      echo "PERINGATAN: Gagal mengunduh teknisi-v4.0.42.apk dari GitHub Releases."
    fi
  fi

  if [[ "${TEK_APK_READY}" -eq 1 ]]; then
    cp -f "${TEK_APK_DST}" "${JADWAL_STAFF}/download/teknisi-latest.apk"
    cp -f "${TEK_APK_DST}" "${JADWAL_STAFF}/apk/teknisi-v4.0.42.apk"
    cp -f "${TEK_APK_DST}" "${JADWAL_STAFF}/apk/teknisi.apk"
    chmod 644 "${TEK_APK_DST}" "${JADWAL_STAFF}/download/teknisi-latest.apk" "${JADWAL_STAFF}/apk/teknisi-v4.0.42.apk" "${JADWAL_STAFF}/apk/teknisi.apk"
    cat > "${JADWAL_STAFF}/api_app_version.php.tmp" <<'EOFPHP'
<?php
header('Content-Type: application/json');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET');
header('Cache-Control: no-store, no-cache, must-revalidate, max-age=0');
header('Cache-Control: post-check=0, pre-check=0', false);
header('Pragma: no-cache');
header('Expires: Mon, 26 Jul 1997 05:00:00 GMT');

$response = [
    'min_version'     => '4.0.42',
    'latest_version'  => '4.0.42',
    'update_url'      => 'https://jadwal.id-giti.com/staff/download/teknisi-v4.0.42.apk?v=' . time(),
    'update_message'  => 'Versi terbaru (v4.0.42) tersedia! Penambahan Menu Slip Gaji Bulanan langsung di Aplikasi Teknisi, Menu Cuti & Izin, serta Form Survei Teknisi ke Quotation (quo.id-giti.com).',
    'force_message'   => 'Silakan perbarui ke versi v4.0.42 untuk mengakses Menu Slip Gaji Bulanan, Pengajuan Cuti & Izin, serta Form Survei Teknisi.',
];

echo json_encode($response);
?>
EOFPHP
    chmod 644 "${JADWAL_STAFF}/api_app_version.php.tmp"
    mv -f "${JADWAL_STAFF}/api_app_version.php.tmp" "${JADWAL_STAFF}/api_app_version.php"
    if id -u www >/dev/null 2>&1; then
      chown www:www "${TEK_APK_DST}" "${JADWAL_STAFF}/download/teknisi-latest.apk" "${JADWAL_STAFF}/apk/teknisi-v4.0.42.apk" "${JADWAL_STAFF}/apk/teknisi.apk" "${JADWAL_STAFF}/api_app_version.php"
    fi
    echo "    OK: OTA Aplikasi Teknisi v4.0.42 aktif di jadwal.id-giti.com!"
  fi

  echo "==> 3e. Menyiapkan update OTA APK Loewix Sales v2.2.3 di ${JADWAL_STAFF}..."
  SALES_APK_URL="https://github.com/WagYu31/Absensi-Loewix-2026/releases/download/sales-v2.2.3/LoewixSales-v2.2.3.apk"
  SALES_APK_SHA="9efde77876990c46f13fff508a96d517bc44c3f37870ebec9db9617ee0027896"
  SALES_APK_DST="${JADWAL_STAFF}/download/LoewixSales-v2.2.3.apk"
  NEED_SALES_DL=1
  if [[ -f "${SALES_APK_DST}" ]]; then
    CUR_SALES_SHA=$(sha256sum "${SALES_APK_DST}" | awk '{print tolower($1)}')
    if [[ "${CUR_SALES_SHA}" == "${SALES_APK_SHA}" ]]; then
      NEED_SALES_DL=0
    fi
  fi
  SALES_APK_READY=0
  if [[ "${NEED_SALES_DL}" -eq 0 ]]; then
    SALES_APK_READY=1
    echo "    + APK LoewixSales-v2.2.3.apk sudah up-to-date."
  else
    echo "    + Mengunduh LoewixSales-v2.2.3.apk dari GitHub Releases..."
    if curl -fL --retry 3 --connect-timeout 15 -o "${SALES_APK_DST}.tmp" "${SALES_APK_URL}"; then
      DL_SALES_SHA=$(sha256sum "${SALES_APK_DST}.tmp" | awk '{print tolower($1)}')
      if [[ "${DL_SALES_SHA}" == "${SALES_APK_SHA}" ]]; then
        mv -f "${SALES_APK_DST}.tmp" "${SALES_APK_DST}"
        SALES_APK_READY=1
      else
        echo "PERINGATAN: SHA-256 LoewixSales-v2.2.3.apk tidak cocok, unduhan dibatalkan."
        rm -f "${SALES_APK_DST}.tmp"
      fi
    else
      rm -f "${SALES_APK_DST}.tmp"
      echo "PERINGATAN: Gagal mengunduh LoewixSales-v2.2.3.apk dari GitHub Releases."
    fi
  fi

  if [[ "${SALES_APK_READY}" -eq 1 ]]; then
    chmod 644 "${SALES_APK_DST}"
    cat > "${JADWAL_STAFF}/api_sales_version.php.tmp" <<'EOFSALESPHP'
<?php
header('Content-Type: application/json');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET');
header('Cache-Control: no-store, no-cache, must-revalidate, max-age=0');
header('Pragma: no-cache');

$apkUrl = 'https://jadwal.id-giti.com/staff/download/LoewixSales-v2.2.3.apk?v=' . time();
$msg = 'Pembaruan v2.2.3: Penambahan Menu Slip Gaji Bulanan langsung di Aplikasi Loewix Sales, Menu Pengajuan Cuti & Izin HRD, serta penyesuaian jam pulang Sales!';

$response = [
    'status'         => 'success',
    'latest_version' => '2.2.3',
    'min_version'    => '2.2.3',
    'version'        => '2.2.3',
    'version_code'   => 301,
    'force_update'   => true,
    'update_url'     => $apkUrl,
    'download_url'   => $apkUrl,
    'update_message' => $msg,
    'force_message'  => $msg,
    'changelog'      => $msg,
    'data' => [
        'latest_version' => '2.2.3',
        'min_version'    => '2.2.3',
        'version'        => '2.2.3',
        'version_code'   => 301,
        'force_update'   => true,
        'update_url'     => $apkUrl,
        'download_url'   => $apkUrl,
        'update_message' => $msg,
        'force_message'  => $msg,
        'changelog'      => $msg,
    ],
];

echo json_encode($response);
EOFSALESPHP
    chmod 644 "${JADWAL_STAFF}/api_sales_version.php.tmp"
    mv -f "${JADWAL_STAFF}/api_sales_version.php.tmp" "${JADWAL_STAFF}/api_sales_version.php"
    if [[ -d "${TEKNISI_ROOT}/public" ]]; then
      cp -f "${JADWAL_STAFF}/api_sales_version.php" "${TEKNISI_ROOT}/public/api_sales_version.php.tmp"
      chmod 644 "${TEKNISI_ROOT}/public/api_sales_version.php.tmp"
      if id -u www >/dev/null 2>&1; then
        chown www:www "${TEKNISI_ROOT}/public/api_sales_version.php.tmp"
      fi
      mv -f "${TEKNISI_ROOT}/public/api_sales_version.php.tmp" "${TEKNISI_ROOT}/public/api_sales_version.php"
    fi
    if id -u www >/dev/null 2>&1; then
      chown www:www "${SALES_APK_DST}" "${JADWAL_STAFF}/api_sales_version.php"
    fi
    echo "    OK: OTA Aplikasi Loewix Sales v2.2.3 aktif di jadwal.id-giti.com!"
  fi
fi

QUO_ROOT="/www/wwwroot/quo.id-giti.com"
QUO_HOOKS_SRC="${REPO_DEPLOY_DIR}/quo-hooks"
if [[ -d "${QUO_ROOT}/quo" && -d "${QUO_HOOKS_SRC}/quo" ]] && command -v php >/dev/null 2>&1; then
  echo "==> 3f. Memasang integrasi Form Survei Teknisi -> Quotation di ${QUO_ROOT}..."
  QUO_PHP_FILES=(
    "sidebar.php"
    "quo/includes/survei_schema.php"
    "quo/includes/header.php"
    "quo/includes/header-create.php"
    "quo/api_survei.php"
    "quo/dashboard.php"
    "quo/pages/survei/index.php"
    "quo/pages/quotation/create.php"
    "quo/pages/quotation/actions.php"
  )
  QUO_LINT_OK=1
  for qrel in "${QUO_PHP_FILES[@]}"; do
    if [[ -f "${QUO_HOOKS_SRC}/${qrel}" ]]; then
      if ! php -l "${QUO_HOOKS_SRC}/${qrel}" >/dev/null 2>&1; then
        echo "PERINGATAN: Validasi sintaks PHP gagal pada ${qrel}, instalasi hook Quo dibatalkan."
        QUO_LINT_OK=0
        break
      fi
    fi
  done

  if [[ "${QUO_LINT_OK}" -eq 1 ]]; then
    mkdir -p "${QUO_ROOT}/quo/pages/survei" "${QUO_ROOT}/quo/assets/uploads/survei"
    chmod 755 "${QUO_ROOT}/quo/pages/survei" "${QUO_ROOT}/quo/assets/uploads/survei"
    QUO_ALL_FILES=(
      "${QUO_PHP_FILES[@]}"
      "quo/assets/js/app.js"
    )
    for qrel in "${QUO_ALL_FILES[@]}"; do
      if [[ -f "${QUO_HOOKS_SRC}/${qrel}" ]]; then
        mkdir -p "$(dirname "${QUO_ROOT}/${qrel}")"
        cp -f "${QUO_HOOKS_SRC}/${qrel}" "${QUO_ROOT}/${qrel}.tmp"
        chmod 644 "${QUO_ROOT}/${qrel}.tmp"
        if id -u www >/dev/null 2>&1; then
          chown www:www "${QUO_ROOT}/${qrel}.tmp"
        fi
        mv -f "${QUO_ROOT}/${qrel}.tmp" "${QUO_ROOT}/${qrel}"
      fi
    done
    if id -u www >/dev/null 2>&1; then
      chown -R www:www "${QUO_ROOT}/quo/pages/survei" "${QUO_ROOT}/quo/assets/uploads/survei"
    fi
    if [[ -f "${QUO_ROOT}/quo/includes/db.php" && -f "${QUO_ROOT}/quo/includes/survei_schema.php" ]]; then
      php -r '
        $quoDir = $argv[1];
        ob_start();
        include $quoDir . "/includes/db.php";
        ob_end_clean();
        if (isset($conn) && ($conn instanceof mysqli) && !$conn->connect_error) {
          require_once $quoDir . "/includes/survei_schema.php";
          ensureSurveiTeknisiSchema($conn);
          echo "    + Tabel survei_teknisi, survei_teknisi_items, dan survei_teknisi_fotos siap di DB Quotation.\n";
        }
      ' "${QUO_ROOT}/quo" || echo "PERINGATAN: Gagal menjalankan migrasi awal tabel survei_teknisi."
    fi
    echo "    OK: Integrasi Form Survei Teknisi -> Hasil Survei & Buat Penawaran aktif di quo.id-giti.com!"
  fi
fi

echo "==> 4. Memasang & menjalankan systemd service absensi-api..."
cp -f "${SERVICE_SRC}" "${SERVICE_DST}"
systemctl daemon-reload
systemctl enable absensi-api
systemctl restart absensi-api

echo "==> 5. Cek status service & health endpoint lokal..."
systemctl is-active absensi-api
curl -fsS --retry 8 --retry-delay 1 --retry-connrefused http://127.0.0.1:8080/api/v1/health
echo ""
echo "SELESAI! Go API sudah aktif di http://127.0.0.1:8080"
echo "Langkah terakhir: pastikan blok location ^~ /api/v1/ dari backend-go/deploy/nginx-api.conf sudah ditambahkan di Nginx Config ssll.id-giti.com di aaPanel."
