<?php
session_start();

// Cek apakah pengguna telah login (Semua peran bisa melihat pengumuman)
if (!isset($_SESSION['nip'])) {
    header('Location: ../index.php');
    exit();
}

include '../conn.php';
// get-kar-login-data.php menyediakan $nip (session NIP), $nama, $jabatan, $nik (database NIK)
include 'get-kar-login-data.php';
include_once __DIR__ . '/render_announcement_modal.php';

$loggedInUserNip = $_SESSION['nip']; // Untuk link di sidebar/nav bawah
$nama_karyawan_login = $nama ?? 'Karyawan';

// --- PENGATURAN PAGINATION ---
$limit_per_halaman = 5; // Jumlah pengumuman per halaman
$halaman_aktif = isset($_GET['page']) ? (int)$_GET['page'] : 1;
$halaman_aktif = max($halaman_aktif, 1);
$offset = ($halaman_aktif - 1) * $limit_per_halaman;

// Hitung total pengumuman untuk pagination
$totalResultPengumuman = $conn->query("SELECT COUNT(id) as total FROM pengumuman WHERE deleted_at IS NULL");
$totalRowPengumuman = $totalResultPengumuman->fetch_assoc();
$totalDataPengumuman = $totalRowPengumuman['total'] ?? 0;
$totalPagesPengumuman = ceil($totalDataPengumuman / $limit_per_halaman);

// --- AMBIL DATA SEMUA PENGUMUMAN DARI DATABASE DENGAN PAGINATION ---
$pengumuman_semua_list = [];
$sql_semua_pengumuman = "SELECT id, judul, isi, jenis, created_at, gambar, media 
                         FROM pengumuman 
                         WHERE deleted_at IS NULL 
                         ORDER BY created_at DESC 
                         LIMIT ? OFFSET ?";

$stmt_semua_pengumuman = $conn->prepare($sql_semua_pengumuman);
if ($stmt_semua_pengumuman) {
    $stmt_semua_pengumuman->bind_param("ii", $limit_per_halaman, $offset);
    $stmt_semua_pengumuman->execute();
    $result_semua_pengumuman = $stmt_semua_pengumuman->get_result();
    if ($result_semua_pengumuman->num_rows > 0) {
        while ($row_sp = $result_semua_pengumuman->fetch_assoc()) {
            $pengumuman_semua_list[] = $row_sp;
        }
    }
    $stmt_semua_pengumuman->close();
} else {
    error_log("Gagal prepare query semua pengumuman: " . $conn->error);
}

$current_page_basename = basename($_SERVER['PHP_SELF']);
?>

<!DOCTYPE html>
<html lang="id">

<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Semua Pengumuman - Grav-Tech</title>
    <meta name="description" content="Daftar semua pengumuman perusahaan Grav-Tech" />
    <meta name="keywords" content="pengumuman, informasi, kantor, gravitti technology" />
    <meta name="author" content="Irviani & AI Assistant" />

    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link href="https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:wght@400;500;600;700;800&display=swap" rel="stylesheet">
    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.0/dist/css/bootstrap.min.css" rel="stylesheet">
    <script src="https://kit.fontawesome.com/a97d5963a4.js" crossorigin="anonymous"></script>

    <link rel="stylesheet" href="../assets/css/main-styles.css">
    <link rel="stylesheet" href="../assets/css/sidebar.css">
    <link rel="stylesheet" href="../assets/css/bottom-nav.css">
    <link rel="stylesheet" href="../assets/css/footer.css">
    <link rel="stylesheet" href="../assets/css/pengumuman-styles.css">
    <style>
        body {
            font-family: 'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, sans-serif !important;
            background: #f8fafc !important;
        }
        .announcement-item-title a img {
            max-height: 24px !important;
            width: auto !important;
            display: inline-block !important;
            vertical-align: middle !important;
        }
        .ann-feed-card {
            background: #ffffff;
            border: 1px solid rgba(15, 23, 42, 0.08);
            border-radius: 22px;
            padding: 18px 20px;
            margin-bottom: 14px;
            box-shadow: 0 4px 18px -4px rgba(15, 23, 42, 0.05);
            transition: transform 0.2s cubic-bezier(0.22, 1, 0.36, 1), box-shadow 0.2s ease, border-color 0.2s ease;
            cursor: pointer;
        }
        .ann-feed-card:hover {
            transform: translateY(-2px);
            border-color: rgba(37, 99, 235, 0.28);
            box-shadow: 0 14px 30px -10px rgba(15, 23, 42, 0.1);
        }
        .ann-feed-thumb {
            width: 84px;
            height: 84px;
            flex: 0 0 84px;
            border-radius: 16px;
            object-fit: cover;
            background: #0f172a;
            border: 1px solid rgba(15, 23, 42, 0.06);
        }
        .ann-feed-title {
            font-size: 1.04rem;
            font-weight: 800;
            letter-spacing: -0.018em;
            color: #0f172a;
            line-height: 1.35;
            margin: 6px 0;
        }
        .ann-feed-snippet {
            font-size: 0.88rem;
            color: #64748b;
            line-height: 1.58;
            margin: 0;
            display: -webkit-box;
            -webkit-line-clamp: 2;
            -webkit-box-orient: vertical;
            overflow: hidden;
            overflow-wrap: anywhere;
        }
        .ann-feed-cta {
            display: inline-flex;
            align-items: center;
            gap: 6px;
            margin-top: 12px;
            font-size: 0.82rem;
            font-weight: 700;
            color: #2563eb;
        }
    </style>
    <?php renderAppleAnnouncementStyles(); ?>
