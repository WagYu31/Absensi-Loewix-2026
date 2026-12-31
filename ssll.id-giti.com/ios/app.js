/* Absensi Loewix — Mobile Web App Client (iOS & Android, /ios/) */

const STORAGE = {
  TOKEN: 'loewix_ios_jwt',
  EMP: 'loewix_ios_emp',
  REMEMBER_USER: 'loewix_ios_remember_user',
  REMEMBER_FLAG: 'loewix_ios_remember_flag',
  THEME: 'loewix_ios_color_scheme',
  PWA_BANNER_DISMISSED: 'loewix_ios_pwa_banner_closed',
  CHIKA_DISMISSED_DATE: 'loewix_ios_chika_dismissed_ymd',
};

const API_BASE = `${window.location.origin}/api/v1`;

const nowJakarta = () => {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Asia/Jakarta',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
    hour12: false,
  }).formatToParts(new Date());
  const map = Object.fromEntries(parts.map((p) => [p.type, p.value]));
  return {
    year: Number(map.year),
    month: Number(map.month),
    day: Number(map.day),
    hour: Number(map.hour === '24' ? '0' : map.hour),
    minute: Number(map.minute),
    second: Number(map.second),
    ymd: `${map.year}-${map.month}-${map.day}`,
    hms: `${map.hour === '24' ? '00' : map.hour}:${map.minute}:${map.second}`,
  };
};

const MONTH_NAMES_ID = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

const esc = (v) =>
  String(v ?? '').replace(/[&<>"']/g, (ch) => ({
    '&': '&amp;',
    '<': '&lt;',
    '>': '&gt;',
    '"': '&quot;',
    "'": '&#39;',
  }[ch]));

const rupiah = (n) => {
  const val = Math.round(Number(n) || 0);
  return 'Rp ' + val.toLocaleString('id-ID');
};

const greetingNow = () => {
  const h = nowJakarta().hour;
  if (h < 11) return 'Selamat Pagi';
  if (h < 15) return 'Selamat Siang';
  if (h < 18) return 'Selamat Sore';
  return 'Selamat Malam';
};

const isStandalonePWA = () =>
  window.matchMedia('(display-mode: standalone)').matches || window.navigator.standalone === true;

const isAndroidDevice = () => /Android/i.test(navigator.userAgent || '');

function formatDistanceLabel(meters) {
  if (meters == null || Number.isNaN(meters)) return null;
  if (meters >= 1000) {
    const km = meters / 1000;
    return km >= 100 ? `${Math.round(km).toLocaleString('id-ID')} km` : `${km.toFixed(1).replace('.', ',')} km`;
  }
  return `${Math.round(meters)} m`;
}

function haversineMeters(lat1, lon1, lat2, lon2) {
  const R = 6371000;
  const toRad = (d) => (d * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLon / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(a));
}

function getSafeJSON(key, fallback = null) {
  try {
    const raw = localStorage.getItem(key);
    return raw ? JSON.parse(raw) : fallback;
  } catch {
    return fallback;
  }
}

function setSafeStorage(key, val) {
  try {
    if (val === null || val === undefined) localStorage.removeItem(key);
    else localStorage.setItem(key, typeof val === 'string' ? val : JSON.stringify(val));
  } catch {}
}

/* API client */
async function apiRequest(path, { method = 'GET', body = null, json = null, timeoutMs = 30000 } = {}) {
  const headers = {};
  if (state.token) headers.Authorization = `Bearer ${state.token}`;
  if (json !== null) {
    headers['Content-Type'] = 'application/json';
    body = JSON.stringify(json);
  }
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), timeoutMs);
  let res;
  try {
    res = await fetch(`${API_BASE}${path}`, { method, headers, body, signal: ctrl.signal });
  } catch (err) {
    clearTimeout(timer);
    if (err && err.name === 'AbortError') throw new Error('Koneksi ke server melebihi batas waktu.');
    throw new Error('Tidak dapat terhubung ke server. Periksa koneksi internet Anda.');
  }
  clearTimeout(timer);

  let payload = null;
  try {
    payload = await res.json();
  } catch {}

  if (res.status === 401) {
    const msg401 = (payload && payload.message) || 'Sesi login berakhir. Silakan masuk kembali.';
    state.loginNotice = msg401;
    logout(true);
    throw new Error(msg401);
  }
  if (!res.ok || (payload && payload.success === false)) {
    throw new Error((payload && payload.message) || `Terjadi kesalahan server (${res.status}).`);
  }
  return payload || { success: true, message: '', data: null };
}

/* Theme manager (per Modern Web Guidance dark-mode-toggle, default Light matching native apps) */
function getThemePreference() {
  try {
    const v = localStorage.getItem(STORAGE.THEME);
    return v === 'dark' || v === 'system' ? v : 'light';
  } catch {
    return 'light';
  }
}

function applyThemePreference(mode) {
  const meta = document.querySelector('meta[name="color-scheme"]');
  if (mode === 'dark') {
    setSafeStorage(STORAGE.THEME, 'dark');
    if (meta) meta.content = 'dark';
  } else if (mode === 'system') {
    setSafeStorage(STORAGE.THEME, 'system');
    if (meta) meta.content = 'light dark';
  } else {
    setSafeStorage(STORAGE.THEME, 'light');
    if (meta) meta.content = 'light';
  }
}

function isEffectiveDarkMode() {
  const pref = getThemePreference();
  if (pref === 'dark') return true;
  if (pref === 'light') return false;
  return Boolean(window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches);
}

function compactIndonesianDate(raw) {
  let res = String(raw || '-');
  const map = [
    ['Januari', 'Jan'], ['Februari', 'Feb'], ['Maret', 'Mar'],
    ['April', 'Apr'], ['Agustus', 'Agu'], ['September', 'Sep'],
    ['Oktober', 'Okt'], ['November', 'Nov'], ['Desember', 'Des'],
  ];
  for (const [full, short] of map) res = res.replaceAll(full, short);
  return res;
}

function shortTime(jam) {
  if (!jam) return '--:--';
  const parts = String(jam).trim().split(':');
  return parts.length >= 2 ? `${parts[0]}:${parts[1]}` : String(jam);
}

function shiftDisplayName(code) {
  const c = String(code || '').trim().toUpperCase();
  if (c === 'P') return 'Pagi';
  if (c === 'P8') return 'Pagi (08:00)';
  if (c === 'M') return 'Tengah';
  if (c === 'N' || c === 'S') return 'Siang';
  if (c === 'T') return 'Harco (HC)';
  if (c === 'TEST') return 'Testing';
  return c || 'Reguler';
}

function renderLoewixWordmark(small = false) {
  const cls = small ? ' wordmark-sm' : '';
  return `
    <img src="/ios/assets/loewix-wordmark-light.png" alt="Loewix" class="wordmark-light${cls}">
    <img src="/ios/assets/loewix-wordmark-dark.png" alt="Loewix" class="wordmark-dark${cls}">
  `;
}

window.addEventListener('storage', (e) => {
  if (e.key === STORAGE.THEME) applyThemePreference(getThemePreference());
});

/* Native <dialog> fallback for Safari closedby="any" (per Modern Web Guidance) */
function setupLightDismissFallback(dialog) {
  if (!dialog || 'closedBy' in HTMLDialogElement.prototype) return;
  const outside = (e) => {
    const r = dialog.getBoundingClientRect();
    return e.clientX < r.left || e.clientX > r.right || e.clientY < r.top || e.clientY > r.bottom;
  };
  let pressedOutside = false;
  dialog.addEventListener('pointerdown', (e) => { pressedOutside = outside(e); });
  dialog.addEventListener('pointerup', (e) => {
    if (pressedOutside && outside(e)) dialog.close();
  });
}

function openSheetDialog(title, htmlBuilder) {
  const dlg = document.getElementById('sheetDialog');
  document.getElementById('sheetDialogTitle').textContent = title;
  const body = document.getElementById('sheetDialogBody');
  body.innerHTML = '';
  htmlBuilder(body, () => dlg.close());
  if (!dlg.open) dlg.showModal();
}

function openConfirmDialog({ title, message, okText = 'Lanjutkan' }) {
  const dlg = document.getElementById('confirmDialog');
  document.getElementById('confirmDialogTitle').textContent = title;
  document.getElementById('confirmDialogMsg').textContent = message;
  document.getElementById('confirmDialogOk').textContent = okText;
  dlg.returnValue = '';
  return new Promise((resolve) => {
    const onClose = () => {
      dlg.removeEventListener('close', onClose);
      const val = dlg.returnValue;
      dlg.returnValue = '';
      resolve(val === 'ok');
    };
    dlg.addEventListener('close', onClose);
    dlg.showModal();
  });
}

/* Global App State */
const initialNow = nowJakarta();
const state = {
  token: (() => { try { return localStorage.getItem(STORAGE.TOKEN) || ''; } catch { return ''; } })(),
  employee: getSafeJSON(STORAGE.EMP, null),
  tab: 'dashboard',
  subpage: null, // 'payslip' | 'leaves' | 'cashbon' | 'calendar' | 'performance' | 'announcements'
  showSalary: false,
  showSalaryDetails: false,
  showPassword: false,
  dashboard: null,
  dashboardLoading: false,
  dashboardError: null,
  attendance: null,
  attendanceLoading: false,
  attendanceNotice: null,
  geo: {
    lat: null,
    lon: null,
    accuracy: null,
    address: 'Mencari lokasi GPS...',
    lastGeocodeLat: null,
    lastGeocodeLon: null,
    error: null,
    watchId: null,
  },
  map: {
    instance: null,
    officeMarker: null,
    officeCircle: null,
    userMarker: null,
    followUser: true,
  },
  history: {
    month: initialNow.month,
    year: initialNow.year,
    segment: 'presensi', // 'presensi' | 'denda'
    showRules: false,
    data: null,
    loading: false,
    error: null,
  },
  copiedField: null,
  payslip: {
    month: initialNow.month,
    year: initialNow.year,
    data: null,
    loading: false,
    error: null,
  },
  leaves: {
    year: initialNow.year,
    data: null,
    loading: false,
    error: null,
    notice: null,
  },
  cashbon: {
    data: null,
    loading: false,
    error: null,
    notice: null,
  },
  calendar: {
    month: initialNow.month,
    year: initialNow.year,
    data: null,
    loading: false,
    error: null,
  },
  performance: {
    type: 'monthly',
    month: initialNow.month,
    year: initialNow.year,
    rankTab: 'top',
    data: null,
    loading: false,
    error: null,
  },
  announcements: {
    items: null,
    loading: false,
    error: null,
  },
  faceStatus: null,
  loginNotice: null,
  profileNotice: null,
  clockTimer: null,
};

function logout(silent = false) {
  stopGeolocation();
  destroyMap();
  state.token = '';
  state.employee = null;
  state.dashboard = null;
  state.attendance = null;
  state.subpage = null;
  state.tab = 'dashboard';
  setSafeStorage(STORAGE.TOKEN, null);
  setSafeStorage(STORAGE.EMP, null);
  if (!silent) state.dashboardError = null;
  render();
}

/* Icons (crisp inline SVGs matching SF Symbols 1:1 with SwiftUI Simulator) */
const ICONS = {
  home: `<svg viewBox="0 0 24 24" fill="currentColor"><path d="M11.47 3.84a.75.75 0 0 1 1.06 0l8.69 8.69a.75.75 0 1 0 1.06-1.06l-8.689-8.69a2.25 2.25 0 0 0-3.182 0l-8.69 8.69a.75.75 0 0 0 1.061 1.06l8.69-8.69Z"/><path d="m12 5.432 8.159 8.159c.03.03.06.058.091.086v6.198c0 1.035-.84 1.875-1.875 1.875H15a.75.75 0 0 1-.75-.75v-4.5a.75.75 0 0 0-.75-.75h-3a.75.75 0 0 0-.75.75V21a.75.75 0 0 1-.75.75H5.625a1.875 1.875 0 0 1-1.875-1.875v-6.198a2.29 2.29 0 0 0 .091-.086L12 5.43Z"/></svg>`,
  camera: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"><path d="M4 7.5V5.5A2 2 0 0 1 6 3.5h2.2M15.8 3.5H18a2 2 0 0 1 2 2v2M20 16.5v2a2 2 0 0 1-2 2h-2.2M8.2 20.5H6a2 2 0 0 1-2-2v-2"/><rect x="7" y="8" width="10" height="8" rx="2"/><circle cx="12" cy="12" r="2.1"/></svg>`,
  grid: `<svg viewBox="0 0 24 24" fill="currentColor"><rect x="3.5" y="3.5" width="7.5" height="7.5" rx="2"/><rect x="13" y="3.5" width="7.5" height="7.5" rx="2"/><rect x="3.5" y="13" width="7.5" height="7.5" rx="2"/><rect x="13" y="13" width="7.5" height="7.5" rx="2"/></svg>`,
  history: `<svg viewBox="0 0 24 24" fill="none"><rect x="3" y="4.5" width="15.5" height="15" rx="3" stroke="currentColor" stroke-width="2"/><path d="M7.5 2.5v3.5M14 2.5v3.5M3 9h15.5" stroke="currentColor" stroke-width="2" stroke-linecap="round"/><circle cx="7.2" cy="12.5" r="1" fill="currentColor"/><circle cx="10.8" cy="12.5" r="1" fill="currentColor"/><circle cx="7.2" cy="15.8" r="1" fill="currentColor"/><circle cx="17.5" cy="17.2" r="4.5" fill="currentColor"/><path d="M17.5 15v2.3l1.5 1" stroke="var(--surface)" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/></svg>`,
  profile: `<svg viewBox="0 0 24 24" fill="currentColor"><path fill-rule="evenodd" d="M18.685 19.097A9.723 9.723 0 0 0 21.75 12c0-5.385-4.365-9.75-9.75-9.75S2.25 6.615 2.25 12a9.723 9.723 0 0 0 3.065 7.097A9.716 9.716 0 0 0 12 21.75a9.716 9.716 0 0 0 6.685-2.653Zm-12.54-1.285A7.486 7.486 0 0 1 12 15a7.486 7.486 0 0 1 5.855 2.812A8.224 8.224 0 0 1 12 20.25a8.224 8.224 0 0 1-5.855-2.438ZM15.75 9a3.75 3.75 0 1 1-7.5 0 3.75 3.75 0 0 1 7.5 0Z" clip-rule="evenodd"/></svg>`,
  bell: `<svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor"><path d="M5.85 3.5a.75.75 0 0 0-1.117-1 9.719 9.719 0 0 0-2.348 4.876.75.75 0 0 0 1.479.248A8.219 8.219 0 0 1 5.85 3.5ZM19.267 2.5a.75.75 0 1 0-1.118 1 8.22 8.22 0 0 1 1.987 4.124.75.75 0 0 0 1.48-.248A9.72 9.72 0 0 0 19.266 2.5Z"/><path fill-rule="evenodd" d="M12 2.25A6.75 6.75 0 0 0 5.25 9v.75a8.217 8.217 0 0 1-2.119 5.52.75.75 0 0 0 .298 1.206c1.544.57 3.16.99 4.831 1.243a3.75 3.75 0 1 0 7.48 0 24.583 24.583 0 0 0 4.83-1.244.75.75 0 0 0 .298-1.205 8.217 8.217 0 0 1-2.118-5.52V9A6.75 6.75 0 0 0 12 2.25ZM9.75 18c0-.034 0-.067.002-.1a25.05 25.05 0 0 0 4.496 0l.002.1a2.25 2.25 0 1 1-4.5 0Z" clip-rule="evenodd"/></svg>`,
  moon: `<svg width="15" height="15" viewBox="0 0 24 24" fill="currentColor"><path fill-rule="evenodd" d="M9.528 1.718a.75.75 0 0 1 .162.819A8.97 8.97 0 0 0 9 6a9 9 0 0 0 9 9 8.97 8.97 0 0 0 3.463-.69.75.75 0 0 1 .981.98 10.503 10.503 0 0 1-9.694 6.46c-5.799 0-10.5-4.7-10.5-10.5 0-4.368 2.667-8.112 6.46-9.694a.75.75 0 0 1 .818.162Z" clip-rule="evenodd"/></svg>`,
  sun: `<svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor"><path d="M12 2.25a.75.75 0 0 1 .75.75v2.25a.75.75 0 0 1-1.5 0V3a.75.75 0 0 1 .75-.75ZM7.5 12a4.5 4.5 0 1 1 9 0 4.5 4.5 0 0 1-9 0ZM18.894 6.166a.75.75 0 0 0-1.06-1.06l-1.591 1.59a.75.75 0 1 0 1.06 1.061l1.591-1.59ZM21.75 12a.75.75 0 0 1-.75.75h-2.25a.75.75 0 0 1 0-1.5H21a.75.75 0 0 1 .75.75ZM17.834 18.894a.75.75 0 0 0 1.06-1.06l-1.59-1.591a.75.75 0 1 0-1.061 1.06l1.59 1.591ZM12 18a.75.75 0 0 1 .75.75V21a.75.75 0 0 1-1.5 0v-2.25A.75.75 0 0 1 12 18ZM7.758 17.303a.75.75 0 0 0-1.061-1.06l-1.591 1.59a.75.75 0 0 0 1.06 1.061l1.591-1.59ZM6 12a.75.75 0 0 1-.75.75H3a.75.75 0 0 1 0-1.5h2.25A.75.75 0 0 1 6 12ZM6.697 7.757a.75.75 0 0 0 1.06-1.06l-1.59-1.591a.75.75 0 0 0-1.061 1.06l1.59 1.591Z"/></svg>`,
  eye: `<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7-10-7-10-7Z"/><circle cx="12" cy="12" r="3"/></svg>`,
  eyeOff: `<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M9.88 9.88a3 3 0 1 0 4.24 4.24"/><path d="M10.73 5.08A10.43 10.43 0 0 1 12 5c6.4 0 10 7 10 7a13.16 13.16 0 0 1-1.67 2.68"/><path d="M6.61 6.61A13.526 13.526 0 0 0 2 12s3.6 7 10 7a9.74 9.74 0 0 0 5.39-1.61"/><line x1="2" x2="22" y1="2" y2="22"/></svg>`,
  user: `<svg class="field-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><circle cx="12" cy="8" r="4"/><path d="M4 20c1.5-4 4.5-6 8-6s6.5 2 8 6"/></svg>`,
  lock: `<svg class="field-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect x="4" y="11" width="16" height="10" rx="2"/><path d="M8 11V7a4 4 0 0 1 8 0v4"/></svg>`,
  docFill: `<svg viewBox="0 0 24 24" fill="currentColor"><path fill-rule="evenodd" d="M5.625 1.5c-1.036 0-1.875.84-1.875 1.875v17.25c0 1.035.84 1.875 1.875 1.875h12.75c1.035 0 1.875-.84 1.875-1.875V8.625L14.25 1.5H5.625ZM13.5 3.375V7.5c0 .621.504 1.125 1.125 1.125h4.125L13.5 3.375ZM8.25 12a.75.75 0 0 1 .75-.75h6a.75.75 0 0 1 0 1.5H9a.75.75 0 0 1-.75-.75Zm0 3.75a.75.75 0 0 1 .75-.75h3.75a.75.75 0 0 1 0 1.5H9a.75.75 0 0 1-.75-.75Z" clip-rule="evenodd"/></svg>`,
  calPlus: `<svg viewBox="0 0 24 24" fill="none"><rect x="3" y="4.5" width="15.5" height="15" rx="3" stroke="currentColor" stroke-width="2"/><path d="M7.5 2.5v3.5M14 2.5v3.5M3 9h15.5" stroke="currentColor" stroke-width="2" stroke-linecap="round"/><circle cx="7.3" cy="12.6" r="1" fill="currentColor"/><circle cx="10.8" cy="12.6" r="1" fill="currentColor"/><circle cx="7.3" cy="15.8" r="1" fill="currentColor"/><circle cx="17.5" cy="17.2" r="4.5" fill="currentColor"/><path d="M17.5 15.2v4M15.5 17.2h4" stroke="#F57C00" stroke-width="1.8" stroke-linecap="round"/></svg>`,
  calPlusRow: `<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="4" width="18" height="17" rx="3"/><path d="M8 2v4M16 2v4M3 9h18M12 13v5M9.5 15.5h5"/></svg>`,
  banknoteFill: `<svg viewBox="0 0 24 24" fill="none"><rect x="2.5" y="5.5" width="19" height="13" rx="2.6" stroke="currentColor" stroke-width="2"/><rect x="5" y="8" width="14" height="8" rx="1.5" stroke="currentColor" stroke-width="1.4" opacity="0.85"/><circle cx="12" cy="12" r="2.2" fill="currentColor"/></svg>`,
  chartBar: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><path d="M4 19.5h16M7.5 16V11M12 16V6.5M16.5 16V9.5"/></svg>`,
  calGrid: `<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><rect x="3" y="4" width="18" height="17" rx="3"/><path d="M8 2v4M16 2v4M3 9h18"/></svg>`,
  megaphone: `<svg width="20" height="20" viewBox="0 0 24 24" fill="currentColor"><path d="M16.881 4.345A23.112 23.112 0 0 1 8.25 6H7.5a5.25 5.25 0 0 0-.88 10.427 21.593 21.593 0 0 0 1.378 3.94c.464 1.004 1.674 1.32 2.582.796l.657-.379c.88-.508 1.165-1.593.772-2.468a17.116 17.116 0 0 1-.628-1.607c1.918.258 3.76.75 5.5 1.446A21.727 21.727 0 0 0 18 11.25c0-2.414-.393-4.735-1.119-6.905ZM19.5 8.25a.75.75 0 0 1 .75.75v4.5a.75.75 0 0 1-1.5 0V9a.75.75 0 0 1 .75-.75Z"/></svg>`,
  inCircle: `<svg width="15" height="15" viewBox="0 0 24 24" fill="currentColor"><path fill-rule="evenodd" d="M12 2.25c-5.385 0-9.75 4.365-9.75 9.75s4.365 9.75 9.75 9.75 9.75-4.365 9.75-9.75S17.385 2.25 12 2.25Zm3.53 6.22a.75.75 0 0 1 0 1.06L11.06 14h2.69a.75.75 0 0 1 0 1.5h-4.5a.75.75 0 0 1-.75-.75v-4.5a.75.75 0 0 1 1.5 0v2.69l4.47-4.47a.75.75 0 0 1 1.06 0Z" clip-rule="evenodd"/></svg>`,
  outCircle: `<svg width="15" height="15" viewBox="0 0 24 24" fill="currentColor"><path fill-rule="evenodd" d="M12 2.25c-5.385 0-9.75 4.365-9.75 9.75s4.365 9.75 9.75 9.75 9.75-4.365 9.75-9.75S17.385 2.25 12 2.25ZM9.75 8.5a.75.75 0 0 0 0 1.5h2.69l-4.47 4.47a.75.75 0 1 0 1.06 1.06l4.47-4.47v2.69a.75.75 0 0 0 1.5 0v-4.5a.75.75 0 0 0-.75-.75h-4.5Z" clip-rule="evenodd"/></svg>`,
  clockSm: `<svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round"><circle cx="12" cy="12" r="9"/><path d="M12 7.5V12l3 1.8"/></svg>`,
  viewfinderSm: `<svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 7.5V5.5A2 2 0 0 1 6 3.5h2M16 3.5h2a2 2 0 0 1 2 2v2M20 16.5v2a2 2 0 0 1-2 2h-2M8 20.5H6a2 2 0 0 1-2-2v-2"/><circle cx="12" cy="12" r="2.6"/></svg>`,
  arrowRightSm: `<svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"><path d="M5 12h14M13 6l6 6-6 6"/></svg>`,
  chevRightSm: `<svg width="10" height="10" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round"><path d="m9 6 6 6-6 6"/></svg>`,
  chevDownSm: `<svg width="10" height="10" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round"><path d="m6 9 6 6 6-6"/></svg>`,
  chevUpSm: `<svg width="10" height="10" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round"><path d="m18 15-6-6-6 6"/></svg>`,
  arrowUpRightSm: `<svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"><path d="M7 17 17 7M9 7h8v8"/></svg>`,
  locTarget: `<svg width="15" height="15" viewBox="0 0 24 24" fill="currentColor"><path d="M21.426 2.574a.937.937 0 0 0-1.018-.202L2.97 9.654a.938.938 0 0 0 .062 1.758l7.326 2.238 2.238 7.326a.938.938 0 0 0 1.758.062l7.282-17.438a.937.937 0 0 0-.21-1.026Z"/></svg>`,
  buildingSm: `<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"><rect x="4" y="3" width="16" height="18" rx="2"/><path d="M9 7h2M13 7h2M9 11h2M13 11h2M10 21v-4h4v4"/></svg>`,
  refreshSm: `<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.3" stroke-linecap="round" stroke-linejoin="round"><path d="M21 12a9 9 0 1 1-2.64-6.36"/><path d="M21 3v6h-6"/></svg>`,
  pinEllipse: `<svg width="13" height="13" viewBox="0 0 24 24" fill="currentColor"><path fill-rule="evenodd" d="m11.54 22.351.07.04.028.016a.76.76 0 0 0 .723 0l.028-.015.071-.041a16.975 16.975 0 0 0 1.144-.742 19.58 19.58 0 0 0 2.683-2.282c1.944-1.99 3.963-4.98 3.963-8.827a8.25 8.25 0 0 0-16.5 0c0 3.846 2.02 6.837 3.963 8.827a19.58 19.58 0 0 0 2.682 2.282 16.975 16.975 0 0 0 1.145.742ZM12 13.5a3 3 0 1 0 0-6 3 3 0 0 0 0 6Z" clip-rule="evenodd"/></svg>`,
  circleDashed: `<svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-dasharray="3.5 3.5" stroke-linecap="round"><circle cx="12" cy="12" r="9"/></svg>`,
  faceId: `<svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M7 3H5a2 2 0 0 0-2 2v2M17 3h2a2 2 0 0 1 2 2v2M7 21H5a2 2 0 0 1-2-2v-2M17 21h2a2 2 0 0 0 2-2v-2"/><path d="M9 9v1.5M15 9v1.5M12 9v4h-1.2M9.2 15.8a4 4 0 0 0 5.6 0"/></svg>`,
  shieldCheck: `<svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor"><path fill-rule="evenodd" d="M12.516 2.17a.75.75 0 0 0-1.032 0 11.209 11.209 0 0 1-7.877 3.08.75.75 0 0 0-.722.515A12.74 12.74 0 0 0 2.25 9.75c0 5.942 4.064 10.933 9.563 12.348a.749.749 0 0 0 .374 0c5.499-1.415 9.563-6.406 9.563-12.348 0-1.39-.223-2.73-.635-3.985a.75.75 0 0 0-.722-.516l-.143.001c-2.996 0-5.717-1.17-7.734-3.08Zm3.094 8.016a.75.75 0 1 0-1.22-.872l-3.236 4.53L9.53 12.22a.75.75 0 0 0-1.06 1.06l2.25 2.25a.75.75 0 0 0 1.14-.094l3.75-5.25Z" clip-rule="evenodd"/></svg>`,
  warnTriangle: `<svg width="14" height="14" viewBox="0 0 24 24" fill="currentColor"><path fill-rule="evenodd" d="M9.401 3.003c1.155-2 4.043-2 5.197 0l7.355 12.748c1.154 2-.29 4.5-2.599 4.5H4.645c-2.309 0-3.752-2.5-2.598-4.5L9.4 3.003ZM12 8.25a.75.75 0 0 1 .75.75v3.75a.75.75 0 0 1-1.5 0V9a.75.75 0 0 1 .75-.75Zm0 8.25a.75.75 0 1 0 0-1.5.75.75 0 0 0 0 1.5Z" clip-rule="evenodd"/></svg>`,
  circleHalf: `<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><circle cx="12" cy="12" r="8.5"/><path d="M12 3.5a8.5 8.5 0 0 1 0 17V3.5Z" fill="currentColor"/></svg>`,
  wifiSlash: `<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round"><path d="m2 2 20 20M8.5 16.5a5 5 0 0 1 7 0M5 13a10 10 0 0 1 5.2-2.7M14.5 10.5A10 10 0 0 1 19 13M12 20h.01"/></svg>`,
  alarmFill: `<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round"><circle cx="12" cy="13" r="8"/><path d="M12 9v4l2.5 1.5M5 3 2 6M22 6l-3-3"/></svg>`,
  exitDoor: `<svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"><path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4"/><polyline points="16 17 21 12 16 7"/><line x1="21" y1="12" x2="9" y2="12"/></svg>`,
  personCropSq: `<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><rect x="3.5" y="3.5" width="17" height="17" rx="3.5"/><circle cx="12" cy="10" r="3"/><path d="M6.8 18.8c1.2-2.4 3-3.6 5.2-3.6s4 1.2 5.2 3.6"/></svg>`,
  emvChip: `<svg class="emv-chip-svg" viewBox="0 0 42 30" fill="none"><defs><linearGradient id="emvG" x1="0" y1="0" x2="42" y2="30" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#FFFFFF"/><stop offset="0.38" stop-color="#D8E2EE"/><stop offset="0.7" stop-color="#F3F7FB"/><stop offset="1" stop-color="#BDC9D8"/></linearGradient></defs><rect x="0.5" y="0.5" width="41" height="29" rx="6" fill="url(#emvG)" stroke="rgba(255,255,255,0.85)"/><path d="M0.5 10.2H14.3M0.5 19.8H14.3M27.7 10.2H41.5M27.7 19.8H41.5M21 0.5V6.6M21 23.4V29.5" stroke="rgba(100,116,139,0.52)" stroke-width="0.9"/><rect x="14" y="6.6" width="14" height="16.8" rx="3.5" stroke="rgba(100,116,139,0.52)" stroke-width="0.9"/></svg>`,
  nfcWaves: `<svg class="nfc-waves-svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><path d="M6.5 8.8a6.5 6.5 0 0 1 0 6.4"/><path d="M10.5 6.2a10.5 10.5 0 0 1 0 11.6"/><path d="M14.5 3.6a14.5 14.5 0 0 1 0 16.8"/></svg>`,
  opticalRings: `<svg class="optical-rings-svg" viewBox="0 0 180 180" fill="none" stroke="#FFFFFF"><circle cx="115" cy="65" r="34" stroke-width="1"/><circle cx="115" cy="65" r="56" stroke-width="1.3"/><circle cx="115" cy="65" r="80" stroke-width="1"/><path d="M105 65h20M115 55v20" stroke-width="1"/></svg>`,
  sealCheck: `<svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor"><path fill-rule="evenodd" d="M8.603 3.799A4.49 4.49 0 0 1 12 2.25c1.357 0 2.573.6 3.397 1.549a4.49 4.49 0 0 1 3.498 1.307 4.491 4.491 0 0 1 1.307 3.497A4.49 4.49 0 0 1 21.75 12a4.49 4.49 0 0 1-1.549 3.397 4.491 4.491 0 0 1-1.307 3.497 4.491 4.491 0 0 1-3.497 1.307A4.49 4.49 0 0 1 12 21.75a4.49 4.49 0 0 1-3.397-1.549 4.49 4.49 0 0 1-3.498-1.306 4.491 4.491 0 0 1-1.307-3.498A4.49 4.49 0 0 1 2.25 12c0-1.357.6-2.573 1.549-3.397a4.49 4.49 0 0 1 1.307-3.497 4.49 4.49 0 0 1 3.497-1.307Zm7.007 6.387a.75.75 0 1 0-1.22-.872l-3.236 4.53L9.53 12.22a.75.75 0 0 0-1.06 1.06l2.25 2.25a.75.75 0 0 0 1.14-.094l3.75-5.25Z" clip-rule="evenodd"/></svg>`,
  sparkles: `<svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor"><path fill-rule="evenodd" d="M9 4.5a.75.75 0 0 1 .721.544l.813 2.846a3.75 3.75 0 0 0 2.576 2.576l2.846.813a.75.75 0 0 1 0 1.442l-2.846.813a3.75 3.75 0 0 0-2.576 2.576l-.813 2.846a.75.75 0 0 1-1.442 0l-.813-2.846a3.75 3.75 0 0 0-2.576-2.576l-2.846-.813a.75.75 0 0 1 0-1.442l2.846-.813A3.75 3.75 0 0 0 7.466 7.89l.813-2.846A.75.75 0 0 1 9 4.5ZM18 1.5a.75.75 0 0 1 .728.568l.258 1.036c.236.94.97 1.674 1.91 1.91l1.036.258a.75.75 0 0 1 0 1.456l-1.036.258c-.94.236-1.674.97-1.91 1.91l-.258 1.036a.75.75 0 0 1-1.456 0l-.258-1.036a2.625 2.625 0 0 0-1.91-1.91l-1.036-.258a.75.75 0 0 1 0-1.456l1.036-.258a2.625 2.625 0 0 0 1.91-1.91l.258-1.036A.75.75 0 0 1 18 1.5Z" clip-rule="evenodd"/></svg>`,
  sparkle4: `<svg width="15" height="15" viewBox="0 0 24 24" fill="currentColor"><path d="M12 1.8c.35 0 .66.24.75.58l1.25 4.62a5.5 5.5 0 0 0 3.8 3.8l4.62 1.25a.78.78 0 0 1 0 1.5l-4.62 1.25a5.5 5.5 0 0 0-3.8 3.8l-1.25 4.62a.78.78 0 0 1-1.5 0L9.99 18.6a5.5 5.5 0 0 0-3.8-3.8L1.58 13.55a.78.78 0 0 1 0-1.5L6.2 10.8a5.5 5.5 0 0 0 3.8-3.8l1.25-4.62c.09-.34.4-.58.75-.58Z"/></svg>`,
  wifiExclamation: `<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><path d="M2.5 8.8a15 15 0 0 1 19 0"/><path d="M6 12.6a10 10 0 0 1 8.2-2.7"/><path d="M9.5 16.2a5 5 0 0 1 4.5-.5"/><circle cx="12" cy="19.5" r="1" fill="currentColor" stroke="none"/><path d="M18.5 11.5v4.5"/><circle cx="18.5" cy="19" r="1" fill="currentColor" stroke="none"/></svg>`,
  xmarkBold: `<svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.8" stroke-linecap="round"><path d="M6 6l12 12M18 6 6 18"/></svg>`,
  alarmSolid: `<svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><circle cx="12" cy="13" r="7.8"/><path d="M12 9.2V13l2.4 1.5M5.2 3.2 2.3 6.1M21.7 6.1l-2.9-2.9"/></svg>`,
};

