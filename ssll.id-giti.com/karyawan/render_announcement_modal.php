<?php
/**
 * Shared Apple HIG / HarmonyOS NEXT Announcement Modal & Rich Content Formatter
 */
if (!function_exists('formatTanggalIndoPengumuman')) {
    function formatTanggalIndoPengumuman(?string $datetimeStr, bool $withTime = true): string {
        if (empty($datetimeStr)) return '-';
        $ts = strtotime($datetimeStr);
        if (!$ts) return htmlspecialchars($datetimeStr, ENT_QUOTES, 'UTF-8');
        $bulanIndo = [
            1 => 'Jan', 2 => 'Feb', 3 => 'Mar', 4 => 'Apr',
            5 => 'Mei', 6 => 'Jun', 7 => 'Jul', 8 => 'Agu',
            9 => 'Sep', 10 => 'Okt', 11 => 'Nov', 12 => 'Des'
        ];
        $tgl = (int)date('j', $ts);
        $bln = $bulanIndo[(int)date('n', $ts)] ?? date('M', $ts);
        $thn = date('Y', $ts);
        return $withTime ? sprintf('%d %s %s • %s WIB', $tgl, $bln, $thn, date('H:i', $ts)) : sprintf('%d %s %s', $tgl, $bln, $thn);
    }
}

if (!function_exists('renderAnnouncementLinkCard')) {
    function renderAnnouncementLinkCard(string $url): string {
        $safeUrl = htmlspecialchars($url, ENT_QUOTES, 'UTF-8');
        $host = parse_url($url, PHP_URL_HOST) ?: 'Tautan Eksternal';
        $host = preg_replace('/^www\./i', '', $host);

        $iconClass = 'fa-solid fa-arrow-up-right-from-square';
        $accentClass = 'ann-link-default';
        $title = 'Buka Tautan';
        $subtitle = $host;

        if (stripos($url, 'play.google.com/apps/testing') !== false) {
            $iconClass = 'fa-brands fa-google-play';
            $accentClass = 'ann-link-gplay';
            $title = 'Gabung Pengujian di Google Play';
            $subtitle = 'play.google.com • Aktifkan status tester';
        } elseif (stripos($url, 'play.google.com') !== false) {
            $iconClass = 'fa-brands fa-google-play';
            $accentClass = 'ann-link-gplay';
            $title = 'Unduh di Google Play Store';
            $subtitle = 'play.google.com • Aplikasi Android resmi';
        } elseif (stripos($url, 'apps.apple.com') !== false || stripos($url, 'testflight.apple.com') !== false) {
            $iconClass = 'fa-brands fa-apple';
            $accentClass = 'ann-link-apple';
            $title = 'Buka di App Store / TestFlight';
            $subtitle = $host;
        } elseif (stripos($url, 'wa.me') !== false || stripos($url, 'whatsapp.com') !== false) {
            $iconClass = 'fa-brands fa-whatsapp';
            $accentClass = 'ann-link-wa';
            $title = 'Hubungi via WhatsApp';
            $subtitle = $host;
        } elseif (stripos($url, 'forms.gle') !== false || stripos($url, 'docs.google.com') !== false) {
            $iconClass = 'fa-regular fa-file-lines';
            $accentClass = 'ann-link-default';
            $title = 'Buka Formulir / Dokumen';
            $subtitle = $host;
        } else {
            $path = parse_url($url, PHP_URL_PATH) ?: '';
            $short = $host . (strlen($path) > 1 ? (strlen($path) > 28 ? substr($path, 0, 26) . '…' : $path) : '');
            $subtitle = $short;
        }

        return '<a href="' . $safeUrl . '" target="_blank" rel="noopener noreferrer" class="ann-smart-link ' . $accentClass . '">'
             . '<span class="ann-smart-link-icon"><i class="' . $iconClass . '"></i></span>'
             . '<span class="ann-smart-link-meta">'
             . '<span class="ann-smart-link-title">' . htmlspecialchars($title, ENT_QUOTES, 'UTF-8') . '</span>'
             . '<span class="ann-smart-link-sub">' . htmlspecialchars($subtitle, ENT_QUOTES, 'UTF-8') . '</span>'
             . '</span>'
             . '<span class="ann-smart-link-arrow"><i class="fa-solid fa-chevron-right"></i></span>'
             . '</a>';
    }
}

