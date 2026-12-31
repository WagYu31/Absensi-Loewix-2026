<?php
session_start();

include 'conn.php';

if ($_SERVER["REQUEST_METHOD"] === "POST") {
    $username = trim((string)($_POST["username"] ?? ""));
    $password = (string)($_POST["password"] ?? "");

    $stmt = $conn->prepare("SELECT nip, role, password FROM users WHERE username = ?");
    $stmt->bind_param("s", $username);
    $stmt->execute();
    $stmt->bind_result($nip, $role, $hashedPassword);
    $stmt->fetch();
    $stmt->close();

    if ($hashedPassword && password_verify($password, $hashedPassword)) {
        $roleLower = strtolower(trim((string)$role));
        $allowedClassicRoles = ['superadmin', 'admin', 'hrd', 'owner'];

        if (!in_array($roleLower, $allowedClassicRoles, true)) {
            $_SESSION = [];
            setcookie('absensi_nip', '', time() - 3600, '/');
            setcookie('absensi_role', '', time() - 3600, '/');
            setcookie('absensi_token', '', time() - 3600, '/');
            setcookie('loewix_prefer_classic', '', time() - 3600, '/');

            $ua = $_SERVER['HTTP_USER_AGENT'] ?? '';
            $isMobile = (
                stripos($ua, 'iPhone') !== false ||
                stripos($ua, 'iPod') !== false ||
                stripos($ua, 'iPad') !== false ||
                stripos($ua, 'Android') !== false
            );
            $ver = @filemtime(__DIR__ . '/ios/app.js') ?: '20261230b';
            $targetUrl = $isMobile ? ('/ios/index.php?v=' . $ver) : 'index.php?denied=karyawan';
            date_default_timezone_set('Asia/Jakarta');
            $msg = (date('Y-m-d') >= '2027-01-01')
                ? 'Akses ditolak! Web Klasik khusus Super Admin, HRD, dan Owner. Karyawan kantor masuk melalui Aplikasi Absensi, sedangkan Teknisi & Sales wajib menggunakan Aplikasi Teknisi / Loewix Sales masing-masing.'
                : 'Akses ditolak! Web Klasik khusus Super Admin, HRD, dan Owner. Akun Karyawan wajib masuk melalui Aplikasi Absensi.';
            echo "<script>alert(" . json_encode($msg) . "); window.location.href = " . json_encode($targetUrl) . ";</script>";
            exit();
        }

        $effectiveRole = ($roleLower === 'owner') ? 'superadmin' : (($roleLower === 'hrd') ? 'admin' : $roleLower);

        $_SESSION["nip"] = $nip;
        $_SESSION["role"] = $effectiveRole;

        $secret_token = md5($nip . 'SALT_SECRET_LOEWIX_2026' . $effectiveRole);
        setcookie('absensi_nip', $nip, time() + (86400 * 30), '/', '', false, true);
        setcookie('absensi_role', $effectiveRole, time() + (86400 * 30), '/', '', false, true);
        setcookie('absensi_token', $secret_token, time() + (86400 * 30), '/', '', false, true);
        setcookie('loewix_prefer_classic', '1', time() + (86400 * 30), '/', '', false, true);

        header("Location: staff/grafik-kinerja.php");
        exit();
    } else {
        $message = "Login gagal! Silakan periksa kembali Username dan Password Anda.";
        echo "<script>alert('$message'); window.location.href = 'index.php?classic=1';</script>";
        exit();
    }
}

$conn->close();
?>