/* ============================================================================
 * 120Hz Live2D Articulated Chika Mascot Overlay & MinimalSplashView
 * 1:1 Mathematical Port of ios-app/AbsensiLoewix/Components/ChikaMascotOverlay.swift
 * ============================================================================ */
const CHIKA_RIG_SPECS = {
  checkoutReminder: {
    modeClass: 'mode-reminder',
    roleTag: 'PENGINGAT PRESENSI',
    headline: 'Hayo, Jangan Kabur Dulu Bestie!',
    message: 'Udah waktunya pulang nih, tapi kamu belum Absen Pulang lho. Yuk absen dulu sebelum cabut biar kehadiran hari ini lengkap dan dompet tetap aman~',
    primaryTitle: 'Absen Pulang Sekarang',
    primaryIconKey: 'viewfinderSm',
    secondaryTitle: 'Ingatkan Nanti',
    badgeIconKey: 'alarmSolid',
    nativeWidth: 270,
    nativeHeight: 600,
    frontHipBias: 2.0,
    backHipBias: -3.0,
    assets: {
      backThigh: '/ios/assets/rig/ChikaRBackThigh.png',
      backCalf: '/ios/assets/rig/ChikaRBackCalf.png',
      frontThigh: '/ios/assets/rig/ChikaRFrontThigh.png',
      frontCalf: '/ios/assets/rig/ChikaRFrontCalf.png',
      leftArm: '/ios/assets/rig/ChikaRLeftArm.png',
      torso: '/ios/assets/rig/ChikaRTorso.png',
      head: '/ios/assets/rig/ChikaRHead.png',
      headBlink: '/ios/assets/rig/ChikaRHeadBlink.png',
      hijabDrape: '/ios/assets/rig/ChikaRHijabDrape.png',
      sunglasses: '/ios/assets/rig/ChikaRSunglasses.png',
      bag: '/ios/assets/rig/ChikaRBag.png',
    },
    pivots: {
      pelvis: [122, 344],
      waist: [126, 326],
      head: [136, 152],
      hijab: [138, 158],
      sunglasses: [136, 30],
      leftArm: [74, 206],
      bag: [200, 248],
      frontHip: [136, 344],
      backHip: [104, 346],
      frontKnee: [128, 444],
      backKnee: [144, 448],
    },
  },
  offline: {
    modeClass: 'mode-offline',
    roleTag: 'PERINGATAN JARINGAN',
    headline: 'Eits, Sinyalnya Lagi Ngambek Nih!',
    message: 'Internet kamu lagi putus atau kurang stabil nih. Cek Wi-Fi atau paket data dulu ya biar presensi kamu aman dan nggak gagal kebaca.',
    primaryTitle: 'Coba Hubungkan Lagi',
    primaryIconKey: 'wifiExclamation',
    secondaryTitle: 'Tutup',
    badgeIconKey: 'wifiSlash',
    nativeWidth: 273,
    nativeHeight: 600,
    frontHipBias: 0.0,
    backHipBias: 0.0,
    assets: {
      backThigh: '/ios/assets/rig/ChikaOBackThigh.png',
      backCalf: '/ios/assets/rig/ChikaOBackCalf.png',
      frontThigh: '/ios/assets/rig/ChikaOFrontThigh.png',
      frontCalf: '/ios/assets/rig/ChikaOFrontCalf.png',
      leftArm: '/ios/assets/rig/ChikaOLeftArm.png',
      torso: '/ios/assets/rig/ChikaOTorso.png',
      head: '/ios/assets/rig/ChikaOHead.png',
      headBlink: '/ios/assets/rig/ChikaOHeadBlink.png',
      hijabDrape: '/ios/assets/rig/ChikaOHijabDrape.png',
      sunglasses: '/ios/assets/rig/ChikaOSunglasses.png',
      bag: '/ios/assets/rig/ChikaOBag.png',
    },
    pivots: {
      pelvis: [112, 352],
      waist: [114, 334],
      head: [126, 154],
      hijab: [128, 162],
      sunglasses: [126, 30],
      leftArm: [58, 202],
      bag: [208, 268],
      frontHip: [84, 354],
      backHip: [138, 356],
      frontKnee: [92, 460],
      backKnee: [172, 464],
    },
  },
};

const chikaPreloadCache = new Map();

function preloadChikaRig(mode) {
  const spec = CHIKA_RIG_SPECS[mode] || CHIKA_RIG_SPECS.checkoutReminder;
  if (chikaPreloadCache.has(mode)) return chikaPreloadCache.get(mode);
  const urls = Object.values(spec.assets);
  const decodeAll = Promise.all(
    urls.map((src) => new Promise((resolve) => {
      const img = new Image();
      img.decoding = 'async';
      img.onload = () => {
        if (typeof img.decode === 'function') img.decode().catch(() => {}).finally(resolve);
        else resolve();
      };
      img.onerror = () => resolve();
      img.src = src;
    }))
  );
  const guarded = Promise.race([
    decodeAll,
    new Promise((resolve) => setTimeout(resolve, 1100)),
  ]);
  chikaPreloadCache.set(mode, guarded);
  return guarded;
}

const motionEaseInOut = (x) => {
  const t = Math.min(1, Math.max(0, x));
  return t * t * (3 - 2 * t);
};

const motionEaseInOutCubic = (x) => {
  const t = Math.min(1, Math.max(0, x));
  return t < 0.5 ? 4 * t * t * t : 1 - ((-2 * t + 2) ** 3) / 2;
};

const motionBlend = (a, b, t) => a + (b - a) * motionEaseInOut(t);

const WALK_KEYFRAMES = [
  { leadHip: 15.5, leadKnee: -3.0, leadLift: 0.0, trailHip: -15.5, trailKnee: -9.5, trailLift: 0.0, bob: 1.5, hipRot: 4.0, arm: -8.0 },
  { leadHip: 6.0, leadKnee: -12.0, leadLift: 0.0, trailHip: -10.0, trailKnee: -24.0, trailLift: -6.5, bob: 11.5, hipRot: 2.3, arm: -4.5 },
  { leadHip: -2.0, leadKnee: -2.5, leadLift: 0.0, trailHip: 3.0, trailKnee: -26.5, trailLift: -12.5, bob: -3.0, hipRot: 0.0, arm: 0.0 },
  { leadHip: -11.5, leadKnee: -4.5, leadLift: 0.0, trailHip: 13.0, trailKnee: -8.0, trailLift: -5.5, bob: -11.5, hipRot: -2.6, arm: 5.5 },
  { leadHip: -15.5, leadKnee: -9.5, leadLift: 0.0, trailHip: 15.5, trailKnee: -3.0, trailLift: 0.0, bob: 1.5, hipRot: -4.0, arm: 8.0 },
];

function evaluateChikaWalkCycle(strideCycle) {
  const wrapped = strideCycle - Math.floor(strideCycle);
  const isSecondStep = wrapped >= 0.5;
  const stepProgress = isSecondStep ? (wrapped - 0.5) * 2 : wrapped * 2;

  const seg = Math.min(3, Math.floor(stepProgress / 0.25));
  const localT = (stepProgress - seg * 0.25) / 0.25;
  const k0 = WALK_KEYFRAMES[seg];
  const k1 = WALK_KEYFRAMES[seg + 1];

  const leadHip = motionBlend(k0.leadHip, k1.leadHip, localT);
  const leadKnee = motionBlend(k0.leadKnee, k1.leadKnee, localT);
  const leadLift = motionBlend(k0.leadLift, k1.leadLift, localT);
  const trailHip = motionBlend(k0.trailHip, k1.trailHip, localT);
  const trailKnee = motionBlend(k0.trailKnee, k1.trailKnee, localT);
  const trailLift = motionBlend(k0.trailLift, k1.trailLift, localT);
  const bodyBobPx = motionBlend(k0.bob, k1.bob, localT);
  const hipRot = motionBlend(k0.hipRot, k1.hipRot, localT);
  const arm = motionBlend(k0.arm, k1.arm, localT);

  if (!isSecondStep) {
    return {
      frontHipDeg: leadHip,
      frontKneeDeg: leadKnee,
      frontLiftPx: leadLift,
      backHipDeg: trailHip,
      backKneeDeg: trailKnee,
      backLiftPx: trailLift,
      bodyBobPx,
      hipCounterDeg: hipRot,
      shoulderCounterDeg: -hipRot,
      armSwingDeg: arm,
    };
  }
  return {
    frontHipDeg: trailHip,
    frontKneeDeg: trailKnee,
    frontLiftPx: trailLift,
    backHipDeg: leadHip,
    backKneeDeg: leadKnee,
    backLiftPx: leadLift,
    bodyBobPx,
    hipCounterDeg: -hipRot,
    shoulderCounterDeg: hipRot,
    armSwingDeg: -arm,
  };
}

function createDampedSpring1D(stiffness, damping) {
  return {
    value: 0,
    velocity: 0,
    step(target, impulse, dt) {
      this.velocity += impulse;
      const steps = Math.max(1, Math.ceil(dt / (1 / 240)));
      const h = dt / steps;
      for (let i = 0; i < steps; i++) {
        const accel = stiffness * (target - this.value) - damping * this.velocity;
        this.velocity += accel * h;
        this.value += this.velocity * h;
      }
    },
  };
}

function createChikaSecondaryEngine(initialPosX) {
  const bagAngle = createDampedSpring1D(115, 8.2);
  const hijabAngle = createDampedSpring1D(155, 11.0);
  const hijabOffsetX = createDampedSpring1D(165, 12.0);
  const glassesOffsetY = createDampedSpring1D(235, 12.8);
  const glassesAngle = createDampedSpring1D(215, 12.5);

  let lastMs = null;
  let prevPosX = initialPosX;
  let prevVelX = 0;
  let prevBodyY = 0;
  let prevVelY = 0;
  let prevFacing = 1;
  let totalClock = 0;
  let blinkStartAt = null;
  let nextBlinkAt = 2.6 + Math.random() * 2.0;
  const blinkDuration = 0.15;
  const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));

  return {
    update(nowMs, posX, facingSign, bodyY, shoulderRotDeg, headRotDeg, walkBlend, breathPhase, allowBlink) {
      const dt = lastMs == null ? 0 : Math.min(1 / 24, Math.max(0, (nowMs - lastMs) / 1000));
      lastMs = nowMs;

      if (dt > 0.0001) {
        totalClock += dt;
        const velX = (posX - prevPosX) / dt;
        const accelX = clamp((velX - prevVelX) / dt, -2400, 2400);
        const velY = (bodyY - prevBodyY) / dt;
        const accelY = clamp((velY - prevVelY) / dt, -2400, 2400);

        const localDir = facingSign >= 0 ? -1 : 1;
        const localVel = velX * localDir;
        const localAccel = accelX * localDir;
        const facingDelta = facingSign - prevFacing;
        const pivotWhip = Math.abs(facingDelta) > 0.01 ? facingDelta * -140 : 0;

        prevPosX = posX;
        prevVelX = velX;
        prevBodyY = bodyY;
        prevVelY = velY;
        prevFacing = facingSign;

        const bagTarget = clamp(
          -localVel * 0.030 - localAccel * 0.012 + shoulderRotDeg * 1.45 + Math.sin(breathPhase - 0.55) * 1.2 * (1 - walkBlend),
          -18,
          18
        );
        bagAngle.step(bagTarget, pivotWhip * 0.85, dt);

        const hijabAngleTarget = clamp(
          -localVel * 0.014 - localAccel * 0.005 - headRotDeg * 0.42 + shoulderRotDeg * 0.6,
          -7.5,
          7.5
        );
        const hijabShiftTarget = clamp(localVel * 0.018 + localAccel * 0.004, -6.5, 6.5);
        hijabAngle.step(hijabAngleTarget, pivotWhip * 0.35, dt);
        hijabOffsetX.step(hijabShiftTarget, 0, dt);

        const glassesBobTarget = clamp(-velY * 0.045 - accelY * 0.0038, -6.5, 6.5);
        const glassesAngleTarget = clamp(-headRotDeg * 0.45 + localAccel * 0.004, -5.5, 5.5);
        glassesOffsetY.step(glassesBobTarget, 0, dt);
        glassesAngle.step(glassesAngleTarget, pivotWhip * 0.25, dt);

        if (allowBlink) {
          if (blinkStartAt == null && totalClock >= nextBlinkAt) blinkStartAt = totalClock;
          if (blinkStartAt != null && totalClock - blinkStartAt >= blinkDuration) {
            blinkStartAt = null;
            nextBlinkAt = totalClock + 3.0 + Math.random() * 2.0;
          }
        } else {
          blinkStartAt = null;
          if (nextBlinkAt < totalClock + 0.8) nextBlinkAt = totalClock + 1.4 + Math.random() * 1.8;
        }
      }

      let blinkAmount = 0;
      if (blinkStartAt != null) {
        const el = totalClock - blinkStartAt;
        if (el >= 0 && el < blinkDuration) {
          if (el < 0.055) blinkAmount = motionEaseInOut(el / 0.055);
          else if (el < 0.090) blinkAmount = 1;
          else blinkAmount = 1 - motionEaseInOut((el - 0.090) / 0.060);
        }
      }

      return {
        bagAngleDeg: clamp(bagAngle.value, -22, 22),
        hijabAngleDeg: clamp(hijabAngle.value, -9, 9),
        hijabShiftPx: clamp(hijabOffsetX.value, -8, 8),
        glassesBobPx: clamp(glassesOffsetY.value, -7.5, 7.5),
        glassesAngleDeg: clamp(glassesAngle.value, -7, 7),
        blinkAmount,
      };
    },
  };
}

let activeChikaController = null;

async function openChikaMascotOverlay(mode = 'checkoutReminder', {
  isPreview = false,
  onPrimary = null,
  onDismiss = null,
} = {}) {
  const root = document.getElementById('chikaOverlayRoot');
  if (!root) return;
  if (activeChikaController) activeChikaController.destroyImmediate();

  const spec = CHIKA_RIG_SPECS[mode] || CHIKA_RIG_SPECS.checkoutReminder;
  await preloadChikaRig(mode);

  const displayHeight = 274;
  const scale = displayHeight / spec.nativeHeight;
  const displayWidth = spec.nativeWidth * scale;
  const walkInDuration = 2.05;
  const turnDuration = 0.34;
  const walkOutDuration = 1.65;

  const anchorPct = ([px, py]) => `${((px / spec.nativeWidth) * 100).toFixed(3)}% ${((py / spec.nativeHeight) * 100).toFixed(3)}%`;

  root.innerHTML = `
    <div class="chika-overlay" id="chikaOverlayBackdrop" role="dialog" aria-modal="true" aria-labelledby="chikaBubbleTitle">
      <div class="chika-stack">
        <div class="chika-bubble-wrap" id="chikaBubbleWrap">
          <div class="chika-speech-card" id="chikaSpeechCard">
            <div class="chika-card-top">
              <span class="chika-role-pill ${spec.modeClass}">
                <span class="chika-role-dot"></span>
                <span>${esc(spec.roleTag)}</span>
              </span>
              <button type="button" class="chika-close-btn" id="chikaCloseBtn" aria-label="Tutup">
                ${ICONS.xmarkBold}
              </button>
            </div>
            <div>
              <h2 class="chika-headline" id="chikaBubbleTitle">${esc(spec.headline)}</h2>
              <p class="chika-message">${esc(spec.message)}</p>
            </div>
            <div class="chika-btn-row">
              <button type="button" class="chika-primary-btn ${spec.modeClass}" id="chikaPrimaryBtn">
                ${ICONS[spec.primaryIconKey]}
                <span>${esc(spec.primaryTitle)}</span>
              </button>
              <button type="button" class="chika-secondary-btn" id="chikaSecondaryBtn">
                ${esc(spec.secondaryTitle)}
              </button>
            </div>
          </div>
          <svg class="chika-speech-tail" viewBox="0 0 22 12" aria-hidden="true">
            <polygon points="0,0 22,0 11,12" fill="currentColor"/>
          </svg>
        </div>

        <div class="chika-stage">
          <div class="chika-floor-shadow" id="chikaShadow"></div>

          <div id="chikaTrailSparkles">
            <span class="chika-sparkle" id="chikaSp1" style="color:#FDE68A;">${ICONS.sparkle4}</span>
            <span class="chika-sparkle" id="chikaSp2" style="color:#FEF3C7;transform:scale(0.75);">${ICONS.sparkle4}</span>
            <span class="chika-sparkle" id="chikaSp3" style="color:#FBBF24;">${ICONS.sparkles}</span>
          </div>

          <div class="chika-mood-badge ${spec.modeClass}" id="chikaMoodBadge">
            ${ICONS[spec.badgeIconKey]}
          </div>
          <div class="chika-mood-sparkle" id="chikaMoodSparkle">
            ${ICONS.sparkle4}
          </div>

          <div class="chika-puppet" id="chikaPuppet" style="width:${displayWidth.toFixed(2)}px;height:${displayHeight}px;margin-left:${(-displayWidth / 2).toFixed(2)}px;">
            <div class="chika-rig-node" id="chikaLower" style="transform-origin:${anchorPct(spec.pivots.pelvis)};">
              <div class="chika-rig-node" id="chikaBackLeg" style="transform-origin:${anchorPct(spec.pivots.backHip)};">
                <img class="chika-rig-img" src="${spec.assets.backThigh}" alt="">
                <img class="chika-rig-img" id="chikaBackCalf" src="${spec.assets.backCalf}" alt="" style="transform-origin:${anchorPct(spec.pivots.backKnee)};">
              </div>
              <div class="chika-rig-node" id="chikaFrontLeg" style="transform-origin:${anchorPct(spec.pivots.frontHip)};">
                <img class="chika-rig-img" src="${spec.assets.frontThigh}" alt="">
                <img class="chika-rig-img" id="chikaFrontCalf" src="${spec.assets.frontCalf}" alt="" style="transform-origin:${anchorPct(spec.pivots.frontKnee)};">
              </div>
            </div>

            <div class="chika-rig-node" id="chikaUpper" style="transform-origin:${anchorPct(spec.pivots.waist)};">
              <img class="chika-rig-img" id="chikaLeftArm" src="${spec.assets.leftArm}" alt="" style="transform-origin:${anchorPct(spec.pivots.leftArm)};">
              <img class="chika-rig-img" id="chikaTorso" src="${spec.assets.torso}" alt="" style="transform-origin:${anchorPct(spec.pivots.waist)};">
              <div class="chika-rig-node" id="chikaHeadGroup" style="transform-origin:${anchorPct(spec.pivots.head)};">
                <img class="chika-rig-img" src="${spec.assets.head}" alt="">
                <img class="chika-rig-img" id="chikaHeadBlink" src="${spec.assets.headBlink}" alt="" style="opacity:0;">
                <img class="chika-rig-img" id="chikaHijab" src="${spec.assets.hijabDrape}" alt="" style="transform-origin:${anchorPct(spec.pivots.hijab)};">
                <img class="chika-rig-img" id="chikaGlasses" src="${spec.assets.sunglasses}" alt="" style="transform-origin:${anchorPct(spec.pivots.sunglasses)};">
              </div>
              <img class="chika-rig-img" id="chikaBag" src="${spec.assets.bag}" alt="" style="transform-origin:${anchorPct(spec.pivots.bag)};">
            </div>
          </div>
        </div>
      </div>
    </div>
  `;

  const elBackdrop = document.getElementById('chikaOverlayBackdrop');
  const elBubble = document.getElementById('chikaBubbleWrap');
  const elCard = document.getElementById('chikaSpeechCard');
  const elShadow = document.getElementById('chikaShadow');
  const elTrail = document.getElementById('chikaTrailSparkles');
  const elSp1 = document.getElementById('chikaSp1');
  const elSp2 = document.getElementById('chikaSp2');
  const elSp3 = document.getElementById('chikaSp3');
  const elMoodBadge = document.getElementById('chikaMoodBadge');
  const elMoodSparkle = document.getElementById('chikaMoodSparkle');
  const elPuppet = document.getElementById('chikaPuppet');
  const elLower = document.getElementById('chikaLower');
  const elBackLeg = document.getElementById('chikaBackLeg');
  const elBackCalf = document.getElementById('chikaBackCalf');
  const elFrontLeg = document.getElementById('chikaFrontLeg');
  const elFrontCalf = document.getElementById('chikaFrontCalf');
  const elUpper = document.getElementById('chikaUpper');
  const elLeftArm = document.getElementById('chikaLeftArm');
  const elTorso = document.getElementById('chikaTorso');
  const elHeadGroup = document.getElementById('chikaHeadGroup');
  const elHeadBlink = document.getElementById('chikaHeadBlink');
  const elHijab = document.getElementById('chikaHijab');
  const elGlasses = document.getElementById('chikaGlasses');
  const elBag = document.getElementById('chikaBag');

  let stage = 'walkingIn';
  let stageStartMs = performance.now();
  let rafId = 0;
  let destroyed = false;
  const timers = [];
  const screenWidth = () => Math.min(window.innerWidth || 390, 520);
  const engine = createChikaSecondaryEngine(screenWidth() * 0.72);

  const legLengthPt = (576 - 348) * scale;
  const stepDistancePt = 2 * legLengthPt * Math.sin((15.5 * Math.PI) / 180);
  const fullStrideDistancePt = 2 * stepDistancePt;

  requestAnimationFrame(() => {
    if (!destroyed) elBackdrop.classList.add('backdrop-visible');
  });

  timers.push(setTimeout(() => {
    if (destroyed || stage !== 'walkingIn') return;
    stage = 'presenting';
    stageStartMs = performance.now();
    elBubble.classList.add('visible');
    requestAnimationFrame(() => {
      if (!destroyed) elBubble.classList.add('text-visible');
    });
  }, walkInDuration * 1000));

  function destroyImmediate() {
    if (destroyed) return;
    destroyed = true;
    cancelAnimationFrame(rafId);
    timers.forEach(clearTimeout);
    window.removeEventListener('keydown', onKeyDown);
    root.innerHTML = '';
    if (activeChikaController === ctrl) activeChikaController = null;
  }

  function startWalkOutAndDismiss(completionCallback) {
    if (destroyed || stage === 'walkingOut') return;
    stage = 'walkingOut';
    stageStartMs = performance.now();
    elBubble.classList.remove('text-visible', 'visible');
    elBubble.classList.add('exiting');

    const totalExitMs = (turnDuration + walkOutDuration) * 1000;
    timers.push(setTimeout(() => {
      if (!destroyed) {
        elBackdrop.classList.remove('backdrop-visible');
        elBackdrop.classList.add('backdrop-exiting');
      }
    }, Math.max(0, totalExitMs - 280)));

    timers.push(setTimeout(() => {
      const cb = completionCallback || onDismiss;
      destroyImmediate();
      if (typeof cb === 'function') cb();
    }, totalExitMs));
  }

  function onKeyDown(e) {
    if (e.key === 'Escape') startWalkOutAndDismiss();
  }
  window.addEventListener('keydown', onKeyDown);

  elBackdrop.addEventListener('click', (e) => {
    if (e.target === elBackdrop) startWalkOutAndDismiss();
  });
  document.getElementById('chikaCloseBtn')?.addEventListener('click', () => startWalkOutAndDismiss());
  document.getElementById('chikaSecondaryBtn')?.addEventListener('click', () => startWalkOutAndDismiss());
  document.getElementById('chikaPrimaryBtn')?.addEventListener('click', () => {
    if (mode === 'offline' && !isPreview && navigator.onLine === false) {
      elCard.classList.remove('shake');
      void elCard.offsetWidth;
      elCard.classList.add('shake');
      return;
    }
    startWalkOutAndDismiss(() => {
      if (typeof onPrimary === 'function') onPrimary();
    });
  });

  function frame(nowMs) {
    if (destroyed) return;
    const t = Math.max(0, (nowMs - stageStartMs) / 1000);
    const offscreenRightX = screenWidth() * 0.72;

    let posX = 0;
    let facingScaleX = 1;
    let walkBlend = 0;
    let strideCycle = 0;
    let pivotBounceY = 0;
    let showSparkles = false;
    let showMoodBadge = false;

    if (stage === 'walkingIn') {
      const p = Math.min(1, t / walkInDuration);
      const ease = motionEaseInOutCubic(p);
      const traveled = offscreenRightX * ease;
      posX = offscreenRightX - traveled;
      facingScaleX = 1;
      walkBlend = p < 0.80 ? 1 : 1 - motionEaseInOut((p - 0.80) / 0.20);
      strideCycle = traveled / fullStrideDistancePt;
      showSparkles = true;
    } else if (stage === 'presenting') {
      showMoodBadge = true;
    } else if (stage === 'walkingOut') {
      if (t < turnDuration) {
        const tp = Math.min(1, t / turnDuration);
        const smooth = motionEaseInOutCubic(tp);
        const rawScale = 1 - 2 * smooth;
        facingScaleX = Math.abs(rawScale) < 0.06 ? (rawScale >= 0 ? 0.06 : -0.06) : rawScale;
        walkBlend = motionEaseInOut(Math.max(0, (tp - 0.55) / 0.45)) * 0.45;
        strideCycle = 0.05 * motionEaseInOut(tp);
        pivotBounceY = -Math.sin(motionEaseInOut(tp) * Math.PI) * 6.5;
        showSparkles = true;
      } else {
        const wt = t - turnDuration;
        const p = Math.min(1, wt / walkOutDuration);
        const ease = motionEaseInOutCubic(p);
        const traveled = offscreenRightX * ease;
        posX = traveled;
        facingScaleX = -1;
        walkBlend = 0.45 + 0.55 * motionEaseInOut(Math.min(1, p * 3.5));
        strideCycle = 0.05 + traveled / fullStrideDistancePt;
        showSparkles = true;
      }
    }

    const walkSample = evaluateChikaWalkCycle(strideCycle);
    const idleBlend = 1 - walkBlend;
    const breathRaw = (t % 3.6) / 3.6;
    const breathWave = breathRaw < 0.5
      ? motionEaseInOut(breathRaw * 2)
      : 1 - motionEaseInOut((breathRaw - 0.5) * 2);
    const breathPhase = t * ((2 * Math.PI) / 3.6);

    const idleHeadSwayDeg = (Math.sin(t * 1.35) * 2.1 + Math.sin(t * 0.78 + 1.1) * 0.9) * idleBlend;
    const idleHeadShiftPx = Math.sin(t * 1.35 - 0.35) * 1.8 * idleBlend;

    const walkBobPt = walkSample.bodyBobPx * walkBlend * scale;
    const breathLiftPt = -breathWave * 3.0 * idleBlend * scale;
    const upperBodyY = walkBobPt + breathLiftPt;
    const totalBodyY = walkBobPt + (-breathWave * 3.2 * idleBlend * scale) + pivotBounceY;

    const hipCounterDeg = walkSample.hipCounterDeg * walkBlend;
    const shoulderCounterDeg = walkSample.shoulderCounterDeg * walkBlend;
    const headRotDeg = -shoulderCounterDeg * 0.55 + idleHeadSwayDeg;

    const sec = engine.update(
      nowMs,
      posX,
      facingScaleX,
      totalBodyY,
      shoulderCounterDeg,
      headRotDeg,
      walkBlend,
      breathPhase,
      stage === 'presenting'
    );

    const shadowScale = 1 + walkSample.bodyBobPx * walkBlend * 0.008;
    elShadow.style.transform = `translate3d(${posX.toFixed(2)}px, 0, 0) scale(${shadowScale.toFixed(4)})`;

    elTrail.style.display = showSparkles ? 'block' : 'none';
    if (showSparkles) {
      const trailDir = facingScaleX >= 0 ? 1 : -1;
      const s1 = 0.75 + 0.30 * Math.abs(Math.sin(t * 6.0));
      const s2 = 0.70 + 0.30 * Math.abs(Math.cos(t * 6.8));
      elSp1.style.transform = `translate3d(${(posX + trailDir * 66).toFixed(1)}px, ${(-172 + Math.sin(t * 5.2) * 8).toFixed(1)}px, 0) scale(${s1.toFixed(3)})`;
      elSp2.style.transform = `translate3d(${(posX + trailDir * 88).toFixed(1)}px, ${(-118 + Math.cos(t * 4.8) * 8).toFixed(1)}px, 0) scale(${(s2 * 0.75).toFixed(3)})`;
      elSp3.style.transform = `translate3d(${(posX + trailDir * 72).toFixed(1)}px, ${(-70 + Math.sin(t * 6.4) * 6).toFixed(1)}px, 0) scale(0.85)`;
      elSp3.style.opacity = (0.7 + 0.3 * Math.sin(t * 7.5)).toFixed(3);
    }

    const floatY = Math.sin(t * 2.6) * 4.2;
    elMoodBadge.style.opacity = showMoodBadge ? '1' : '0';
    elMoodSparkle.style.opacity = showMoodBadge ? '1' : '0';
    if (showMoodBadge) {
      elMoodBadge.style.transform = `translate3d(-78px, ${(-196 + floatY).toFixed(2)}px, 0) rotate(${(Math.sin(t * 2.8) * 6.5).toFixed(2)}deg)`;
      const ms = 0.85 + 0.25 * Math.sin(t * 3.4);
      elMoodSparkle.style.transform = `translate3d(78px, ${(-174 - floatY * 0.8).toFixed(2)}px, 0) scale(${ms.toFixed(3)})`;
    }

    const breathScaleY = 1 + breathWave * 0.016 * idleBlend;
    const breathScaleX = 1 + breathWave * 0.006 * idleBlend;

    const frontHipDeg = (walkSample.frontHipDeg + spec.frontHipBias) * walkBlend;
    const frontKneeDeg = walkSample.frontKneeDeg * walkBlend;
    const frontLiftPt = walkSample.frontLiftPx * walkBlend * scale;

    const backHipDeg = (walkSample.backHipDeg + spec.backHipBias) * walkBlend;
    const backKneeDeg = walkSample.backKneeDeg * walkBlend;
    const backLiftPt = walkSample.backLiftPx * walkBlend * scale;

    const armDeg = walkSample.armSwingDeg * walkBlend + (-breathWave * 1.4 * idleBlend);

    elPuppet.style.transform = `translate3d(${posX.toFixed(2)}px, ${(pivotBounceY - 4).toFixed(2)}px, 0) scaleX(${facingScaleX.toFixed(4)})`;
    elLower.style.transform = `translate3d(0, ${(walkBobPt * 0.45).toFixed(2)}px, 0) perspective(520px) rotateY(${(hipCounterDeg * 1.4).toFixed(2)}deg) rotate(${hipCounterDeg.toFixed(2)}deg)`;
    elBackLeg.style.transform = `translate3d(0, ${backLiftPt.toFixed(2)}px, 0) rotate(${backHipDeg.toFixed(2)}deg)`;
    elBackCalf.style.transform = `rotate(${backKneeDeg.toFixed(2)}deg)`;
    elFrontLeg.style.transform = `translate3d(0, ${frontLiftPt.toFixed(2)}px, 0) rotate(${frontHipDeg.toFixed(2)}deg)`;
    elFrontCalf.style.transform = `rotate(${frontKneeDeg.toFixed(2)}deg)`;

    elUpper.style.transform = `translate3d(0, ${upperBodyY.toFixed(2)}px, 0) perspective(520px) rotateY(${(shoulderCounterDeg * 1.4).toFixed(2)}deg) rotate(${shoulderCounterDeg.toFixed(2)}deg)`;
    elLeftArm.style.transform = `rotate(${armDeg.toFixed(2)}deg)`;
    elTorso.style.transform = `scale(${breathScaleX.toFixed(4)}, ${breathScaleY.toFixed(4)})`;
    elHeadGroup.style.transform = `translate3d(${(idleHeadShiftPx * scale).toFixed(2)}px, ${(breathLiftPt * 0.4).toFixed(2)}px, 0) rotate(${headRotDeg.toFixed(2)}deg)`;
    elHeadBlink.style.opacity = sec.blinkAmount > 0.01 ? sec.blinkAmount.toFixed(3) : '0';
    elHijab.style.transform = `translate3d(${(sec.hijabShiftPx * scale).toFixed(2)}px, 0, 0) rotate(${sec.hijabAngleDeg.toFixed(2)}deg)`;
    elGlasses.style.transform = `translate3d(0, ${(sec.glassesBobPx * scale).toFixed(2)}px, 0) rotate(${sec.glassesAngleDeg.toFixed(2)}deg)`;
    elBag.style.transform = `rotate(${sec.bagAngleDeg.toFixed(2)}deg)`;

    rafId = requestAnimationFrame(frame);
  }

  const ctrl = { mode, isPreview, destroyImmediate, startWalkOutAndDismiss };
  activeChikaController = ctrl;
  rafId = requestAnimationFrame(frame);
}