if (!function_exists('formatAnnouncementInlineSegment')) {
    function formatAnnouncementInlineSegment(string $text, array $preservedTags): string {
        // Escape raw text safely first
        $escaped = htmlspecialchars($text, ENT_QUOTES, 'UTF-8');

        // Convert bare URLs into rich interactive link cards
        $escaped = preg_replace_callback(
            '~https?://[^\s<>"\']+~i',
            function ($m) {
                $rawUrl = html_entity_decode($m[0], ENT_QUOTES, 'UTF-8');
                $trailing = '';
                while ($rawUrl !== '' && preg_match('/[.,;:!?)\]]$/', $rawUrl)) {
                    $trailing = substr($rawUrl, -1) . $trailing;
                    $rawUrl = substr($rawUrl, 0, -1);
                }
                return renderAnnouncementLinkCard($rawUrl) . htmlspecialchars($trailing, ENT_QUOTES, 'UTF-8');
            },
            $escaped
        );

        // Restore whitelisted inline tags (stickers <img> and existing <a>)
        foreach ($preservedTags as $token => $htmlTag) {
            $escaped = str_replace(htmlspecialchars($token, ENT_QUOTES, 'UTF-8'), $htmlTag, $escaped);
            $escaped = str_replace($token, $htmlTag, $escaped);
        }

        return $escaped;
    }
}

if (!function_exists('formatAnnouncementRichBody')) {
    function formatAnnouncementRichBody(?string $raw): string {
        if ($raw === null || trim($raw) === '') return '';

        $text = str_replace(["\r\n", "\r"], "\n", trim($raw));
        $text = preg_replace('~<br\s*/?>~i', "\n", $text);
        $text = preg_replace('~</p>\s*<p[^>]*>~i', "\n\n", $text);

        // Preserve safe inline <img> (e.g. Giphy stickers from admin picker) and existing <a> tags
        $preserved = [];
        $idx = 0;
        $text = preg_replace_callback(
            '~<(img|a)\b[^>]*>(?:.*?</a>)?~is',
            function ($m) use (&$preserved, &$idx) {
                $tag = $m[0];
                if (preg_match('/on\w+\s*=|javascript:/i', $tag)) {
                    return strip_tags($tag);
                }
                $token = "%%ANNTAG_{$idx}%%";
                $idx++;
                if (stripos($tag, '<img') === 0) {
                    $tag = preg_replace('/style\s*=\s*["\'][^"\']*["\']/i', 'class="ann-inline-sticker"', $tag);
                    if (stripos($tag, 'ann-inline-sticker') === false) {
                        $tag = preg_replace('/<img/i', '<img class="ann-inline-sticker"', $tag, 1);
                    }
                }
                $preserved[$token] = $tag;
                return $token;
            },
            $text
        );

        // Strip any other stray HTML tags while keeping text intact
        $text = strip_tags($text);

        // Ensure inline numbered items like "...Android): 1. Aktifkan..." break cleanly into step blocks
        $text = preg_replace('/(?<=[:.!])\s+(?=\d+\.\s+[A-Z0-9])/u', "\n", $text);

        $lines = explode("\n", $text);
        $blocks = [];
        $currentStep = null;
        $currentPara = [];

        $flushPara = function () use (&$currentPara, &$blocks, $preserved) {
            if (!empty($currentPara)) {
                $joined = implode('<br>', array_map(fn($l) => formatAnnouncementInlineSegment($l, $preserved), $currentPara));
                $joined = preg_replace('~<br>\s*(<a\b[^>]*class="ann-smart-link)~i', '$1', $joined);
                $joined = preg_replace('~(</a>)\s*<br>~i', '$1', $joined);
                $blocks[] = '<p class="ann-prose-p">' . $joined . '</p>';
                $currentPara = [];
            }
        };

        $flushStep = function () use (&$currentStep, &$blocks, $preserved) {
            if ($currentStep !== null) {
                $num = htmlspecialchars($currentStep['num'], ENT_QUOTES, 'UTF-8');
                $titleHtml = formatAnnouncementInlineSegment($currentStep['title'], $preserved);
                $bodyHtml = '';
                if (!empty($currentStep['lines'])) {
                    $renderedLines = array_map(fn($l) => formatAnnouncementInlineSegment($l, $preserved), $currentStep['lines']);
                    $joinedStep = implode('<br>', $renderedLines);
                    $joinedStep = preg_replace('~<br>\s*(<a\b[^>]*class="ann-smart-link)~i', '$1', $joinedStep);
                    $joinedStep = preg_replace('~(</a>)\s*<br>~i', '$1', $joinedStep);
                    $bodyHtml = '<div class="ann-step-desc">' . $joinedStep . '</div>';
                }
                $blocks[] = '<div class="ann-step-card">'
                          . '<div class="ann-step-num">' . $num . '</div>'
                          . '<div class="ann-step-content">'
                          . '<div class="ann-step-title">' . $titleHtml . '</div>'
                          . $bodyHtml
                          . '</div>'
                          . '</div>';
                $currentStep = null;
            }
        };

        foreach ($lines as $rawLine) {
            $line = trim($rawLine);
            if ($line === '') {
                $flushStep();
                $flushPara();
                continue;
            }

            if (preg_match('/^(\d{1,2})\.\s+(.+)$/u', $line, $m)) {
                $flushPara();
                $flushStep();
                $currentStep = [
                    'num' => $m[1],
                    'title' => $m[2],
                    'lines' => []
                ];
                continue;
            }

            if ($currentStep !== null) {
                $currentStep['lines'][] = $line;
            } else {
                $currentPara[] = $line;
            }
        }

        $flushStep();
        $flushPara();

        return implode("\n", $blocks);
    }
}

