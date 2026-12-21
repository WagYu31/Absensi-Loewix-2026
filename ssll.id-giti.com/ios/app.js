/* Absensi Loewix — iPhone Safari Web App Client (/ios/) */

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
    logout(true);
    throw new Error((payload && payload.message) || 'Sesi login berakhir. Silakan masuk kembali.');
  }
  if (!res.ok || (payload && payload.success === false)) {
    throw new Error((payload && payload.message) || `Terjadi kesalahan server (${res.status}).`);
  }
  return payload || { success: true, message: '', data: null };
}

/* Theme manager (per Modern Web Guidance dark-mode-toggle) */
function getThemePreference() {
  try {
    const v = localStorage.getItem(STORAGE.THEME);
    return v === 'light' || v === 'dark' ? v : 'system';
  } catch {
    return 'system';
  }
}

function applyThemePreference(mode) {
  const meta = document.querySelector('meta[name="color-scheme"]');
  if (mode === 'light' || mode === 'dark') {
    setSafeStorage(STORAGE.THEME, mode);
    if (meta) meta.content = mode;
  } else {
    setSafeStorage(STORAGE.THEME, null);
    if (meta) meta.content = 'light dark';
  }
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
    data: null,
    loading: false,
    error: null,
  },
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

/* Icons (crisp inline SVGs matching SF Symbols) */
const ICONS = {
  home: `<svg viewBox="0 0 24 24" fill="currentColor"><path d="M11.47 3.84a.75.75 0 0 1 1.06 0l8.69 8.69a.75.75 0 1 0 1.06-1.06l-8.689-8.69a2.25 2.25 0 0 0-3.182 0l-8.69 8.69a.75.75 0 0 0 1.061 1.06l8.69-8.69Z"/><path d="m12 5.432 8.159 8.159c.03.03.06.058.091.086v6.198c0 1.035-.84 1.875-1.875 1.875H15a.75.75 0 0 1-.75-.75v-4.5a.75.75 0 0 0-.75-.75h-3a.75.75 0 0 0-.75.75V21a.75.75 0 0 1-.75.75H5.625a1.875 1.875 0 0 1-1.875-1.875v-6.198a2.29 2.29 0 0 0 .091-.086L12 5.43Z"/></svg>`,
  camera: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 7V5a2 2 0 0 1 2-2h2M16 3h2a2 2 0 0 1 2 2v2M20 17v2a2 2 0 0 1-2 2h-2M8 21H6a2 2 0 0 1-2-2v-2"/><circle cx="12" cy="12" r="3.5"/></svg>`,
  grid: `<svg viewBox="0 0 24 24" fill="currentColor"><rect x="3" y="3" width="8" height="8" rx="2.2"/><rect x="13" y="3" width="8" height="8" rx="2.2"/><rect x="3" y="13" width="8" height="8" rx="2.2"/><rect x="13" y="13" width="8" height="8" rx="2.2"/></svg>`,
  history: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="4" width="18" height="17" rx="3"/><path d="M8 2v4M16 2v4M3 9h18M12 13v3l2 1"/></svg>`,
  profile: `<svg viewBox="0 0 24 24" fill="currentColor"><path fill-rule="evenodd" d="M18.685 19.097A9.723 9.723 0 0 0 21.75 12c0-5.385-4.365-9.75-9.75-9.75S2.25 6.615 2.25 12a9.723 9.723 0 0 0 3.065 7.097A9.716 9.716 0 0 0 12 21.75a9.716 9.716 0 0 0 6.685-2.653Zm-12.54-1.285A7.486 7.486 0 0 1 12 15a7.486 7.486 0 0 1 5.855 2.812A8.224 8.224 0 0 1 12 20.25a8.224 8.224 0 0 1-5.855-2.438ZM15.75 9a3.75 3.75 0 1 1-7.5 0 3.75 3.75 0 0 1 7.5 0Z" clip-rule="evenodd"/></svg>`,
  bell: `<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9"/><path d="M10.3 21a1.94 1.94 0 0 0 3.4 0"/></svg>`,
  eye: `<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7-10-7-10-7Z"/><circle cx="12" cy="12" r="3"/></svg>`,
  eyeOff: `<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M9.88 9.88a3 3 0 1 0 4.24 4.24"/><path d="M10.73 5.08A10.43 10.43 0 0 1 12 5c6.4 0 10 7 10 7a13.16 13.16 0 0 1-1.67 2.68"/><path d="M6.61 6.61A13.526 13.526 0 0 0 2 12s3.6 7 10 7a9.74 9.74 0 0 0 5.39-1.61"/><line x1="2" x2="22" y1="2" y2="22"/></svg>`,
  user: `<svg class="field-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><circle cx="12" cy="8" r="4"/><path d="M4 20c1.5-4 4.5-6 8-6s6.5 2 8 6"/></svg>`,
  lock: `<svg class="field-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect x="4" y="11" width="16" height="10" rx="2"/><path d="M8 11V7a4 4 0 0 1 8 0v4"/></svg>`,
};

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

        <div id="loginErrorSlot"></div>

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
          <a href="/index.php?classic=1" class="classic-link">Masuk sebagai Admin / HRD atau Web Klasik →</a>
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
    errSlot.innerHTML = '';

    try {
      const res = await apiRequest('/auth/login', {
        method: 'POST',
        json: { username, password },
      });
      const data = res.data;
      state.token = data.token;
      state.employee = data.employee;
      setSafeStorage(STORAGE.TOKEN, data.token);
      setSafeStorage(STORAGE.EMP, data.employee);

      const keep = remChk.checked;
      setSafeStorage(STORAGE.REMEMBER_FLAG, keep ? '1' : '0');
      setSafeStorage(STORAGE.REMEMBER_USER, keep ? username : null);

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

function renderAvatar(emp, large = false) {
  const cls = large ? 'avatar-ring avatar-ring-lg' : 'avatar-ring';
  const init = esc(employeeInitials(emp));
  if (emp?.photo_url) {
    return `<div class="${cls}"><div class="avatar-inner"><img src="${esc(emp.photo_url)}" alt="${esc(emp.nama)}" onerror="this.remove()"></div></div>`;
  }
  return `<div class="${cls}"><div class="avatar-inner">${init}</div></div>`;
}

/* Tab 1: Beranda */
function renderDashboard() {
  const d = state.dashboard;
  const emp = d?.employee || state.employee;
  const firstName = String(emp?.nama || 'Karyawan').trim().split(/\s+/)[0];
  const payroll = d?.payroll_estimate;
  const today = d?.today;
  const summary = d?.attendance_summary;
  const latest = d?.latest_announcement;
  const bannerClosed = (() => { try { return localStorage.getItem(STORAGE.PWA_BANNER_DISMISSED) === '1'; } catch { return false; } })();

  const showChikaReminder = (() => {
    const t = nowJakarta();
    const weekday = new Date().toLocaleDateString('en-US', { timeZone: 'Asia/Jakarta', weekday: 'short' });
    if (weekday === 'Sun') return false;
    const mins = t.hour * 60 + t.minute;
    if (mins < 17 * 60 + 45 || mins > 19 * 60) return false;
    if (!today?.masuk || today?.pulang) return false;
    try { return localStorage.getItem(STORAGE.CHIKA_DISMISSED_DATE) !== t.ymd; } catch { return true; }
  })();

  return `
    <div class="shell-page skywash-bg">
      <div class="page-pad">
        <header class="brand-topbar">
          <div class="brand-pill">
            <img src="/img/loewix-logo.png" alt="Loewix" onerror="this.src='/img/loewix-icon-192.png'">
            <span class="brand-wordmark">Absensi Loewix</span>
          </div>
          <button type="button" id="dashBellBtn" class="bell-btn" aria-label="Pengumuman">
            ${ICONS.bell}
            ${latest ? '<span class="bell-dot"></span>' : ''}
          </button>
        </header>

        <div class="greeting-row">
          ${renderAvatar(emp)}
          <div>
            <h1 class="greet-title">${esc(greetingNow())}, ${esc(firstName)}</h1>
            <p class="greet-meta">
              ${esc(d?.server_date_label || 'Memuat jadwal...')}
              ${emp?.jabatan ? ` · <span class="greet-role">${esc(emp.jabatan)}</span>` : ''}
            </p>
          </div>
        </div>

        ${!isStandalonePWA() && !bannerClosed ? `
          <div class="pwa-banner" id="pwaGuideBanner">
            <img src="/img/loewix-icon-192.png" alt="" width="36" height="36" style="border-radius:9px;">
            <div>
              <strong>Simpan ke Layar Utama iPhone</strong>
              Ketuk tombol <b>Bagikan (Share)</b> di Safari → <b>Tambahkan ke Layar Utama</b> agar buka layar penuh seperti aplikasi.
            </div>
            <button type="button" id="closePwaBanner" class="pwa-close" aria-label="Tutup panduan">&times;</button>
          </div>
        ` : ''}

        ${showChikaReminder ? `
          <div class="chika-card" id="chikaReminderCard">
            <img src="/ios/assets/chika-reminder.png" alt="Pengingat Pulang">
            <div style="flex:1;">
              <strong style="display:block;font-size:13.5px;">Sebentar lagi jam pulang!</strong>
              <span style="font-size:12px;">Jangan lupa tekan <b>Absen Pulang</b> sebelum keluar kantor ya.</span>
              <div style="margin-top:8px;display:flex;gap:8px;">
                <button type="button" id="chikaGoAbsen" class="cap-white" style="background:#92400E;color:#FFF;">Absen Pulang</button>
                <button type="button" id="chikaDismiss" class="cap-glass" style="color:#78350F;border-color:rgba(120,53,15,0.3);">Nanti</button>
              </div>
            </div>
          </div>
        ` : ''}

        ${state.dashboardError ? `<div class="inline-notice error">${esc(state.dashboardError)}</div>` : ''}

        ${payroll ? renderPayrollCard(payroll, emp) : renderLoadingCard(180)}

        <div class="shortcuts-dock">
          <button type="button" class="shortcut-btn" data-subpage="payslip">
            <span class="shortcut-icon" style="background:var(--emerald-tint);color:var(--emerald);">💸</span>
            <span class="shortcut-label">Slip Gaji</span>
          </button>
          <button type="button" class="shortcut-btn" data-subpage="leaves">
            <span class="shortcut-icon" style="background:var(--warning-tint);color:var(--warning);">📅</span>
            <span class="shortcut-label">Cuti</span>
          </button>
          <button type="button" class="shortcut-btn" data-subpage="cashbon">
            <span class="shortcut-icon" style="background:var(--cerulean-tint);color:var(--cerulean);">💳</span>
            <span class="shortcut-label">Cashbon</span>
          </button>
          <button type="button" class="shortcut-btn" data-subpage="performance">
            <span class="shortcut-icon" style="background:var(--indigo-tint);color:var(--indigo);">📊</span>
            <span class="shortcut-label">Kinerja</span>
          </button>
        </div>

        <section>
          <div class="section-head">
            <div class="section-title-wrap">
              <span class="section-dot" style="background:var(--cerulean);"></span>
              <h2 class="section-title">Presensi Hari Ini</h2>
            </div>
            <span class="section-trail">${esc(d?.shift?.name || '')}</span>
          </div>
          <div class="bento-2">
            <div class="bento-tile">
              <span class="bento-k">Absen Masuk</span>
              <span class="bento-v tabular">${esc(today?.masuk?.jam || '--:--')}</span>
              ${today?.masuk
                ? `<span class="pill ${today.masuk.verif === 'Yes' ? 'pill-green' : 'pill-warn'}">${today.masuk.verif === 'Yes' ? 'Terverifikasi' : 'Menunggu Verif'}</span>`
                : `<span class="pill pill-muted">Belum absen</span>`}
            </div>
            <div class="bento-tile">
              <span class="bento-k">Absen Pulang</span>
              <span class="bento-v tabular">${esc(today?.pulang?.jam || '--:--')}</span>
              ${today?.pulang
                ? `<span class="pill ${today.pulang.verif === 'Yes' ? 'pill-green' : 'pill-warn'}">${today.pulang.verif === 'Yes' ? 'Terverifikasi' : 'Menunggu Verif'}</span>`
                : `<span class="pill pill-muted">Belum absen</span>`}
            </div>
          </div>
          ${(!today?.masuk || !today?.pulang) ? `
            <button type="button" id="dashGoAttendanceBtn" class="ios-btn ios-btn-cerulean" style="margin-top:10px;">
              ${!today?.masuk ? 'Absen Masuk Sekarang' : 'Absen Pulang Sekarang'}
            </button>
          ` : ''}
        </section>

        ${summary ? `
          <section>
            <div class="section-head">
              <div class="section-title-wrap">
                <span class="section-dot" style="background:var(--emerald);"></span>
                <h2 class="section-title">Ringkasan Bulan Ini</h2>
              </div>
              <span class="section-trail">${esc(summary.periode)}</span>
            </div>
            <div class="bento-2">
              <div class="bento-tile">
                <span class="bento-k">Kehadiran</span>
                <span class="bento-v tabular">${esc(summary.jumlah_hadir)} / ${esc(summary.total_hari_kerja)} hari</span>
              </div>
              <div class="bento-tile">
                <span class="bento-k">Terlambat · Izin</span>
                <span class="bento-v tabular">${esc(summary.total_menit_terlambat)}m · ${esc(summary.jumlah_izin_sakit)}h</span>
              </div>
            </div>
          </section>
        ` : ''}

        ${latest ? `
          <section>
            <div class="section-head">
              <div class="section-title-wrap">
                <span class="section-dot" style="background:var(--danger);"></span>
                <h2 class="section-title">Pengumuman Terbaru</h2>
              </div>
              <button type="button" class="link-btn" data-subpage="announcements">Semua →</button>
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
        <span class="payroll-eyebrow">GAJI BERSIH</span>
        <span class="payroll-period">${esc(payroll.periode)}</span>
        <button type="button" id="toggleSalaryBtn" class="payroll-eye-btn" aria-label="Tampilkan atau sembunyikan gaji">
          ${show ? ICONS.eye : ICONS.eyeOff}
        </button>
      </div>

      <div class="payroll-row2">
        <div class="emv-chip" aria-hidden="true"></div>
        <div class="payroll-chip-actions">
          <button type="button" id="toggleSalaryDetailsBtn" class="cap-glass">
            ${state.showSalaryDetails ? 'Tutup ▴' : 'Rincian ▾'}
          </button>
          <button type="button" class="cap-white" data-subpage="payslip">Slip →</button>
        </div>
      </div>

      <div>
        <div class="payroll-amount tabular">${show ? esc(payroll.gaji_bersih_formatted) : masked}</div>
        <div class="payroll-sub">Gaji Pokok ${show ? esc(payroll.gaji_pokok_formatted) : '••••••••'}</div>
      </div>

      ${state.showSalaryDetails ? `
        <div class="payroll-drawer tabular">
          <div class="payroll-drawer-row"><span>Gaji Pokok</span><span>${show ? esc(rupiah(payroll.gaji_pokok)) : masked}</span></div>
          ${payroll.tunjangan_jabatan > 0 ? `<div class="payroll-drawer-row"><span>Tunj. Jabatan</span><span>${show ? '+' + esc(rupiah(payroll.tunjangan_jabatan)) : '••••••••'}</span></div>` : ''}
          ${payroll.tunjangan_masa_kerja > 0 ? `<div class="payroll-drawer-row"><span>Tunj. Masa Kerja</span><span>${show ? '+' + esc(rupiah(payroll.tunjangan_masa_kerja)) : '••••••••'}</span></div>` : ''}
          ${payroll.tunjangan_lainnya > 0 ? `<div class="payroll-drawer-row"><span>Tunj. Lainnya</span><span>${show ? '+' + esc(rupiah(payroll.tunjangan_lainnya)) : '••••••••'}</span></div>` : ''}
          ${payroll.total_denda > 0 ? `<div class="payroll-drawer-row"><span>Denda Absensi</span><span>${show ? '-' + esc(rupiah(payroll.total_denda)) : '••••••••'}</span></div>` : ''}
          ${payroll.denda_cuti > 0 ? `<div class="payroll-drawer-row"><span>Potongan Kelebihan Cuti</span><span>${show ? '-' + esc(rupiah(payroll.denda_cuti)) : '••••••••'}</span></div>` : ''}
          ${payroll.total_cashbon > 0 ? `<div class="payroll-drawer-row"><span>Potongan Cashbon</span><span>${show ? '-' + esc(rupiah(payroll.total_cashbon)) : '••••••••'}</span></div>` : ''}
        </div>
      ` : ''}

      <div class="payroll-footer">
        <span>${esc(holder)}</span>
        <span>TGL GAJIAN: ${esc(payroll.tanggal_bayar || '-')}</span>
      </div>
    </div>
  `;
}

function renderLoadingCard(height = 120) {
  return `<div class="loewix-card" style="height:${height}px;display:grid;place-items:center;color:var(--ink-3);font-size:13px;">Memuat data...</div>`;
}

function bindDashboardEvents() {
  document.getElementById('dashBellBtn')?.addEventListener('click', () => openSubpage('announcements'));
  document.getElementById('latestAnnCard')?.addEventListener('click', () => openSubpage('announcements'));
  document.getElementById('closePwaBanner')?.addEventListener('click', () => {
    setSafeStorage(STORAGE.PWA_BANNER_DISMISSED, '1');
    document.getElementById('pwaGuideBanner')?.remove();
  });
  document.getElementById('chikaGoAbsen')?.addEventListener('click', () => switchTab('attendance'));
  document.getElementById('chikaDismiss')?.addEventListener('click', () => {
    setSafeStorage(STORAGE.CHIKA_DISMISSED_DATE, nowJakarta().ymd);
    document.getElementById('chikaReminderCard')?.remove();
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

function renderAttendance() {
  const att = state.attendance;
  const shift = att?.shift;
  const today = att?.today;
  const fv = att?.face_verification;
  const dist = currentDistanceMeters();
  const radius = officeCoords().radius;
  const inRadius = dist != null ? dist <= radius : null;
  const distLabel = formatDistanceLabel(dist);
  const t = nowJakarta();

  let badgeHtml = `<span class="map-badge">Mencari GPS...</span>`;
  if (state.geo.error) {
    badgeHtml = `<span class="map-badge" style="color:var(--danger);">GPS Terkunci</span>`;
  } else if (distLabel) {
    badgeHtml = inRadius
      ? `<span class="map-badge" style="color:var(--emerald);">● Dalam Radius (${esc(distLabel)})</span>`
      : `<span class="map-badge" style="color:var(--warning);">● Di Luar Radius (${esc(distLabel)})</span>`;
  }

  let faceHtml = '';
  if (fv && (fv.mode === 'trial' || fv.mode === 'strict')) {
    const tone = fv.is_approved || fv.profile_state === 'approved' ? 'success' : fv.profile_state === 'pending' ? 'warning' : 'error';
    faceHtml = `
      <div class="loewix-card">
        <div style="display:flex;justify-content:space-between;align-items:center;gap:8px;margin-bottom:6px;">
          <strong style="font-size:13.5px;">Verifikasi Wajah (${esc(fv.mode.toUpperCase())})</strong>
          <span class="pill ${tone === 'success' ? 'pill-green' : tone === 'warning' ? 'pill-warn' : 'pill-red'}">${esc(fv.profile_state)}</span>
        </div>
        ${fv.notice ? `<p style="margin:0;font-size:12.5px;color:var(--ink-2);">${esc(fv.notice)}</p>` : ''}
        ${fv.must_enroll ? `<button type="button" id="attEnrollFaceBtn" class="ios-btn ios-btn-soft" style="margin-top:10px;min-height:42px;">Daftarkan Wajah Sekarang</button>` : ''}
      </div>
    `;
  }

  const hasMasuk = Boolean(today?.masuk);
  const hasPulang = Boolean(today?.pulang);
  const blockedStrictFace = Boolean(fv && fv.mode === 'strict' && !fv.can_punch_now);

  let actionBlock = '';
  if (hasMasuk && hasPulang) {
    actionBlock = `<div class="inline-notice success">Presensi masuk dan pulang hari ini sudah lengkap.</div>`;
  } else {
    const wantMasuk = !hasMasuk;
    const lockMsg = wantMasuk && shift?.is_past_check_in_lock
      ? `Presensi masuk terkunci (maksimal 1 jam setelah jam masuk: ${esc(shift.check_in_limit)} WIB).`
      : (!wantMasuk && shift?.is_before_check_out
        ? `Absen pulang baru dapat dilakukan mulai pukul ${esc(shift.min_check_out_time)} WIB.`
        : null);

    actionBlock = `
      ${lockMsg ? `<div class="inline-notice warning">${lockMsg}</div>` : ''}
      <button type="button" id="punchMainBtn" data-type="${wantMasuk ? 'masuk' : 'pulang'}"
        class="ios-btn ${wantMasuk ? 'ios-btn-cerulean' : 'ios-btn-emerald'}"
        ${lockMsg || blockedStrictFace ? 'disabled' : ''}>
        ${wantMasuk ? '📸 Ambil Selfie & Absen Masuk' : '📸 Ambil Selfie & Absen Pulang'}
      </button>
    `;
  }

  return `
    <div class="shell-page">
      <div class="large-title-head">
        <h1 class="large-title">Presensi</h1>
        <button type="button" id="refreshAttBtn" class="cap-white" style="border:1px solid var(--border);">Refresh</button>
      </div>
      <div class="page-pad" style="padding-top:12px;">
        <div class="map-hero">
          <div class="map-overlay-top">
            ${badgeHtml}
            <div class="map-focus-btns">
              <button type="button" id="focusUserBtn" class="map-mini-btn" title="Posisi Saya">📍</button>
              <button type="button" id="focusOfficeBtn" class="map-mini-btn" title="Lokasi Kantor">🏢</button>
            </div>
          </div>
          <div id="geofenceMap" class="map-canvas"></div>
          <div class="map-footer">
            <div class="map-address" id="attAddressLabel">${esc(state.geo.error || state.geo.address)}</div>
          </div>
        </div>

        <div class="loewix-card clock-card">
          <div>
            <div class="live-clock tabular" id="liveClockWIB">${esc(t.hms)}</div>
            <div style="font-size:12px;color:var(--ink-2);">Waktu Indonesia Barat (WIB)</div>
          </div>
          <div style="text-align:right;">
            <span class="pill pill-blue">${esc(shift?.name || 'Shift')}</span>
            <div style="font-size:12px;color:var(--ink-2);margin-top:4px;">${esc(shift?.schedule || '-')}</div>
          </div>
        </div>

        ${state.attendanceNotice ? `<div class="inline-notice ${esc(state.attendanceNotice.tone)}">${esc(state.attendanceNotice.text)}</div>` : ''}
        ${faceHtml}
        ${actionBlock}

        <section class="loewix-card">
          <h2 class="section-title" style="margin-bottom:10px;">Catatan Hari Ini</h2>
          <div class="kv-row">
            <span class="kv-k">Absen Masuk</span>
            <span class="kv-v tabular">${esc(today?.masuk?.jam || 'Belum absen')} ${today?.masuk ? `(${esc(today.masuk.verif)})` : ''}</span>
          </div>
          <div class="kv-row">
            <span class="kv-k">Absen Pulang</span>
            <span class="kv-v tabular">${esc(today?.pulang?.jam || 'Belum absen')} ${today?.pulang ? `(${esc(today.pulang.verif)})` : ''}</span>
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
    state.geo.error = 'Browser Safari tidak mendukung GPS.';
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
        const badge = document.querySelector('.map-overlay-top .map-badge');
        const dist = currentDistanceMeters();
        const lbl = formatDistanceLabel(dist);
        if (badge && lbl) {
          const ok = dist <= officeCoords().radius;
          badge.style.color = ok ? 'var(--emerald)' : 'var(--warning)';
          badge.textContent = ok ? `● Dalam Radius (${lbl})` : `● Di Luar Radius (${lbl})`;
        }
      }
    },
    (err) => {
      state.geo.error = err.code === 1
        ? 'Izin lokasi ditolak. Buka Pengaturan Safari / iPhone → Lokasi → Izinkan.'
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
    loadAttendanceToday();
  });
  document.getElementById('focusUserBtn')?.addEventListener('click', () => {
    state.map.followUser = true;
    if (state.map.instance && state.geo.lat != null) state.map.instance.setView([state.geo.lat, state.geo.lon], 17);
  });
  document.getElementById('focusOfficeBtn')?.addEventListener('click', () => {
    state.map.followUser = false;
    const off = officeCoords();
    if (state.map.instance) state.map.instance.setView([off.lat, off.lon], 17);
  });
  document.getElementById('attEnrollFaceBtn')?.addEventListener('click', () => startFaceEnrollmentFlow());
  document.getElementById('punchMainBtn')?.addEventListener('click', (e) => {
    const type = e.currentTarget.dataset.type;
    startAttendanceCaptureFlow(type);
  });
}