/* MinimalSplashView replay (1:1 AbsensiLoewixApp.swift MinimalSplashView) */
function playMinimalIntroSplash() {
  const root = document.getElementById('splashReplayRoot');
  if (!root) return;
  root.innerHTML = `
    <div class="minimal-splash-overlay" id="minimalSplashOverlay">
      <img src="/ios/assets/loewix-wordmark-light.png" alt="Loewix" class="minimal-splash-logo">
    </div>
  `;
  const el = document.getElementById('minimalSplashOverlay');
  requestAnimationFrame(() => el?.classList.add('appeared'));
  setTimeout(() => el?.classList.add('exiting'), 900);
  setTimeout(() => { root.innerHTML = ''; }, 1360);
}

/* Automatic CheckoutReminderManager & NetworkMonitor (1:1 SwiftUI services) */
function parseShiftEndHourMin(schedule) {
  const norm = String(schedule || '').replaceAll('.', ':');
  const parts = norm.split('-').map((s) => s.trim());
  if (parts.length >= 2) {
    const hm = parts[1].split(':');
    const h = Number(hm[0]);
    const m = Number(hm[1]);
    if (Number.isInteger(h) && Number.isInteger(m) && h >= 0 && h <= 23 && m >= 0 && m <= 59) {
      return [h, m];
    }
  }
  return [18, 0];
}

function evaluateCheckoutReminder(today, shift) {
  if (!state.token || activeChikaController) return;
  if (!today?.masuk || today?.pulang) return;
  const weekday = new Date().toLocaleDateString('en-US', { timeZone: 'Asia/Jakarta', weekday: 'short' });
  if (weekday === 'Sun') return;

  const t = nowJakarta();
  const [endH, endM] = parseShiftEndHourMin(shift?.schedule);
  const nowMin = t.hour * 60 + t.minute;
  const targetMin = endH * 60 + endM;
  const todayKey = today.tanggal || t.ymd;

  let dismissed = '';
  try { dismissed = localStorage.getItem(STORAGE.CHIKA_DISMISSED_DATE) || ''; } catch {}
  if (nowMin >= targetMin - 15 && dismissed !== todayKey) {
    openChikaMascotOverlay('checkoutReminder', {
      onPrimary: () => switchTab('attendance'),
      onDismiss: () => setSafeStorage(STORAGE.CHIKA_DISMISSED_DATE, todayKey),
    });
  }
}

let offlineDebounceTimer = null;
let dismissedForCurrentOutage = false;

window.addEventListener('offline', () => {
  clearTimeout(offlineDebounceTimer);
  offlineDebounceTimer = setTimeout(() => {
    if (navigator.onLine === false && !dismissedForCurrentOutage && state.token) {
      openChikaMascotOverlay('offline', {
        isPreview: false,
        onDismiss: () => { dismissedForCurrentOutage = true; },
      });
    }
  }, 1100);
});

window.addEventListener('online', () => {
  clearTimeout(offlineDebounceTimer);
  dismissedForCurrentOutage = false;
  if (activeChikaController && activeChikaController.mode === 'offline' && !activeChikaController.isPreview) {
    activeChikaController.startWalkOutAndDismiss(() => {
      if (state.token) loadDashboard(true);
    });
  }
});

/* Login Screen */
function renderLogin() {
  const remembered = (() => {
    try { return localStorage.getItem(STORAGE.REMEMBER_USER) || ''; } catch { return ''; }
  })();
  const rememberFlag = (() => {
    try { return localStorage.getItem(STORAGE.REMEMBER_FLAG) !== '0'; } catch { return true; }
  })();

  return `
    <main class="login-screen">
      <div class="login-hero">
        <img src="/ios/assets/login-hero.jpg" alt="Ilustrasi Absensi Loewix">
      </div>
      <section class="login-sheet">
        <div class="login-head">
          <h1 class="login-title">Selamat Datang</h1>
          <p class="login-subtitle">Kelola presensi, jadwal kerja, dan slip gaji Anda</p>
        </div>

        <div id="loginErrorSlot">${state.loginNotice ? `<div class="inline-notice error">${esc(state.loginNotice)}</div>` : ''}</div>

        <form id="loginForm" class="form-stack" novalidate>
          <div>
            <label for="loginUsername" class="sr-only">NIP atau Username</label>
            <div class="pill-field">
              ${ICONS.user}
              <input
                id="loginUsername"
                name="username"
                type="text"
                autocomplete="username"
                spellcheck="false"
                autocorrect="off"
                autocapitalize="none"
                enterkeyhint="next"
                placeholder="NIP, username, atau email"
                value="${esc(rememberFlag ? remembered : '')}"
                required
              >
            </div>
          </div>

          <div>
            <label for="loginPassword" class="sr-only">Password</label>
            <div class="pill-field">
              ${ICONS.lock}
              <input
                id="loginPassword"
                name="password"
                type="${state.showPassword ? 'text' : 'password'}"
                autocomplete="current-password"
                enterkeyhint="done"
                placeholder="Password"
                required
              >
              <button type="button" id="togglePwdBtn" class="eye-btn" aria-label="Tampilkan atau sembunyikan password">
                ${state.showPassword ? ICONS.eyeOff : ICONS.eye}
              </button>
            </div>
          </div>

          <div class="login-options">
            <label class="remember-wrap">
              <input type="checkbox" id="rememberChk" ${rememberFlag ? 'checked' : ''}>
              <span>Ingat saya</span>
            </label>
            <button type="button" id="forgotPwdBtn" class="link-btn">Lupa password?</button>
          </div>

          <button type="submit" id="loginSubmitBtn" class="ios-btn ios-btn-primary">Masuk</button>
        </form>

        <div class="login-footer-links">
          <a href="/index.php?classic=1" class="classic-link">Login Khusus Super Admin / HRD / Owner &rarr;</a>
        </div>
      </section>
    </main>
  `;
}

function bindLoginEvents() {
  const form = document.getElementById('loginForm');
  const toggleBtn = document.getElementById('togglePwdBtn');
  const forgotBtn = document.getElementById('forgotPwdBtn');
  const pwdInput = document.getElementById('loginPassword');
  const userInput = document.getElementById('loginUsername');
  const remChk = document.getElementById('rememberChk');

  toggleBtn?.addEventListener('click', () => {
    state.showPassword = !state.showPassword;
    pwdInput.type = state.showPassword ? 'text' : 'password';
    toggleBtn.innerHTML = state.showPassword ? ICONS.eyeOff : ICONS.eye;
  });

  forgotBtn?.addEventListener('click', () => {
    openSheetDialog('Lupa Password', (body, close) => {
      body.innerHTML = `
        <div class="inline-notice info">
          Hubungi Admin HRD untuk mereset password akun karyawan Anda. Jika Anda Admin/Staff, gunakan portal Web Klasik.
        </div>
        <button type="button" id="closeForgotBtn" class="ios-btn ios-btn-cerulean">Mengerti</button>
      `;
      body.querySelector('#closeForgotBtn').addEventListener('click', close);
    });
  });

  form?.addEventListener('submit', async (e) => {
    e.preventDefault();
    const errSlot = document.getElementById('loginErrorSlot');
    const submitBtn = document.getElementById('loginSubmitBtn');
    const username = userInput.value.trim();
    const password = pwdInput.value;

    if (!username || !password) {
      errSlot.innerHTML = `<div class="inline-notice error">Username dan password wajib diisi.</div>`;
      return;
    }

    submitBtn.disabled = true;
    submitBtn.textContent = 'Memeriksa akun...';
    state.loginNotice = null;
    errSlot.innerHTML = '';

    try {
      const res = await apiRequest('/auth/login', {
        method: 'POST',
        json: { username, password },
      });
      const data = res.data;

      const keep = remChk.checked;
      setSafeStorage(STORAGE.REMEMBER_FLAG, keep ? '1' : '0');
      setSafeStorage(STORAGE.REMEMBER_USER, keep ? username : null);

      if (data && data.classic_admin_redirect) {
        submitBtn.textContent = 'Membuka Dashboard Admin...';
        const classicForm = document.createElement('form');
        classicForm.method = 'POST';
        classicForm.action = '/login.php';
        classicForm.hidden = true;
        const uField = document.createElement('input');
        uField.name = 'username';
        uField.value = username;
        const pField = document.createElement('input');
        pField.name = 'password';
        pField.value = password;
        classicForm.append(uField, pField);
        document.body.appendChild(classicForm);
        classicForm.submit();
        return;
      }

      state.token = data.token;
      state.employee = data.employee;
      setSafeStorage(STORAGE.TOKEN, data.token);
      setSafeStorage(STORAGE.EMP, data.employee);

      state.tab = 'dashboard';
      state.subpage = null;
      render();
      loadDashboard(true);
    } catch (err) {
      errSlot.innerHTML = `<div class="inline-notice error">${esc(err.message)}</div>`;
      submitBtn.disabled = false;
      submitBtn.textContent = 'Masuk';
    }
  });
}

/* Helpers for avatars & notices */
function employeeInitials(emp) {
  const parts = String(emp?.nama || '?').trim().split(/\s+/);
  return ((parts[0]?.[0] || '?') + (parts[1]?.[0] || '')).toUpperCase();
}

function renderAvatar(emp, large = false, ringTone = 'blue') {
  const toneCls = ringTone === 'emerald' ? ' ring-emerald' : ringTone === 'neutral' ? ' ring-neutral' : '';
  const cls = large ? `avatar-ring avatar-ring-lg${toneCls}` : `avatar-ring${toneCls}`;
  const init = esc(employeeInitials(emp));
  if (emp?.photo_url) {
    return `<div class="${cls}"><div class="avatar-inner"><img src="${esc(emp.photo_url)}" alt="${esc(emp.nama)}" onerror="this.remove()"></div></div>`;
  }
  return `<div class="${cls}"><div class="avatar-inner">${init}</div></div>`;
}

function parseScheduleEndpoints(scheduleStr) {
  const norm = String(scheduleStr || '').replaceAll('.', ':');
  const parts = norm.split('-').map((s) => s.trim());
  const toMin = (hhmm) => {
    const m = /^(\d{1,2}):(\d{2})$/.exec(hhmm);
    if (!m) return null;
    return Number(m[1]) * 60 + Number(m[2]);
  };
  if (parts.length >= 2) {
    const s = toMin(parts[0]);
    const e = toMin(parts[1]);
    if (s != null && e != null && e > s) {
      return { startLabel: parts[0], endLabel: parts[1], startMin: s, endMin: e };
    }
  }
  return { startLabel: '09:00', endLabel: '18:00', startMin: 9 * 60, endMin: 18 * 60 };
}

function renderShiftTimeline(scheduleStr, today) {
  const ep = parseScheduleEndpoints(scheduleStr);
  const hasMasuk = Boolean(today?.masuk);
  const hasPulang = Boolean(today?.pulang);
  let pct = 0;
  if (hasMasuk && hasPulang) {
    pct = 100;
  } else if (hasMasuk) {
    const now = nowJakarta();
    const curMin = now.hour * 60 + now.minute;
    const span = Math.max(ep.endMin - ep.startMin, 60);
    const raw = (curMin - ep.startMin) / span;
    pct = Math.round(Math.min(Math.max(raw, 0.14), 0.94) * 100);
  }
  const leftNodeCls = hasMasuk ? (hasPulang ? 'filled-green' : 'filled-blue') : '';
  const rightNodeCls = hasPulang ? 'filled-green' : '';

  return `
    <div class="shift-timeline">
      <div class="shift-track-wrap">
        <div class="shift-track">
          <div class="shift-track-fill ${hasMasuk && hasPulang ? 'done' : ''}" style="width:${pct}%;"></div>
        </div>
        <span class="shift-node left ${leftNodeCls}"></span>
        <span class="shift-node right ${rightNodeCls}"></span>
      </div>
      <div class="shift-labels tabular">
        <span class="${hasMasuk ? 'recorded' : ''}">${hasMasuk ? `Masuk ${esc(shortTime(today.masuk.jam))}` : `Jadwal ${esc(ep.startLabel)}`}</span>
        <span class="${hasPulang ? 'recorded' : ''}">${hasPulang ? `Pulang ${esc(shortTime(today.pulang.jam))}` : `Target ${esc(ep.endLabel)}`}</span>
      </div>
    </div>
  `;
}

function renderAttendanceSummaryBento(summary) {
  const hadir = Number(summary.jumlah_hadir) || 0;
  const kerja = Number(summary.total_hari_kerja) || 0;
  const izin = Number(summary.jumlah_izin_sakit) || 0;
  const telat = Number(summary.total_menit_terlambat) || 0;
  const ratio = kerja > 0 ? Math.min(Math.max(hadir / kerja, 0), 1) : 0;
  const pct = Math.round(ratio * 100);
  const r = 41;
  const circ = 2 * Math.PI * r;
  const dashOffset = (circ * (1 - ratio)).toFixed(2);
  const ringStroke = pct >= 85 ? '#12C98E' : pct >= 60 ? '#1882F5' : '#F59E0B';
  const isLate = telat > 0;

  return `
    <section>
      <div class="editorial-head">
        <h2 class="editorial-title">Ringkasan Kehadiran</h2>
        <span class="editorial-badge">${esc(summary.periode)}</span>
      </div>
      <div class="summary-bento-grid">
        <div class="ring-hero-tile">
          <div class="ring-gauge-box">
            <svg width="96" height="96" viewBox="0 0 96 96">
              <circle cx="48" cy="48" r="${r}" fill="none" stroke="var(--surface-muted)" stroke-width="11"/>
              <circle cx="48" cy="48" r="${r}" fill="none" stroke="${ringStroke}" stroke-width="11"
                stroke-linecap="round" stroke-dasharray="${circ.toFixed(2)}" stroke-dashoffset="${dashOffset}"
                transform="rotate(-90 48 48)"/>
            </svg>
            <div class="ring-gauge-center">
              <strong style="font-size:21px;font-weight:800;" class="tabular">${pct}%</strong>
              <span style="font-size:10.5px;font-weight:600;color:var(--ink-2);">Hadir</span>
            </div>
          </div>
          <span style="font-size:11.5px;font-weight:600;color:var(--ink-2);" class="tabular">${hadir} dari ${kerja} hari</span>
        </div>

        <div class="summary-right-col">
          <div class="stat-micro-pair">
            <div class="stat-micro-chip" style="background:var(--cerulean-tint);border-color:rgba(24,130,245,0.18);">
              <span style="color:var(--cerulean);display:inline-flex;">${ICONS.sealCheck}</span>
              <div>
                <div style="font-size:11px;font-weight:600;color:var(--ink-2);">Hadir</div>
                <div class="tabular"><strong style="font-size:18px;font-weight:800;">${hadir}</strong> <span style="font-size:11px;color:var(--ink-2);">hr</span></div>
              </div>
            </div>
            <div class="stat-micro-chip" style="background:var(--emerald-tint);border-color:rgba(15,184,126,0.18);">
              <span style="color:var(--emerald);display:inline-flex;">${ICONS.calGrid}</span>
              <div>
                <div style="font-size:11px;font-weight:600;color:var(--ink-2);">Cuti/Izin</div>
                <div class="tabular"><strong style="font-size:18px;font-weight:800;">${izin}</strong> <span style="font-size:11px;color:var(--ink-2);">hr</span></div>
              </div>
            </div>
          </div>

          <div class="discipline-wide-tile" style="background:${isLate ? 'var(--warning-tint)' : 'var(--emerald-tint)'};border-color:${isLate ? 'rgba(245,158,11,0.22)' : 'rgba(15,184,126,0.22)'};">
            <div style="width:34px;height:34px;border-radius:10px;display:grid;place-items:center;background:${isLate ? 'rgba(245,158,11,0.16)' : 'rgba(15,184,126,0.16)'};color:${isLate ? 'var(--warning)' : 'var(--emerald)'};flex-shrink:0;">
              ${isLate ? ICONS.clockSm : ICONS.sparkles}
            </div>
            <div>
              <div style="font-size:11px;font-weight:600;color:var(--ink-2);">${isLate ? 'Terlambat' : 'Kedisiplinan'}</div>
              <div style="font-size:${isLate ? '17px' : '14px'};font-weight:800;color:${isLate ? 'var(--warning)' : 'var(--emerald)'};" class="tabular">
                ${isLate ? `${telat} <span style="font-size:11px;font-weight:600;color:var(--ink-2);">menit</span>` : 'Tepat Waktu'}
              </div>
            </div>
          </div>
        </div>
      </div>
    </section>
  `;
}

/* Tab 1: Beranda (1:1 SwiftUI DashboardView.swift) */
function renderDashboard() {
  const d = state.dashboard;
  const emp = d?.employee || state.employee;
  const firstName = String(emp?.nama || 'Karyawan').trim().split(/\s+/)[0];
  const payroll = d?.payroll_estimate;
  const today = d?.today;
  const summary = d?.attendance_summary;
  const latest = d?.latest_announcement;
  const isDark = isEffectiveDarkMode();
  const bannerClosed = (() => { try { return localStorage.getItem(STORAGE.PWA_BANNER_DISMISSED) === '1'; } catch { return false; } })();

  const hasMasuk = Boolean(today?.masuk);
  const hasPulang = Boolean(today?.pulang);
  const bothDone = hasMasuk && hasPulang;
  const beforeCheckOut = Boolean(d?.shift?.is_before_check_out);
  const showCheckoutCta = hasMasuk && !hasPulang;
  const canAlsoDirectCheckout = !hasMasuk && !hasPulang && !beforeCheckOut;
  const liveLabel = bothDone
    ? 'Selesai Hari Ini'
    : hasPulang
      ? 'Pulang Tercatat'
      : hasMasuk
        ? 'Sedang Bekerja'
        : 'Siap Presensi';
  const livePillStyle = (bothDone || hasPulang)
    ? 'background:var(--emerald-tint);color:var(--emerald);'
    : (hasMasuk ? 'background:var(--cerulean-tint);color:var(--cerulean);' : 'background:var(--warning-tint);color:var(--warning);');
  const shiftMetaLabel = [d?.shift?.name, d?.shift?.schedule].filter(Boolean).join(' · ') || 'Memuat shift...';

  return `
    <div class="shell-page skywash-bg">
      <div class="page-pad">
        <header class="brand-topbar">
          <div class="brand-pill">
            ${renderLoewixWordmark(false)}
            <span class="brand-hr-pill">HR</span>
          </div>
          <div class="top-actions">
            <button type="button" id="dashThemeBtn" class="top-circle-btn" aria-label="Ganti Tema">
              ${isDark ? ICONS.sun : ICONS.moon}
            </button>
            <button type="button" id="dashBellBtn" class="bell-btn" aria-label="Pengumuman">
              ${ICONS.bell}
              ${latest ? '<span class="bell-dot"></span>' : ''}
            </button>
          </div>
        </header>

        <div class="greeting-row">
          ${renderAvatar(emp, false, hasMasuk ? 'emerald' : 'blue')}
          <div style="min-width:0;">
            <h1 class="greet-title">${esc(greetingNow())}, ${esc(firstName)}</h1>
            <p class="greet-meta">
              ${esc(d?.server_date_label || 'Memuat jadwal...')}
              ${emp?.jabatan ? ` &middot; <span class="greet-role">${esc(emp.jabatan)}</span>` : ''}
            </p>
          </div>
        </div>

        ${state.dashboardError ? `<div class="inline-notice error">${esc(state.dashboardError)}</div>` : ''}

        ${payroll ? renderPayrollCard(payroll, emp) : renderLoadingCard(196)}

        <div class="shortcuts-dock">
          <button type="button" class="shortcut-btn" data-subpage="payslip">
            <span class="shortcut-orb orb-emerald">${ICONS.docFill}</span>
            <span class="shortcut-label">Slip Gaji</span>
          </button>
          <button type="button" class="shortcut-btn" data-subpage="leaves">
            <span class="shortcut-orb orb-amber">${ICONS.calPlus}</span>
            <span class="shortcut-label">Cuti</span>
          </button>
          <button type="button" class="shortcut-btn" data-subpage="cashbon">
            <span class="shortcut-orb orb-azure">${ICONS.banknoteFill}</span>
            <span class="shortcut-label">Cashbon</span>
          </button>
          <button type="button" class="shortcut-btn" data-subpage="performance">
            <span class="shortcut-orb orb-indigo">${ICONS.chartBar}</span>
            <span class="shortcut-label">Kinerja</span>
          </button>
        </div>

        <section>
          <div class="editorial-head">
            <h2 class="editorial-title">Presensi Hari Ini</h2>
            <button type="button" id="dashOpenMapBtn" class="editorial-action">
              <span>Buka Peta</span>
              ${ICONS.chevRightSm}
            </button>
          </div>

          <div class="presence-hub-card">
            <div class="presence-top-row">
              <span class="status-glow-pill" style="${livePillStyle}">
                <span class="status-glow-dot"></span>
                <span>${liveLabel}</span>
              </span>
              <span class="shift-inline-meta tabular">
                ${ICONS.clockSm}
                <span>${esc(shiftMetaLabel)}</span>
              </span>
            </div>

            <div class="bento-2">
              <div class="punch-subtile ${hasMasuk ? 'recorded-in' : ''}">
                <div class="punch-tile-head">
                  <span style="color:${hasMasuk ? 'var(--cerulean)' : 'var(--ink-3)'};display:inline-flex;">${ICONS.inCircle}</span>
                  <span>Absen Masuk</span>
                </div>
                ${hasMasuk ? `
                  <div class="punch-tile-time tabular">${esc(shortTime(today.masuk.jam))}<span class="punch-tile-wib">WIB</span></div>
                  <span class="pill ${today.masuk.verif === 'Yes' ? 'pill-green' : 'pill-warn'}">${today.masuk.verif === 'Yes' ? 'Terverifikasi' : 'Menunggu Verif'}</span>
                ` : `
                  <div class="punch-tile-time empty tabular">--:--</div>
                  <div class="punch-tile-sub">Belum absen</div>
                `}
              </div>

              <div class="punch-subtile ${hasPulang ? 'recorded-out' : ''}">
                <div class="punch-tile-head">
                  <span style="color:${hasPulang ? 'var(--emerald)' : 'var(--ink-3)'};display:inline-flex;">${ICONS.outCircle}</span>
                  <span>Absen Pulang</span>
                </div>
                ${hasPulang ? `
                  <div class="punch-tile-time tabular">${esc(shortTime(today.pulang.jam))}<span class="punch-tile-wib">WIB</span></div>
                  <span class="pill ${today.pulang.verif === 'Yes' ? 'pill-green' : 'pill-warn'}">${today.pulang.verif === 'Yes' ? 'Terverifikasi' : 'Menunggu Verif'}</span>
                ` : `
                  <div class="punch-tile-time empty tabular">--:--</div>
                  <div class="punch-tile-sub">Belum absen</div>
                `}
              </div>
            </div>

            ${renderShiftTimeline(d?.shift?.schedule, today)}

            ${!hasPulang ? `
              <button type="button" id="dashGoAttendanceBtn" class="pill-cta-btn ${!showCheckoutCta ? 'cta-blue' : 'cta-emerald'}">
                ${ICONS.viewfinderSm}
                <span>${!showCheckoutCta ? 'Absen Masuk Sekarang' : 'Absen Pulang Sekarang'}</span>
                <span class="pill-cta-arrow">${ICONS.arrowRightSm}</span>
              </button>
              ${canAlsoDirectCheckout ? `
                <button type="button" id="dashGoDirectCheckoutBtn" class="pill-cta-btn cta-emerald" style="margin-top:8px;">
                  ${ICONS.viewfinderSm}
                  <span>Absen Pulang Sekarang</span>
                  <span class="pill-cta-arrow">${ICONS.arrowRightSm}</span>
                </button>
              ` : ''}
            ` : ''}
          </div>
        </section>

        ${summary ? renderAttendanceSummaryBento(summary) : ''}

        ${latest ? `
          <section>
            <div class="editorial-head">
              <h2 class="editorial-title">Pengumuman Terbaru</h2>
              <button type="button" class="editorial-action" data-subpage="announcements">
                <span>Semua</span>
                ${ICONS.chevRightSm}
              </button>
            </div>
            <article class="loewix-card" id="latestAnnCard" style="cursor:pointer;">
              <div style="display:flex;justify-content:space-between;align-items:center;gap:8px;margin-bottom:6px;">
                <span class="pill pill-red">${esc(latest.jenis_label || 'Informasi')}</span>
                <span style="font-size:11.5px;color:var(--ink-3);">${esc(latest.created_at_label)}</span>
              </div>
              <h3 style="margin:0 0 4px;font-size:15px;font-weight:800;">${esc(latest.judul)}</h3>
              <p style="margin:0;font-size:13px;color:var(--ink-2);line-height:1.45;">${esc(latest.snippet)}</p>
            </article>
          </section>
        ` : ''}

        ${!isStandalonePWA() && !bannerClosed ? `
          <div class="pwa-banner" id="pwaGuideBanner">
            <img src="/img/loewix-icon-192.png" alt="" width="36" height="36" style="border-radius:9px;">
            <div>
              ${isAndroidDevice() ? `
                <strong>Pasang ke Layar Utama Android</strong>
                Ketuk menu browser <b>(&#8942;)</b> &rarr; <b>Tambahkan ke Layar utama</b>, atau <a href="/app-android.php" style="color:var(--cerulean);font-weight:700;text-decoration:underline;">unduh APK resmi</a>.
              ` : `
                <strong>Simpan ke Layar Utama iPhone</strong>
                Ketuk tombol <b>Bagikan (Share)</b> &rarr; <b>Tambahkan ke Layar Utama</b> agar tampil layar penuh seperti aplikasi.
              `}
            </div>
            <button type="button" id="closePwaBanner" class="pwa-close" aria-label="Tutup panduan">&times;</button>
          </div>
        ` : ''}
      </div>
    </div>
  `;
}

function renderPayrollCard(payroll, emp) {
  const show = state.showSalary;
  const holder = String(emp?.nama || 'KARYAWAN').toUpperCase();
  const masked = 'Rp ••••••••';

  return `
    <div class="payroll-card">
      <div class="payroll-row1">
        <span class="fintech-glyph" aria-hidden="true">L</span>
        <span class="payroll-eyebrow">GAJI BERSIH</span>
        <span class="payroll-period">${esc(payroll.periode)}</span>
        <button type="button" id="toggleSalaryBtn" class="payroll-eye-btn" aria-label="Tampilkan atau sembunyikan gaji">
          ${show ? ICONS.eye : ICONS.eyeOff}
        </button>
      </div>

      <div class="payroll-row2">
        ${ICONS.emvChip}
        ${ICONS.nfcWaves}
        <div class="payroll-chip-actions">
          <button type="button" id="toggleSalaryDetailsBtn" class="cap-glass">
            <span>${state.showSalaryDetails ? 'Tutup' : 'Rincian'}</span>
            ${state.showSalaryDetails ? ICONS.chevUpSm : ICONS.chevDownSm}
          </button>
          <button type="button" class="cap-white" data-subpage="payslip">
            <span>Slip</span>
            ${ICONS.arrowRightSm}
          </button>
        </div>
      </div>

      <div>
        <div class="payroll-amount tabular">${show ? esc(payroll.gaji_bersih_formatted) : masked}</div>
        <div class="payroll-sub">Gaji Pokok ${show ? esc(payroll.gaji_pokok_formatted) : '••••••••'}</div>
      </div>

      ${state.showSalaryDetails ? `
        <div class="payroll-drawer tabular">
          <div class="payroll-drawer-row"><span>Gaji Pokok</span><strong>${show ? esc(rupiah(payroll.gaji_pokok)) : masked}</strong></div>
          ${payroll.tunjangan_jabatan > 0 ? `<div class="payroll-drawer-row"><span>Tunjangan Jabatan</span><strong>${show ? '+' + esc(rupiah(payroll.tunjangan_jabatan)) : '••••••••'}</strong></div>` : ''}
          ${payroll.tunjangan_masa_kerja > 0 ? `<div class="payroll-drawer-row"><span>Tunjangan Masa Kerja</span><strong>${show ? '+' + esc(rupiah(payroll.tunjangan_masa_kerja)) : '••••••••'}</strong></div>` : ''}
          ${payroll.tunjangan_lainnya > 0 ? `<div class="payroll-drawer-row"><span>Tunjangan Lainnya</span><strong>${show ? '+' + esc(rupiah(payroll.tunjangan_lainnya)) : '••••••••'}</strong></div>` : ''}
          ${payroll.total_denda > 0 ? `<div class="payroll-drawer-row"><span>Denda Keterlambatan</span><strong>${show ? '-' + esc(rupiah(payroll.total_denda)) : '••••••••'}</strong></div>` : ''}
          ${payroll.denda_cuti > 0 ? `<div class="payroll-drawer-row"><span>Potongan Cuti</span><strong>${show ? '-' + esc(rupiah(payroll.denda_cuti)) : '••••••••'}</strong></div>` : ''}
          ${payroll.total_cashbon > 0 ? `<div class="payroll-drawer-row"><span>Cicilan Cashbon</span><strong>${show ? '-' + esc(rupiah(payroll.total_cashbon)) : '••••••••'}</strong></div>` : ''}
        </div>
      ` : ''}

      <div class="payroll-footer">
        <div class="payroll-holder-pill">
          <span class="payroll-meta-k">KARYAWAN</span>
          <span class="payroll-meta-v">${esc(holder)}</span>
        </div>
        <div class="payroll-paydate">
          <span class="payroll-meta-k">TGL GAJIAN</span>
          <span class="payroll-meta-v tabular">${esc(compactIndonesianDate(payroll.tanggal_bayar))}</span>
        </div>
        <button type="button" class="dual-circle-btn" data-subpage="payslip" aria-label="Buka Slip Gaji">
          <span class="dual-c1"></span>
          <span class="dual-c2"></span>
        </button>
      </div>
    </div>
  `;
}

function renderLoadingCard(height = 120) {
  return `<div class="loewix-card" style="height:${height}px;display:grid;place-items:center;color:var(--ink-3);font-size:13px;">Memuat data...</div>`;
}

function bindDashboardEvents() {
  document.getElementById('dashThemeBtn')?.addEventListener('click', () => {
    const next = isEffectiveDarkMode() ? 'light' : 'dark';
    applyThemePreference(next);
    render();
  });
  document.getElementById('dashOpenMapBtn')?.addEventListener('click', () => switchTab('attendance'));
  document.getElementById('dashBellBtn')?.addEventListener('click', () => openSubpage('announcements'));
  document.getElementById('latestAnnCard')?.addEventListener('click', () => openSubpage('announcements'));
  document.getElementById('closePwaBanner')?.addEventListener('click', () => {
    setSafeStorage(STORAGE.PWA_BANNER_DISMISSED, '1');
    document.getElementById('pwaGuideBanner')?.remove();
  });
  document.getElementById('toggleSalaryBtn')?.addEventListener('click', () => {
    state.showSalary = !state.showSalary;
    if (!state.showSalary) state.showSalaryDetails = false;
    render();
  });
  document.getElementById('toggleSalaryDetailsBtn')?.addEventListener('click', () => {
    state.showSalaryDetails = !state.showSalaryDetails;
    render();
  });
  document.getElementById('dashGoAttendanceBtn')?.addEventListener('click', () => switchTab('attendance'));
  document.getElementById('dashGoDirectCheckoutBtn')?.addEventListener('click', () => switchTab('attendance'));
  document.querySelectorAll('[data-subpage]').forEach((el) => {
    el.addEventListener('click', () => openSubpage(el.dataset.subpage));
  });
}

