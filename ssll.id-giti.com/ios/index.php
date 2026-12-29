<?php
header('Content-Type: text/html; charset=UTF-8');
header('Cache-Control: no-store, no-cache, must-revalidate, max-age=0');
header('Pragma: no-cache');
header('Expires: 0');

$html = file_get_contents(__DIR__ . '/index.html');
$cssVer = @filemtime(__DIR__ . '/app.css') ?: '20261229d';
$jsVer = @filemtime(__DIR__ . '/app.js') ?: '20261229d';

$html = preg_replace('/\/ios\/app\.css(?:\?[^"\']*)?/', '/ios/app.css?v=' . $cssVer, $html);
$html = preg_replace('/\/ios\/app\.js(?:\?[^"\']*)?/', '/ios/app.js?v=' . $jsVer, $html);

echo $html;