</head>

<body>
    <?php include 'nav/sidebar.php'; ?>

    <div class="main-content-wrapper">
        <div class="header-banner page-specific-header no-print">
            <div class="container-fluid px-lg-4">
                <h1>Semua Pengumuman</h1>
                <p>Informasi dan berita terbaru dari perusahaan.</p>
            </div>
        </div>

        <div class="dashboard-content">
            <div class="container-fluid px-lg-4">

                <?php if (empty($pengumuman_semua_list)): ?>
                    <div class="text-center p-5">
                        <i class="fa-solid fa-folder-open fa-4x text-muted mb-3"></i>
                        <h4 class="text-muted">Belum Ada Pengumuman</h4>
                        <p class="text-muted">Saat ini tidak ada pengumuman yang dapat ditampilkan.</p>
                        <a href="dashboard_karyawan.php" class="btn btn-outline-primary mt-2">Kembali ke Dashboard</a>
                    </div>
                <?php else: ?>
                    <div class="announcement-list-container" style="max-width: 780px; margin: 0 auto;">
                        <?php foreach ($pengumuman_semua_list as $item):
                            $j_low = strtolower(trim($item['jenis'] ?? 'info'));
                            $pillCls = ($j_low === 'penting') ? 'ann-cat-penting' : (($j_low === 'acara') ? 'ann-cat-acara' : 'ann-cat-info');
                            $pillTxt = ($j_low === 'penting') ? 'Penting' : (($j_low === 'acara') ? 'Acara' : 'Informasi');
                            $hasImgCard = (!empty($item['gambar']) && file_exists(__DIR__ . '/../uploads/pengumuman/' . $item['gambar']));
                            $cleanSnippet = trim(preg_replace('/\s+/', ' ', preg_replace('~https?://\S+~', '', strip_tags($item['isi']))));
                        ?>
                            <div class="ann-feed-card" data-bs-toggle="modal" data-bs-target="#announcementDetailModal_<?php echo htmlspecialchars($item['id']); ?>">
                                <div class="d-flex align-items-start gap-3">
                                    <div class="flex-grow-1" style="min-width: 0;">
                                        <div class="d-flex align-items-center flex-wrap gap-2">
                                            <span class="ann-cat-pill <?php echo $pillCls; ?>"><?php echo $pillTxt; ?></span>
                                            <span class="ann-date-label"><?php echo formatTanggalIndoPengumuman($item['created_at']); ?></span>
                                        </div>
                                        <h5 class="ann-feed-title announcement-item-title"><?php echo $item['judul']; ?></h5>
                                        <p class="ann-feed-snippet"><?php echo htmlspecialchars($cleanSnippet); ?></p>
                                        <span class="ann-feed-cta">Baca Pengumuman <i class="fa-solid fa-chevron-right" style="font-size: 0.72rem;"></i></span>
                                    </div>
                                    <?php if ($hasImgCard): ?>
                                        <img src="../uploads/pengumuman/<?php echo htmlspecialchars($item['gambar']); ?>" alt="" class="ann-feed-thumb" loading="lazy">
                                    <?php endif; ?>
                                </div>
                            </div>
                        <?php endforeach; ?>
                    </div>

                    <?php if ($totalPagesPengumuman > 1): ?>
                        <nav aria-label="Page navigation Pengumuman" class="mt-4 pt-2">
                            <ul class="pagination justify-content-center">
                                <?php if ($halaman_aktif > 1): ?>
                                    <li class="page-item"><a class="page-link" href="?page=<?php echo $halaman_aktif - 1; ?>">Sebelumnya</a></li>
                                <?php endif; ?>

                                <?php
                                $start_page_nav = max(1, $halaman_aktif - 2);
                                $end_page_nav = min($totalPagesPengumuman, $halaman_aktif + 2);
                                if ($halaman_aktif <= 3) $end_page_nav = min($totalPagesPengumuman, 5);
                                if ($halaman_aktif >= $totalPagesPengumuman - 2) $start_page_nav = max(1, $totalPagesPengumuman - 4);

                                if ($start_page_nav > 1) echo '<li class="page-item disabled"><span class="page-link">...</span></li>';
                                for ($p_nav = $start_page_nav; $p_nav <= $end_page_nav; $p_nav++): ?>
                                    <li class="page-item <?php echo ($p_nav == $halaman_aktif) ? 'active' : ''; ?>">
                                        <a class="page-link" href="?page=<?php echo $p_nav; ?>"><?php echo $p_nav; ?></a>
                                    </li>
                                <?php endfor;
                                if ($end_page_nav < $totalPagesPengumuman) echo '<li class="page-item disabled"><span class="page-link">...</span></li>';
                                ?>

                                <?php if ($halaman_aktif < $totalPagesPengumuman): ?>
                                    <li class="page-item"><a class="page-link" href="?page=<?php echo $halaman_aktif + 1; ?>">Berikutnya</a></li>
                                <?php endif; ?>
                            </ul>
                        </nav>
                    <?php endif; ?>

                <?php endif; ?>

                <div class="footer">
                    Copyright &copy; Gravitti Technology <?php echo date("Y"); ?>. All Rights Reserved.
                    <br><small>Version 1.1.0</small>
                </div>
            </div>
        </div>
    </div> <?php include 'nav/bottom-nav.php'; ?>

    <?php
    renderAppleAnnouncementStyles();
    if (!empty($pengumuman_semua_list)):
        foreach ($pengumuman_semua_list as $item_modal):
            renderAppleAnnouncementModal($item_modal, 'announcementDetailModal_' . $item_modal['id']);
        endforeach;
    endif;
    ?>


    <script src="https://code.jquery.com/jquery-3.7.0.min.js"></script>
    <script src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.0/dist/js/bootstrap.bundle.min.js"></script>
    <script>
        $(document).ready(function() {
            // Skrip untuk menu aktif (sesuaikan dengan nama file PHP yang benar)
            var currentPath = "<?php echo $current_page_basename; ?>";

            $('.sidebar-menu a').each(function() {
                var linkHref = $(this).attr('href').split("?")[0];
                if (linkHref === currentPath) {
                    $('.sidebar-menu a.active').removeClass('active');
                    $(this).addClass('active');
                } else {
                    $(this).removeClass('active');
                }
            });
            // Khusus untuk halaman ini
            if (currentPath === "semua-pengumuman.php" && !$('.sidebar-menu a[href="semua-pengumuman.php"]').hasClass('active')) {
                $('.sidebar-menu a.active').removeClass('active');
                $('.sidebar-menu a[href="semua-pengumuman.php"]').addClass('active');
            }


            // Untuk Navigasi Bawah Mobile
            $('.custom-nav__link.active').removeClass('active');
            var fabLinkTarget = "absensi.php";
            if (currentPath === fabLinkTarget) {
                // FAB is visually distinct
            } else if (currentPath === "dashboard_karyawan.php") {
                $('.custom-nav__link[href="dashboard_karyawan.php"]').addClass('active');
            } else if (currentPath === "profile.php") {
                $('.custom-nav__link[href="profile.php"]').addClass('active');
            }
            // Halaman semua pengumuman tidak ada di bottom nav utama
        });
    </script>
</body>

</html>