async function loadDashboard(force = false) {
  if (state.dashboardLoading || (!force && state.dashboard)) return;
  state.dashboardLoading = true;
  state.dashboardError = null;
  try {
    const res = await apiRequest('/dashboard');
    state.dashboard = res.data;
    if (res.data?.employee) {
      state.employee = res.data.employee;
      setSafeStorage(STORAGE.EMP, res.data.employee);
    }
    evaluateCheckoutReminder(res.data?.today, res.data?.shift);
    warmBiometricLandmarker().catch(() => {});
  } catch (err) {
    state.dashboardError = err.message;
  } finally {
    state.dashboardLoading = false;
    if (state.tab === 'dashboard' && !state.subpage) render();
  }
}

/* Tab 2: Presensi (Map + Geolocation + Camera + Face Verify + Submit) */
function officeCoords() {
  const g = state.attendance?.geofence || state.dashboard?.geofence;
  return {
    lat: g?.office_lat ?? -6.130189784035325,
    lon: g?.office_lon ?? 106.75142085117402,
    radius: g?.radius_meters ?? 150,
  };
}

function currentDistanceMeters() {
  if (state.geo.lat == null || state.geo.lon == null) return null;
  const off = officeCoords();
  return haversineMeters(state.geo.lat, state.geo.lon, off.lat, off.lon);
}

function formatIndonesianFullDate() {
  return new Intl.DateTimeFormat('id-ID', {
    timeZone: 'Asia/Jakarta',
    weekday: 'long',
    day: '2-digit',
    month: 'long',
    year: 'numeric',
  }).format(new Date());
}

function renderFaceThumb(photoUrl, title, hasPunch, small = false) {
  const cls = small ? 'face-thumb-box sm' : 'face-thumb-box';
  if (photoUrl) {
    return `
      <button type="button" class="${cls} view-photo-btn" data-url="${esc(photoUrl)}" data-title="${esc(title)}" style="padding:0;cursor:pointer;">
        <img src="${esc(photoUrl)}" alt="${esc(title)}">
      </button>
    `;
  }
  return `<div class="${cls}">${hasPunch ? ICONS.personCropSq : ICONS.clockSm}</div>`;
}

function renderAttendanceTimelineRow(title, punch, tone, showBottomLine) {
  const isRec = Boolean(punch);
  const dotCls = isRec ? (tone === 'emerald' ? 'out' : 'in') : '';
  const colorVar = tone === 'emerald' ? 'var(--emerald)' : 'var(--cerulean)';
  return `
    <div class="v-timeline-row">
      <div class="v-timeline-rail">
        <span class="v-timeline-dot ${dotCls}"></span>
        ${showBottomLine ? '<span class="v-timeline-line"></span>' : ''}
      </div>
      ${renderFaceThumb(punch?.photo_url, `${title} Hari Ini`, isRec, false)}
      <div style="flex:1;min-width:0;padding-bottom:${showBottomLine ? '16px' : '2px'};">
        <div style="display:flex;justify-content:space-between;align-items:center;gap:6px;">
          <strong style="font-size:14.5px;font-weight:700;">${esc(title)}</strong>
          ${isRec ? `<span class="pill ${punch.verif === 'Yes' ? 'pill-green' : 'pill-warn'}">${punch.verif === 'Yes' ? 'Terverifikasi' : 'Menunggu Verif'}</span>` : ''}
        </div>
        ${isRec ? `
          <div style="font-size:15px;font-weight:800;color:${colorVar};margin-top:3px;" class="tabular">${esc(punch.jam)} WIB</div>
          <div style="font-size:12px;color:var(--ink-2);margin-top:2px;">${esc(punch.lokasi_absen || 'Lokasi tidak tercatat')}</div>
        ` : `
          <div style="font-size:13px;color:var(--ink-3);margin-top:4px;">Belum melakukan presensi</div>
        `}
      </div>
    </div>
  `;
}

function renderAttendance() {
  const att = state.attendance;
  const shift = att?.shift;
  const today = att?.today;
  const fv = att?.face_verification;
  const dist = currentDistanceMeters();
  const radius = Math.round(officeCoords().radius || 150);
  const inRadius = dist != null ? dist <= radius : null;
  const distLabel = formatDistanceLabel(dist);
  const t = nowJakarta();

  let statusColor = 'var(--cerulean)';
  let statusText = 'Mencari GPS...';
  if (state.geo.error) {
    statusColor = 'var(--danger)';
    statusText = 'GPS Nonaktif';
  } else if (distLabel) {
    statusColor = inRadius ? 'var(--emerald)' : 'var(--warning)';
    statusText = inRadius ? 'Dalam Radius' : 'Di Luar Radius';
  }

  const topStatusPillHtml = `
    <span class="map-hud-pill" id="mapStatusPill">
      <span class="status-glow-dot" style="color:${statusColor};"></span>
      <span>${esc(statusText)}</span>
      ${distLabel && !state.geo.error ? `<span style="color:var(--ink-3);">&middot;</span><span class="tabular" style="color:${statusColor};">${esc(distLabel)}</span>` : ''}
    </span>
  `;

  let faceHtml = '';
  if (fv && (fv.mode === 'trial' || fv.mode === 'strict')) {
    const isStrict = fv.mode === 'strict';
    const isApproved = fv.is_approved || fv.profile_state === 'approved';
    const isPending = fv.profile_state === 'pending';
    const isRejected = fv.profile_state === 'rejected';
    const toneColor = isApproved ? 'var(--emerald)' : isPending ? 'var(--warning)' : isRejected ? 'var(--danger)' : 'var(--cerulean)';
    const toneBg = isApproved ? 'var(--emerald-tint)' : isPending ? 'var(--warning-tint)' : isRejected ? 'var(--danger-tint)' : 'var(--cerulean-tint)';
    const titleTxt = isApproved ? 'Wajah Terverifikasi' : isPending ? 'Menunggu Persetujuan HR' : isRejected ? 'Pendaftaran Wajah Ditolak' : 'Daftarkan Wajah Anda';

    faceHtml = `
      <div class="loewix-card" style="padding:14px;">
        <div style="display:flex;align-items:flex-start;gap:10px;">
          <div style="width:40px;height:40px;border-radius:12px;background:${toneBg};color:${toneColor};display:grid;place-items:center;flex-shrink:0;">
            ${isApproved ? ICONS.shieldCheck : ICONS.faceId}
          </div>
          <div style="flex:1;min-width:0;">
            <div style="display:flex;align-items:center;gap:6px;flex-wrap:wrap;">
              <strong style="font-size:14px;">${titleTxt}</strong>
              <span class="pill ${isStrict ? 'pill-blue' : 'pill-warn'}" style="font-size:9.5px;padding:2px 7px;">${isStrict ? 'WAJIB' : 'UJI COBA'}</span>
            </div>
            ${fv.notice ? `<p style="margin:3px 0 0;font-size:11.5px;color:var(--ink-2);line-height:1.4;">${esc(fv.notice)}</p>` : ''}
          </div>
        </div>
        ${fv.must_enroll ? `<button type="button" id="attEnrollFaceBtn" class="tactile-primary-btn tone-blue" style="margin-top:11px;height:42px;font-size:13.5px;">${ICONS.faceId}<span>${isRejected ? 'Daftar Ulang Wajah (3 Pose)' : 'Daftarkan Wajah Sekarang'}</span></button>` : ''}
      </div>
    `;
  }

  const hasMasuk = Boolean(today?.masuk);
  const hasPulang = Boolean(today?.pulang);
  const blockedStrictFace = Boolean(fv && fv.mode === 'strict' && !fv.can_punch_now);
  const useFaceScanner = Boolean(fv && (fv.mode === 'trial' || fv.mode === 'strict') && (fv.is_approved || fv.profile_state === 'approved'));

  let actionBlock = '';
  if (hasMasuk && hasPulang) {
    actionBlock = `
      <div class="loewix-card" style="background:var(--emerald-tint);border-color:rgba(15,184,126,0.28);display:flex;align-items:center;gap:12px;padding:14px;">
        <div style="width:34px;height:34px;border-radius:50%;background:var(--emerald);color:#FFF;display:grid;place-items:center;flex-shrink:0;">✓</div>
        <div>
          <strong style="font-size:15px;display:block;">Presensi Hari Ini Lengkap</strong>
          <span style="font-size:12.5px;color:var(--ink-2);">Absen masuk dan pulang sudah tercatat di sistem.</span>
        </div>
      </div>
    `;
  } else if (hasPulang) {
    actionBlock = `
      <div class="loewix-card" style="background:var(--emerald-tint);border-color:rgba(15,184,126,0.28);display:flex;align-items:center;gap:12px;padding:14px;">
        <div style="width:34px;height:34px;border-radius:50%;background:var(--emerald);color:#FFF;display:grid;place-items:center;flex-shrink:0;">✓</div>
        <div>
          <strong style="font-size:15px;display:block;">Absen Pulang Tercatat</strong>
          <span style="font-size:12.5px;color:var(--ink-2);">Presensi pulang hari ini sudah tersimpan (tanpa catatan absen masuk).</span>
        </div>
      </div>
    `;
  } else if (!hasMasuk) {
    const inLabel = blockedStrictFace
      ? 'Selesaikan Verifikasi Wajah Dulu'
      : (useFaceScanner ? 'Scan Wajah & Absen Masuk' : 'Absen Masuk (Check-In)');
    const outLabel = blockedStrictFace
      ? 'Selesaikan Verifikasi Wajah Dulu'
      : (useFaceScanner ? 'Scan Wajah & Absen Pulang' : 'Absen Pulang (Check-Out)');

    const subCaption = inRadius === false
      ? `<div style="font-size:11.5px;color:var(--ink-2);text-align:center;margin-top:6px;">Di luar radius ${radius} m &mdash; presensi tetap bisa dikirim dan akan diverifikasi HR.</div>`
      : '';

    actionBlock = `
      <div style="display:flex;flex-direction:column;gap:10px;">
        <button type="button" id="punchMainBtn" data-type="masuk"
          class="tactile-primary-btn tone-blue"
          ${blockedStrictFace ? 'disabled' : ''}>
          ${useFaceScanner ? ICONS.faceId : ICONS.viewfinderSm}
          <span>${esc(inLabel)}</span>
        </button>
        <button type="button" id="punchSecondaryOutBtn" data-type="pulang"
          class="tactile-primary-btn tone-emerald"
          ${blockedStrictFace ? 'disabled' : ''}>
          ${useFaceScanner ? ICONS.faceId : ICONS.viewfinderSm}
          <span>${esc(outLabel)}</span>
        </button>
        ${subCaption}
      </div>
    `;
  } else {
    const btnLabel = blockedStrictFace
      ? 'Selesaikan Verifikasi Wajah Dulu'
      : (useFaceScanner ? 'Scan Wajah & Absen Pulang' : 'Absen Pulang (Check-Out)');

    const subCaption = inRadius === false
      ? `<div style="font-size:11.5px;color:var(--ink-2);text-align:center;margin-top:6px;">Di luar radius ${radius} m &mdash; presensi tetap bisa dikirim dan akan diverifikasi HR.</div>`
      : '';

    actionBlock = `
      <div>
        <button type="button" id="punchMainBtn" data-type="pulang"
          class="tactile-primary-btn tone-emerald"
          ${blockedStrictFace ? 'disabled' : ''}>
          ${useFaceScanner ? ICONS.faceId : ICONS.viewfinderSm}
          <span>${esc(btnLabel)}</span>
        </button>
        ${subCaption}
      </div>
    `;
  }

  return `
    <div class="shell-page">
      <div class="large-title-head">
        <h1 class="large-title">Presensi</h1>
      </div>
      <div class="page-pad" style="padding-top:10px;gap:15px;">
        <div class="map-hero">
          <div id="geofenceMap" class="map-canvas"></div>
          <div class="map-scrim-top"></div>
          <div class="map-scrim-bottom"></div>

          <div class="map-overlay-top">
            ${topStatusPillHtml}
            <span class="map-hud-pill tabular">
              <span style="color:var(--cerulean);display:inline-flex;">${ICONS.circleDashed}</span>
              <span>${radius} m</span>
            </span>
          </div>

          <div class="map-overlay-bottom">
            <div class="map-address-pill">
              <span style="color:${statusColor};display:inline-flex;flex-shrink:0;">${ICONS.pinEllipse}</span>
              <span class="map-address-text" id="attAddressLabel">${esc(state.geo.error || state.geo.address)}</span>
            </div>
            <div class="map-focus-btns">
              <button type="button" id="focusOfficeBtn" class="map-mini-btn ${!state.map.followUser ? 'active-blue' : ''}" title="Lokasi Kantor" style="color:${!state.map.followUser ? '#FFF' : 'var(--cerulean)'};">${ICONS.buildingSm}</button>
              <button type="button" id="focusUserBtn" class="map-mini-btn ${state.map.followUser ? 'active-emerald' : ''}" title="Ikuti Posisi Saya" style="color:${state.map.followUser ? '#FFF' : 'var(--emerald)'};">${ICONS.locTarget}</button>
              <button type="button" id="refreshAttBtn" class="map-mini-btn" title="Perbarui Lokasi">${ICONS.refreshSm}</button>
            </div>
          </div>
        </div>

        <div class="precision-clock-card">
          <div class="precision-clock-bar ${hasMasuk && hasPulang ? 'done' : ''}"></div>
          <div class="precision-clock-top">
            <div>
              <div class="server-wib-eyebrow">
                <span style="width:6.5px;height:6.5px;border-radius:50%;background:var(--emerald);display:inline-block;"></span>
                <span>WAKTU SERVER WIB</span>
              </div>
              <div class="live-clock tabular" id="liveClockWIB">${esc(t.hms)}</div>
            </div>
            <div style="text-align:right;">
              <span class="pill pill-blue">${esc(shift?.name || 'Shift')}</span>
              <div style="font-size:11.5px;color:var(--ink-2);font-weight:500;margin-top:5px;">${esc(formatIndonesianFullDate())}</div>
            </div>
          </div>
          ${shift ? renderShiftTimeline(shift.schedule, today) : ''}
        </div>

        ${state.attendanceNotice ? `<div class="inline-notice ${esc(state.attendanceNotice.tone)}">${esc(state.attendanceNotice.text)}</div>` : ''}
        ${faceHtml}
        ${actionBlock}

        <section>
          <div class="section-head">
            <div class="section-title-wrap">
              <span class="section-dot" style="background:var(--cerulean);"></span>
              <h2 class="section-title">Catatan Hari Ini</h2>
            </div>
          </div>
          <div class="loewix-card">
            ${renderAttendanceTimelineRow('Absen Masuk', today?.masuk, 'cerulean', true)}
            ${renderAttendanceTimelineRow('Absen Pulang', today?.pulang, 'emerald', false)}
          </div>
        </section>
      </div>
    </div>
  `;
}

function initOrUpdateMap() {
  const container = document.getElementById('geofenceMap');
  if (!container || typeof L === 'undefined') return;
  const off = officeCoords();

  if (!state.map.instance || state.map.instance._container !== container) {
    destroyMap();
    const map = L.map(container, { zoomControl: false, attributionControl: false }).setView([off.lat, off.lon], 16);
    L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', { maxZoom: 19 }).addTo(map);
    state.map.officeCircle = L.circle([off.lat, off.lon], {
      radius: off.radius,
      color: '#1882F5',
      fillColor: '#1882F5',
      fillOpacity: 0.14,
      weight: 2,
    }).addTo(map);
    state.map.officeMarker = L.circleMarker([off.lat, off.lon], {
      radius: 7,
      color: '#FFFFFF',
      weight: 2,
      fillColor: '#0E67D8',
      fillOpacity: 1,
    }).addTo(map).bindTooltip('Kantor Loewix');
    state.map.instance = map;
  }

  if (state.geo.lat != null && state.geo.lon != null) {
    if (!state.map.userMarker) {
      state.map.userMarker = L.circleMarker([state.geo.lat, state.geo.lon], {
        radius: 8,
        color: '#FFFFFF',
        weight: 2.5,
        fillColor: '#0FB87E',
        fillOpacity: 1,
      }).addTo(state.map.instance);
    } else {
      state.map.userMarker.setLatLng([state.geo.lat, state.geo.lon]);
    }
    if (state.map.followUser) {
      state.map.instance.setView([state.geo.lat, state.geo.lon], 17);
    }
  }
}

function destroyMap() {
  if (state.map.instance) {
    try { state.map.instance.remove(); } catch {}
  }
  state.map.instance = null;
  state.map.officeCircle = null;
  state.map.officeMarker = null;
  state.map.userMarker = null;
}

async function reverseGeocodeIfNeeded(lat, lon) {
  if (state.geo.lastGeocodeLat != null) {
    const moved = haversineMeters(lat, lon, state.geo.lastGeocodeLat, state.geo.lastGeocodeLon);
    if (moved < 25) return;
  }
  state.geo.lastGeocodeLat = lat;
  state.geo.lastGeocodeLon = lon;
  try {
    const res = await fetch(`https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=${lat}&lon=${lon}&accept-language=id`);
    const json = await res.json();
    const addr = json?.address || {};
    const parts = [addr.road, addr.suburb || addr.village, addr.city_district || addr.city, addr.state].filter(Boolean);
    state.geo.address = parts.length ? parts.join(', ') : (json.display_name || `${lat.toFixed(5)}, ${lon.toFixed(5)}`);
  } catch {
    state.geo.address = `${lat.toFixed(5)}, ${lon.toFixed(5)}`;
  }
  const el = document.getElementById('attAddressLabel');
  if (el && !state.geo.error) el.textContent = state.geo.address;
}

function startGeolocation() {
  if (!('geolocation' in navigator)) {
    state.geo.error = 'Browser perangkat tidak mendukung GPS.';
    return;
  }
  if (state.geo.watchId != null) return;
  state.geo.watchId = navigator.geolocation.watchPosition(
    (pos) => {
      state.geo.lat = pos.coords.latitude;
      state.geo.lon = pos.coords.longitude;
      state.geo.accuracy = pos.coords.accuracy;
      state.geo.error = null;
      reverseGeocodeIfNeeded(pos.coords.latitude, pos.coords.longitude);
      if (state.tab === 'attendance' && !state.subpage) {
        initOrUpdateMap();
        const pill = document.getElementById('mapStatusPill');
        const dist = currentDistanceMeters();
        const lbl = formatDistanceLabel(dist);
        if (pill && lbl) {
          const ok = dist <= officeCoords().radius;
          const c = ok ? 'var(--emerald)' : 'var(--warning)';
          pill.innerHTML = `<span class="status-glow-dot" style="color:${c};"></span><span>${ok ? 'Dalam Radius' : 'Di Luar Radius'}</span><span style="color:var(--ink-3);">&middot;</span><span class="tabular" style="color:${c};">${esc(lbl)}</span>`;
        }
      }
    },
    (err) => {
      state.geo.error = err.code === 1
        ? (isAndroidDevice()
          ? 'Izin lokasi ditolak. Buka Pengaturan Browser / Android → Izin Situs → Lokasi → Izinkan.'
          : 'Izin lokasi ditolak. Buka Pengaturan Safari / iPhone → Lokasi → Izinkan.')
        : 'Gagal mendapatkan sinyal GPS. Pastikan Lokasi aktif.';
      if (state.tab === 'attendance' && !state.subpage) render();
    },
    { enableHighAccuracy: true, timeout: 15000, maximumAge: 5000 }
  );
}

function stopGeolocation() {
  if (state.geo.watchId != null && 'geolocation' in navigator) {
    navigator.geolocation.clearWatch(state.geo.watchId);
    state.geo.watchId = null;
  }
}

async function loadAttendanceToday() {
  if (state.attendanceLoading) return;
  state.attendanceLoading = true;
  try {
    const res = await apiRequest('/attendance/today');
    state.attendance = res.data;
  } catch (err) {
    state.attendanceNotice = { tone: 'error', text: err.message };
  } finally {
    state.attendanceLoading = false;
    if (state.tab === 'attendance' && !state.subpage) render();
  }
}

function bindAttendanceEvents() {
  initOrUpdateMap();
  startGeolocation();
  if (state.clockTimer) clearInterval(state.clockTimer);
  state.clockTimer = setInterval(() => {
    const el = document.getElementById('liveClockWIB');
    if (el) el.textContent = nowJakarta().hms;
  }, 1000);

  document.getElementById('refreshAttBtn')?.addEventListener('click', () => {
    state.attendanceNotice = null;
    stopGeolocation();
    startGeolocation();
    loadAttendanceToday();
  });
  document.getElementById('focusUserBtn')?.addEventListener('click', () => {
    state.map.followUser = true;
    render();
    if (state.map.instance && state.geo.lat != null) state.map.instance.setView([state.geo.lat, state.geo.lon], 17);
  });
  document.getElementById('focusOfficeBtn')?.addEventListener('click', () => {
    state.map.followUser = false;
    render();
    const off = officeCoords();
    if (state.map.instance) state.map.instance.setView([off.lat, off.lon], 17);
  });
  document.querySelectorAll('.view-photo-btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      openSheetDialog(btn.dataset.title || 'Foto Presensi', (body) => {
        body.innerHTML = `<img src="${esc(btn.dataset.url)}" alt="Foto Presensi" style="width:100%;border-radius:16px;">`;
      });
    });
  });
  document.getElementById('attEnrollFaceBtn')?.addEventListener('click', () => startFaceEnrollmentFlow());
  document.getElementById('punchMainBtn')?.addEventListener('click', (e) => {
    const type = e.currentTarget.dataset.type;
    startAttendanceCaptureFlow(type);
  });
  document.getElementById('punchSecondaryOutBtn')?.addEventListener('click', (e) => {
    const type = e.currentTarget.dataset.type;
    startAttendanceCaptureFlow(type);
  });
  warmBiometricLandmarker();
}

/* 1:1 Android v1.0.3 Enterprise Biometric Face Scanner (MediaPipe 478-Landmark 3D HUD) */
const BIOMETRIC_COLORS = {
  emerald: { hex: '#22C55E', rgb: [34, 197, 94] },
  amber: { hex: '#F59E0B', rgb: [245, 158, 11] },
  blue: { hex: '#38BDF8', rgb: [56, 189, 248] },
  red: { hex: '#F43F5E', rgb: [244, 63, 94] },
};

const BIOMETRIC_ORB_SVGS = {
  FACE_RETICLE: `<svg viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M2 7.5V5.2A3.2 3.2 0 0 1 5.2 2h2.3M16.5 2h2.3A3.2 3.2 0 0 1 22 5.2v2.3M22 16.5v2.3a3.2 3.2 0 0 1-3.2 3.2h-2.3M7.5 22H5.2A3.2 3.2 0 0 1 2 18.8v-2.3"/><path d="M8.5 8.5v2M15.5 8.5v2M12 8.7V13h-1.4"/><path d="M8.6 16.3q3.4 2.3 6.8 0"/></svg>`,
  LIVENESS_EYE: `<svg viewBox="0 0 24 24" width="23" height="23" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M2.2 12S5.8 5.5 12 5.5 21.8 12 21.8 12 18.2 18.5 12 18.5 2.2 12 2.2 12Z"/><circle cx="12" cy="12" r="3.1"/></svg>`,
  SUCCESS: `<svg viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="9.5"/><path d="m8.2 12.3 2.5 2.5 5.2-5.3"/></svg>`,
  REJECT: `<svg viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="currentColor" stroke-width="2.3" stroke-linecap="round"><path d="M17.5 6.5 6.5 17.5M6.5 6.5l11 11"/></svg>`,
};

const ENROLL_STEPS_META = [
  {
    num: '01',
    pill: 'Frontal',
    title: 'Pemindaian Wajah Frontal',
    subtitle: 'Tahap 1 dari 3 · Tatap layar sejenak untuk mengunci sudut utama',
  },
  {
    num: '02',
    pill: 'Sisi Kiri',
    title: 'Pindai Sudut Sisi Kiri',
    subtitle: 'Tahap 2 dari 3 · Geser sedikit arah wajah perlahan ke sisi kiri',
  },
  {
    num: '03',
    pill: 'Sisi Kanan',
    title: 'Pindai Sudut Sisi Kanan',
    subtitle: 'Tahap 3 dari 3 · Geser sedikit arah wajah perlahan ke sisi kanan',
  },
];

const VERIFY_STEPS_META = [
  {
    num: '01',
    pill: 'Pemindaian Wajah',
    title: 'Pemindaian Face ID Instan',
    subtitle: 'Tatap layar sejenak untuk verifikasi biometrik otomatis',
  },
  {
    num: '02',
    pill: 'Autentikasi AI',
    title: 'Mengautentikasi Identitas Wajah',
    subtitle: 'Memvalidasi kecocokan vektor biometrik 3D secara instan',
  },
];

let biometricLandmarkerPromise = null;
let biometricLandmarkerInstance = null;

function warmBiometricLandmarker() {
  if (biometricLandmarkerInstance) return Promise.resolve(biometricLandmarkerInstance);
  if (biometricLandmarkerPromise) return biometricLandmarkerPromise;

  const VISION_MJS = 'https://cdn.jsdelivr.net/npm/@mediapipe/tasks-vision@0.10.14/vision_bundle.mjs';
  const VISION_WASM = 'https://cdn.jsdelivr.net/npm/@mediapipe/tasks-vision@0.10.14/wasm';
  const MODEL_URL = 'https://storage.googleapis.com/mediapipe-models/face_landmarker/face_landmarker/float16/1/face_landmarker.task';

  biometricLandmarkerPromise = (async () => {
    const mod = await import(VISION_MJS);
    const vision = await mod.FilesetResolver.forVisionTasks(VISION_WASM);
    // Explicit DOM <canvas> + CPU delegate + IMAGE mode bypasses iOS 17+ Safari OffscreenCanvas & HTMLVideoElement WebGL bugs
    const mpGlCanvas = document.createElement('canvas');
    mpGlCanvas.width = 320;
    mpGlCanvas.height = 426;
    biometricLandmarkerInstance = await mod.FaceLandmarker.createFromOptions(vision, {
      canvas: mpGlCanvas,
      baseOptions: { modelAssetPath: MODEL_URL, delegate: 'CPU' },
      runningMode: 'IMAGE',
      numFaces: 1,
      minFaceDetectionConfidence: 0.30,
      minFacePresenceConfidence: 0.30,
      minTrackingConfidence: 0.30,
      outputFaceBlendshapes: true,
    });
    return biometricLandmarkerInstance;
  })().catch((err) => {
    biometricLandmarkerPromise = null;
    throw err;
  });

  return biometricLandmarkerPromise;
}

function resolveBiometricPrompt({ mode, isSuccess, framing, enrollIdx, verifyIdx, usingServerPose = false }) {
  if (isSuccess) {
    if (mode === 'enroll') {
      return {
        title: 'Registrasi Biometrik Selesai',
        subtitle: 'Ketiga sudut wajah berhasil direkam · Mengunggah profil biometrik...',
        color: BIOMETRIC_COLORS.emerald,
      };
    }
    return {
      title: 'Verifikasi Biometrik Berhasil',
      subtitle: 'Identitas terkonfirmasi · Memproses pencatatan presensi Anda...',
      color: BIOMETRIC_COLORS.emerald,
    };
  }

  if (mode === 'selfie') {
    return {
      title: 'Dokumentasi Foto Presensi',
      subtitle: 'Tempatkan wajah di tengah bingkai lalu tekan tombol kamera',
      color: BIOMETRIC_COLORS.emerald,
    };
  }

  switch (framing) {
    case 'NO_FACE':
      return {
        title: 'Tempatkan Wajah pada Pemindai',
        subtitle: 'Pastikan seluruh wajah tampak jelas dengan pencahayaan yang merata',
        color: BIOMETRIC_COLORS.blue,
      };
    case 'TOO_FAR':
      return {
        title: 'Sesuaikan Jarak Lebih Dekat',
        subtitle: 'Jarak perangkat terlalu jauh · Dekatkan perangkat secara perlahan',
        color: BIOMETRIC_COLORS.amber,
      };
    case 'TOO_CLOSE':
      return {
        title: 'Sesuaikan Jarak Pemindaian',
        subtitle: 'Jarak terlalu dekat · Beri jarak sedikit agar seluruh wajah tampak utuh',
        color: BIOMETRIC_COLORS.amber,
      };
    case 'OFF_CENTER':
      return {
        title: 'Posisikan Wajah di Tengah Area',
        subtitle: 'Sejajarkan perangkat hingga wajah berada tepat di tengah bingkai',
        color: BIOMETRIC_COLORS.amber,
      };
    case 'TILTED':
      return {
        title: 'Sejajarkan Posisi Wajah',
        subtitle: 'Pertahankan posisi wajah tegak lurus menghadap lensa kamera',
        color: BIOMETRIC_COLORS.amber,
      };
    default:
      break;
  }

  if (mode === 'enroll') {
    const st = ENROLL_STEPS_META[enrollIdx] || ENROLL_STEPS_META[0];
    return { title: st.title, subtitle: st.subtitle, color: BIOMETRIC_COLORS.emerald };
  }

  const vst = VERIFY_STEPS_META[verifyIdx] || VERIFY_STEPS_META[0];
  return {
    title: vst.title,
    subtitle: vst.subtitle,
    color: BIOMETRIC_COLORS.emerald,
  };
}

function captureVideoJpegBlob(video, canvas, mirror) {
  return new Promise((resolve) => {
    const vw = video.videoWidth || 720;
    const vh = video.videoHeight || 960;
    const maxDim = 1080;
    const scale = Math.min(1, maxDim / Math.max(vw, vh));
    const outW = Math.max(1, Math.round(vw * scale));
    const outH = Math.max(1, Math.round(vh * scale));
    canvas.width = outW;
    canvas.height = outH;
    const ctx = canvas.getContext('2d');
    ctx.save();
    if (mirror) {
      ctx.translate(outW, 0);
      ctx.scale(-1, 1);
    }
    ctx.drawImage(video, 0, 0, outW, outH);
    ctx.restore();
    canvas.toBlob((blob) => resolve(blob), 'image/jpeg', 0.85);
  });
}