/* Safari Camera Modal (Verification + 3-Angle Enrollment) */
async function capturePhotoWithCamera({ title, stepLabel, hint }) {
  const dlg = document.getElementById('cameraDialog');
  const video = document.getElementById('camVideo');
  const canvas = document.getElementById('camCanvas');
  const statusPill = document.getElementById('camStatusPill');
  const ring = document.getElementById('camOvalRing');
  const shutterBtn = document.getElementById('camShutterBtn');
  const cancelBtn = document.getElementById('camCancelBtn');
  const fileFallback = document.getElementById('camFileFallback');

  document.getElementById('cameraDialogTitle').textContent = title;
  document.getElementById('cameraDialogStep').textContent = stepLabel;
  document.getElementById('camHintText').textContent = hint;
  fileFallback.value = '';
  ring.classList.remove('ready');

  let stream = null;
  const stopStream = () => {
    if (stream) stream.getTracks().forEach((tr) => tr.stop());
    stream = null;
    video.srcObject = null;
  };

  return new Promise(async (resolve) => {
    let settled = false;
    const finish = (blob) => {
      if (settled) return;
      settled = true;
      stopStream();
      cancelBtn.removeEventListener('click', onCancel);
      shutterBtn.removeEventListener('click', onShutter);
      fileFallback.removeEventListener('change', onFile);
      dlg.removeEventListener('close', onClose);
      if (dlg.open) dlg.close();
      resolve(blob);
    };

    const onCancel = () => finish(null);
    const onClose = () => finish(null);
    const onShutter = () => {
      if (!video.videoWidth) return;
      const w = video.videoWidth;
      const h = video.videoHeight;
      canvas.width = w;
      canvas.height = h;
      const ctx = canvas.getContext('2d');
      ctx.translate(w, 0);
      ctx.scale(-1, 1);
      ctx.drawImage(video, 0, 0, w, h);
      canvas.toBlob((blob) => finish(blob), 'image/jpeg', 0.85);
    };
    const onFile = () => {
      const f = fileFallback.files?.[0];
      if (!f) return;
      finish(f);
    };

    cancelBtn.addEventListener('click', onCancel);
    shutterBtn.addEventListener('click', onShutter);
    fileFallback.addEventListener('change', onFile);
    dlg.addEventListener('close', onClose);
    dlg.showModal();

    if (!navigator.mediaDevices?.getUserMedia) {
      statusPill.textContent = 'Kamera live tidak tersedia — pakai Kamera Bawaan iPhone di bawah.';
      return;
    }

    try {
      stream = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: 'user', width: { ideal: 960 }, height: { ideal: 1280 } },
        audio: false,
      });
      video.srcObject = stream;
      await video.play();
      ring.classList.add('ready');
      statusPill.textContent = 'Kamera siap · Tekan tombol putih untuk foto';
    } catch {
      statusPill.textContent = 'Izin kamera Safari diblokir · Gunakan tombol Kamera Bawaan di bawah.';
    }
  });
}

