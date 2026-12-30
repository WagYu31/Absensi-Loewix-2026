<?php
session_start();
$_SESSION = array();
if (ini_get("session.use_cookies")) {
    $params = session_get_cookie_params();
    setcookie(session_name(), '', time() - 42000,
        $params["path"], $params["domain"],
        $params["secure"], $params["httponly"]
    );
}
setcookie('absensi_nip', '', time() - 3600, '/');
setcookie('absensi_role', '', time() - 3600, '/');
setcookie('absensi_token', '', time() - 3600, '/');
setcookie('loewix_prefer_classic', '', time() - 3600, '/');
session_destroy();
header('Location: index.php');
exit();
?>