function extractFaceMetrics(result, video, stageW, stageH, ovalTop, ovalH, useFrontCamera) {
  const landmarks = result?.faceLandmarks?.[0];
  if (!landmarks || landmarks.length < 400) return null;

  let minX = 1;
  let maxX = 0;
  let minY = 1;
  let maxY = 0;
  for (let i = 0; i < landmarks.length; i += 1) {
    const pt = landmarks[i];
    if (pt.x < minX) minX = pt.x;
    if (pt.x > maxX) maxX = pt.x;
    if (pt.y < minY) minY = pt.y;
    if (pt.y > maxY) maxY = pt.y;
  }

  const vidW = video.videoWidth || 720;
  const vidH = video.videoHeight || 960;
  const rawWidthFrac = maxX - minX;
  const rawBoxW = rawWidthFrac * vidW;
  const rawCxNorm = useFrontCamera ? (1 - (minX + maxX) * 0.5) : ((minX + maxX) * 0.5);
  const rawCyNorm = (minY + maxY) * 0.5;

  // Map raw video coordinates into unzoomed 3:4 aperture-centered stage (where oval center == 0.50, 0.50)
  const scale = (stageW > 1 && stageH > 1) ? Math.max(stageW / vidW, stageH / vidH) : 1;
  const leftOff = (stageW - vidW * scale) * 0.5;
  const topOff = (stageH - vidH * scale) * 0.5;
  const widthFrac = stageW > 1 ? (rawBoxW * scale) / stageW : rawWidthFrac;
  const cxNorm = stageW > 1 ? (leftOff + rawCxNorm * vidW * scale) / stageW : rawCxNorm;
  const cyNorm = stageH > 1 ? (topOff + rawCyNorm * vidH * scale) / stageH : rawCyNorm;

  const inOvalZone = cxNorm >= 0.16 && cxNorm <= 0.84 && cyNorm >= 0.18 && cyNorm <= 0.82;

  // 3D geometric yaw, pitch & roll from canonical landmarks
  const nose = landmarks[1];
  const leftCheek = landmarks[234];
  const rightCheek = landmarks[454];
  const forehead = landmarks[10];
  const chin = landmarks[152];
  const eyeOuterL = landmarks[33];
  const eyeOuterR = landmarks[263];

  const faceSpanX = Math.max(1e-4, Math.hypot(rightCheek.x - leftCheek.x, rightCheek.y - leftCheek.y));
  const midCheekX = (leftCheek.x + rightCheek.x) * 0.5;
  const rawYawDeg = ((nose.x - midCheekX) / faceSpanX) * 74;
  const yawDeg = useFrontCamera ? -rawYawDeg : rawYawDeg;

  const faceSpanY = Math.max(1e-4, Math.hypot(chin.x - forehead.x, chin.y - forehead.y));
  const noseRatioY = (nose.y - forehead.y) / faceSpanY;
  const pitchOk = noseRatioY >= 0.18 && noseRatioY <= 0.88;
  const rollDeg = (Math.atan2(eyeOuterR.y - eyeOuterL.y, Math.max(1e-4, Math.abs(eyeOuterR.x - eyeOuterL.x))) * 180) / Math.PI;
  const postureOk = pitchOk && Math.abs(rollDeg) < 38;

  // Eye blink & horizontal gaze blendshapes (enables effortless glance sensitivity)
  let blinkL = 0;
  let blinkR = 0;
  let lookOutL = 0;
  let lookOutR = 0;
  let lookInL = 0;
  let lookInR = 0;
  const cats = result?.faceBlendshapes?.[0]?.categories;
  if (Array.isArray(cats)) {
    for (let i = 0; i < cats.length; i += 1) {
      const c = cats[i];
      if (c.categoryName === 'eyeBlinkLeft') blinkL = c.score;
      else if (c.categoryName === 'eyeBlinkRight') blinkR = c.score;
      else if (c.categoryName === 'eyeLookOutLeft') lookOutL = c.score;
      else if (c.categoryName === 'eyeLookOutRight') lookOutR = c.score;
      else if (c.categoryName === 'eyeLookInLeft') lookInL = c.score;
      else if (c.categoryName === 'eyeLookInRight') lookInR = c.score;
    }
  }
  const rawGaze = ((lookOutR + lookInL) - (lookOutL + lookInR)) * 0.5;
  const gazeDeg = (useFrontCamera ? -rawGaze : rawGaze) * 16;

  const dist2d = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);
  const earL = (dist2d(landmarks[159], landmarks[145]) + dist2d(landmarks[158], landmarks[153])) /
    Math.max(1e-4, 2 * dist2d(landmarks[33], landmarks[133]));
  const earR = (dist2d(landmarks[386], landmarks[374]) + dist2d(landmarks[385], landmarks[380])) /
    Math.max(1e-4, 2 * dist2d(landmarks[263], landmarks[362]));
  const earAvg = (earL + earR) * 0.5;
  const blinkAvg = (blinkL + blinkR) * 0.5;

  let framing = 'ALIGNED';
  if (widthFrac < 0.11) framing = 'TOO_FAR';
  else if (rawWidthFrac > 0.93) framing = 'TOO_CLOSE';
  else if (!inOvalZone) framing = 'OFF_CENTER';
  else if (!postureOk) framing = 'TILTED';

  return {
    framing,
    yawDeg,
    gazeDeg,
    cxNorm,
    cyNorm,
    pitchRatio: noseRatioY,
    earAvg,
    blinkAvg,
    hasEyeLandmarks: true,
  };
}

function extractServerFaceMetrics(srv, video, stageW, stageH, ovalTop, ovalH, useFrontCamera) {
  if (!srv || !srv.has_face || !srv.box || !(srv.img_w > 0) || !(srv.img_h > 0)) return null;

  const minX = srv.box.x / srv.img_w;
  const maxX = (srv.box.x + srv.box.w) / srv.img_w;
  const minY = srv.box.y / srv.img_h;
  const maxY = (srv.box.y + srv.box.h) / srv.img_h;

  const vidW = video.videoWidth || srv.img_w;
  const vidH = video.videoHeight || srv.img_h;
  const rawWidthFrac = srv.box.w / srv.img_w;
  const rawBoxW = rawWidthFrac * vidW;
  const rawCxNorm = useFrontCamera ? (1 - (minX + maxX) * 0.5) : ((minX + maxX) * 0.5);
  const rawCyNorm = (minY + maxY) * 0.5;

  const scale = (stageW > 1 && stageH > 1) ? Math.max(stageW / vidW, stageH / vidH) : 1;
  const leftOff = (stageW - vidW * scale) * 0.5;
  const topOff = (stageH - vidH * scale) * 0.5;
  const widthFrac = stageW > 1 ? (rawBoxW * scale) / stageW : rawWidthFrac;
  const cxNorm = stageW > 1 ? (leftOff + rawCxNorm * vidW * scale) / stageW : rawCxNorm;
  const cyNorm = stageH > 1 ? (topOff + rawCyNorm * vidH * scale) / stageH : rawCyNorm;

  const inOvalZone = cxNorm >= 0.16 && cxNorm <= 0.84 && cyNorm >= 0.18 && cyNorm <= 0.82;

  const rawYaw = Number(srv.raw_yaw_deg || 0);
  const yawDeg = useFrontCamera ? -rawYaw : rawYaw;
  const pitchRatio = Number(srv.pitch_ratio ?? 0.54);
  const rollDeg = Number(srv.roll_deg || 0);
  const postureOk = pitchRatio >= 0.16 && pitchRatio <= 0.88 && Math.abs(rollDeg) < 38;

  let framing = 'ALIGNED';
  if (widthFrac < 0.11) framing = 'TOO_FAR';
  else if (rawWidthFrac > 0.93) framing = 'TOO_CLOSE';
  else if (!inOvalZone) framing = 'OFF_CENTER';
  else if (!postureOk) framing = 'TILTED';

  return {
    framing,
    yawDeg,
    gazeDeg: 0,
    cxNorm,
    cyNorm,
    pitchRatio,
    earAvg: 0,
    blinkAvg: 0,
    hasEyeLandmarks: false,
  };
}

async function runBiometricCameraModal({ mode, punchLabel = '', verifyOnServer = null }) {
  const dlg = document.getElementById('cameraDialog');
  const video = document.getElementById('camVideo');
  const captureCanvas = document.getElementById('camCanvas');
  const hudCanvas = document.getElementById('camHudCanvas');
  const centerBadge = document.getElementById('camCenterBadge');
  const cancelBtn = document.getElementById('camCancelBtn');
  const flipBtn = document.getElementById('camFlipBtn');
  const headerDot = document.getElementById('camHeaderDot');
  const topTitle = document.getElementById('camTopTitle');
  const permCard = document.getElementById('camPermCard');
  const permOrb = document.getElementById('camPermOrb');
  const permTitle = document.getElementById('camPermTitle');
  const permDesc = document.getElementById('camPermDesc');
  const fileFallback = document.getElementById('camFileFallback');
  const consoleEl = document.getElementById('camConsole');
  const telemetryLabel = document.getElementById('camTelemetryLabel');
  const telemetryRight = document.getElementById('camTelemetryRight');
  const stepsRow = document.getElementById('camStepsRow');
  const scannerOrb = document.getElementById('camScannerOrb');
  const promptTitleEl = document.getElementById('camPromptTitle');
  const promptSubtitleEl = document.getElementById('camPromptSubtitle');
  const retryBtn = document.getElementById('camRetryBtn');
  const footerWrap = document.getElementById('camFooterWrap');
  const manualStepBtn = document.getElementById('camManualStepBtn');
  const selfieShutterWrap = document.getElementById('camSelfieShutterWrap');
  const shutterBtn = document.getElementById('camShutterBtn');

  topTitle.textContent = mode === 'enroll'
    ? 'Registrasi Biometrik Wajah'
    : mode === 'verify'
      ? `Verifikasi Biometrik · ${punchLabel}`
      : 'Dokumentasi Foto Presensi';

  permOrb.innerHTML = BIOMETRIC_ORB_SVGS.FACE_RETICLE;
  fileFallback.value = '';

  let useFrontCamera = true;
  let stream = null;
  let cameraReady = false;
  let cameraBlocked = false;
  let rafId = 0;
  let fallbackTimer = 0;
  let landmarker = biometricLandmarkerInstance;
  let landmarkerUnavailable = false;
  let usingServerPose = false;
  let serverProbeInFlight = false;
  let serverDetectErrorStreak = 0;
  let localZeroFaceStreak = 0;
  let lastLocalFaceMs = 0;
  let lastServerFaceMs = 0;
  let lastServerProbeStartMs = 0;
  let lastServerApplyMs = 0;

  // Offscreen 2D canvases for local MediaPipe & compact Server YuNet frame probes
  const detCanvas = document.createElement('canvas');
  const detCtx = detCanvas.getContext('2d', { willReadFrequently: true });
  const srvCanvas = document.createElement('canvas');
  const srvCtx = srvCanvas.getContext('2d');

  // Biometric state machine (Instant Apple Face ID Engine)
  let enrollIdx = 0;
  let verifyIdx = 0;
  let framingState = 'NO_FACE';
  let isAligned = false;
  let holdMs = 0;
  let liveValidFrames = 0;
  let firstYawSign = 0;
  let baselineYaw = 0;
  let baselineCx = 0.5;
  let baselineGaze = 0;
  let baselinePitch = 0.54;
  let baselineEar = 0.24;
  let baselineBlink = 0.08;
  let sawEyeClose = false;
  let capturedLock = false;
  let detectErrorStreak = 0;
  let ringProgress = 0;
  let animatedProgress = 0;
  let lockPulseMs = 0;
  let currentRingRgb = [...BIOMETRIC_COLORS.blue.rgb];
  const pulseHaptic = (ms = 14) => {
    try { navigator.vibrate?.(ms); } catch {}
  };

  let frontBlob = null;
  let leftBlob = null;
  let rightBlob = null;
  let verifyResultData = null;

  let isCheckingIdentity = false;
  let isSuccess = false;
  let rejectMessage = null;
  let lastFrameMs = performance.now();
  let lastDetectWallMs = 0;
  let lastUiKey = '';

  const stopStream = () => {
    if (stream) stream.getTracks().forEach((tr) => tr.stop());
    stream = null;
    video.srcObject = null;
  };

  const computeOvalRect = (vw, vh) => {
    const oW = Math.min(vw * 0.72, 266);
    const oH = oW * 1.24;
    const consoleH = consoleEl && !consoleEl.hidden ? consoleEl.offsetHeight : 200;
    const idealTop = Math.max(vh * 0.155, 88);
    const maxSafeTop = Math.max(64, vh - consoleH - oH - 18);
    const ovalTop = Math.min(idealTop, maxSafeTop);
    const ovalLeft = (vw - oW) * 0.5;
    const cy = ovalTop + oH * 0.5;
    const stageW = vw;
    const stageH = Math.max(Math.round(vw * (4 / 3)), Math.round(oH + 48));
    const stageTop = Math.round(cy - stageH * 0.5);
    return { oW, oH, ovalLeft, ovalTop, cx: vw * 0.5, cy, stageW, stageH, stageTop };
  };

  const syncConsoleDom = () => {
    const isRejected = Boolean(rejectMessage);
    let activeColor = BIOMETRIC_COLORS.blue;
    let pTitle = '';
    let pSub = '';

    if (isRejected) {
      pTitle = 'Verifikasi Identitas Belum Sesuai';
      pSub = rejectMessage || 'Pastikan pencahayaan merata dan wajah menghadap lurus tanpa penutup.';
      activeColor = BIOMETRIC_COLORS.red;
    } else if (isCheckingIdentity) {
      pTitle = 'Memproses Otentikasi Biometrik...';
      pSub = 'Memvalidasi kecocokan profil wajah terenkripsi pada server';
      activeColor = BIOMETRIC_COLORS.blue;
    } else {
      const pr = resolveBiometricPrompt({
        mode,
        isSuccess,
        framing: framingState,
        enrollIdx,
        verifyIdx,
        usingServerPose,
      });
      pTitle = pr.title;
      pSub = pr.subtitle;
      activeColor = pr.color;
    }

    const glyphKey = isRejected
      ? 'REJECT'
      : isSuccess
        ? 'SUCCESS'
        : (mode === 'verify' && verifyIdx === 1 && framingState === 'ALIGNED')
          ? 'LIVENESS_EYE'
          : 'FACE_RETICLE';

    const tLabel = isRejected
      ? 'VERIFIKASI TIDAK SESUAI'
      : isSuccess
        ? 'BIOMETRIK TERVERIFIKASI'
        : isCheckingIdentity
          ? 'OTENTIKASI BIOMETRIK'
          : (mode === 'verify' && verifyIdx === 1)
            ? 'VALIDASI KEASLIAN'
            : mode === 'selfie'
              ? 'DOKUMENTASI PRESENSI'
              : isAligned
                ? 'MENGUNCI DATA BIOMETRIK'
                : 'SISTEM BIOMETRIK AI';

    const pctInt = Math.max(0, Math.min(100, Math.round(animatedProgress * 100)));
    const tRight = mode === 'enroll'
      ? `TAHAP ${enrollIdx + 1}/3 · ${pctInt}%`
      : mode === 'verify'
        ? `TAHAP ${verifyIdx + 1}/2 · ${pctInt}%`
        : 'SIAP';

    telemetryRight.textContent = tRight;

    const autoDetectUnavailable = landmarkerUnavailable && serverDetectErrorStreak >= 4;
    const hasLm = Boolean(landmarker);
    const uiKey = `${tLabel}|${pTitle}|${pSub}|${glyphKey}|${activeColor.hex}|${enrollIdx}|${verifyIdx}|${isSuccess}|${isRejected}|${isCheckingIdentity}|${cameraBlocked}|${cameraReady}|${hasLm}|${autoDetectUnavailable}|${usingServerPose}`;
    if (uiKey === lastUiKey) return activeColor;
    lastUiKey = uiKey;

    headerDot.style.backgroundColor = activeColor.hex;
    consoleEl.style.setProperty('--cam-tint', activeColor.hex);
    consoleEl.style.setProperty('--cam-tint-rgb', activeColor.rgb.join(', '));
    telemetryLabel.textContent = tLabel;
    scannerOrb.innerHTML = BIOMETRIC_ORB_SVGS[glyphKey];
    promptTitleEl.textContent = pTitle;
    promptSubtitleEl.textContent = pSub;
    retryBtn.hidden = !isRejected;

    if (mode === 'selfie') {
      stepsRow.hidden = true;
      footerWrap.hidden = true;
      selfieShutterWrap.hidden = cameraBlocked;
    } else {
      stepsRow.hidden = false;
      footerWrap.hidden = false;
      selfieShutterWrap.hidden = true;
      const metaList = mode === 'enroll' ? ENROLL_STEPS_META : VERIFY_STEPS_META;
      const curIdx = mode === 'enroll' ? enrollIdx : verifyIdx;
      const checkSvg = `<svg viewBox="0 0 24 24" width="12" height="12" fill="none" stroke="currentColor" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round"><path d="m5 12.5 4.5 4.5L19 7.5"/></svg>`;
      stepsRow.innerHTML = metaList.map((st, idx) => {
        const done = idx < curIdx || isSuccess;
        const active = idx === curIdx && !isSuccess;
        const cls = done ? 'cam-step-node done' : active ? 'cam-step-node active' : 'cam-step-node';
        const conn = idx < metaList.length - 1
          ? `<span class="cam-step-conn ${done ? 'lit' : ''}"></span>`
          : '';
        return `
          <div class="${cls}">
            ${done ? checkSvg : `<span class="cam-step-num">${st.num}</span>`}
            <span class="cam-step-text">${st.pill}</span>
          </div>
          ${conn}
        `;
      }).join('');

      manualStepBtn.hidden = !(autoDetectUnavailable && cameraReady && !isCheckingIdentity && !isSuccess && !isRejected);
      if (!manualStepBtn.hidden) {
        manualStepBtn.textContent = mode === 'enroll'
          ? `Ambil Tahap ${enrollIdx + 1}/3`
          : 'Ambil & Verifikasi';
      }
    }

    if (cameraBlocked) {
      permCard.hidden = false;
      consoleEl.hidden = true;
      centerBadge.hidden = true;
      hudCanvas.hidden = true;
    } else {
      permCard.hidden = true;
      consoleEl.hidden = false;
      hudCanvas.hidden = false;
      if (isCheckingIdentity) {
        centerBadge.hidden = false;
        centerBadge.innerHTML = `<div class="cam-center-spinner"></div>`;
      } else if (isRejected) {
        centerBadge.hidden = false;
        centerBadge.innerHTML = `<div class="cam-center-circle err"><svg viewBox="0 0 24 24" width="38" height="38" fill="none" stroke="#FFF" stroke-width="2.6" stroke-linecap="round"><path d="M17 7 7 17M7 7l10 10"/></svg></div>`;
      } else if (isSuccess) {
        centerBadge.hidden = false;
        centerBadge.innerHTML = `<div class="cam-center-circle ok"><svg viewBox="0 0 24 24" width="38" height="38" fill="none" stroke="#FFF" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round"><path d="m5.5 12.5 4.5 4.5 8.5-9"/></svg></div>`;
      } else {
        centerBadge.hidden = true;
        centerBadge.innerHTML = '';
      }
    }

    return activeColor;
  };

  return new Promise((resolve) => {
    let settled = false;

    const cleanupAndResolve = (payload) => {
      if (settled) return;
      settled = true;
      if (rafId) cancelAnimationFrame(rafId);
      if (fallbackTimer) clearTimeout(fallbackTimer);
      stopStream();
      cancelBtn.removeEventListener('click', onCancel);
      flipBtn.removeEventListener('click', onFlip);
      shutterBtn.removeEventListener('click', onManualAction);
      manualStepBtn.removeEventListener('click', onManualAction);
      retryBtn.removeEventListener('click', onRetry);
      fileFallback.removeEventListener('change', onFileFallback);
      dlg.removeEventListener('close', onDialogClose);
      if (dlg.open) dlg.close();
      resolve(payload);
    };

    const triggerVerifyCheck = async (blob) => {
      if (!verifyOnServer) {
        ringProgress = 1;
        isSuccess = true;
        setTimeout(() => cleanupAndResolve({ blob, verifyData: null }), 650);
        return;
      }
      isCheckingIdentity = true;
      rejectMessage = null;
      syncConsoleDom();
      try {
        const vData = await verifyOnServer(blob);
        isCheckingIdentity = false;
        if (vData && vData.allow_attendance === false) {
          ringProgress = 0;
          rejectMessage = vData.message || 'Wajah tidak sesuai dengan profil terdaftar.';
          capturedLock = false;
          syncConsoleDom();
          return;
        }
        verifyResultData = vData;
        ringProgress = 1;
        isSuccess = true;
        syncConsoleDom();
        setTimeout(() => cleanupAndResolve({ blob, verifyData: verifyResultData }), 650);
      } catch (err) {
        isCheckingIdentity = false;
        ringProgress = 0;
        rejectMessage = err?.message || 'Gagal memvalidasi biometrik wajah ke server.';
        capturedLock = false;
        syncConsoleDom();
      }
    };

    const advanceManualOrFallbackBlob = async (blob) => {
      if (!blob) return;
      if (mode === 'selfie') {
        cleanupAndResolve({ blob });
        return;
      }
      if (mode === 'verify') {
        capturedLock = true;
        ringProgress = 0.92;
        await triggerVerifyCheck(blob);
        return;
      }
      if (enrollIdx === 0) {
        frontBlob = blob;
        enrollIdx = 1;
        ringProgress = 0.34;
        syncConsoleDom();
      } else if (enrollIdx === 1) {
        leftBlob = blob;
        enrollIdx = 2;
        ringProgress = 0.67;
        syncConsoleDom();
      } else {
        rightBlob = blob;
        capturedLock = true;
        ringProgress = 1;
        isSuccess = true;
        syncConsoleDom();
        setTimeout(() => cleanupAndResolve({ frontBlob: frontBlob || blob, leftBlob, rightBlob }), 700);
      }
    };

    const onCancel = () => cleanupAndResolve(null);
    const onDialogClose = () => cleanupAndResolve(null);

    const onRetry = () => {
      rejectMessage = null;
      verifyIdx = 0;
      holdMs = 0;
      liveValidFrames = 0;
      sawEyeClose = false;
      ringProgress = 0;
      capturedLock = false;
      syncConsoleDom();
    };

    const onManualAction = async () => {
      if (!cameraReady || isCheckingIdentity || isSuccess) return;
      const blob = await captureVideoJpegBlob(video, captureCanvas, useFrontCamera);
      await advanceManualOrFallbackBlob(blob);
    };

    const onFileFallback = async () => {
      const f = fileFallback.files?.[0];
      fileFallback.value = '';
      if (!f) return;
      await advanceManualOrFallbackBlob(f);
    };

    const startCameraStream = async () => {
      stopStream();
      cameraReady = false;
      if (!navigator.mediaDevices?.getUserMedia) {
        cameraBlocked = true;
        permTitle.textContent = 'Kamera Langsung Tidak Tersedia';
        permDesc.textContent = 'Gunakan kamera perangkat di bawah untuk melanjutkan.';
        syncConsoleDom();
        return;
      }
      try {
        try {
          stream = await navigator.mediaDevices.getUserMedia({
            video: {
              facingMode: useFrontCamera ? 'user' : 'environment',
              width: { ideal: 960 },
              height: { ideal: 720 },
              aspectRatio: { ideal: 1.333333 },
            },
            audio: false,
          });
        } catch {
          stream = await navigator.mediaDevices.getUserMedia({
            video: { facingMode: useFrontCamera ? 'user' : 'environment' },
            audio: false,
          });
        }
        const vTrack = stream.getVideoTracks?.()[0];
        if (vTrack?.getCapabilities && vTrack?.applyConstraints) {
          try {
            const caps = vTrack.getCapabilities();
            if (caps?.zoom && typeof caps.zoom.min === 'number') {
              await vTrack.applyConstraints({ advanced: [{ zoom: caps.zoom.min }] });
            }
          } catch {}
        }
        video.classList.toggle('unmirrored', !useFrontCamera);
        video.srcObject = stream;
        await video.play();
        cameraReady = true;
        cameraBlocked = false;
        holdMs = 0;
        syncConsoleDom();
      } catch {
        cameraBlocked = true;
        permTitle.textContent = 'Akses Kamera Diperlukan';
        permDesc.textContent = 'Izin kamera diblokir · Izinkan akses kamera pada browser atau gunakan Kamera Perangkat di bawah.';
        syncConsoleDom();
      }
    };

    const onFlip = () => {
      useFrontCamera = !useFrontCamera;
      startCameraStream();
    };

    cancelBtn.addEventListener('click', onCancel);
    flipBtn.addEventListener('click', onFlip);
    shutterBtn.addEventListener('click', onManualAction);
    manualStepBtn.addEventListener('click', onManualAction);
    retryBtn.addEventListener('click', onRetry);
    fileFallback.addEventListener('change', onFileFallback);
    dlg.addEventListener('close', onDialogClose);

    dlg.showModal();
    syncConsoleDom();
    startCameraStream();

    if (mode !== 'selfie') {
      fallbackTimer = window.setTimeout(() => {
        if (!landmarker) {
          landmarkerUnavailable = true;
          syncConsoleDom();
        }
      }, 4500);

      warmBiometricLandmarker()
        .then((lm) => {
          landmarker = lm;
          landmarkerUnavailable = false;
          if (fallbackTimer) clearTimeout(fallbackTimer);
          syncConsoleDom();
        })
        .catch(() => {
          landmarkerUnavailable = true;
          syncConsoleDom();
        });
    }

    const renderHudLoop = (nowMs) => {
      if (settled) return;
      const dt = Math.min(120, Math.max(1, nowMs - lastFrameMs));
      lastFrameMs = nowMs;

      const vw = hudCanvas.clientWidth || window.innerWidth;
      const vh = hudCanvas.clientHeight || window.innerHeight;
      const dpr = Math.min(window.devicePixelRatio || 1, 2.5);
      const targetW = Math.max(1, Math.round(vw * dpr));
      const targetH = Math.max(1, Math.round(vh * dpr));
      if (hudCanvas.width !== targetW || hudCanvas.height !== targetH) {
        hudCanvas.width = targetW;
        hudCanvas.height = targetH;
      }

      const { oW, oH, ovalLeft, ovalTop, cx, cy, stageW, stageH, stageTop } = computeOvalRect(vw, vh);
      const wantTopPx = `${stageTop}px`;
      const wantHPx = `${stageH}px`;
      if (video.style.top !== wantTopPx) video.style.top = wantTopPx;
      if (video.style.height !== wantHPx) video.style.height = wantHPx;
      if (!centerBadge.hidden) {
        centerBadge.style.top = `${Math.round(cy)}px`;
      }

      const applyBiometricObservation = (metrics, obsDt) => {
        if (settled || capturedLock || isCheckingIdentity || isSuccess || rejectMessage) return;

        if (!metrics) {
          framingState = 'NO_FACE';
          isAligned = false;
          holdMs = Math.max(0, holdMs - obsDt * 0.35);
          if (mode === 'verify' && verifyIdx === 0) {
            ringProgress = Math.max(0, Math.min(0.54, (holdMs / 170) * 0.54));
          } else if (mode === 'enroll' && enrollIdx === 0) {
            ringProgress = Math.max(0, Math.min(0.33, (holdMs / 240) * 0.33));
          }
          return;
        }

        framingState = metrics.framing;
        const insideOval = metrics.framing === 'ALIGNED';
        const yaw = metrics.yawDeg;
        const cxVal = metrics.cxNorm ?? 0.5;
        const gazeVal = metrics.gazeDeg ?? 0;

        if (mode === 'verify') {
          // Instant iOS Face ID Direct Unlock: glance at screen (~280ms across >= 3 live frames) -> auto-verify!
          const naturalAngle = insideOval && Math.abs(yaw) < 26;
          isAligned = naturalAngle;
          if (!naturalAngle) {
            holdMs = Math.max(0, holdMs - obsDt * 0.35);
            if (verifyIdx === 0) {
              ringProgress = Math.max(0, Math.min(0.54, (holdMs / 170) * 0.54));
            }
            return;
          }

          liveValidFrames += 1;
          holdMs += obsDt;

          if (verifyIdx === 0) {
            ringProgress = Math.max(0, Math.min(0.56, (holdMs / 160) * 0.56));
            if (holdMs >= 160) {
              verifyIdx = 1;
              lockPulseMs = performance.now();
              pulseHaptic(10);
            }
          } else {
            ringProgress = 0.56 + Math.max(0, Math.min(0.40, ((holdMs - 160) / 130) * 0.40));
            if (holdMs >= 280 && liveValidFrames >= 3) {
              capturedLock = true;
              ringProgress = 0.98;
              lockPulseMs = performance.now();
              pulseHaptic(18);
              captureVideoJpegBlob(video, captureCanvas, useFrontCamera).then((blob) => {
                if (blob && !settled) triggerVerifyCheck(blob);
              });
            }
          }
        } else if (mode === 'enroll') {
          // Continuous Apple Face ID 3-Angle Sweep (progressive tick lock, close-up & gaze-assisted)
          if (enrollIdx === 0) {
            const ok = insideOval && Math.abs(yaw) < 22;
            isAligned = ok;
            if (ok) {
              baselineYaw = holdMs === 0 ? yaw : (baselineYaw * 0.70 + yaw * 0.30);
              baselineCx = holdMs === 0 ? cxVal : (baselineCx * 0.70 + cxVal * 0.30);
              baselineGaze = holdMs === 0 ? gazeVal : (baselineGaze * 0.70 + gazeVal * 0.30);
              holdMs += obsDt;
            } else {
              holdMs = Math.max(0, holdMs - obsDt * 0.30);
            }
            ringProgress = Math.max(0, Math.min(0.33, (holdMs / 240) * 0.33));
            if (holdMs >= 240) {
              holdMs = 0;
              enrollIdx = 1;
              ringProgress = 0.34;
              lockPulseMs = performance.now();
              pulseHaptic(14);
              captureVideoJpegBlob(video, captureCanvas, useFrontCamera).then((b) => { frontBlob = b; });
            }
          } else if (enrollIdx === 1) {
            const effectiveTurn = (yaw - baselineYaw) + (cxVal - baselineCx) * 42 + (gazeVal - baselineGaze) * 0.85;
            const turned = insideOval && Math.abs(effectiveTurn) >= 3.8;
            isAligned = insideOval;
            if (turned) {
              holdMs += obsDt;
            } else if (insideOval && Math.abs(effectiveTurn) >= 1.8) {
              holdMs += obsDt * 0.35;
            } else {
              holdMs = Math.max(0, holdMs - obsDt * 0.18);
            }
            ringProgress = 0.34 + Math.max(0, Math.min(0.32, (holdMs / 210) * 0.32));
            if (holdMs >= 210) {
              firstYawSign = effectiveTurn >= 0 ? 1 : -1;
              holdMs = 0;
              enrollIdx = 2;
              ringProgress = 0.67;
              lockPulseMs = performance.now();
              pulseHaptic(14);
              captureVideoJpegBlob(video, captureCanvas, useFrontCamera).then((b) => { leftBlob = b; });
            }
          } else {
            const effectiveTurn = (yaw - baselineYaw) + (cxVal - baselineCx) * 42 + (gazeVal - baselineGaze) * 0.85;
            const oppMetric = -(effectiveTurn * firstYawSign);
            const oppTurned = insideOval && oppMetric >= 3.2;
            isAligned = insideOval;
            if (oppTurned) {
              holdMs += obsDt;
            } else if (insideOval && oppMetric >= 1.2) {
              holdMs += obsDt * 0.35;
            } else {
              holdMs = Math.max(0, holdMs - obsDt * 0.18);
            }
            ringProgress = 0.67 + Math.max(0, Math.min(0.33, (holdMs / 210) * 0.33));
            if (holdMs >= 210) {
              capturedLock = true;
              ringProgress = 1;
              isSuccess = true;
              lockPulseMs = performance.now();
              pulseHaptic(22);
              captureVideoJpegBlob(video, captureCanvas, useFrontCamera).then((rb) => {
                rightBlob = rb;
                const fb = frontBlob || rb;
                setTimeout(() => {
                  if (!settled) cleanupAndResolve({ frontBlob: fb, leftBlob, rightBlob: rb });
                }, 520);
              });
            }
          }
        }
      };

      const canScanFrame =
        mode !== 'selfie' &&
        cameraReady &&
        !capturedLock &&
        !isCheckingIdentity &&
        !isSuccess &&
        !rejectMessage &&
        video.readyState >= 2 &&
        video.videoWidth > 0;

      // Engine A: Local MediaPipe 3D FaceLandmarker (~24 FPS instant Face ID cadence)
      if (canScanFrame && landmarker && nowMs - lastDetectWallMs >= 42) {
        const detectDt = Math.min(160, Math.max(16, nowMs - (lastDetectWallMs || (nowMs - 42))));
        lastDetectWallMs = nowMs;
        try {
          const vidW = video.videoWidth;
          const vidH = video.videoHeight;
          const detW = 320;
          const detH = Math.max(240, Math.round((320 * vidH) / Math.max(1, vidW)));
          if (detCanvas.width !== detW || detCanvas.height !== detH) {
            detCanvas.width = detW;
            detCanvas.height = detH;
          }
          detCtx.drawImage(video, 0, 0, detW, detH);
          const centerPx = detCtx.getImageData(detW >> 1, detH >> 1, 1, 1).data;
          if (centerPx[3] === 0) {
            rafId = requestAnimationFrame(renderHudLoop);
            return;
          }

          const res = landmarker.detect(detCanvas);
          detectErrorStreak = 0;
          const metrics = extractFaceMetrics(res, video, stageW, stageH, ovalTop, oH, useFrontCamera);

          if (metrics) {
            lastLocalFaceMs = nowMs;
            localZeroFaceStreak = 0;
            usingServerPose = false;
            applyBiometricObservation(metrics, detectDt);
          } else {
            localZeroFaceStreak += 1;
            // Do not overwrite active Server YuNet tracking if local WebGL returned 0 faces
            if (nowMs - lastServerFaceMs >= 900) {
              applyBiometricObservation(null, detectDt);
            }
          }
        } catch {
          detectErrorStreak += 1;
          if (detectErrorStreak >= 3) {
            try { landmarker.close?.(); } catch {}
            biometricLandmarkerInstance = null;
            biometricLandmarkerPromise = null;
            landmarker = null;
            landmarkerUnavailable = true;
            syncConsoleDom();
          }
        }
      }

      // Engine B: Instant Server YuNet ONNX Pose Stream (~4.5 FPS, zero WebGL/CDN dependency)
      // Fires immediately while WASM loads OR whenever local WebGL fails / misses face on iOS Safari
      if (
        canScanFrame &&
        !serverProbeInFlight &&
        nowMs - lastServerProbeStartMs >= 150 &&
        (!landmarker || nowMs - lastLocalFaceMs >= 360)
      ) {
        serverProbeInFlight = true;
        lastServerProbeStartMs = nowMs;
        const vidW = video.videoWidth;
        const vidH = video.videoHeight;
        const srvW = 288;
        const srvH = Math.max(216, Math.round((288 * vidH) / Math.max(1, vidW)));
        if (srvCanvas.width !== srvW || srvCanvas.height !== srvH) {
          srvCanvas.width = srvW;
          srvCanvas.height = srvH;
        }
        srvCtx.drawImage(video, 0, 0, srvW, srvH);
        srvCanvas.toBlob(async (frameBlob) => {
          try {
            if (!frameBlob || settled || capturedLock || isCheckingIdentity || isSuccess || rejectMessage) return;
            const fd = new FormData();
            fd.append('photo', frameBlob, 'frame.jpg');
            const resp = await apiRequest('/face/detect-frame', { method: 'POST', body: fd, timeoutMs: 3500 });
            serverDetectErrorStreak = 0;
            const doneMs = performance.now();
            if (settled || capturedLock || isCheckingIdentity || isSuccess || rejectMessage) return;
            if (doneMs - lastLocalFaceMs < 380) return;

            const srvDt = Math.min(360, Math.max(130, doneMs - (lastServerApplyMs || (doneMs - 210))));
            lastServerApplyMs = doneMs;
            const curVw = hudCanvas.clientWidth || window.innerWidth;
            const curVh = hudCanvas.clientHeight || window.innerHeight;
            const curOval = computeOvalRect(curVw, curVh);
            const srvMetrics = extractServerFaceMetrics(
              resp?.data,
              video,
              curOval.stageW,
              curOval.stageH,
              curOval.ovalTop,
              curOval.oH,
              useFrontCamera
            );

            if (srvMetrics) {
              lastServerFaceMs = doneMs;
              usingServerPose = true;
              // If Server YuNet sees a clear face while local WebGL saw 0 faces repeatedly, retire broken local WebGL
              if (landmarker && localZeroFaceStreak >= 3) {
                landmarker = null;
                landmarkerUnavailable = true;
              }
              applyBiometricObservation(srvMetrics, srvDt);
            } else if (doneMs - lastLocalFaceMs >= 480) {
              applyBiometricObservation(null, srvDt);
            }
          } catch {
            serverDetectErrorStreak += 1;
          } finally {
            serverProbeInFlight = false;
          }
        }, 'image/jpeg', 0.68);
      }

      // Smooth progress & ring color interpolation (matching Compose tween(220/240))
      const progAlpha = 1 - Math.exp(-dt / 95);
      animatedProgress += (ringProgress - animatedProgress) * progAlpha;

      const isRejected = Boolean(rejectMessage);
      const targetColor = isRejected
        ? BIOMETRIC_COLORS.red
        : isSuccess
          ? BIOMETRIC_COLORS.emerald
          : isCheckingIdentity
            ? BIOMETRIC_COLORS.blue
            : mode === 'selfie'
              ? BIOMETRIC_COLORS.emerald
              : isAligned
                ? BIOMETRIC_COLORS.emerald
                : framingState === 'NO_FACE'
                  ? BIOMETRIC_COLORS.blue
                  : BIOMETRIC_COLORS.amber;

      const colAlpha = 1 - Math.exp(-dt / 110);
      currentRingRgb[0] += (targetColor.rgb[0] - currentRingRgb[0]) * colAlpha;
      currentRingRgb[1] += (targetColor.rgb[1] - currentRingRgb[1]) * colAlpha;
      currentRingRgb[2] += (targetColor.rgb[2] - currentRingRgb[2]) * colAlpha;
      const rInt = Math.round(currentRingRgb[0]);
      const gInt = Math.round(currentRingRgb[1]);
      const bInt = Math.round(currentRingRgb[2]);
      const rgbaRing = (a) => `rgba(${rInt}, ${gInt}, ${bInt}, ${a})`;

      syncConsoleDom();

      // Draw 1:1 Android Precision Biometric Optical Aperture + 64-Tick Ring + Laser Curtain
      if (!cameraBlocked) {
        const ctx = hudCanvas.getContext('2d');
        ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
        ctx.clearRect(0, 0, vw, vh);

        const rxOval = oW * 0.5;
        const ryOval = oH * 0.5;

        // 1. Deep obsidian scrim outside oval aperture
        ctx.beginPath();
        ctx.rect(0, 0, vw, vh);
        ctx.ellipse(cx, cy, rxOval, ryOval, 0, 0, Math.PI * 2);
        ctx.fillStyle = 'rgba(6, 11, 22, 0.97)';
        ctx.fill('evenodd');

        // 2. Soft ambient radial biometric halo around aperture (clipped outside oval)
        ctx.save();
        ctx.beginPath();
        ctx.rect(0, 0, vw, vh);
        ctx.ellipse(cx, cy, rxOval, ryOval, 0, 0, Math.PI * 2);
        ctx.clip('evenodd');
        const haloRadius = Math.max(oW, oH) * 0.76;
        const haloGrad = ctx.createRadialGradient(cx, cy, Math.min(rxOval, ryOval) * 0.75, cx, cy, haloRadius);
        haloGrad.addColorStop(0, rgbaRing(0.20));
        haloGrad.addColorStop(0.55, rgbaRing(0.06));
        haloGrad.addColorStop(1, rgbaRing(0));
        ctx.fillStyle = haloGrad;
        ctx.fillRect(cx - haloRadius, cy - haloRadius, haloRadius * 2, haloRadius * 2);
        ctx.restore();

        // 3. Inside-aperture clipped HUD overlays (vignette + volumetric laser curtain)
        ctx.save();
        ctx.beginPath();
        ctx.ellipse(cx, cy, rxOval, ryOval, 0, 0, Math.PI * 2);
        ctx.clip();

        const vigGrad = ctx.createRadialGradient(cx, cy, ryOval * 0.25, cx, cy, oH * 0.56);
        vigGrad.addColorStop(0, 'rgba(0, 0, 0, 0)');
        vigGrad.addColorStop(1, 'rgba(0, 0, 0, 0.20)');
        ctx.fillStyle = vigGrad;
        ctx.fillRect(ovalLeft, ovalTop, oW, oH);

        if (mode !== 'selfie' && !isSuccess && !isRejected) {
          // 2100ms back-and-forth linear sweep (0.07 <-> 0.93)
          const cycle = (nowMs % 4200) / 2100;
          const tri = cycle <= 1 ? cycle : (2 - cycle);
          const sweepFraction = 0.07 + tri * 0.86;
          const lineY = ovalTop + oH * sweepFraction;
          const curtainH = 34;

          const curtainGrad = ctx.createLinearGradient(0, lineY - curtainH, 0, lineY + curtainH);
          curtainGrad.addColorStop(0, rgbaRing(0));
          curtainGrad.addColorStop(0.5, rgbaRing(0.22));
          curtainGrad.addColorStop(1, rgbaRing(0));
          ctx.fillStyle = curtainGrad;
          ctx.fillRect(ovalLeft, lineY - curtainH, oW, curtainH * 2);

          const dy = Math.max(-1, Math.min(1, (lineY - cy) / ryOval));
          const halfChord = (oW * 0.485) * Math.sqrt(Math.max(0, 1 - dy * dy));
          if (halfChord > 8) {
            const beamGrad = ctx.createLinearGradient(cx - halfChord, 0, cx + halfChord, 0);
            beamGrad.addColorStop(0, rgbaRing(0));
            beamGrad.addColorStop(0.25, rgbaRing(0.85));
            beamGrad.addColorStop(0.5, 'rgba(224, 242, 254, 0.95)');
            beamGrad.addColorStop(0.75, rgbaRing(0.85));
            beamGrad.addColorStop(1, rgbaRing(0));
            ctx.beginPath();
            ctx.moveTo(cx - halfChord, lineY);
            ctx.lineTo(cx + halfChord, lineY);
            ctx.strokeStyle = beamGrad;
            ctx.lineWidth = 2;
            ctx.lineCap = 'round';
            ctx.stroke();
          }
        }
        ctx.restore();

        // 4. Crisp inner optical glass rim
        ctx.beginPath();
        ctx.ellipse(cx, cy, rxOval, ryOval, 0, 0, Math.PI * 2);
        ctx.strokeStyle = 'rgba(255, 255, 255, 0.26)';
        ctx.lineWidth = 1.5;
        ctx.stroke();

        if (mode === 'selfie') {
          ctx.beginPath();
          ctx.ellipse(cx, cy, rxOval, ryOval, 0, 0, Math.PI * 2);
          ctx.strokeStyle = BIOMETRIC_COLORS.emerald.hex;
          ctx.lineWidth = 3.5;
          ctx.stroke();
        } else {
          // 5. 4 Sculpted Biometric Corner Reticle Arcs on inner rim
          const bracketAngles = [-58, 32, 122, 212];
          ctx.strokeStyle = rgbaRing(0.88);
          ctx.lineWidth = 3.2;
          ctx.lineCap = 'round';
          for (let b = 0; b < bracketAngles.length; b += 1) {
            const startRad = (bracketAngles[b] * Math.PI) / 180;
            const endRad = ((bracketAngles[b] + 26) * Math.PI) / 180;
            ctx.beginPath();
            ctx.ellipse(cx, cy, rxOval, ryOval, 0, startRad, endRad);
            ctx.stroke();
          }

          // 6. 64-Tick Apple Face ID Precision Normal-Aligned Radial Ring
          const tickCount = 64;
          const gapPx = 9;
          const rx = rxOval + gapPx;
          const ry = ryOval + gapPx;
          const litLen = 11.5;
          const baseLen = 7;
          const orbitPhase = (nowMs % 2600) / 2600;
          const effectiveProg = isRejected ? 1 : Math.max(animatedProgress, isAligned ? 0.06 : 0);

          for (let i = 0; i < tickCount; i += 1) {
            const frac = i / tickCount;
            const theta = -Math.PI * 0.5 + (2 * Math.PI * i) / tickCount;
            const cosT = Math.cos(theta);
            const sinT = Math.sin(theta);
            const px = cx + rx * cosT;
            const py = cy + ry * sinT;

            // True outward ellipse normal so every tick stands 100% perpendicular
            const nxRaw = cosT / rx;
            const nyRaw = sinT / ry;
            const nNorm = Math.max(1e-6, Math.hypot(nxRaw, nyRaw));
            const nx = nxRaw / nNorm;
            const ny = nyRaw / nNorm;

            const isLit = isSuccess || isRejected || frac < effectiveProg;
            const diff = Math.abs(frac - orbitPhase);
            const waveDist = Math.min(diff, 1 - diff);
            const waveBoost = Math.max(0, Math.min(1, 1 - waveDist / 0.14));
            const tickLen = isLit ? litLen : (baseLen + 3.2 * waveBoost);

            ctx.beginPath();
            ctx.moveTo(px, py);
            ctx.lineTo(px + nx * tickLen, py + ny * tickLen);
            ctx.strokeStyle = isRejected
              ? BIOMETRIC_COLORS.red.hex
              : (isSuccess || isLit)
                ? BIOMETRIC_COLORS.emerald.hex
                : rgbaRing(0.20 + 0.52 * waveBoost);
            ctx.lineWidth = isLit ? 2.8 : 1.8;
            ctx.lineCap = 'round';
            ctx.stroke();
          }

          // 7. iOS Face ID Dynamic Telemetry Arc & Stage-Lock Emerald Optical Ripple
          if (isAligned && !isRejected) {
            const outerRx = rx + 17;
            const outerRy = ry + 17;
            const rot = -(nowMs % 3200) / 3200 * Math.PI * 2;
            ctx.strokeStyle = rgbaRing(0.32);
            ctx.lineWidth = 1.4;
            ctx.lineCap = 'round';
            for (let s = 0; s < 2; s += 1) {
              const a0 = rot + s * Math.PI;
              ctx.beginPath();
              ctx.ellipse(cx, cy, outerRx, outerRy, 0, a0, a0 + 0.62);
              ctx.stroke();
            }
          }

          if (lockPulseMs > 0 && nowMs - lockPulseMs < 560) {
            const p = (nowMs - lockPulseMs) / 560;
            const ease = 1 - (1 - p) * (1 - p);
            ctx.beginPath();
            ctx.ellipse(cx, cy, rxOval + ease * 28, ryOval + ease * 28, 0, 0, Math.PI * 2);
            ctx.strokeStyle = `rgba(34, 197, 94, ${(1 - p) * 0.65})`;
            ctx.lineWidth = 2.6 * (1 - p * 0.5);
            ctx.stroke();
          }
        }
      }

      rafId = requestAnimationFrame(renderHudLoop);
    };

    rafId = requestAnimationFrame(renderHudLoop);
  });
}