async function startAttendanceCaptureFlow(type) {
  const label = type === 'pulang' ? 'Absen Pulang' : 'Absen Masuk';
  const blob = await capturePhotoWithCamera({
    title: label,
    stepLabel: 'Hadapkan wajah ke kamera',
    hint: 'Pastikan wajah terlihat jelas di dalam oval lalu tekan tombol foto.',
  });
  if (!blob) return;

  const fv = state.attendance?.face_verification;
  let faceVerifyInfo = null;
  if (fv && (fv.mode === 'trial' || fv.mode === 'strict')) {
    openSheetDialog('Memverifikasi Wajah...', (body) => {
      body.innerHTML = `<p style="margin:0;color:var(--ink-2);text-align:center;">Mengirim foto ke layanan verifikasi wajah...</p>`;
    });
    try {
      const fd = new FormData();
      fd.append('liveness_passed', '1');
      fd.append('photo', blob, 'selfie.jpg');
      const vr = await apiRequest('/face/verify', { method: 'POST', body: fd, timeoutMs: 35000 });
      faceVerifyInfo = vr.data;
    } catch (err) {
      document.getElementById('sheetDialog').close();
      state.attendanceNotice = { tone: 'error', text: err.message };
      render();
      return;
    }
  }

  openConfirmPunchSheet(type, blob, faceVerifyInfo);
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
        fd.append('device_name', isStandalonePWA() ? 'iPhone PWA' : 'iPhone Safari');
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
  const front = await capturePhotoWithCamera({
    title: 'Daftar Wajah (1/3)',
    stepLabel: 'Foto 1: Hadap Depan',
    hint: 'Tatap lurus ke kamera lalu ambil foto.',
  });
  if (!front) return;
  const left = await capturePhotoWithCamera({
    title: 'Daftar Wajah (2/3)',
    stepLabel: 'Foto 2: Hadap Sedikit ke Kiri',
    hint: 'Toleh sedikit ke kiri lalu ambil foto.',
  });
  if (!left) return;
  const right = await capturePhotoWithCamera({
    title: 'Daftar Wajah (3/3)',
    stepLabel: 'Foto 3: Hadap Sedikit ke Kanan',
    hint: 'Toleh sedikit ke kanan lalu ambil foto.',
  });
  if (!right) return;

  try {
    const fd = new FormData();
    fd.append('photo_front', front, 'face_front.jpg');
    fd.append('photo_left', left, 'face_left.jpg');
    fd.append('photo_right', right, 'face_right.jpg');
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

/* Tab 3: Layanan Hub */
function renderServicesHub() {
  return `
    <div class="shell-page">
      <div class="large-title-head">
        <h1 class="large-title">Layanan</h1>
      </div>
      <div class="page-pad" style="padding-top:12px;">
        <div class="featured-pair">
          <button type="button" class="featured-card featured-emerald" data-subpage="payslip">
            <span class="featured-eyebrow">KEUANGAN</span>
            <span style="font-size:24px;">🧾</span>
            <span class="featured-title">Slip Gaji</span>
            <span class="featured-sub">Rincian gaji bulanan</span>
          </button>
          <button type="button" class="featured-card featured-indigo" data-subpage="performance">
            <span class="featured-eyebrow">PERFORMA</span>
            <span style="font-size:24px;">🏆</span>
            <span class="featured-title">Kinerja Saya</span>
            <span class="featured-sub">Skor & peringkat tim</span>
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
              <span class="row-icon-box" style="background:var(--warning-tint);color:var(--warning);">📅</span>
              <div class="row-text">
                <p class="row-title">Cuti & Izin</p>
                <p class="row-sub">Pantau kuota tahunan dan ajukan izin</p>
              </div>
              <span class="row-chev">›</span>
            </button>
            <button type="button" class="list-row" data-subpage="cashbon">
              <span class="row-icon-box" style="background:var(--emerald-tint);color:var(--emerald);">💵</span>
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
              <span class="row-icon-box" style="background:var(--cerulean-tint);color:var(--cerulean);">🗓️</span>
              <div class="row-text">
                <p class="row-title">Kalender Kerja</p>
                <p class="row-sub">Hari libur nasional, acara kantor & ulang tahun</p>
              </div>
              <span class="row-chev">›</span>
            </button>
            <button type="button" class="list-row" data-subpage="announcements">
              <span class="row-icon-box" style="background:var(--danger-tint);color:var(--danger);">📣</span>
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

/* Tab 4: Riwayat */
function renderHistory() {
  const h = state.history;
  const data = h.data;
  const sk = data?.skema_denda;

  return `
    <div class="shell-page">
      <div class="large-title-head">
        <h1 class="large-title">Riwayat</h1>
      </div>
      <div class="page-pad" style="padding-top:12px;">
        <div class="stepper">
          <button type="button" id="histPrevBtn" class="stepper-btn">‹</button>
          <span class="stepper-label">${MONTH_NAMES_ID[h.month - 1]} ${h.year}</span>
          <button type="button" id="histNextBtn" class="stepper-btn">›</button>
        </div>

        ${h.error ? `<div class="inline-notice error">${esc(h.error)}</div>` : ''}

        ${h.loading && !data ? renderLoadingCard(140) : data ? `
          <div class="bento-2">
            <div class="bento-tile">
              <span class="bento-k">Total Hadir</span>
              <span class="bento-v tabular">${esc(data.total_hadir)} hari</span>
            </div>
            <div class="bento-tile">
              <span class="bento-k">Total Terlambat</span>
              <span class="bento-v tabular">${esc(data.total_terlambat)} mnt</span>
            </div>
          </div>

          ${sk ? (sk.is_new_rule ? `
            <div class="loewix-card">
              <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:8px;">
                <strong style="font-size:13.5px;">Aturan Konversi Cuti (2027+)</strong>
                <span class="pill pill-blue">Potong ${esc(sk.potong_cuti_bulan)} hr</span>
              </div>
              <div class="kv-row"><span class="kv-k">Telat + Carry Masuk</span><span class="kv-v tabular">${esc(sk.raw_telat_menit)} + ${esc(sk.carry_in_menit)} = ${esc(sk.total_menit_terhitung)} mnt</span></div>
              <div class="kv-row"><span class="kv-k">Sisa Carry Keluar</span><span class="kv-v tabular">${esc(sk.carry_out_menit)} mnt</span></div>
              <div class="kv-row"><span class="kv-k">Lupa Absen Masuk</span><span class="kv-v tabular">${esc(sk.tidak_absen_masuk)}x</span></div>
              ${sk.free_300_aktif ? `<div class="kv-row"><span class="kv-k">Bonus Toleransi 300 mnt</span><span class="kv-v tabular" style="color:var(--emerald);">Sisa ${esc(sk.free_300_sisa)} mnt</span></div>` : ''}
            </div>
          ` : `
            <div class="loewix-card">
              <strong style="font-size:13.5px;display:block;margin-bottom:6px;">Ringkasan Jam Kerja</strong>
              <div class="kv-row"><span class="kv-k">Total Jam Kerja</span><span class="kv-v tabular">${esc(data.total_jam_kerja)}</span></div>
              <div class="kv-row"><span class="kv-k">Tidak Absen Masuk / Pulang</span><span class="kv-v tabular">${esc(sk.tidak_absen_masuk)} / ${esc(sk.tidak_absen_pulang)}</span></div>
            </div>
          `) : ''}

          <section>
            <div class="section-head">
              <div class="section-title-wrap">
                <span class="section-dot" style="background:var(--cerulean);"></span>
                <h2 class="section-title">Log Harian</h2>
              </div>
              <span class="section-trail">${esc(data.items?.length || 0)} hari</span>
            </div>
            <div style="display:flex;flex-direction:column;gap:10px;">
              ${(data.items || []).map((item) => `
                <article class="loewix-card" style="padding:13px;">
                  <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:8px;">
                    <strong style="font-size:14px;">${esc(item.hari)}, ${esc(item.tanggal_id)}</strong>
                    <span class="pill pill-muted tabular">${esc(item.durasi_kerja || '-')}</span>
                  </div>
                  <div class="bento-2" style="gap:8px;">
                    <div style="background:var(--surface-muted);padding:8px 10px;border-radius:11px;">
                      <div style="font-size:11px;color:var(--ink-2);">Masuk</div>
                      <div style="font-size:15px;font-weight:800;" class="tabular">${esc(item.masuk?.jam || '--:--')}</div>
                      ${item.masuk?.photo_url ? `<button type="button" class="link-btn view-photo-btn" data-url="${esc(item.masuk.photo_url)}" data-title="Foto Masuk · ${esc(item.tanggal_id)}" style="font-size:11.5px;">Lihat Foto</button>` : ''}
                    </div>
                    <div style="background:var(--surface-muted);padding:8px 10px;border-radius:11px;">
                      <div style="font-size:11px;color:var(--ink-2);">Pulang</div>
                      <div style="font-size:15px;font-weight:800;" class="tabular">${esc(item.pulang?.jam || '--:--')}</div>
                      ${item.pulang?.photo_url ? `<button type="button" class="link-btn view-photo-btn" data-url="${esc(item.pulang.photo_url)}" data-title="Foto Pulang · ${esc(item.tanggal_id)}" style="font-size:11.5px;">Lihat Foto</button>` : ''}
                    </div>
                  </div>
                </article>
              `).join('')}
            </div>
          </section>
        ` : ''}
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

/* Tab 5: Profil */
function renderProfile() {
  const emp = state.employee;
  const theme = getThemePreference();
  const fv = state.faceStatus;
  const isPwa = isStandalonePWA();

  return `
    <div class="shell-page">
      <div class="large-title-head">
        <h1 class="large-title">Profil</h1>
      </div>
      <div class="page-pad" style="padding-top:12px;">
        ${state.profileNotice ? `<div class="inline-notice ${esc(state.profileNotice.tone)}">${esc(state.profileNotice.text)}</div>` : ''}

        ${emp ? `
          <div class="loewix-card">
            <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:14px;">
              <strong style="font-size:13px;color:var(--cerulean);">ID KARYAWAN LOEWIX</strong>
              <span class="pill ${String(emp.status_karyawan).toLowerCase() === 'aktif' ? 'pill-green' : 'pill-muted'}">${esc(emp.status_karyawan || 'Aktif')}</span>
            </div>
            <div style="display:flex;align-items:center;gap:14px;margin-bottom:14px;">
              ${renderAvatar(emp, true)}
              <div>
                <h2 style="margin:0;font-size:18px;font-weight:800;">${esc(emp.nama)}</h2>
                <p style="margin:2px 0;font-size:13px;color:var(--ink-2);">${esc(emp.jabatan || '-')}</p>
                <span class="pill pill-blue">Shift ${esc(emp.shifting || '-')}</span>
              </div>
            </div>
            <div class="kv-row"><span class="kv-k">NIP</span><span class="kv-v tabular">${esc(emp.nip)}</span></div>
            <div class="kv-row"><span class="kv-k">NIK / PIN Absen</span><span class="kv-v tabular">${esc(emp.nik)} · ${esc(emp.pin_absen)}</span></div>
            <div class="kv-row"><span class="kv-k">Tanggal Masuk</span><span class="kv-v">${esc(emp.tanggal_masuk || '-')}</span></div>
          </div>

          <div class="loewix-card">
            <h2 class="section-title" style="margin-bottom:10px;">Tampilan</h2>
            <div class="segmented" role="group" aria-label="Tema tampilan">
              <button type="button" class="seg-btn theme-opt ${theme === 'light' ? 'active' : ''}" data-theme="light">☀️ Terang</button>
              <button type="button" class="seg-btn theme-opt ${theme === 'dark' ? 'active' : ''}" data-theme="dark">🌙 Gelap</button>
              <button type="button" class="seg-btn theme-opt ${theme === 'system' ? 'active' : ''}" data-theme="system">◐ Otomatis</button>
            </div>
          </div>

          <div class="loewix-card">
            <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:8px;">
              <h2 class="section-title" style="margin:0;">Verifikasi Wajah</h2>
              ${fv ? `<span class="pill pill-blue">${esc(fv.mode?.toUpperCase())} · ${esc(fv.profile_state)}</span>` : ''}
            </div>
            <p style="margin:0 0 10px;font-size:12.5px;color:var(--ink-2);">${esc(fv?.notice || 'Pendaftaran foto wajah untuk keamanan presensi.')}</p>
            <button type="button" id="profEnrollFaceBtn" class="ios-btn ios-btn-soft" style="min-height:42px;">
              ${fv?.profile_state === 'approved' ? 'Perbarui Data Wajah' : 'Daftarkan Wajah'}
            </button>
          </div>

          <div class="loewix-card">
            <h2 class="section-title" style="margin-bottom:6px;">Mode Aplikasi Safari iPhone</h2>
            <p style="margin:0;font-size:12.5px;color:var(--ink-2);line-height:1.45;">
              ${isPwa
                ? 'Sedang berjalan dalam mode <b>Layar Utama (Standalone)</b>.'
                : 'Untuk pengalaman layar penuh tanpa bar Safari: tekan ikon <b>Bagikan (Share)</b> di bawah → pilih <b>Tambahkan ke Layar Utama</b>.'}
            </p>
          </div>

          <div class="loewix-card">
            <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:8px;">
              <h2 class="section-title" style="margin:0;">Kontak & Rekening</h2>
              <button type="button" id="editContactBtn" class="link-btn">Ubah</button>
            </div>
            <div class="kv-row"><span class="kv-k">Email</span><span class="kv-v">${esc(emp.email || '-')}</span></div>
            <div class="kv-row"><span class="kv-k">No. Handphone</span><span class="kv-v tabular">${esc(emp.nomor_handphone || '-')}</span></div>
            <div class="kv-row"><span class="kv-k">Alamat</span><span class="kv-v">${esc(emp.alamat || '-')}</span></div>
            <div class="kv-row"><span class="kv-k">Bank / Rekening</span><span class="kv-v tabular">${esc(emp.nama_bank || '-')} · ${esc(emp.nomor_rekening || '-')}</span></div>
          </div>

          <button type="button" id="logoutBtn" class="ios-btn ios-btn-danger">Keluar dari Akun</button>

          <div style="text-align:center;padding:8px 0 4px;">
            <a href="/index.php?classic=1" class="classic-link">Buka Web Klasik →</a>
            <div style="font-size:11.5px;color:var(--ink-3);margin-top:4px;">Absensi Loewix Safari Edition · Gravitti Technology</div>
          </div>
        ` : ''}
      </div>
    </div>
  `;
}

function bindProfileEvents() {
  document.querySelectorAll('.theme-opt').forEach((btn) => {
    btn.addEventListener('click', () => {
      applyThemePreference(btn.dataset.theme);
      render();
    });
  });

  document.getElementById('profEnrollFaceBtn')?.addEventListener('click', () => startFaceEnrollmentFlow());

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
          <span class="payroll-eyebrow">SLIP GAJI RESMI</span>
          <span class="payroll-period">${esc(d.periode_label)}</span>
        </div>
        <div class="payroll-amount tabular">${esc(d.gaji_bersih_formatted)}</div>
        <div class="payroll-footer">
          <span>${esc(d.nama)} (${esc(d.nik)})</span>
          <span>${esc(d.nama_bank)} · ${esc(d.nomor_rekening)}</span>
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
    apiRequest('/auth/me').then((res) => {
      if (res.data) {
        state.employee = res.data;
        setSafeStorage(STORAGE.EMP, res.data);
      }
    }).catch(() => {});
  }
})();