if (!function_exists('renderAppleAnnouncementStyles')) {
    function renderAppleAnnouncementStyles(): void {
        static $printed = false;
        if ($printed) return;
        $printed = true;
        ?>
        <style>
            /* Apple HIG / HarmonyOS NEXT Sheet & Typography System */
            .modal-backdrop.show {
                background-color: rgba(15, 23, 42, 0.48) !important;
                backdrop-filter: blur(14px) saturate(160%) !important;
                -webkit-backdrop-filter: blur(14px) saturate(160%) !important;
            }
            .modern-announcement-modal .modal-dialog {
                max-width: 580px;
                margin: 1.25rem auto;
            }
            .modern-announcement-modal .modal-content {
                border-radius: 26px !important;
                border: 1px solid rgba(15, 23, 42, 0.08) !important;
                background: #ffffff !important;
                box-shadow:
                    0 32px 64px -16px rgba(15, 23, 42, 0.28),
                    0 8px 20px -6px rgba(15, 23, 42, 0.08) !important;
                overflow: hidden;
                font-family: 'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, 'SF Pro Text', 'Segoe UI', sans-serif !important;
                animation: annSheetSpring 0.32s cubic-bezier(0.22, 1, 0.36, 1);
            }
            @keyframes annSheetSpring {
                0% { transform: translateY(18px) scale(0.97); opacity: 0; }
                100% { transform: translateY(0) scale(1); opacity: 1; }
            }
            @media (prefers-reduced-motion: reduce) {
                .modern-announcement-modal .modal-content { animation: none; }
            }
            .ann-sheet-grabber {
                width: 38px;
                height: 4px;
                border-radius: 999px;
                background: #e2e8f0;
                margin: 10px auto 0;
                flex-shrink: 0;
            }
            .modern-announcement-modal .modal-header {
                background: #ffffff !important;
                color: #0f172a !important;
                padding: 14px 22px 14px !important;
                border-bottom: 1px solid #f1f5f9 !important;
                display: block !important;
            }
            .ann-eyebrow-row {
                display: flex;
                align-items: center;
                justify-content: space-between;
                gap: 10px;
                margin-bottom: 10px;
            }
            .ann-meta-cluster {
                display: flex;
                align-items: center;
                flex-wrap: wrap;
                gap: 8px;
                min-width: 0;
            }
            .ann-cat-pill {
                display: inline-flex;
                align-items: center;
                gap: 6px;
                font-size: 0.72rem;
                font-weight: 700;
                letter-spacing: 0.03em;
                text-transform: uppercase;
                padding: 4px 10px;
                border-radius: 999px;
                line-height: 1.2;
            }
            .ann-cat-pill::before {
                content: '';
                width: 6px;
                height: 6px;
                border-radius: 50%;
                flex-shrink: 0;
            }
            .ann-cat-penting {
                background: #fef2f2;
                color: #dc2626;
                border: 1px solid rgba(220, 38, 38, 0.16);
            }
            .ann-cat-penting::before { background: #ef4444; box-shadow: 0 0 0 3px rgba(239, 68, 68, 0.16); }
            .ann-cat-acara {
                background: #fffbeb;
                color: #b45309;
                border: 1px solid rgba(217, 119, 6, 0.18);
            }
            .ann-cat-acara::before { background: #f59e0b; }
            .ann-cat-info {
                background: #eff6ff;
                color: #2563eb;
                border: 1px solid rgba(37, 99, 235, 0.16);
            }
            .ann-cat-info::before { background: #3b82f6; }
            .ann-date-label {
                font-size: 0.78rem;
                font-weight: 500;
                color: #64748b;
                white-space: nowrap;
            }
            .modern-announcement-modal .btn-close-modal {
                width: 32px !important;
                height: 32px !important;
                flex: 0 0 32px !important;
                aspect-ratio: 1 / 1;
                border-radius: 50% !important;
                background: #f1f5f9 !important;
                border: none !important;
                color: #475569 !important;
                display: inline-flex !important;
                align-items: center !important;
                justify-content: center !important;
                font-size: 0.88rem !important;
                cursor: pointer;
                transition: background-color 0.18s ease, color 0.18s ease, transform 0.18s ease;
                padding: 0 !important;
            }
            .modern-announcement-modal .btn-close-modal:hover {
                background: #e2e8f0 !important;
                color: #0f172a !important;
                transform: scale(1.05);
            }
            .modern-announcement-modal .btn-close-modal:active {
                transform: scale(0.94);
            }
            .modern-announcement-modal .ann-headline {
                color: #0f172a !important;
                font-size: 1.24rem !important;
                font-weight: 800 !important;
                line-height: 1.32 !important;
                letter-spacing: -0.022em !important;
                margin: 0 !important;
                text-wrap: balance;
                overflow-wrap: anywhere;
            }
            .modern-announcement-modal .ann-headline img {
                max-height: 26px !important;
                width: auto !important;
                vertical-align: middle !important;
            }
            .modern-announcement-modal .modal-body {
                padding: 18px 22px 20px !important;
                background: #ffffff !important;
                overscroll-behavior: contain;
            }
            .ann-hero-media {
                margin-bottom: 18px;
                border-radius: 18px;
                overflow: hidden;
                background: #0f172a;
                box-shadow: 0 10px 26px -8px rgba(15, 23, 42, 0.18), 0 0 0 1px rgba(15, 23, 42, 0.06);
            }
            .ann-hero-media img {
                display: block;
                width: 100%;
                height: auto;
                max-height: 420px;
                object-fit: contain;
            }
            .ann-rich-content {
                color: #334155;
                font-size: 0.94rem;
                line-height: 1.68;
                letter-spacing: -0.006em;
                overflow-wrap: anywhere;
                word-break: break-word;
            }
            .ann-prose-p {
                margin: 0 0 14px 0;
            }
            .ann-prose-p:last-child {
                margin-bottom: 0;
            }
            /* Structured Step Cards (Apple Setup / HarmonyOS Guide Card) */
            .ann-step-card {
                display: flex;
                align-items: flex-start;
                gap: 12px;
                background: #f8fafc;
                border: 1px solid #e2e8f0;
                border-radius: 18px;
                padding: 14px 15px;
                margin-bottom: 12px;
            }
            .ann-step-card:last-child {
                margin-bottom: 0;
            }
            .ann-step-num {
                width: 26px;
                height: 26px;
                flex: 0 0 26px;
                border-radius: 50%;
                background: #0f172a;
                color: #ffffff;
                font-size: 0.78rem;
                font-weight: 800;
                display: inline-flex;
                align-items: center;
                justify-content: center;
                margin-top: 1px;
                box-shadow: 0 2px 6px rgba(15, 23, 42, 0.16);
            }
            .ann-step-content {
                flex: 1 1 auto;
                min-width: 0;
            }
            .ann-step-title {
                font-weight: 700;
                color: #0f172a;
                font-size: 0.93rem;
                line-height: 1.42;
                margin-bottom: 4px;
            }
            .ann-step-desc {
                font-size: 0.88rem;
                color: #475569;
                line-height: 1.6;
            }
            /* Interactive Smart Action Link Card */
            .ann-smart-link {
                display: flex;
                align-items: center;
                gap: 11px;
                margin-top: 9px;
                margin-bottom: 4px;
                padding: 10px 13px;
                border-radius: 14px;
                background: #ffffff;
                border: 1px solid #cbd5e1;
                text-decoration: none !important;
                transition: transform 0.16s ease, box-shadow 0.16s ease, border-color 0.16s ease;
                box-shadow: 0 2px 8px rgba(15, 23, 42, 0.04);
                max-width: 100%;
            }
            .ann-smart-link:hover {
                transform: translateY(-1px);
                border-color: #2563eb;
                box-shadow: 0 6px 16px rgba(37, 99, 235, 0.12);
            }
            .ann-smart-link:active {
                transform: scale(0.985);
            }
            .ann-smart-link-icon {
                width: 36px;
                height: 36px;
                flex: 0 0 36px;
                border-radius: 10px;
                display: inline-flex;
                align-items: center;
                justify-content: center;
                font-size: 1.05rem;
                background: #eff6ff;
                color: #2563eb;
            }
            .ann-link-gplay .ann-smart-link-icon {
                background: linear-gradient(135deg, #059669 0%, #10b981 100%);
                color: #ffffff;
                box-shadow: 0 4px 10px rgba(16, 185, 129, 0.25);
            }
            .ann-link-apple .ann-smart-link-icon {
                background: #0f172a;
                color: #ffffff;
            }
            .ann-link-wa .ann-smart-link-icon {
                background: #16a34a;
                color: #ffffff;
            }
            .ann-smart-link-meta {
                flex: 1 1 auto;
                min-width: 0;
                display: flex;
                flex-direction: column;
            }
            .ann-smart-link-title {
                font-size: 0.85rem;
                font-weight: 700;
                color: #0f172a;
                line-height: 1.25;
                white-space: nowrap;
                overflow: hidden;
                text-overflow: ellipsis;
            }
            .ann-smart-link-sub {
                font-size: 0.73rem;
                font-weight: 500;
                color: #64748b;
                line-height: 1.3;
                white-space: nowrap;
                overflow: hidden;
                text-overflow: ellipsis;
            }
            .ann-smart-link-arrow {
                flex: 0 0 auto;
                color: #94a3b8;
                font-size: 0.78rem;
                padding-left: 4px;
            }
            .ann-inline-sticker {
                width: 64px;
                height: 64px;
                object-fit: contain;
                display: inline-block;
                vertical-align: middle;
            }
            .modern-announcement-modal .modal-footer {
                background: rgba(248, 250, 252, 0.92) !important;
                backdrop-filter: blur(10px);
                border-top: 1px solid #f1f5f9 !important;
                padding: 12px 22px !important;
            }
            .btn-dismiss-announcement {
                background: #0f172a !important;
                color: #ffffff !important;
                font-weight: 700 !important;
                font-size: 0.9rem !important;
                padding: 11px 26px !important;
                border-radius: 14px !important;
                border: none !important;
                transition: background-color 0.18s ease, transform 0.15s ease;
                letter-spacing: -0.01em;
            }
            .btn-dismiss-announcement:hover {
                background: #1e293b !important;
                color: #ffffff !important;
            }
            .btn-dismiss-announcement:active {
                transform: scale(0.98);
            }
            @media (max-width: 575.98px) {
                .modern-announcement-modal {
                    --bs-modal-margin: 12px;
                }
                .modern-announcement-modal .modal-dialog {
                    margin: 12px;
                }
                .modern-announcement-modal .modal-content {
                    border-radius: 24px !important;
                }
                .modern-announcement-modal .modal-header {
                    padding: 12px 18px 12px !important;
                }
                .modern-announcement-modal .ann-headline {
                    font-size: 1.12rem !important;
                }
                .modern-announcement-modal .modal-body {
                    padding: 15px 18px 18px !important;
                }
                .modern-announcement-modal .modal-footer {
                    padding: 12px 18px !important;
                }
                .btn-dismiss-announcement {
                    width: 100%;
                }
            }
        </style>
        <?php
    }
}

if (!function_exists('renderAppleAnnouncementModal')) {
    function renderAppleAnnouncementModal(array $item_modal, string $modalId): void {
        $jenis_lower = strtolower(trim($item_modal['jenis'] ?? 'info'));
        if ($jenis_lower === 'penting') {
            $catClass = 'ann-cat-penting';
            $catLabel = 'Penting';
        } elseif ($jenis_lower === 'acara') {
            $catClass = 'ann-cat-acara';
            $catLabel = 'Acara';
        } else {
            $catClass = 'ann-cat-info';
            $catLabel = 'Informasi';
        }

        $dateFormatted = formatTanggalIndoPengumuman($item_modal['created_at'] ?? '');
        $gambarFile = trim($item_modal['gambar'] ?? '');
        $hasGambar = ($gambarFile !== '' && file_exists(__DIR__ . '/../uploads/pengumuman/' . $gambarFile));
        $mediaUrl = trim($item_modal['media'] ?? '');
        ?>
        <div class="modal fade modern-announcement-modal" id="<?php echo htmlspecialchars($modalId, ENT_QUOTES, 'UTF-8'); ?>" tabindex="-1" aria-hidden="true" style="z-index: 1100;">
            <div class="modal-dialog modal-dialog-centered modal-dialog-scrollable">
                <div class="modal-content">
                    <div class="ann-sheet-grabber d-sm-none"></div>
                    <div class="modal-header">
                        <div class="ann-eyebrow-row">
                            <div class="ann-meta-cluster">
                                <span class="ann-cat-pill <?php echo $catClass; ?>"><?php echo $catLabel; ?></span>
                                <span class="ann-date-label"><?php echo $dateFormatted; ?></span>
                            </div>
                            <button type="button" class="btn-close-modal" data-bs-dismiss="modal" aria-label="Tutup">
                                <i class="fa-solid fa-xmark"></i>
                            </button>
                        </div>
                        <h5 class="ann-headline"><?php echo $item_modal['judul']; ?></h5>
                    </div>
                    <div class="modal-body">
                        <?php if ($hasGambar): ?>
                            <div class="ann-hero-media">
                                <img src="../uploads/pengumuman/<?php echo htmlspecialchars($gambarFile, ENT_QUOTES, 'UTF-8'); ?>"
                                     alt="<?php echo htmlspecialchars(strip_tags($item_modal['judul'] ?? 'Pengumuman'), ENT_QUOTES, 'UTF-8'); ?>"
                                     loading="lazy">
                            </div>
                        <?php endif; ?>

                        <div class="ann-rich-content">
                            <?php echo formatAnnouncementRichBody($item_modal['isi'] ?? ''); ?>
                        </div>

                        <?php if ($mediaUrl !== ''):
                            $youtube_embed_url = '';
                            if (preg_match('/(?:https?:\/\/)?(?:www\.)?(?:youtube\.com\/(?:[^\/\n\s]+\/\S+\/|(?:v|e(?:mbed)?)\/|\S*?[?&]v=)|youtu\.be\/)([a-zA-Z0-9_-]{11})/', $mediaUrl, $matches)) {
                                $youtube_embed_url = 'https://www.youtube.com/embed/' . $matches[1];
                            }
                        ?>
                            <div class="mt-3 pt-3 border-top">
                                <?php if ($youtube_embed_url !== ''): ?>
                                    <div class="ratio ratio-16x9 rounded-4 overflow-hidden shadow-sm">
                                        <iframe src="<?php echo htmlspecialchars($youtube_embed_url, ENT_QUOTES, 'UTF-8'); ?>" title="Video Pengumuman" frameborder="0" allowfullscreen></iframe>
                                    </div>
                                <?php else: ?>
                                    <?php echo renderAnnouncementLinkCard($mediaUrl); ?>
                                <?php endif; ?>
                            </div>
                        <?php endif; ?>
                    </div>
                    <div class="modal-footer">
                        <button type="button" class="btn-dismiss-announcement" data-bs-dismiss="modal">Selesai</button>
                    </div>
                </div>
            </div>
        </div>
        <?php
    }
}