async function startAttendanceCaptureFlow(type) {
  const label = type === 'pulang' ? 'Absen Pulang' : 'Absen Masuk';
  const fv = state.attendance?.face_verification;
  const fvActive = Boolean(fv && (fv.mode === 'trial' || fv.mode === 'strict'));
  const fvApproved = Boolean(fv && (fv.is_approved || fv.profile_state === 'approved'));

  if (fvActive && fv.mode === 'strict' && !fvApproved) {
    state.attendanceNotice = {
      tone: 'warning',
      text: fv.notice || 'Daftarkan wajah terlebih dahulu sebelum melakukan presensi.',
    };
    render();
    if (fv.must_enroll) await startFaceEnrollmentFlow();
    return;
  }

  if (fvActive && fvApproved) {
    const res = await runBiometricCameraModal({
      mode: 'verify',
      punchLabel: label,
      verifyOnServer: async (blob) => {
        const fd = new FormData();
        fd.append('liveness_passed', '1');
        fd.append('photo', blob, 'face_verify.jpg');
        const vr = await apiRequest('/face/verify', { method: 'POST', body: fd, timeoutMs: 35000 });
        return vr.data;
      },
    });
    if (!res?.blob) return;
    openConfirmPunchSheet(type, res.blob, res.verifyData);
    return;
  }

  const res = await runBiometricCameraModal({ mode: 'selfie', punchLabel: label });
  if (!res?.blob) return;
  openConfirmPunchSheet(type, res.blob, null);
}

function openConfirmPunchSheet(type, blob, faceVerifyInfo) {
  const imgUrl = URL.createObjectURL(blob);
  const dist = currentDistanceMeters();
  const inRadius = dist != null && dist <= officeCoords().radius;
  const distLabel = formatDistanceLabel(dist);

  openSheetDialog('Konfirmasi Presensi', (body, close) => {
    body.innerHTML = `
      <img src="${imgUrl}" alt="Foto Selfie Presensi" class="confirm-selfie-img">
      <div class="loewix-card" style="padding:12px;">
        <div class="kv-row">
          <span class="kv-k">Jenis Presensi</span>
          <span class="kv-v" style="color:var(--cerulean);">${type === 'pulang' ? 'Absen Pulang' : 'Absen Masuk'}</span>
        </div>
        <div class="kv-row">
          <span class="kv-k">Lokasi</span>
          <span class="kv-v" style="font-size:12px;">
            ${esc(state.geo.address)}
            <br><span style="color:${inRadius ? 'var(--emerald)' : 'var(--warning)'};">${inRadius ? 'Otomatis Terverifikasi' : 'Di Luar Radius'} ${distLabel ? `(${esc(distLabel)})` : ''}</span>
          </span>
        </div>
        ${faceVerifyInfo ? `
          <div class="kv-row">
            <span class="kv-k">Verifikasi Wajah</span>
            <span class="kv-v" style="color:var(--emerald);">Skor ${Math.round(faceVerifyInfo.score_pct || 0)}% (${esc(faceVerifyInfo.status)})</span>
          </div>
        ` : ''}
      </div>
      <div id="confirmPunchErrSlot"></div>
      <button type="button" id="confirmSubmitPunchBtn" class="ios-btn ios-btn-cerulean">Kirim Presensi Sekarang</button>
    `;

    const submitBtn = body.querySelector('#confirmSubmitPunchBtn');
    const errSlot = body.querySelector('#confirmPunchErrSlot');
    submitBtn.addEventListener('click', async () => {
      submitBtn.disabled = true;
      submitBtn.textContent = 'Mengirim presensi...';
      errSlot.innerHTML = '';

      try {
        const fd = new FormData();
        fd.append('tipe_absen', type);
        fd.append('lokasi_absen', state.geo.address || 'Lokasi tidak terdeteksi');
        const deviceLabel = isAndroidDevice()
          ? (isStandalonePWA() ? 'Android PWA' : 'Android Web')
          : (isStandalonePWA() ? 'iPhone PWA' : 'iPhone Safari');
        fd.append('device_name', deviceLabel);
        if (state.geo.lat != null) fd.append('latitude', state.geo.lat.toFixed(7));
        if (state.geo.lon != null) fd.append('longitude', state.geo.lon.toFixed(7));
        fd.append('liveness_passed', '1');
        fd.append('photo', blob, 'selfie.jpg');

        const res = await apiRequest('/attendance/submit', { method: 'POST', body: fd, timeoutMs: 35000 });
        URL.revokeObjectURL(imgUrl);
        close();
        const verifOk = String(res.data?.verif || '').toLowerCase() === 'yes';
        state.attendanceNotice = { tone: verifOk ? 'success' : 'warning', text: res.message || 'Presensi berhasil dicatat.' };
        loadAttendanceToday();
        loadDashboard(true);
        render();
      } catch (err) {
        errSlot.innerHTML = `<div class="inline-notice error">${esc(err.message)}</div>`;
        submitBtn.disabled = false;
        submitBtn.textContent = 'Kirim Ulang Presensi';
      }
    });
  });
}

async function startFaceEnrollmentFlow() {
  const captured = await runBiometricCameraModal({ mode: 'enroll' });
  if (!captured?.frontBlob) return;

  const profBtn = document.getElementById('profEnrollFaceBtn');
  const attBtn = document.getElementById('attEnrollFaceBtn');
  if (profBtn) { profBtn.disabled = true; profBtn.textContent = 'Mengirim...'; }
  if (attBtn) { attBtn.disabled = true; attBtn.textContent = 'Mengirim...'; }

  try {
    const fd = new FormData();
    fd.append('photo_front', captured.frontBlob, 'face_front.jpg');
    if (captured.leftBlob) fd.append('photo_left', captured.leftBlob, 'face_left.jpg');
    if (captured.rightBlob) fd.append('photo_right', captured.rightBlob, 'face_right.jpg');
    const res = await apiRequest('/face/enroll', { method: 'POST', body: fd, timeoutMs: 40000 });
    state.faceStatus = res.data;
    state.attendanceNotice = { tone: 'success', text: res.message || 'Pendaftaran wajah berhasil dikirim.' };
    state.profileNotice = { tone: 'success', text: res.message || 'Pendaftaran wajah berhasil dikirim.' };
    loadAttendanceToday();
    render();
  } catch (err) {
    state.attendanceNotice = { tone: 'error', text: err.message };
    state.profileNotice = { tone: 'error', text: err.message };
    render();
  }
}

/* Tab 3: Layanan Hub (1:1 SwiftUI ServicesHubView.swift) */
function renderServicesHub() {
  return `
    <div class="shell-page">
      <div class="large-title-head">
        <h1 class="large-title">Layanan</h1>
      </div>
      <div class="page-pad" style="padding-top:12px;">
        <div class="featured-pair">
          <button type="button" class="featured-card featured-emerald" data-subpage="payslip">
            ${ICONS.opticalRings}
            <div class="featured-top-row">
              <span class="featured-icon-circle"><span style="width:18px;height:18px;display:inline-flex;">${ICONS.docFill}</span></span>
              <span style="opacity:0.88;display:inline-flex;">${ICONS.arrowUpRightSm}</span>
            </div>
            <div style="position:relative;z-index:1;">
              <div class="featured-eyebrow">KEUANGAN</div>
              <div class="featured-title" style="margin-top:3px;">Slip Gaji</div>
              <div class="featured-sub" style="margin-top:2px;">Rincian & potongan</div>
            </div>
          </button>
          <button type="button" class="featured-card featured-cerulean" data-subpage="performance">
            ${ICONS.opticalRings}
            <div class="featured-top-row">
              <span class="featured-icon-circle"><span style="width:18px;height:18px;display:inline-flex;">${ICONS.chartBar}</span></span>
              <span style="opacity:0.88;display:inline-flex;">${ICONS.arrowUpRightSm}</span>
            </div>
            <div style="position:relative;z-index:1;">
              <div class="featured-eyebrow">EVALUASI</div>
              <div class="featured-title" style="margin-top:3px;">Kinerja Saya</div>
              <div class="featured-sub" style="margin-top:2px;">Skor & peringkat tim</div>
            </div>
          </button>
        </div>

        <section>
          <div class="section-head">
            <div class="section-title-wrap">
              <span class="section-dot" style="background:var(--emerald);"></span>
              <h2 class="section-title">Pengajuan & Keuangan</h2>
            </div>
          </div>
          <div class="loewix-card list-group-card">
            <button type="button" class="list-row" data-subpage="leaves">
              <span class="row-icon-box" style="background:var(--warning-tint);color:var(--warning);">${ICONS.calPlusRow}</span>
              <div class="row-text">
                <p class="row-title">Cuti & Izin</p>
                <p class="row-sub">Pantau kuota tahunan dan ajukan izin</p>
              </div>
              <span class="row-chev">›</span>
            </button>
            <button type="button" class="list-row" data-subpage="cashbon">
              <span class="row-icon-box" style="background:var(--emerald-tint);color:var(--emerald);"><span style="width:20px;height:20px;display:inline-flex;">${ICONS.banknoteFill}</span></span>
              <div class="row-text">
                <p class="row-title">Cashbon</p>
                <p class="row-sub">Pengajuan pinjaman karyawan & cicilan</p>
              </div>
              <span class="row-chev">›</span>
            </button>
          </div>
        </section>

        <section>
          <div class="section-head">
            <div class="section-title-wrap">
              <span class="section-dot" style="background:var(--cerulean);"></span>
              <h2 class="section-title">Jadwal & Informasi</h2>
            </div>
          </div>
          <div class="loewix-card list-group-card">
            <button type="button" class="list-row" data-subpage="calendar">
              <span class="row-icon-box" style="background:var(--cerulean-tint);color:var(--cerulean);">${ICONS.calGrid}</span>
              <div class="row-text">
                <p class="row-title">Kalender Kerja</p>
                <p class="row-sub">Hari libur nasional, acara kantor & ulang tahun</p>
              </div>
              <span class="row-chev">›</span>
            </button>
            <button type="button" class="list-row" data-subpage="announcements">
              <span class="row-icon-box" style="background:var(--danger-tint);color:var(--danger);">${ICONS.megaphone}</span>
              <div class="row-text">
                <p class="row-title">Pengumuman</p>
                <p class="row-sub">Info penting dan pembaruan internal perusahaan</p>
              </div>
              <span class="row-chev">›</span>
            </button>
          </div>
        </section>
      </div>
    </div>
  `;
}

function bindServicesEvents() {
  document.querySelectorAll('[data-subpage]').forEach((el) => {
    el.addEventListener('click', () => openSubpage(el.dataset.subpage));
  });
}

/* Tab 4: Riwayat (1:1 SwiftUI HistoryView.swift — Presensi & History Denda) */
function computeMonthlyFineSummary(data, emp) {
  if (!data) return null;
  const nik = String(emp?.nik || '').trim();
  const nip = String(emp?.nip || '').trim().toUpperCase();
  const nama = String(emp?.nama || '');
  const baseShift = String(emp?.shifting || 'N').trim().toUpperCase();
  const isBypass = nip === 'TEST001' || baseShift === 'TEST';
  const isWahyu = nik === '577' || nama.toLowerCase().includes('wahyu utomo');
  const b1 = isWahyu ? 60 : 20;
  const b2 = b1 + 60;
  const b3 = b1 + 120;
  const todayYmd = nowJakarta().ymd;

  const parseSec = (raw) => {
    if (!raw) return null;
    const p = String(raw).trim().split(':');
    if (p.length < 2) return null;
    return Number(p[0]) * 3600 + Number(p[1]) * 60 + (Number(p[2]) || 0);
  };
  const expTime = (code) => {
    if (code === 'P') return '07:00';
    if (code === 'P8' || code === 'P8W') return '08:00';
    if (code === 'M' || code === 'W') return '08:30';
    if (code === 'T' || code === 'TW') return '09:10';
    if (code === 'S') return '09:30';
    return '09:00';
  };

  let totalLateMin = 0;
  let lateDays = 0;
  let missIn = 0;
  let missOut = 0;
  const dayRecords = {};
  const penaltyDays = [];

  for (const item of data.items || []) {
    const isSat = String(item.hari || '').toLowerCase().includes('sabtu');
    const effCode = isSat ? (baseShift === 'T' ? 'TW' : baseShift === 'P8' ? 'P8W' : 'W') : (baseShift || 'N');
    const expected = expTime(effCode);
    const shiftLabel = isSat ? `Sabtu · ${expected}` : `Shift ${effCode} · ${expected}`;

    if (isBypass) {
      dayRecords[item.tanggal] = { item, shiftLabel, expected, lateMinutes: 0, isMissingIn: false, isMissingOut: false, hasPenalty: false };
      continue;
    }

    const isPast = item.tanggal < todayYmd;
    const mSec = parseSec(item.masuk?.jam);
    const pSec = parseSec(item.pulang?.jam);
    let errIn = false;
    let errOut = false;

    if (mSec != null && pSec == null) {
      if (mSec >= 12 * 3600) errIn = true;
      else if (isPast) errOut = true;
    } else if (mSec == null && pSec != null) {
      errIn = true;
    } else if (mSec != null && pSec != null) {
      if (mSec > 13 * 3600) errIn = true;
      if (pSec < 11 * 3600) errOut = true;
    }

    let lateMin = 0;
    const expSec = parseSec(expected);
    if (!errIn && mSec != null && expSec != null && mSec > expSec) {
      lateMin = Math.floor((mSec - expSec) / 60);
    }
    if (lateMin > 0) {
      totalLateMin += lateMin;
      lateDays++;
    }
    if (errIn) missIn++;
    if (errOut) missOut++;

    const hasPenalty = lateMin > 0 || errIn || errOut;
    const rec = { item, shiftLabel, expected, lateMinutes: lateMin, isMissingIn: errIn, isMissingOut: errOut, hasPenalty };
    dayRecords[item.tanggal] = rec;
    if (hasPenalty) penaltyDays.push(rec);
  }

  const sk = data.skema_denda || {};
  const isNewRule = sk.is_new_rule ?? (Number(data.tahun) >= 2027);
  const effLateTotal = sk.raw_telat_menit ?? totalLateMin;
  const carryIn = sk.carry_in_menit ?? 0;
  const combinedMin = sk.total_menit_terhitung ?? (carryIn + effLateTotal);
  const leaveFromLate = sk.potong_cuti_telat ?? Math.floor(combinedMin / 480);
  const carryOut = sk.carry_out_menit ?? (combinedMin % 480);
  const effMissIn = sk.tidak_absen_masuk ?? missIn;
  const effMissOut = sk.tidak_absen_pulang ?? missOut;
  const leaveFromMissing = isNewRule ? (sk.potong_cuti_lupa ?? effMissIn) : 0;
  const totalLeaveDeducted = sk.potong_cuti_bulan ?? (leaveFromLate + leaveFromMissing);

  let lateFineRupiah = 0;
  if (!isNewRule) {
    if (effLateTotal <= b1) lateFineRupiah = 0;
    else if (effLateTotal <= b2) lateFineRupiah = (effLateTotal - b1) * 300;
    else if (effLateTotal <= b3) lateFineRupiah = 60 * 300 + (effLateTotal - b2) * 600;
    else lateFineRupiah = 60 * 300 + 60 * 600 + (effLateTotal - b3) * 2000;
  }
  const missingFineRupiah = isNewRule ? 0 : (effMissIn + effMissOut) * 25000;
  const totalAttendanceFineRupiah = lateFineRupiah + missingFineRupiah;

  let activeTierLabel = effLateTotal === 0
    ? `Bebas telat · Kuota ${b1} mnt utuh`
    : `Dalam kuota gratis · Sisa ${Math.max(b1 - effLateTotal, 0)} mnt`;
  if (effLateTotal > b3) activeTierLabel = 'Tarif aktif · Rp 2.000 / menit';
  else if (effLateTotal > b2) activeTierLabel = 'Tarif aktif · Rp 600 / menit';
  else if (effLateTotal > b1) activeTierLabel = 'Tarif aktif · Rp 300 / menit';

  return {
    isNewRule,
    carryInMinutes: carryIn,
    totalMinutesCombined: combinedMin,
    leaveFromLate,
    carryOutMinutes: carryOut,
    leaveFromMissing,
    totalLeaveDeducted,
    free300Aktif: Boolean(sk.free_300_aktif),
    free300Sisa: sk.free_300_sisa ?? 0,
    isWahyuSpecialQuota: isWahyu,
    freeQuotaMinutes: b1,
    tier1MaxMinutes: b2,
    tier2MaxMinutes: b3,
    totalLateMinutes: effLateTotal,
    lateDayCount: lateDays,
    missingInCount: effMissIn,
    missingOutCount: effMissOut,
    totalMissingCount: effMissIn + effMissOut,
    lateFineRupiah,
    missingFineRupiah,
    totalAttendanceFineRupiah,
    activeTierLabel,
    dayRecords,
    penaltyDays,
  };
}

