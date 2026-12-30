<?php
// Web Klasik karyawan dinonaktifkan: hanya Super Admin, HRD & Owner yang boleh mengakses Web Klasik
unset($_SESSION['nip'], $_SESSION['role']);
if (!headers_sent()) {
    setcookie('absensi_nip', '', time() - 3600, '/');
    setcookie('absensi_role', '', time() - 3600, '/');
    setcookie('absensi_token', '', time() - 3600, '/');
    setcookie('loewix_prefer_classic', '', time() - 3600, '/');
    $_kl_ua = $_SERVER['HTTP_USER_AGENT'] ?? '';
    $_kl_mobile = (
        stripos($_kl_ua, 'iPhone') !== false ||
        stripos($_kl_ua, 'iPod') !== false ||
        stripos($_kl_ua, 'iPad') !== false ||
        stripos($_kl_ua, 'Android') !== false
    );
    header('Cache-Control: no-store, no-cache, must-revalidate, max-age=0');
    if ($_kl_mobile) {
        $_kl_ver = @filemtime(dirname(__DIR__) . '/ios/app.js') ?: '20261230b';
        header('Location: /ios/index.php?v=' . $_kl_ver);
    } else {
        header('Location: ../index.php?denied=karyawan');
    }
}
exit();

$nip = $_SESSION['nip'];

$query = "SELECT *
        FROM karyawan
        WHERE karyawan.nip = '$nip'";
$result = $conn->query($query);
if ($result->num_rows > 0) {
    $row = $result->fetch_assoc();
    $nama = $row['nama'];
    $nik = $row['nik'];
    $jabatan = $row['jabatan'];
    $shifting = $row['shifting'];
    $pinAbsen = $row['pin_absen'];
    $gajiPokok = "Rp " . number_format($row['gaji_pokok'], 0, ',', '.');
    $tunjangan = "Rp " . number_format($row['tunjangan'], 0, ',', '.');
    $tempatLahir = $row['tempat_lahir'];
    $tanggalLahir = $row['tanggal_lahir'];
    $alamat = $row['alamat'];
    $nomorHP = $row['nomor_handphone'];
    $nomorTelepon = $row['nomor_telepon'];
    $email = $row['email'];
    $photo = $row['pas_photo'];
    $nomorKTP = $row['nomor_ktp'];
    $gambarKTP = $row['gambar_ktp'];
    $tanggalMasuk = $row['tanggal_masuk'];
    $namaBank = $row['nama_bank'];
    $nomorRekening = $row['nomor_rekening'];
    $namaPemilikRekening = $row['nama_pemilik_rekening'];
    $statusKaryawan = $row['status_karyawan'];
} else {
    // Jika data karyawan tidak ditemukan, arahkan ke halaman lain atau berikan pesan error
    header('Location: error.html');
    exit();
}