function renderHistoryPresensiSegment(data, fines, monthName) {
  const hadir = Number(data.total_hadir) || 0;
  const lateCount = fines.lateDayCount;
  const onTime = Math.max(hadir - lateCount, 0);
  const onTimePct = hadir > 0 ? Math.round((onTime / hadir) * 100) : 0;

  const hasIssue = fines.isNewRule ? fines.totalLeaveDeducted > 0 : fines.totalAttendanceFineRupiah > 0;
  const hasNotice = fines.penaltyDays.length > 0 || fines.totalMinutesCombined > 0;
  const stripColor = hasIssue ? 'var(--danger)' : hasNotice ? 'var(--warning)' : 'var(--emerald)';
  const stripBg = hasIssue ? 'var(--danger-tint)' : hasNotice ? 'var(--warning-tint)' : 'var(--emerald-tint)';
  const stripBorder = hasIssue ? 'rgba(244,63,94,0.22)' : hasNotice ? 'rgba(245,158,11,0.22)' : 'rgba(15,184,126,0.22)';

  const stripTitle = fines.isNewRule
    ? (fines.totalLeaveDeducted > 0
      ? `Potong Cuti ${fines.totalLeaveDeducted} Hari · Sisa ${fines.carryOutMinutes}/480m`
      : (hasNotice ? `Telat ${fines.totalMinutesCombined}/480 mnt · Belum Potong Cuti` : 'Disiplin Baik · 0 Potong Cuti'))
    : (hasIssue
      ? `Est. Denda ${rupiah(fines.totalAttendanceFineRupiah)}`
      : (hasNotice ? `Total Telat ${fines.totalLateMinutes} mnt · Bebas Denda` : 'Tidak Ada Denda Bulan Ini'));

  const stripSub = hasNotice
    ? `${fines.penaltyDays.length} tanggal tercatat · Ketuk untuk lihat rincian`
    : (fines.isNewRule ? 'Ketuk untuk cek progres 480 menit & aturan cuti' : 'Ketuk untuk cek kuota gratis & skema denda');

  const monthShort = monthName.slice(0, 3).toUpperCase();

  return `
    <div class="loewix-card" style="display:flex;flex-direction:column;gap:14px;">
      <div class="hist-metrics-3 tabular">
        <div class="hist-metric-cell">
          <div><strong style="font-size:19px;font-weight:800;color:var(--emerald);">${hadir}</strong> <span style="font-size:11px;color:var(--ink-3);">hari</span></div>
          <div style="font-size:11.5px;color:var(--ink-2);margin-top:2px;">Hadir</div>
        </div>
        <div class="hist-metric-cell">
          <div><strong style="font-size:19px;font-weight:800;color:${lateCount > 0 ? 'var(--warning)' : 'var(--ink-3)'};">${lateCount}</strong> <span style="font-size:11px;color:var(--ink-3);">kali</span></div>
          <div style="font-size:11.5px;color:var(--ink-2);margin-top:2px;">Terlambat</div>
        </div>
        <div class="hist-metric-cell">
          <div><strong style="font-size:19px;font-weight:800;color:var(--cerulean);">${esc(data.total_jam_kerja || '0j 0m')}</strong></div>
          <div style="font-size:11.5px;color:var(--ink-2);margin-top:2px;">Jam Kerja</div>
        </div>
      </div>

      ${hadir > 0 ? `
        <div style="display:flex;flex-direction:column;gap:5px;">
          <div style="height:6.5px;border-radius:999px;background:var(--warning-tint);overflow:hidden;">
            <div style="height:100%;width:${onTimePct}%;border-radius:999px;background:linear-gradient(90deg,#26E2A3,var(--emerald));"></div>
          </div>
          <div style="display:flex;justify-content:space-between;font-size:11.5px;" class="tabular">
            <span style="color:var(--emerald);font-weight:600;">Tepat waktu: ${onTime} hari</span>
            <strong style="color:var(--ink-2);">${onTimePct}% disiplin</strong>
          </div>
        </div>
      ` : ''}

      <button type="button" id="histJumpDendaBtn" class="hist-jump-strip" style="background:${stripBg};border-color:${stripBorder};">
        <span style="width:30px;height:30px;border-radius:50%;background:var(--surface);color:${stripColor};display:grid;place-items:center;flex-shrink:0;">
          ${hasIssue ? ICONS.warnTriangle : ICONS.shieldCheck}
        </span>
        <div style="flex:1;min-width:0;">
          <div style="font-size:12.5px;font-weight:700;color:var(--ink);">${esc(stripTitle)}</div>
          <div style="font-size:11px;color:var(--ink-2);margin-top:1px;">${esc(stripSub)}</div>
        </div>
        <span style="color:${stripColor};display:inline-flex;">${ICONS.chevRightSm}</span>
      </button>
    </div>

    ${!(data.items || []).length ? `
      <div class="empty-state-card">
        <div style="width:54px;height:54px;border-radius:50%;background:var(--cerulean-tint);color:var(--cerulean);display:grid;place-items:center;">
          ${ICONS.calGrid}
        </div>
        <strong style="font-size:16px;">Belum Ada Riwayat</strong>
        <p style="margin:0;font-size:13px;color:var(--ink-2);max-width:260px;">Tidak ada data presensi tercatat pada ${esc(monthName)} ${esc(data.tahun || state.history.year)}.</p>
      </div>
    ` : `
      <div style="display:flex;flex-direction:column;gap:12px;">
        ${data.items.map((item) => {
          const rec = fines.dayRecords[item.tanggal];
          const dayNum = String(item.tanggal || '').slice(-2);
          const hasMiss = rec?.isMissingIn || rec?.isMissingOut;
          const isLate = (rec?.lateMinutes || 0) > 0;
          const bFg = hasMiss ? 'var(--danger)' : isLate ? 'var(--warning)' : 'var(--cerulean)';
          const bBg = hasMiss ? 'var(--danger-tint)' : isLate ? 'var(--warning-tint)' : 'var(--cerulean-tint)';
          const hasDur = item.durasi_kerja && item.durasi_kerja !== '-';
          const penText = rec?.isMissingIn && rec?.isMissingOut
            ? 'Lupa Masuk & Pulang'
            : rec?.isMissingIn ? 'Lupa Masuk' : rec?.isMissingOut ? 'Lupa Pulang' : `Telat ${rec?.lateMinutes}m`;

          const renderPunch = (lbl, punch, colorVar) => `
            <div style="display:flex;align-items:center;gap:12px;">
              ${renderFaceThumb(punch?.photo_url, `Foto ${lbl} · ${item.tanggal_id}`, Boolean(punch), true)}
              <div style="flex:1;min-width:0;">
                <div style="font-size:12.5px;font-weight:600;color:var(--ink-2);">
                  ${lbl}
                  ${punch ? ` &middot; <strong style="font-size:14px;color:${colorVar};" class="tabular">${esc(shortTime(punch.jam))} WIB</strong>` : ''}
                </div>
                <div style="font-size:12px;color:${punch ? 'var(--ink-2)' : 'var(--ink-3)'};white-space:nowrap;overflow:hidden;text-overflow:ellipsis;margin-top:2px;">
                  ${punch ? esc(punch.lokasi_absen || 'Lokasi tidak tercatat') : 'Belum tercatat'}
                </div>
              </div>
              ${punch ? `<span class="pill ${punch.verif === 'Yes' ? 'pill-green' : 'pill-warn'}">${punch.verif === 'Yes' ? 'Terverifikasi' : 'Menunggu'}</span>` : ''}
            </div>
          `;

          return `
            <article class="loewix-card" style="padding:14px;display:flex;flex-direction:column;gap:12px;">
              <div style="display:flex;align-items:center;gap:12px;">
                <div class="date-badge-44 tabular" style="background:${bBg};color:${bFg};">
                  <strong style="font-size:18px;font-weight:800;">${esc(dayNum)}</strong>
                  <span style="font-size:9.5px;font-weight:800;letter-spacing:0.5px;">${esc(monthShort)}</span>
                </div>
                <div style="flex:1;min-width:0;">
                  <strong style="font-size:15.5px;display:block;">${esc(item.hari)}</strong>
                  <span style="font-size:12px;color:var(--ink-2);">${esc(item.tanggal_id)}</span>
                </div>
                <div style="display:flex;flex-direction:column;align-items:flex-end;gap:4px;">
                  ${hasDur ? `<span class="pill pill-green tabular">${esc(item.durasi_kerja)}</span>` : ''}
                  ${rec?.hasPenalty ? `<span class="pill ${hasMiss ? 'pill-red' : 'pill-warn'} tabular">${esc(penText)}</span>` : ''}
                </div>
              </div>
              <div style="border-top:0.8px solid var(--border);"></div>
              <div style="display:flex;flex-direction:column;gap:10px;">
                ${renderPunch('Masuk', item.masuk, 'var(--cerulean)')}
                ${renderPunch('Pulang', item.pulang, 'var(--emerald)')}
              </div>
            </article>
          `;
        }).join('')}
      </div>
    `}
  `;
}

function renderHistoryDendaSegment(data, fines, periodeLabel, monthName) {
  const hasFine = fines.isNewRule ? fines.totalLeaveDeducted > 0 : fines.totalAttendanceFineRupiah > 0;
  const hasLateWithin = fines.isNewRule ? (!hasFine && fines.totalMinutesCombined > 0) : (!hasFine && fines.totalLateMinutes > 0);
  const heroCls = hasFine ? 'denda-hero-danger' : hasLateWithin ? 'denda-hero-amber' : 'denda-hero-emerald';
  const statusPill = fines.isNewRule
    ? (fines.totalLeaveDeducted > 0 ? `Potong ${fines.totalLeaveDeducted} Hari Cuti` : (fines.totalMinutesCombined > 0 ? 'Akumulasi Berjalan' : 'Disiplin Baik'))
    : (hasFine ? 'Kena Denda' : (hasLateWithin ? 'Dalam Kuota Gratis' : 'Bebas Denda'));
  const ratioPct = fines.isNewRule
    ? Math.round(Math.min(Math.max(fines.carryOutMinutes / 480, 0), 1) * 100)
    : Math.round(Math.min(Math.max(fines.totalLateMinutes / Math.max(fines.freeQuotaMinutes, 1), 0), 1) * 100);
  const monthShort = monthName.slice(0, 3).toUpperCase();
  const missSub = fines.totalMissingCount === 0
    ? 'Absen lengkap'
    : [fines.missingInCount > 0 ? `${fines.missingInCount} masuk` : '', fines.missingOutCount > 0 ? `${fines.missingOutCount} pulang` : ''].filter(Boolean).join(' · ');

  return `
    <div class="denda-hero-card ${heroCls}">
      <div style="display:flex;justify-content:space-between;align-items:center;gap:8px;">
        <span style="display:inline-flex;align-items:center;gap:6px;padding:5px 10px;border-radius:999px;background:rgba(255,255,255,0.22);font-size:10.5px;font-weight:800;letter-spacing:0.9px;">
          ${hasFine ? ICONS.warnTriangle : ICONS.sealCheck}
          <span>${fines.isNewRule ? 'POTONGAN CUTI ABSENSI' : 'AKUMULASI DENDA'}</span>
        </span>
        <span style="padding:5px 10px;border-radius:999px;background:rgba(0,0,0,0.16);font-size:11px;font-weight:700;">${esc(statusPill)}</span>
      </div>

      <div>
        <div style="font-size:33px;font-weight:800;line-height:1.1;" class="tabular">
          ${fines.isNewRule ? `${fines.totalLeaveDeducted} Hari Cuti` : esc(rupiah(fines.totalAttendanceFineRupiah))}
        </div>
        <div style="font-size:12.5px;opacity:0.9;margin-top:4px;">
          ${fines.isNewRule ? `Konversi telat & lupa absen periode ${esc(periodeLabel)}` : `Estimasi denda presensi periode ${esc(periodeLabel)}`}
        </div>
      </div>

      <div style="background:rgba(0,0,0,0.14);border:0.8px solid rgba(255,255,255,0.2);border-radius:14px;padding:12px;display:flex;flex-direction:column;gap:7px;">
        <div style="display:flex;justify-content:space-between;font-size:11.5px;font-weight:600;" class="tabular">
          <span>${fines.isNewRule ? 'Akumulasi Telat (480m = 1 Cuti)' : `Kuota Gratis${fines.isWahyuSpecialQuota ? ' (KHUSUS 60m)' : ''}`}</span>
          <strong>${fines.isNewRule ? `${fines.carryOutMinutes} / 480 mnt` : `${fines.totalLateMinutes} / ${fines.freeQuotaMinutes} mnt`}</strong>
        </div>
        <div style="height:7px;border-radius:999px;background:rgba(0,0,0,0.22);overflow:hidden;">
          <div style="height:100%;width:${ratioPct}%;background:#FFF;border-radius:999px;"></div>
        </div>
        <div style="font-size:11px;opacity:0.92;">
          ${fines.isNewRule
            ? (fines.free300Aktif ? `Bonus Free 300m aktif · Sisa ${fines.free300Sisa}/300 mnt` : 'Tanpa kuota gratis · Sisa menit dibawa ke bln berikut')
            : esc(fines.activeTierLabel)}
        </div>
      </div>
    </div>

    <div class="bento-2">
      <div class="loewix-card" style="padding:14px;display:flex;flex-direction:column;gap:9px;">
        <div style="display:flex;align-items:center;gap:8px;">
          <span style="width:32px;height:32px;border-radius:10px;background:var(--warning-tint);color:var(--warning);display:grid;place-items:center;">${ICONS.clockSm}</span>
          <strong style="font-size:12.5px;color:var(--ink-2);">${fines.isNewRule ? 'Keterlambatan' : 'Denda Telat'}</strong>
        </div>
        <div>
          <div class="tabular"><strong style="font-size:24px;font-weight:800;">${fines.totalLateMinutes}</strong> <span style="font-size:12px;color:var(--ink-3);">menit</span></div>
          <div style="font-size:11px;color:var(--ink-3);">${fines.lateDayCount > 0 ? `${fines.lateDayCount} hari terlambat` : 'Tidak ada telat'}</div>
        </div>
        <div style="border-top:0.8px solid var(--border);padding-top:8px;font-size:14px;font-weight:800;color:${fines.totalLateMinutes > 0 ? 'var(--warning)' : 'var(--ink-2)'};" class="tabular">
          ${fines.isNewRule ? `${fines.leaveFromLate} Hari Cuti · +${fines.carryOutMinutes}m` : esc(rupiah(fines.lateFineRupiah))}
        </div>
      </div>

      <div class="loewix-card" style="padding:14px;display:flex;flex-direction:column;gap:9px;">
        <div style="display:flex;align-items:center;gap:8px;">
          <span style="width:32px;height:32px;border-radius:10px;background:var(--danger-tint);color:var(--danger);display:grid;place-items:center;">${ICONS.warnTriangle}</span>
          <strong style="font-size:12.5px;color:var(--ink-2);">Tidak Absen</strong>
        </div>
        <div>
          <div class="tabular"><strong style="font-size:24px;font-weight:800;">${fines.totalMissingCount}</strong> <span style="font-size:12px;color:var(--ink-3);">kali</span></div>
          <div style="font-size:11px;color:var(--ink-3);">${esc(missSub)}</div>
        </div>
        <div style="border-top:0.8px solid var(--border);padding-top:8px;font-size:14px;font-weight:800;color:${fines.totalMissingCount > 0 ? 'var(--danger)' : 'var(--ink-2)'};" class="tabular">
          ${fines.isNewRule ? `${fines.leaveFromMissing} Hari Cuti` : esc(rupiah(fines.missingFineRupiah))}
        </div>
      </div>
    </div>

    <section>
      <div class="section-head">
        <div class="section-title-wrap">
          <span class="section-dot" style="background:${fines.penaltyDays.length ? 'var(--danger)' : 'var(--emerald)'};"></span>
          <h2 class="section-title">Rincian Tanggal Kena Denda</h2>
        </div>
        <span class="section-trail">${fines.penaltyDays.length ? `${fines.penaltyDays.length} hari` : 'Bersih'}</span>
      </div>

      ${!fines.penaltyDays.length ? `
        <div class="empty-state-card">
          <div style="width:56px;height:56px;border-radius:50%;background:var(--emerald-tint);color:var(--emerald);display:grid;place-items:center;">
            ${ICONS.shieldCheck}
          </div>
          <strong style="font-size:16px;">Mantap! Bebas Denda</strong>
          <p style="margin:0;font-size:13px;color:var(--ink-2);max-width:270px;">Tidak ada keterlambatan maupun lupa absen yang tercatat pada ${esc(periodeLabel)}.</p>
        </div>
      ` : `
        <div style="display:flex;flex-direction:column;gap:11px;">
          ${fines.penaltyDays.map((rec) => {
            const it = rec.item;
            const dayNum = String(it.tanggal || '').slice(-2);
            const sev = rec.isMissingIn || rec.isMissingOut;
            const c = sev ? 'var(--danger)' : 'var(--warning)';
            const bg = sev ? 'var(--danger-tint)' : 'var(--warning-tint)';
            return `
              <article class="loewix-card" style="padding:14px;display:flex;flex-direction:column;gap:10px;">
                <div style="display:flex;align-items:center;gap:12px;">
                  <div class="date-badge-44 tabular" style="background:${bg};color:${c};">
                    <strong style="font-size:18px;font-weight:800;">${esc(dayNum)}</strong>
                    <span style="font-size:9.5px;font-weight:800;">${esc(monthShort)}</span>
                  </div>
                  <div>
                    <strong style="font-size:14.5px;display:block;">${esc(it.hari)}, ${esc(it.tanggal_id)}</strong>
                    <span class="pill pill-blue" style="margin-top:3px;">${esc(rec.shiftLabel)}</span>
                  </div>
                </div>
                <div class="bento-2" style="gap:8px;">
                  <div style="background:var(--surface-muted);padding:8px 10px;border-radius:11px;">
                    <div style="font-size:10.5px;color:var(--ink-3);">Masuk</div>
                    <strong style="font-size:13px;color:${rec.isMissingIn ? 'var(--danger)' : rec.lateMinutes > 0 ? 'var(--warning)' : 'var(--ink)'};" class="tabular">${it.masuk ? `${esc(shortTime(it.masuk.jam))} WIB` : 'Tidak absen'}</strong>
                  </div>
                  <div style="background:var(--surface-muted);padding:8px 10px;border-radius:11px;">
                    <div style="font-size:10.5px;color:var(--ink-3);">Pulang</div>
                    <strong style="font-size:13px;color:${rec.isMissingOut ? 'var(--danger)' : 'var(--ink)'};" class="tabular">${it.pulang ? `${esc(shortTime(it.pulang.jam))} WIB` : 'Tidak absen'}</strong>
                  </div>
                </div>
              </article>
            `;
          }).join('')}
        </div>
      `}
    </section>
  `;
}

function renderHistory() {
  const h = state.history;
  const data = h.data;
  const monthName = MONTH_NAMES_ID[h.month - 1];
  const periodeLabel = `${monthName} ${h.year}`;
  const fines = computeMonthlyFineSummary(data, state.employee);
  const penCount = fines?.penaltyDays?.length || 0;

  return `
    <div class="shell-page skywash-bg">
      <div class="large-title-head">
        <h1 class="large-title">Riwayat</h1>
      </div>
      <div class="page-pad" style="padding-top:12px;gap:16px;">
        <div class="stepper" style="padding:8px 10px;">
          <button type="button" id="histPrevBtn" class="stepper-btn">‹</button>
          <div style="text-align:center;">
            <div class="stepper-label">${esc(periodeLabel)}</div>
            <div style="font-size:11.5px;color:var(--ink-3);font-weight:500;margin-top:1px;">
              ${h.segment === 'presensi' ? 'Rekap Kehadiran Bulanan' : 'Rincian Denda & Keterlambatan'}
            </div>
          </div>
          <button type="button" id="histNextBtn" class="stepper-btn">›</button>
        </div>

        <div class="hist-segment-track" role="tablist">
          <button type="button" class="hist-seg-pill ${h.segment === 'presensi' ? 'active' : ''}" data-hseg="presensi">
            <span style="width:15px;height:15px;display:inline-flex;color:${h.segment === 'presensi' ? 'var(--cerulean)' : 'var(--ink-2)'};">${ICONS.history}</span>
            <span>Presensi</span>
          </button>
          <button type="button" class="hist-seg-pill ${h.segment === 'denda' ? 'active' : ''}" data-hseg="denda">
            <span style="display:inline-flex;color:${h.segment === 'denda' ? (penCount > 0 ? 'var(--danger)' : 'var(--cerulean)') : 'var(--ink-2)'};">${ICONS.warnTriangle}</span>
            <span>History Denda</span>
            ${fines ? (penCount > 0
              ? `<span style="background:${fines.totalAttendanceFineRupiah > 0 || fines.totalLeaveDeducted > 0 ? 'var(--danger)' : 'var(--warning)'};color:#FFF;border-radius:999px;padding:1px 6.5px;font-size:10.5px;font-weight:800;" class="tabular">${penCount}</span>`
              : `<span style="color:var(--emerald);display:inline-flex;">${ICONS.sealCheck}</span>`) : ''}
          </button>
        </div>

        ${h.error ? `<div class="inline-notice error">${esc(h.error)}</div>` : ''}

        ${h.loading && !data ? renderLoadingCard(160) : (data && fines) ? (
          h.segment === 'presensi'
            ? renderHistoryPresensiSegment(data, fines, monthName)
            : renderHistoryDendaSegment(data, fines, periodeLabel, monthName)
        ) : ''}
      </div>
    </div>
  `;
}

function bindHistoryEvents() {
  document.getElementById('histPrevBtn')?.addEventListener('click', () => {
    if (state.history.month === 1) { state.history.month = 12; state.history.year--; }
    else state.history.month--;
    loadHistory();
  });
  document.getElementById('histNextBtn')?.addEventListener('click', () => {
    if (state.history.month === 12) { state.history.month = 1; state.history.year++; }
    else state.history.month++;
    loadHistory();
  });
  document.querySelectorAll('[data-hseg]').forEach((btn) => {
    btn.addEventListener('click', () => {
      state.history.segment = btn.dataset.hseg;
      render();
    });
  });
  document.getElementById('histJumpDendaBtn')?.addEventListener('click', () => {
    state.history.segment = 'denda';
    render();
  });
  document.querySelectorAll('.view-photo-btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      openSheetDialog(btn.dataset.title || 'Foto Presensi', (body) => {
        body.innerHTML = `<img src="${esc(btn.dataset.url)}" alt="Foto Presensi" style="width:100%;border-radius:16px;">`;
      });
    });
  });
}

async function loadHistory() {
  state.history.loading = true;
  state.history.error = null;
  render();
  try {
    const res = await apiRequest(`/attendance/history?bulan=${state.history.month}&tahun=${state.history.year}`);
    state.history.data = res.data;
  } catch (err) {
    state.history.error = err.message;
  } finally {
    state.history.loading = false;
    if (state.tab === 'history' && !state.subpage) render();
  }
}

function formattedJoinDate(raw) {
  const s = String(raw || '').trim();
  if (!s || s === '0000-00-00') return '';
  const m = /^(\d{4})-(\d{2})/.exec(s);
  if (!m) return s;
  const shorts = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
  const idx = Number(m[2]) - 1;
  return idx >= 0 && idx < 12 ? `${shorts[idx]} ${m[1]}` : s;
}

/* Tab 5: Profil (1:1 SwiftUI ProfileView.swift) */
function renderProfile() {
  const emp = state.employee;
  const theme = getThemePreference();
  const fv = state.faceStatus;
  const isActive = !emp?.status_karyawan || String(emp.status_karyawan).toLowerCase() === 'aktif';
  const joinLbl = formattedJoinDate(emp?.tanggal_masuk);
  const fvActive = Boolean(fv && (fv.mode === 'trial' || fv.mode === 'strict'));
  const fvApproved = Boolean(fv?.is_approved || fv?.profile_state === 'approved');
  const fvPending = fv?.profile_state === 'pending';
  const fvRejected = fv?.profile_state === 'rejected';

  return `
    <div class="shell-page">
      <div class="large-title-head">
        <h1 class="large-title">Profil</h1>
      </div>
      <div class="page-pad" style="padding-top:12px;gap:18px;">
        ${state.profileNotice ? `<div class="inline-notice ${esc(state.profileNotice.tone)}">${esc(state.profileNotice.text)}</div>` : ''}

        ${emp ? `
          <div class="loewix-card id-card-shell">
            <div class="id-card-top">
              <div style="display:flex;justify-content:space-between;align-items:center;">
                <div class="brand-pill">${renderLoewixWordmark(true)}</div>
                <span class="pill ${isActive ? 'pill-green' : 'pill-muted'}">● ${esc(emp.status_karyawan ? emp.status_karyawan.charAt(0).toUpperCase() + emp.status_karyawan.slice(1) : 'Aktif')}</span>
              </div>
              <div style="display:flex;align-items:center;gap:14px;">
                <div style="position:relative;">
                  ${renderAvatar(emp, true, 'neutral')}
                  ${fvApproved ? `<span style="position:absolute;right:-1px;bottom:-1px;width:20px;height:20px;border-radius:50%;background:var(--emerald);color:#FFF;border:2px solid var(--surface);display:grid;place-items:center;font-size:10px;font-weight:800;">✓</span>` : ''}
                </div>
                <div style="min-width:0;">
                  <h2 style="margin:0;font-size:19.5px;font-weight:800;letter-spacing:-0.3px;">${esc(emp.nama)}</h2>
                  <p style="margin:3px 0 0;font-size:13.5px;color:var(--ink-2);font-weight:500;">${esc(emp.jabatan || 'Karyawan')}</p>
                  ${joinLbl ? `<p style="margin:2px 0 0;font-size:12px;color:var(--ink-3);">Bergabung ${esc(joinLbl)}</p>` : ''}
                </div>
              </div>
            </div>
            <div class="id-card-meta-bar">
              <button type="button" class="id-meta-col copy-meta-btn" data-copy-key="NIK" data-copy-val="${esc(emp.nik || '')}">
                <span class="id-meta-k" style="${state.copiedField === 'NIK' ? 'color:var(--emerald);' : ''}">${state.copiedField === 'NIK' ? 'TERSALIN' : 'NIK'}</span>
                <span class="id-meta-v tabular" style="font-size:15px;">${esc(emp.nik || '-')}</span>
              </button>
              <button type="button" class="id-meta-col copy-meta-btn" data-copy-key="NIP" data-copy-val="${esc(emp.nip || '')}">
                <span class="id-meta-k" style="${state.copiedField === 'NIP' ? 'color:var(--emerald);' : ''}">${state.copiedField === 'NIP' ? 'TERSALIN' : 'NIP'}</span>
                <span class="id-meta-v tabular" style="font-size:15px;">${esc(emp.nip || '-')}</span>
              </button>
              <div class="id-meta-col">
                <span class="id-meta-k">SHIFT</span>
                <span class="id-meta-v" style="font-size:15px;">${esc(shiftDisplayName(emp.shifting))}</span>
              </div>
            </div>
          </div>

          <section>
            <div class="section-head">
              <div class="section-title-wrap">
                <span class="section-dot" style="background:var(--warning);"></span>
                <h2 class="section-title">Asisten Presensi</h2>
              </div>
            </div>
            <div class="loewix-card" style="padding:14px;">
              <div style="display:flex;align-items:center;gap:12px;">
                <img src="/ios/assets/chika-reminder.png" alt="Asisten Loewix" width="48" height="48"
                  style="width:48px;height:48px;border-radius:50%;object-fit:contain;background:var(--warning-tint);border:1px solid rgba(245,158,11,0.35);flex-shrink:0;">
                <div style="min-width:0;">
                  <strong style="font-size:14.5px;display:block;">Asisten Loewix</strong>
                  <span style="font-size:12px;color:var(--ink-2);">Pengingat absen pulang otomatis &amp; deteksi sinyal</span>
                </div>
              </div>
              <div class="chika-preview-btns">
                <button type="button" id="profPreviewSignalBtn" class="chika-soft-btn" style="background:var(--danger-tint);color:var(--danger);">
                  ${ICONS.wifiSlash}
                  <span>Preview Sinyal</span>
                </button>
                <button type="button" id="profPreviewCheckoutBtn" class="chika-soft-btn" style="background:var(--cerulean-tint);color:var(--cerulean);">
                  ${ICONS.alarmFill}
                  <span>Preview Pulang</span>
                </button>
              </div>
            </div>
          </section>

          <section>
            <div class="section-head">
              <div class="section-title-wrap">
                <span class="section-dot" style="background:var(--cerulean);"></span>
                <h2 class="section-title">Tampilan Aplikasi</h2>
              </div>
              <button type="button" id="profPreviewIntroBtn" class="link-btn" style="display:inline-flex;align-items:center;gap:3px;">
                <span>Preview Intro</span>
                ${ICONS.chevRightSm}
              </button>
            </div>
            <div class="loewix-card" style="padding:10px;">
              <div class="theme-pills-3" role="group" aria-label="Tema tampilan">
                <button type="button" class="theme-pill-btn theme-opt ${theme === 'light' ? 'active' : ''}" data-theme="light">
                  ${ICONS.sun}
                  <span>Terang</span>
                </button>
                <button type="button" class="theme-pill-btn theme-opt ${theme === 'dark' ? 'active' : ''}" data-theme="dark">
                  ${ICONS.moon}
                  <span>Gelap</span>
                </button>
                <button type="button" class="theme-pill-btn theme-opt ${theme === 'system' ? 'active' : ''}" data-theme="system">
                  ${ICONS.circleHalf}
                  <span>Otomatis</span>
                </button>
              </div>
            </div>
          </section>

          <section>
            <div class="section-head">
              <div class="section-title-wrap">
                <span class="section-dot" style="background:var(--emerald);"></span>
                <h2 class="section-title">Keamanan</h2>
              </div>
            </div>
            <div class="loewix-card" style="padding:14px;">
              <div style="display:flex;align-items:center;gap:12px;">
                <div style="width:36px;height:36px;border-radius:10px;background:${fvApproved ? 'var(--emerald-tint)' : 'var(--cerulean-tint)'};color:${fvApproved ? 'var(--emerald)' : 'var(--cerulean)'};display:grid;place-items:center;flex-shrink:0;">
                  ${fvApproved ? ICONS.shieldCheck : ICONS.faceId}
                </div>
                <div style="flex:1;min-width:0;">
                  <div style="display:flex;align-items:center;gap:6px;flex-wrap:wrap;">
                    <strong style="font-size:14px;">Verifikasi Wajah Absen</strong>
                    <span class="pill ${fv?.mode === 'strict' ? 'pill-blue' : fvActive ? 'pill-warn' : 'pill-muted'}" style="font-size:9px;padding:2px 6.5px;">
                      ${fv?.mode === 'strict' ? 'WAJIB' : fvActive ? 'UJI COBA' : 'NONAKTIF'}
                    </span>
                  </div>
                  <div style="font-size:12px;color:var(--ink-2);margin-top:2px;">
                    ${fvApproved ? 'Terkunci & Aktif (Reset via Admin)'
                      : fvPending ? 'Menunggu persetujuan HR/Admin'
                      : fvRejected ? 'Ditolak — ketuk untuk daftar ulang'
                      : 'Belum mendaftarkan wajah'}
                  </div>
                </div>
                ${!fvApproved ? `
                  <button type="button" id="profEnrollFaceBtn" style="border:0;background:var(--cerulean);color:#FFF;font-size:12.5px;font-weight:700;padding:6.5px 13px;border-radius:999px;flex-shrink:0;">
                    Daftar
                  </button>
                ` : ''}
              </div>
            </div>
          </section>

          <section>
            <div class="section-head">
              <div class="section-title-wrap">
                <span class="section-dot" style="background:var(--cerulean);"></span>
                <h2 class="section-title">Kontak &amp; Alamat</h2>
              </div>
              <button type="button" id="editContactBtn" class="link-btn" style="display:inline-flex;align-items:center;gap:3px;">
                <span>Ubah</span>
                ${ICONS.chevRightSm}
              </button>
            </div>
            <div class="loewix-card">
              <div class="kv-row"><span class="kv-k">Email</span><span class="kv-v">${esc(emp.email || '-')}</span></div>
              <div class="kv-row"><span class="kv-k">No. HP</span><span class="kv-v tabular">${esc(emp.nomor_handphone || '-')}</span></div>
              <div class="kv-row"><span class="kv-k">Telepon</span><span class="kv-v tabular">${esc(emp.nomor_telepon || '-')}</span></div>
              <div class="kv-row"><span class="kv-k">Alamat</span><span class="kv-v">${esc(emp.alamat || '-')}</span></div>
            </div>
          </section>

          <section>
            <div class="section-head">
              <div class="section-title-wrap">
                <span class="section-dot" style="background:var(--emerald);"></span>
                <h2 class="section-title">Rekening Gaji</h2>
              </div>
            </div>
            <div class="loewix-card">
              <div class="kv-row"><span class="kv-k">Bank</span><span class="kv-v">${esc(emp.nama_bank || '-')}</span></div>
              <div class="kv-row"><span class="kv-k">No. Rekening</span><span class="kv-v tabular">${esc(emp.nomor_rekening || '-')}</span></div>
              <div class="kv-row"><span class="kv-k">Atas Nama</span><span class="kv-v">${esc(emp.nama_pemilik_rekening || emp.nama || '-')}</span></div>
              <div class="kv-row"><span class="kv-k">Tanggal Masuk</span><span class="kv-v tabular">${esc(emp.tanggal_masuk || '-')}</span></div>
            </div>
          </section>

          <button type="button" id="logoutBtn" class="ios-btn ios-btn-danger">
            ${ICONS.exitDoor}
            <span>Keluar dari Akun</span>
          </button>

          <div style="display:flex;flex-direction:column;align-items:center;gap:6px;padding:6px 0 4px;">
            <div class="brand-pill">${renderLoewixWordmark(true)}</div>
            <div style="font-size:11.5px;color:var(--ink-3);">Absensi Loewix &middot; Gravitti Technology</div>
          </div>
        ` : ''}
      </div>
    </div>
  `;
}

function bindProfileEvents() {
  document.querySelectorAll('.copy-meta-btn').forEach((btn) => {
    btn.addEventListener('click', async () => {
      const val = btn.dataset.copyVal;
      const key = btn.dataset.copyKey;
      if (!val) return;
      try { await navigator.clipboard?.writeText(val); } catch {}
      state.copiedField = key;
      render();
      setTimeout(() => {
        if (state.copiedField === key) {
          state.copiedField = null;
          if (state.tab === 'profile' && !state.subpage) render();
        }
      }, 1400);
    });
  });

  document.getElementById('profPreviewSignalBtn')?.addEventListener('click', () => {
    openChikaMascotOverlay('offline', { isPreview: true });
  });

  document.getElementById('profPreviewCheckoutBtn')?.addEventListener('click', () => {
    openChikaMascotOverlay('checkoutReminder', {
      isPreview: true,
      onPrimary: () => switchTab('attendance'),
    });
  });

  document.getElementById('profPreviewIntroBtn')?.addEventListener('click', () => {
    playMinimalIntroSplash();
  });

  document.querySelectorAll('.theme-opt').forEach((btn) => {
    btn.addEventListener('click', () => {
      applyThemePreference(btn.dataset.theme);
      render();
    });
  });

  document.getElementById('profEnrollFaceBtn')?.addEventListener('click', () => startFaceEnrollmentFlow());
  warmBiometricLandmarker();

  document.getElementById('editContactBtn')?.addEventListener('click', () => {
    const emp = state.employee;
    if (!emp) return;
    openSheetDialog('Ubah Data Kontak', (body, close) => {
      body.innerHTML = `
        <form id="editContactForm" class="form-stack">
          <div class="field-group">
            <label for="edEmail">Email</label>
            <input id="edEmail" class="ios-input" type="email" value="${esc(emp.email || '')}">
          </div>
          <div class="field-group">
            <label for="edHP">Nomor Handphone</label>
            <input id="edHP" class="ios-input" type="tel" value="${esc(emp.nomor_handphone || '')}">
          </div>
          <div class="field-group">
            <label for="edTelp">Nomor Telepon</label>
            <input id="edTelp" class="ios-input" type="tel" value="${esc(emp.nomor_telepon || '')}">
          </div>
          <div class="field-group">
            <label for="edAlamat">Alamat</label>
            <textarea id="edAlamat" class="ios-textarea" rows="3">${esc(emp.alamat || '')}</textarea>
          </div>
          <div id="editContactErr"></div>
          <button type="submit" id="saveContactBtn" class="ios-btn ios-btn-cerulean">Simpan Perubahan</button>
        </form>
      `;
      body.querySelector('#editContactForm').addEventListener('submit', async (e) => {
        e.preventDefault();
        const btn = body.querySelector('#saveContactBtn');
        const errBox = body.querySelector('#editContactErr');
        btn.disabled = true;
        btn.textContent = 'Menyimpan...';
        try {
          const res = await apiRequest('/profile', {
            method: 'PUT',
            json: {
              email: body.querySelector('#edEmail').value.trim(),
              nomor_handphone: body.querySelector('#edHP').value.trim(),
              nomor_telepon: body.querySelector('#edTelp').value.trim(),
              alamat: body.querySelector('#edAlamat').value.trim(),
            },
          });
          state.employee = res.data;
          setSafeStorage(STORAGE.EMP, res.data);
          state.profileNotice = { tone: 'success', text: res.message || 'Profil berhasil diperbarui.' };
          close();
          render();
        } catch (err) {
          errBox.innerHTML = `<div class="inline-notice error">${esc(err.message)}</div>`;
          btn.disabled = false;
          btn.textContent = 'Simpan Perubahan';
        }
      });
    });
  });

  document.getElementById('logoutBtn')?.addEventListener('click', async () => {
    const ok = await openConfirmDialog({
      title: 'Keluar dari Absensi Loewix?',
      message: 'Anda dapat masuk kembali kapan saja dengan username dan password karyawan.',
      okText: 'Keluar',
    });
    if (ok) logout(false);
  });
}

async function loadFaceStatus() {
  try {
    const res = await apiRequest('/face/status');
    state.faceStatus = res.data;
    if (state.tab === 'profile' && !state.subpage) render();
  } catch {}
}

/* Sub-pages inside Services Hub */
function openSubpage(name) {
  state.subpage = name;
  render();
  if (name === 'payslip') loadPayslip();
  else if (name === 'leaves') loadLeaves();
  else if (name === 'cashbon') loadCashbon();
  else if (name === 'calendar') loadCalendar();
  else if (name === 'performance') loadPerformance();
  else if (name === 'announcements') loadAnnouncements();
}

function renderSubpageShell(title, contentHtml) {
  return `
    <div class="shell-page">
      <header class="subpage-head">
        <button type="button" id="subBackBtn" class="back-btn" aria-label="Kembali">‹</button>
        <h1 class="subpage-title">${esc(title)}</h1>
      </header>
      <div class="page-pad" style="padding-top:14px;">
        ${contentHtml}
      </div>
    </div>
  `;
}

/* Subpage 1: Slip Gaji */
function renderPayslipPage() {
  const p = state.payslip;
  const d = p.data;
  return renderSubpageShell('Slip Gaji', `
    <div class="stepper">
      <button type="button" id="slipPrevBtn" class="stepper-btn">‹</button>
      <span class="stepper-label">${MONTH_NAMES_ID[p.month - 1]} ${p.year}</span>
      <button type="button" id="slipNextBtn" class="stepper-btn">›</button>
    </div>
    ${p.error ? `<div class="inline-notice error">${esc(p.error)}</div>` : ''}
    ${p.loading && !d ? renderLoadingCard(180) : d ? `
      <div class="payroll-card">
        <div class="payroll-row1">
          <span class="fintech-glyph" aria-hidden="true">L</span>
          <span class="payroll-eyebrow">SLIP GAJI RESMI</span>
          <span class="payroll-period">${esc(d.periode_label)}</span>
        </div>
        <div class="payroll-row2">
          ${ICONS.emvChip}
          ${ICONS.nfcWaves}
        </div>
        <div class="payroll-amount tabular">${esc(d.gaji_bersih_formatted)}</div>
        <div class="payroll-footer">
          <div class="payroll-holder-pill">
            <span class="payroll-meta-k">KARYAWAN</span>
            <span class="payroll-meta-v">${esc(d.nama)} (${esc(d.nik)})</span>
          </div>
          <div class="payroll-paydate">
            <span class="payroll-meta-k">REKENING</span>
            <span class="payroll-meta-v tabular">${esc(d.nama_bank)} &middot; ${esc(d.nomor_rekening)}</span>
          </div>
          <span class="dual-circle-btn" aria-hidden="true"><span class="dual-c1"></span><span class="dual-c2"></span></span>
        </div>
      </div>

      <div class="loewix-card">
        <h2 class="section-title" style="margin-bottom:8px;">Pendapatan (${esc(d.subtotal_pendapatan_formatted)})</h2>
        ${(d.pendapatan || []).map((it) => `
          <div class="kv-row"><span class="kv-k">${esc(it.deskripsi)}</span><span class="kv-v tabular" style="color:var(--emerald);">${esc(it.jumlah_formatted)}</span></div>
        `).join('')}
      </div>

      <div class="loewix-card">
        <h2 class="section-title" style="margin-bottom:8px;">Potongan (${esc(d.subtotal_potongan_formatted)})</h2>
        ${(d.potongan || []).length ? d.potongan.map((it) => `
          <div class="kv-row"><span class="kv-k">${esc(it.deskripsi)}</span><span class="kv-v tabular" style="color:var(--danger);">${esc(it.jumlah_formatted)}</span></div>
        `).join('') : '<p style="margin:0;font-size:13px;color:var(--ink-2);">Tidak ada potongan bulan ini.</p>'}
      </div>

      ${d.info_cuti ? `
        <div class="loewix-card">
          <h2 class="section-title" style="margin-bottom:8px;">Info Kuota Cuti</h2>
          <div class="kv-row"><span class="kv-k">Jatah Tahunan</span><span class="kv-v tabular">${esc(d.info_cuti.jatah)} hari</span></div>
          <div class="kv-row"><span class="kv-k">Terpakai Tahun Berjalan</span><span class="kv-v tabular">${esc(d.info_cuti.terpakai_ytd)} hari</span></div>
          <div class="kv-row"><span class="kv-k">Kelebihan Cuti Bulan Lalu</span><span class="kv-v tabular">${esc(d.info_cuti.hari_kena_denda)} hari</span></div>
        </div>
      ` : ''}
    ` : ''}
  `);
}

async function loadPayslip() {
  state.payslip.loading = true;
  state.payslip.error = null;
  render();
  try {
    const res = await apiRequest(`/payroll/slip?bulan=${state.payslip.month}&tahun=${state.payslip.year}`);
    state.payslip.data = res.data;
  } catch (err) {
    state.payslip.error = err.message;
  } finally {
    state.payslip.loading = false;
    if (state.subpage === 'payslip') render();
  }
}

/* Subpage 2: Cuti & Izin */
function renderLeavesPage() {
  const lv = state.leaves;
  const d = lv.data;
  const st = d?.stats;
  return renderSubpageShell('Cuti & Izin', `
    <div class="stepper">
      <button type="button" id="lvPrevBtn" class="stepper-btn">‹</button>
      <span class="stepper-label">Tahun ${lv.year}</span>
      <button type="button" id="lvNextBtn" class="stepper-btn">›</button>
    </div>
    ${lv.notice ? `<div class="inline-notice ${esc(lv.notice.tone)}">${esc(lv.notice.text)}</div>` : ''}
    ${lv.error ? `<div class="inline-notice error">${esc(lv.error)}</div>` : ''}
    ${lv.loading && !d ? renderLoadingCard(150) : d ? `
      <div class="loewix-card">
        <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:8px;">
          <h2 class="section-title" style="margin:0;">Kuota Cuti Tahunan</h2>
          <span class="pill ${st.sisa > 0 ? 'pill-green' : 'pill-red'}">Sisa ${esc(st.sisa)} / ${esc(st.jatah)} hr</span>
        </div>
        <div class="kv-row"><span class="kv-k">Terpakai (Potong Cuti)</span><span class="kv-v tabular">${esc(st.terpakai_potong)} hari</span></div>
        <div class="kv-row"><span class="kv-k">Cuti Khusus (Tidak Potong)</span><span class="kv-v tabular">${esc(st.cuti_khusus)} hari</span></div>
        ${st.is_new_rule ? `
          <div class="kv-row"><span class="kv-k">Batas Pengajuan Bulan Ini</span><span class="kv-v tabular">${esc(st.terpakai_cuti_bulanan ?? 0)} / ${esc(st.batas_cuti_bulanan ?? 3)} hari</span></div>
          <div class="kv-row"><span class="kv-k">Sisa Carry Menit Telat</span><span class="kv-v tabular">${esc(st.sisa_menit_carry ?? 0)} menit</span></div>
        ` : ''}
      </div>

      <button type="button" id="openCreateLeaveBtn" class="ios-btn ios-btn-cerulean">+ Ajukan Cuti / Izin</button>

      <div style="display:flex;flex-direction:column;gap:10px;">
        ${(d.items || []).length ? d.items.map((it) => `
          <article class="loewix-card" style="padding:13px;">
            <div style="display:flex;justify-content:space-between;align-items:center;gap:8px;margin-bottom:6px;">
              <strong style="font-size:14px;">${esc(it.jenis_label)} (${esc(it.durasi_hari)} hr)</strong>
              <span class="pill ${it.verif === 'Yes' ? 'pill-green' : it.verif === 'No' ? 'pill-red' : 'pill-warn'}">${esc(it.verif === 'Yes' ? 'Disetujui' : it.verif === 'No' ? 'Ditolak' : 'Menunggu')}</span>
            </div>
            <div style="font-size:12.5px;color:var(--ink-2);">${esc(it.tgl_mulai_id)} – ${esc(it.tgl_selesai_id)}</div>
            <p style="margin:6px 0 0;font-size:13px;">${esc(it.keterangan)}</p>
          </article>
        `).join('') : `<div class="loewix-card" style="text-align:center;color:var(--ink-2);">Belum ada pengajuan cuti tahun ${lv.year}.</div>`}
      </div>
    ` : ''}
  `);
}

async function loadLeaves() {
  state.leaves.loading = true;
  state.leaves.error = null;
  render();
  try {
    const res = await apiRequest(`/leaves?tahun=${state.leaves.year}`);
    state.leaves.data = res.data;
  } catch (err) {
    state.leaves.error = err.message;
  } finally {
    state.leaves.loading = false;
    if (state.subpage === 'leaves') render();
  }
}

/* Subpage 3: Cashbon */
function renderCashbonPage() {
  const cb = state.cashbon;
  const d = cb.data;
  return renderSubpageShell('Cashbon', `
    ${cb.notice ? `<div class="inline-notice ${esc(cb.notice.tone)}">${esc(cb.notice.text)}</div>` : ''}
    ${cb.error ? `<div class="inline-notice error">${esc(cb.error)}</div>` : ''}
    ${cb.loading && !d ? renderLoadingCard(150) : d ? `
      <div class="loewix-card">
        <div class="kv-row"><span class="kv-k">Batas Maksimal Pinjaman</span><span class="kv-v tabular" style="color:var(--emerald);">${esc(d.max_limit_formatted)}</span></div>
        <div class="kv-row"><span class="kv-k">Status Kelayakan</span><span class="kv-v">${d.eligible_tenure ? 'Memenuhi syarat' : 'Masa kerja belum cukup'}</span></div>
      </div>
      <button type="button" id="openCreateCashbonBtn" class="ios-btn ios-btn-emerald" ${!d.eligible_tenure || d.has_active_request ? 'disabled' : ''}>
        ${d.has_active_request ? 'Masih Ada Pengajuan Aktif' : '+ Ajukan Cashbon'}
      </button>
      <div style="display:flex;flex-direction:column;gap:10px;">
        ${(d.items || []).length ? d.items.map((it) => `
          <article class="loewix-card" style="padding:13px;">
            <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:4px;">
              <strong class="tabular">${esc(it.jumlah_formatted)}</strong>
              <span class="pill ${String(it.status).toLowerCase().includes('setuju') || it.status === 'Approved' ? 'pill-green' : String(it.status).toLowerCase().includes('tolak') ? 'pill-red' : 'pill-warn'}">${esc(it.status)}</span>
            </div>
            <div style="font-size:12px;color:var(--ink-2);">${esc(it.tanggal_id)} · Cicil ${esc(it.cicil)}x (${esc(it.cicilan_per_bulan_formatted)}/bln)</div>
            <p style="margin:6px 0 0;font-size:13px;">${esc(it.keterangan)}</p>
          </article>
        `).join('') : `<div class="loewix-card" style="text-align:center;color:var(--ink-2);">Belum ada riwayat cashbon.</div>`}
      </div>
    ` : ''}
  `);
}

async function loadCashbon() {
  state.cashbon.loading = true;
  state.cashbon.error = null;
  render();
  try {
    const res = await apiRequest('/cashbon');
    state.cashbon.data = res.data;
  } catch (err) {
    state.cashbon.error = err.message;
  } finally {
    state.cashbon.loading = false;
    if (state.subpage === 'cashbon') render();
  }
}

/* Subpage 4: Kalender Kerja */
function renderCalendarPage() {
  const c = state.calendar;
  const d = c.data;
  return renderSubpageShell('Kalender Kerja', `
    <div class="stepper">
      <button type="button" id="calPrevBtn" class="stepper-btn">‹</button>
      <span class="stepper-label">${MONTH_NAMES_ID[c.month - 1]} ${c.year}</span>
      <button type="button" id="calNextBtn" class="stepper-btn">›</button>
    </div>
    ${c.error ? `<div class="inline-notice error">${esc(c.error)}</div>` : ''}
    ${c.loading && !d ? renderLoadingCard(150) : d ? `
      <div class="bento-2">
        <div class="bento-tile"><span class="bento-k">Libur Nasional</span><span class="bento-v tabular">${esc(d.total_libur)}</span></div>
        <div class="bento-tile"><span class="bento-k">Acara · Ultah</span><span class="bento-v tabular">${esc(d.total_acara)} · ${esc(d.total_ultah)}</span></div>
      </div>
      ${(d.today_birthdays || []).length ? `
        <div class="loewix-card">
          <h2 class="section-title" style="margin-bottom:8px;">🎂 Ulang Tahun Hari Ini</h2>
          ${d.today_birthdays.map((p) => `<div class="kv-row"><span class="kv-k">${esc(p.nama)}</span><span class="kv-v">${esc(p.jabatan)}</span></div>`).join('')}
        </div>
      ` : ''}
      <div style="display:flex;flex-direction:column;gap:10px;">
        ${(d.events || []).length ? d.events.map((ev) => `
          <article class="loewix-card" style="padding:13px;display:flex;justify-content:space-between;align-items:center;gap:10px;">
            <div>
              <strong style="font-size:14px;">${esc(ev.title)}</strong>
              <div style="font-size:12px;color:var(--ink-2);">${esc(ev.day_name)}, ${esc(ev.date_id)}</div>
            </div>
            <span class="pill ${ev.category === 'libur' ? 'pill-red' : ev.category === 'ultah' ? 'pill-warn' : 'pill-blue'}">${esc(ev.label)}</span>
          </article>
        `).join('') : `<div class="loewix-card" style="text-align:center;color:var(--ink-2);">Tidak ada agenda tercatat bulan ini.</div>`}
      </div>
    ` : ''}
  `);
}

async function loadCalendar() {
  state.calendar.loading = true;
  state.calendar.error = null;
  render();
  try {
    const res = await apiRequest(`/calendar?bulan=${state.calendar.month}&tahun=${state.calendar.year}`);
    state.calendar.data = res.data;
  } catch (err) {
    state.calendar.error = err.message;
  } finally {
    state.calendar.loading = false;
    if (state.subpage === 'calendar') render();
  }
}

/* Subpage 5: Peringkat Kinerja */
function renderPerformancePage() {
  const pf = state.performance;
  const d = pf.data;
  const list = pf.rankTab === 'telat' ? d?.top_telat : pf.rankTab === 'cuti' ? d?.top_cuti : d?.top_performance;

  return renderSubpageShell('Peringkat Kinerja', `
    <div class="segmented">
      <button type="button" class="seg-btn pf-type-btn ${pf.type === 'monthly' ? 'active' : ''}" data-type="monthly">Bulanan</button>
      <button type="button" class="seg-btn pf-type-btn ${pf.type === 'yearly' ? 'active' : ''}" data-type="yearly">Tahunan</button>
    </div>
    <div class="stepper">
      <button type="button" id="pfPrevBtn" class="stepper-btn">‹</button>
      <span class="stepper-label">${pf.type === 'yearly' ? `Tahun ${pf.year}` : `${MONTH_NAMES_ID[pf.month - 1]} ${pf.year}`}</span>
      <button type="button" id="pfNextBtn" class="stepper-btn">›</button>
    </div>
    ${pf.error ? `<div class="inline-notice error">${esc(pf.error)}</div>` : ''}
    ${pf.loading && !d ? renderLoadingCard(150) : d ? `
      ${d.my_performance ? `
        <div class="loewix-card">
          <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:8px;">
            <strong style="font-size:14px;">Performa Saya</strong>
            <span class="pill pill-blue">Peringkat #${esc(d.my_performance.rank)}</span>
          </div>
          <div class="bento-2">
            <div class="bento-tile"><span class="bento-k">Skor Kinerja</span><span class="bento-v tabular">${esc(Math.round(d.my_performance.performance_score))}</span></div>
            <div class="bento-tile"><span class="bento-k">Hadir · Telat</span><span class="bento-v tabular">${esc(d.my_performance.hadir_count)}h · ${esc(d.my_performance.total_telat_menit)}m</span></div>
          </div>
        </div>
      ` : ''}

      <div class="segmented">
        <button type="button" class="seg-btn pf-rank-btn ${pf.rankTab === 'top' ? 'active' : ''}" data-rank="top">Top Kinerja</button>
        <button type="button" class="seg-btn pf-rank-btn ${pf.rankTab === 'telat' ? 'active' : ''}" data-rank="telat">Terlambat</button>
        <button type="button" class="seg-btn pf-rank-btn ${pf.rankTab === 'cuti' ? 'active' : ''}" data-rank="cuti">Cuti</button>
      </div>

      <div class="loewix-card list-group-card">
        ${(list || []).map((row, idx) => `
          <div class="list-row" style="${row.is_me ? 'background:var(--cerulean-tint);' : ''}">
            <strong style="width:26px;color:var(--cerulean);" class="tabular">#${esc(row.rank || idx + 1)}</strong>
            <div class="row-text">
              <p class="row-title">${esc(row.nama)} ${row.is_me ? '(Saya)' : ''}</p>
              <p class="row-sub">${esc(row.jabatan)} · Hadir ${esc(row.hadir_count)}h · Telat ${esc(row.total_telat_menit)}m</p>
            </div>
            <strong class="tabular">${esc(Math.round(row.performance_score))}</strong>
          </div>
        `).join('')}
      </div>
    ` : ''}
  `);
}

async function loadPerformance() {
  state.performance.loading = true;
  state.performance.error = null;
  render();
  try {
    const res = await apiRequest(`/performance?type=${state.performance.type}&bulan=${state.performance.month}&tahun=${state.performance.year}`);
    state.performance.data = res.data;
  } catch (err) {
    state.performance.error = err.message;
  } finally {
    state.performance.loading = false;
    if (state.subpage === 'performance') render();
  }
}

/* Subpage 6: Pengumuman */
function renderAnnouncementsPage() {
  const an = state.announcements;
  return renderSubpageShell('Pengumuman', `
    ${an.error ? `<div class="inline-notice error">${esc(an.error)}</div>` : ''}
    ${an.loading && !an.items ? renderLoadingCard(150) : (an.items || []).length ? `
      <div style="display:flex;flex-direction:column;gap:12px;">
        ${an.items.map((it) => `
          <article class="loewix-card">
            <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:8px;">
              <span class="pill pill-red">${esc(it.jenis_label || 'Informasi')}</span>
              <span style="font-size:11.5px;color:var(--ink-3);">${esc(it.created_at_label)}</span>
            </div>
            <h2 style="margin:0 0 6px;font-size:16px;font-weight:800;">${esc(it.judul)}</h2>
            ${it.gambar_url ? `<img src="${esc(it.gambar_url)}" alt="" style="width:100%;border-radius:12px;margin-bottom:8px;">` : ''}
            <p style="margin:0;font-size:13.5px;color:var(--ink-2);line-height:1.5;white-space:pre-line;">${esc(it.isi_plain)}</p>
            ${(it.links || []).map((lk) => `
              <a href="${esc(lk.url)}" target="_blank" rel="noopener" class="ios-btn ios-btn-soft" style="margin-top:10px;min-height:42px;text-decoration:none;">
                ${esc(lk.title || 'Buka Lampiran')} ↗
              </a>
            `).join('')}
          </article>
        `).join('')}
      </div>
    ` : `<div class="loewix-card" style="text-align:center;color:var(--ink-2);">Belum ada pengumuman.</div>`}
  `);
}

async function loadAnnouncements() {
  state.announcements.loading = true;
  state.announcements.error = null;
  render();
  try {
    const res = await apiRequest('/announcements');
    state.announcements.items = res.data?.items || [];
  } catch (err) {
    state.announcements.error = err.message;
  } finally {
    state.announcements.loading = false;
    if (state.subpage === 'announcements') render();
  }
}

function bindSubpageEvents() {
  document.getElementById('subBackBtn')?.addEventListener('click', () => {
    state.subpage = null;
    render();
  });

  // Slip Gaji steppers
  document.getElementById('slipPrevBtn')?.addEventListener('click', () => {
    if (state.payslip.month === 1) { state.payslip.month = 12; state.payslip.year--; }
    else state.payslip.month--;
    loadPayslip();
  });
  document.getElementById('slipNextBtn')?.addEventListener('click', () => {
    if (state.payslip.month === 12) { state.payslip.month = 1; state.payslip.year++; }
    else state.payslip.month++;
    loadPayslip();
  });

  // Cuti steppers + create sheet
  document.getElementById('lvPrevBtn')?.addEventListener('click', () => { state.leaves.year--; loadLeaves(); });
  document.getElementById('lvNextBtn')?.addEventListener('click', () => { state.leaves.year++; loadLeaves(); });
  document.getElementById('openCreateLeaveBtn')?.addEventListener('click', () => {
    const todayYmd = nowJakarta().ymd;
    openSheetDialog('Ajukan Cuti / Izin', (body, close) => {
      body.innerHTML = `
        <form id="leaveForm" class="form-stack">
          <div class="field-group">
            <label for="lvJenis">Jenis Cuti</label>
            <select id="lvJenis" class="ios-select">
              <option value="dipotong">Cuti Tahunan / Izin (Potong Cuti)</option>
              <option value="khusus">Cuti Khusus (Sakit Surat Dokter / Pernikahan / Duka)</option>
            </select>
          </div>
          <div class="bento-2">
            <div class="field-group">
              <label for="lvStart">Tanggal Mulai</label>
              <input id="lvStart" type="date" class="ios-input" value="${todayYmd}" required>
            </div>
            <div class="field-group">
              <label for="lvEnd">Tanggal Selesai</label>
              <input id="lvEnd" type="date" class="ios-input" value="${todayYmd}" required>
            </div>
          </div>
          <div class="field-group">
            <label for="lvKet">Keterangan</label>
            <textarea id="lvKet" class="ios-textarea" rows="3" placeholder="Tuliskan alasan cuti/izin" required></textarea>
          </div>
          <div class="field-group">
            <label for="lvBukti">Lampiran Bukti (Opsional JPG/PNG/PDF)</label>
            <input id="lvBukti" type="file" accept=".jpg,.jpeg,.png,.pdf" class="ios-input">
          </div>
          <div id="lvErrSlot"></div>
          <button type="submit" id="lvSubmitBtn" class="ios-btn ios-btn-cerulean">Kirim Pengajuan</button>
        </form>
      `;
      body.querySelector('#leaveForm').addEventListener('submit', async (e) => {
        e.preventDefault();
        const btn = body.querySelector('#lvSubmitBtn');
        const errSlot = body.querySelector('#lvErrSlot');
        btn.disabled = true;
        btn.textContent = 'Mengirim...';
        try {
          const fd = new FormData();
          fd.append('tgl_mulai', body.querySelector('#lvStart').value);
          fd.append('tgl_selesai', body.querySelector('#lvEnd').value);
          fd.append('jenis', body.querySelector('#lvJenis').value);
          fd.append('keterangan', body.querySelector('#lvKet').value.trim());
          const file = body.querySelector('#lvBukti').files?.[0];
          if (file) fd.append('bukti', file);
          const res = await apiRequest('/leaves', { method: 'POST', body: fd });
          state.leaves.notice = { tone: 'success', text: res.message || 'Pengajuan cuti berhasil dikirim.' };
          close();
          loadLeaves();
        } catch (err) {
          errSlot.innerHTML = `<div class="inline-notice error">${esc(err.message)}</div>`;
          btn.disabled = false;
          btn.textContent = 'Kirim Pengajuan';
        }
      });
    });
  });

  // Cashbon create sheet
  document.getElementById('openCreateCashbonBtn')?.addEventListener('click', () => {
    const maxLim = state.cashbon.data?.max_limit || 0;
    openSheetDialog('Ajukan Cashbon', (body, close) => {
      body.innerHTML = `
        <form id="cashbonForm" class="form-stack">
          <div class="inline-notice info">Batas maksimal pinjaman Anda: ${esc(rupiah(maxLim))}</div>
          <div class="field-group">
            <label for="cbJumlah">Nominal (Rp)</label>
            <input id="cbJumlah" type="number" inputmode="numeric" min="10000" step="10000" class="ios-input" placeholder="Contoh: 500000" required>
          </div>
          <div class="field-group">
            <label for="cbCicil">Tenor Cicilan (Bulan)</label>
            <select id="cbCicil" class="ios-select">
              <option value="1">1 Bulan</option>
              <option value="2">2 Bulan</option>
              <option value="3">3 Bulan</option>
              <option value="6">6 Bulan</option>
            </select>
          </div>
          <div class="field-group">
            <label for="cbKet">Keperluan</label>
            <textarea id="cbKet" class="ios-textarea" rows="3" placeholder="Tuliskan keperluan cashbon" required></textarea>
          </div>
          <div id="cbErrSlot"></div>
          <button type="submit" id="cbSubmitBtn" class="ios-btn ios-btn-emerald">Kirim Pengajuan</button>
        </form>
      `;
      body.querySelector('#cashbonForm').addEventListener('submit', async (e) => {
        e.preventDefault();
        const btn = body.querySelector('#cbSubmitBtn');
        const errSlot = body.querySelector('#cbErrSlot');
        btn.disabled = true;
        btn.textContent = 'Mengirim...';
        try {
          const res = await apiRequest('/cashbon', {
            method: 'POST',
            json: {
              jumlah: Number(body.querySelector('#cbJumlah').value),
              cicil: Number(body.querySelector('#cbCicil').value),
              keterangan: body.querySelector('#cbKet').value.trim(),
            },
          });
          state.cashbon.notice = { tone: 'success', text: res.message || 'Pengajuan cashbon berhasil dikirim.' };
          close();
          loadCashbon();
        } catch (err) {
          errSlot.innerHTML = `<div class="inline-notice error">${esc(err.message)}</div>`;
          btn.disabled = false;
          btn.textContent = 'Kirim Pengajuan';
        }
      });
    });
  });

  // Calendar steppers
  document.getElementById('calPrevBtn')?.addEventListener('click', () => {
    if (state.calendar.month === 1) { state.calendar.month = 12; state.calendar.year--; }
    else state.calendar.month--;
    loadCalendar();
  });
  document.getElementById('calNextBtn')?.addEventListener('click', () => {
    if (state.calendar.month === 12) { state.calendar.month = 1; state.calendar.year++; }
    else state.calendar.month++;
    loadCalendar();
  });

  // Performance controls
  document.querySelectorAll('.pf-type-btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      state.performance.type = btn.dataset.type;
      loadPerformance();
    });
  });
  document.querySelectorAll('.pf-rank-btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      state.performance.rankTab = btn.dataset.rank;
      render();
    });
  });
  document.getElementById('pfPrevBtn')?.addEventListener('click', () => {
    if (state.performance.type === 'yearly') state.performance.year--;
    else if (state.performance.month === 1) { state.performance.month = 12; state.performance.year--; }
    else state.performance.month--;
    loadPerformance();
  });
  document.getElementById('pfNextBtn')?.addEventListener('click', () => {
    if (state.performance.type === 'yearly') state.performance.year++;
    else if (state.performance.month === 12) { state.performance.month = 1; state.performance.year++; }
    else state.performance.month++;
    loadPerformance();
  });
}

/* Tabbar + Main Router */
function renderTabBar() {
  const tabs = [
    { id: 'dashboard', label: 'Beranda', icon: ICONS.home },
    { id: 'attendance', label: 'Presensi', icon: ICONS.camera },
    { id: 'services', label: 'Layanan', icon: ICONS.grid },
    { id: 'history', label: 'Riwayat', icon: ICONS.history },
    { id: 'profile', label: 'Profil', icon: ICONS.profile },
  ];
  return `
    <nav class="tabbar" aria-label="Menu Utama">
      ${tabs.map((t) => `
        <button type="button" class="tab-item ${state.tab === t.id && !state.subpage ? 'active' : ''}" data-tab="${t.id}">
          ${t.icon}
          <span>${t.label}</span>
        </button>
      `).join('')}
    </nav>
  `;
}

function switchTab(tabId) {
  if (state.tab === 'attendance' && tabId !== 'attendance') {
    stopGeolocation();
    destroyMap();
  }
  state.subpage = null;
  state.tab = tabId;
  render();

  if (tabId === 'dashboard') loadDashboard(false);
  else if (tabId === 'attendance') loadAttendanceToday();
  else if (tabId === 'history' && !state.history.data) loadHistory();
  else if (tabId === 'profile') loadFaceStatus();
}

function render() {
  const root = document.getElementById('app');
  if (!state.token) {
    root.innerHTML = renderLogin();
    bindLoginEvents();
    return;
  }

  let bodyHtml = '';
  if (state.subpage) {
    if (state.subpage === 'payslip') bodyHtml = renderPayslipPage();
    else if (state.subpage === 'leaves') bodyHtml = renderLeavesPage();
    else if (state.subpage === 'cashbon') bodyHtml = renderCashbonPage();
    else if (state.subpage === 'calendar') bodyHtml = renderCalendarPage();
    else if (state.subpage === 'performance') bodyHtml = renderPerformancePage();
    else if (state.subpage === 'announcements') bodyHtml = renderAnnouncementsPage();
  } else {
    if (state.tab === 'dashboard') bodyHtml = renderDashboard();
    else if (state.tab === 'attendance') bodyHtml = renderAttendance();
    else if (state.tab === 'services') bodyHtml = renderServicesHub();
    else if (state.tab === 'history') bodyHtml = renderHistory();
    else if (state.tab === 'profile') bodyHtml = renderProfile();
  }

  root.innerHTML = bodyHtml + renderTabBar();

  document.querySelectorAll('.tab-item').forEach((btn) => {
    btn.addEventListener('click', () => switchTab(btn.dataset.tab));
  });

  if (state.subpage) {
    bindSubpageEvents();
  } else {
    if (state.tab === 'dashboard') bindDashboardEvents();
    else if (state.tab === 'attendance') bindAttendanceEvents();
    else if (state.tab === 'services') bindServicesEvents();
    else if (state.tab === 'history') bindHistoryEvents();
    else if (state.tab === 'profile') bindProfileEvents();
  }
}

/* Boot */
(function init() {
  const sheetDlg = document.getElementById('sheetDialog');
  const confirmDlg = document.getElementById('confirmDialog');
  document.getElementById('sheetDialogClose')?.addEventListener('click', () => sheetDlg.close());
  setupLightDismissFallback(sheetDlg);
  setupLightDismissFallback(confirmDlg);

  render();
  if (state.token) {
    loadDashboard(true);
    setTimeout(() => {
      warmBiometricLandmarker().catch(() => {});
    }, 500);
    setTimeout(() => {
      preloadChikaRig('checkoutReminder');
      preloadChikaRig('offline');
    }, 1200);
    apiRequest('/auth/me').then((res) => {
      if (res.data) {
        state.employee = res.data;
        setSafeStorage(STORAGE.EMP, res.data);
      }
    }).catch(() => {});
  }
})();

