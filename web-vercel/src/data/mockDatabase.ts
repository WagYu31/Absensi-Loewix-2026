export interface KaryawanRow {
  nip: string;
  nik: string;
  pinAbsen: string;
  nama: string;
  jabatan: string;
  divisi: string;
  shifting: string;
  status: "Aktif" | "Tidak Aktif";
  tglMasuk: string;
  email: string;
  noHp: string;
  noTelepon: string;
  alamat: string;
  tempatLahir: string;
  tglLahir: string;
  noKtp: string;
  pasPhoto?: string;
  gambarKtp?: string;
  namaBank: string;
  noRekening: string;
  pemilikRekening: string;
  username: string;
  roleAccount: "karyawan" | "admin" | "superadmin";
  faceMode: "off" | "trial" | "strict";
  faceState: "approved" | "pending" | "unregistered";
  faceSource?: "Via HP User" | "Via Admin";
  faceUpdatedAt?: string;
  hadirCount: number;
  jamKerja: number;
  overtime: number;
  telatMenit: number;
  tidakAbsenCount: number;
  tidakAbsenMasukCount?: number;
  tidakAbsenPulangCount?: number;
  cutiTerpakai: number;
  jatahCuti: number;
  skorKinerja: number;
  gajiPokok: number;
  tunjanganJabatan: number;
  tunjanganMasaKerja: number;
  tunjanganLainnya: number;
  bonusBulanIni?: number;
  jenisGaji: "bulanan" | "mingguan";
  gajiMingguan: number;
}

export interface AbsensiHarianRow {
  id: number;
  nip: string;
  nama: string;
  jabatan: string;
  shift: string;
  tanggal: string;
  masuk: string;
  pulang: string;
  terlambatMenit: number;
  durasi: string;
  lokasi: string;
  lokasiPulang?: string;
  koordinat: string;
  koordinatPulang?: string;
  jarakMeter: number;
  dalamKantor: boolean;
  tipe: "masuk" | "pulang";
  faceConfidence: number;
  livenessOk: boolean;
  verifStatus: "Pending" | "Approved" | "Rejected";
  verifPulangStatus?: "Pending" | "Approved" | "Rejected";
  fotoMasuk?: string;
  fotoPulang?: string;
}

export interface RequestJamRow {
  id: number;
  nip: string;
  nama: string;
  tanggal: string;
  jam: string;
  keterangan: string;
}

export interface ShiftOverrideRow {
  id: number;
  nip: string;
  nama: string;
  tglMulai: string;
  tglSelesai: string;
  shift: string;
}

export interface JatahCutiTahunRow {
  tahun: number;
  jumlah: number;
  hariLiburNonMinggu: number;
}

export interface CutiRequestRow {
  id: number;
  nip: string;
  nama: string;
  jabatan: string;
  tglPengajuan: string;
  jenis: "Cuti Hak" | "Cuti Khusus" | "Cuti Lainnya";
  tglMulai: string;
  tglSelesai: string;
  durasiHari: number;
  alasan: string;
  potongCuti: boolean;
  bukti?: string;
  status: "Pending" | "Disetujui" | "Ditolak";
  alasanPenolakan?: string;
  locked?: boolean;
}

export interface CashbonPaymentItem {
  ke: number;
  tanggal: string;
  jumlah: number;
}

export interface CashbonRequestRow {
  id: number;
  nip: string;
  nama: string;
  jabatan: string;
  tanggalAmbil: string;
  tglMulaiBayar: string;
  jumlah: number;
  cicilanBulan: number;
  sudahDibayar: number;
  alasan: string;
  status: "Pending" | "Disetujui" | "Lunas" | "Ditolak" | "Dibatalkan";
  createdAt?: string;
  riwayatBayar?: CashbonPaymentItem[];
}

export interface BiayaOrDendaRow {
  id: number;
  nip: string;
  nama: string;
  nik: string;
  tanggal: string;
  jumlah: number;
  keterangan: string;
  jenis: "ganti" | "bonus" | "denda";
}

export interface PengumumanRow {
  id: number;
  kategori: "Informasi" | "Penting" | "Acara";
  judul: string;
  isi: string;
  tanggal: string;
  coverImage?: string;
  mediaLink?: string;
  mediaLabel?: string;
  steps?: string[];
}

export interface CalendarEventItem {
  id: string;
  date: string;
  dayNum: number;
  title: string;
  type: "libur" | "acara" | "ultah" | "payroll";
}

export interface BirthdayWishRow {
  id: number;
  pengirim: string;
  jabatan: string;
  targetNama?: string;
  pesan: string;
  waktu: string;
}

export interface CurhatanComment {
  id: number;
  author: string;
  waktu: string;
  isi: string;
}

export interface CurhatanPostRow {
  id: number;
  author: string;
  jabatan: string;
  waktu: string;
  isi: string;
  likes: number;
  likedByMe: boolean;
  mediaUrl?: string;
  mediaKind?: "image" | "video";
  comments?: CurhatanComment[];
}

export interface ShiftSchedule {
  code: string;
  name: string;
  shortLabel: string;
  jamMasuk: string;
  jamPulang: string;
}

export const MONTH_NAMES = [
  "Januari",
  "Februari",
  "Maret",
  "April",
  "Mei",
  "Juni",
  "Juli",
  "Agustus",
  "September",
  "Oktober",
  "November",
  "Desember",
];

export const MOTIVATIONAL_QUOTES = [
  "Disiplin adalah jembatan antara tujuan perusahaan dan pencapaian bersama.",
  "Konsistensi kecil setiap pagi melahirkan kualitas kerja yang luar biasa.",
  "Waktu yang dihargai hari ini adalah kepercayaan yang tumbuh di masa depan.",
  "Tim terbaik bukan yang tanpa kendala, melainkan yang saling menjaga komitmen.",
  "Ketepatan waktu mencerminkan respek pada rekan kerja dan tanggung jawab.",
  "Produktivitas sejati lahir dari ritme kerja yang terukur dan jujur.",
  "Hadir tepat waktu adalah langkah pertama menuju performa unggulan.",
];

export const BANK_OPTIONS = [
  "BCA",
  "Mandiri",
  "BRI",
  "BNI",
  "BTN",
  "CIMB Niaga",
  "BSI",
  "OCBC NISP",
  "Bank Panin",
  "Bank Danamon",
  "Permata",
  "Blu by BCA Digital",
  "Bank Jago",
  "SeaBank",
  "GoPay",
  "OVO",
  "LinkAja",
  "DANA",
  "Lainnya",
];

export const SHIFT_LIST: ShiftSchedule[] = [
  { code: "P", name: "Shift Pagi 07", shortLabel: "Pagi (07.00)", jamMasuk: "07:00", jamPulang: "16:00" },
  { code: "P8", name: "Shift Pagi 08", shortLabel: "Pagi (08.00)", jamMasuk: "08:00", jamPulang: "17:00" },
  { code: "M", name: "Shift Tengah", shortLabel: "Tengah (08.30)", jamMasuk: "08:30", jamPulang: "17:30" },
  { code: "N", name: "Shift Normal", shortLabel: "Siang (09.00)", jamMasuk: "09:00", jamPulang: "18:00" },
  { code: "S", name: "Shift Siang", shortLabel: "Siang (09.30)", jamMasuk: "09:30", jamPulang: "18:30" },
  { code: "T", name: "Shift Harco", shortLabel: "Toko (09.10)", jamMasuk: "09:10", jamPulang: "18:00" },
  { code: "TEST", name: "Shift Testing", shortLabel: "Test (09.00)", jamMasuk: "09:00", jamPulang: "18:00" },
];

export const SHIFT_OVERRIDE_OPTIONS = [
  { code: "W", label: "Shift Weekend (08:30 - 13:00)", color: "bg-sky-100 text-sky-700" },
  { code: "WH", label: "Shift Harco Weekend (09:10 - 14:00)", color: "bg-indigo-100 text-indigo-700" },
  { code: "P", label: "Shift Pagi (07:00 - 16:00)", color: "bg-emerald-100 text-emerald-700" },
  { code: "P8", label: "Shift Pagi 08 (08:00 - 17:00)", color: "bg-teal-100 text-teal-700" },
  { code: "M", label: "Shift Tengah (08:30 - 17:30)", color: "bg-amber-100 text-amber-700" },
  { code: "N", label: "Shift Normal (09:00 - 18:00)", color: "bg-blue-100 text-blue-700" },
  { code: "S", label: "Shift Siang (09:30 - 18:30)", color: "bg-violet-100 text-violet-700" },
  { code: "T", label: "Shift Harco (09:10 - 18:00)", color: "bg-rose-100 text-rose-700" },
];

export const REQUEST_JAM_PRESETS = [
  { value: "07:00", label: "Masuk Shift Pagi (07:00)" },
  { value: "08:00", label: "Masuk Shift Pagi 08 (08:00)" },
  { value: "08:30", label: "Masuk Shift Tengah (08:30)" },
  { value: "09:00", label: "Masuk Shift Siang (09:00)" },
  { value: "09:30", label: "Masuk Shift Siang (09:30)" },
  { value: "09:10", label: "Masuk Shift Harco (09:10)" },
  { value: "08:30-W", label: "Masuk Weekend (08:30)" },
  { value: "16:00", label: "Pulang Shift Pagi (16:00)" },
  { value: "17:00", label: "Pulang Shift Pagi 08 (17:00)" },
  { value: "17:30", label: "Pulang Shift Tengah (17:30)" },
  { value: "18:30", label: "Pulang Shift Siang (18:30)" },
  { value: "18:00", label: "Pulang Shift Kantor dan Harco (18:00)" },
  { value: "13:00", label: "Pulang Weekend (13:00)" },
  { value: "14:00", label: "Pulang Shift Harco Weekend (14:00)" },
];

export const HELP_CONTACTS = [
  {
    role: "Human Resources (HRD)",
    name: "Ibu Chika Retno A.",
    email: "info@grav-tech.com",
    ext: "Ext. 812",
    phone: "812",
    desc: "Kebijakan Kepegawaian & Administrasi",
    responsibilities: [
      "Konsultasi saldo & pengajuan cuti tahunan",
      "Koreksi absensi, izin sakit & surat dokter",
      "Rincian slip gaji, tunjangan & BPJS",
      "Pembaruan data profil, KTP & rekening",
      "Pertanyaan peraturan perusahaan (Pasal 10 & 36)",
    ],
  },
  {
    role: "IT Support & System",
    name: "IT Helpdesk & Admin",
    email: "it.support@grav-tech.com",
    ext: "Ext. 814",
    phone: "814",
    desc: "Bantuan Aplikasi, Jaringan & Face ID",
    responsibilities: [
      "Reset password akun portal & aplikasi",
      "Kendala verifikasi wajah (Face Recognition)",
      "Akurasi radius GPS & error kamera perangkat",
      "Akses Wi-Fi kantor & perangkat operasional",
    ],
  },
  {
    role: "Bagian Umum (GA)",
    name: "Rosalina Megawati",
    email: "ga@grav-tech.com",
    ext: "Ext. 813",
    phone: "813",
    desc: "Sarana Kantor & Perlengkapan Kerja",
    responsibilities: [
      "Peminjaman ruang meeting & proyektor",
      "Pengadaan alat tulis kantor & ID card",
      "Pemeliharaan AC, listrik & kebersihan area",
    ],
  },
  {
    role: "Kontak Darurat Internal",
    name: "Keamanan & P3K Gedung",
    email: "info@grav-tech.com",
    ext: "24 Jam",
    phone: "810",
    desc: "Respon Cepat Keamanan & Medis",
    emergencies: [
      { label: "Informasi Keamanan Gedung (24 Jam)", ext: "Ext. 810" },
      { label: "Petugas P3K / Klinik Internal", ext: "Ext. 813" },
    ],
    responsibilities: [
      "Keadaan darurat medis / P3K di area kantor",
      "Laporan kehilangan barang atau akses keamanan",
    ],
  },
];

export function makeSvgDataUrl(svg: string): string {
  return `data:image/svg+xml;utf8,${encodeURIComponent(svg)}`;
}

export function makeAvatarSvg(initials: string, bg1 = "#0066FF", bg2 = "#3B82F6"): string {
  return makeSvgDataUrl(
    `<svg xmlns="http://www.w3.org/2000/svg" width="160" height="160" viewBox="0 0 160 160"><defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0%" stop-color="${bg1}"/><stop offset="100%" stop-color="${bg2}"/></linearGradient></defs><rect width="160" height="160" rx="80" fill="url(#g)"/><text x="80" y="92" font-family="-apple-system,sans-serif" font-size="54" font-weight="700" fill="#ffffff" text-anchor="middle">${initials}</text></svg>`
  );
}

export function makeKtpPreviewSvg(nama: string, nikKtp: string, alamat: string): string {
  return makeSvgDataUrl(
    `<svg xmlns="http://www.w3.org/2000/svg" width="480" height="290" viewBox="0 0 480 290"><defs><linearGradient id="k" x1="0" y1="0" x2="1" y2="1"><stop offset="0%" stop-color="#DCEFFF"/><stop offset="100%" stop-color="#EFF6FF"/></linearGradient></defs><rect width="480" height="290" rx="18" fill="url(#k)" stroke="#93C5FD" stroke-width="2"/><rect x="0" y="0" width="480" height="44" rx="18" fill="#1D4ED8"/><text x="240" y="28" font-family="-apple-system,sans-serif" font-size="14" font-weight="700" fill="#fff" text-anchor="middle">PROVINSI DKI JAKARTA · DOKUMEN IDENTITAS DEMO</text><text x="24" y="82" font-family="monospace" font-size="18" font-weight="700" fill="#0F172A">NIK : ${nikKtp}</text><text x="24" y="114" font-family="-apple-system,sans-serif" font-size="13" font-weight="600" fill="#1E293B">Nama : ${nama.toUpperCase()}</text><text x="24" y="138" font-family="-apple-system,sans-serif" font-size="11" fill="#475569">Alamat : ${alamat.slice(0, 42)}</text><text x="24" y="162" font-family="-apple-system,sans-serif" font-size="11" fill="#475569">Status : KARYAWAN TETAP · VERIFIED</text><rect x="348" y="68" width="106" height="132" rx="12" fill="#BFDBFE" stroke="#60A5FA"/><circle cx="401" cy="116" r="24" fill="#2563EB"/><path d="M366 184 C366 154, 436 154, 436 184" fill="#2563EB"/><text x="24" y="256" font-family="-apple-system,sans-serif" font-size="10" fill="#64748B">Watermark Preview Migrasi Vercel · Data Dummy Simulasi</text></svg>`
  );
}

export function makeSelfieSampleSvg(nama: string, pose: "Depan" | "Kiri" | "Kanan" | "Masuk" | "Pulang", accent = "#0066FF"): string {
  const offset = pose === "Kiri" ? -10 : pose === "Kanan" ? 10 : 0;
  return makeSvgDataUrl(
    `<svg xmlns="http://www.w3.org/2000/svg" width="320" height="320" viewBox="0 0 320 320"><defs><linearGradient id="bg" x1="0" y1="0" x2="1" y2="1"><stop offset="0%" stop-color="#0F172A"/><stop offset="100%" stop-color="#1E293B"/></linearGradient></defs><rect width="320" height="320" rx="24" fill="url(#bg)"/><circle cx="160" cy="140" r="88" fill="none" stroke="${accent}" stroke-width="3" stroke-dasharray="8 6"/><circle cx="${160 + offset}" cy="128" r="38" fill="#FDE68A"/><path d="M96 240 C96 186, 224 186, 224 240" fill="#334155"/><circle cx="${146 + offset}" cy="124" r="4" fill="#0F172A"/><circle cx="${174 + offset}" cy="124" r="4" fill="#0F172A"/><path d="M148 144 Q160 154 172 144" stroke="#92400E" stroke-width="3" fill="none" stroke-linecap="round"/><rect x="20" y="262" width="280" height="38" rx="10" fill="rgba(0,0,0,0.45)"/><text x="160" y="286" font-family="-apple-system,sans-serif" font-size="13" font-weight="600" fill="#fff" text-anchor="middle">${nama} · ${pose}</text></svg>`
  );
}

export const INITIAL_KARYAWAN: KaryawanRow[] = [
  {
    nip: "2026041",
    nik: "1041",
    pinAbsen: "1041",
    nama: "Budi Santoso",
    jabatan: "Staff Operasional",
    divisi: "Operasional",
    shifting: "N",
    status: "Aktif",
    tglMasuk: "2024-03-01",
    email: "budi.santoso@grav-tech.demo",
    noHp: "081234567890",
    noTelepon: "0215548120",
    alamat: "Jl. Kemang Raya No. 18, Jakarta Selatan",
    tempatLahir: "Jakarta",
    tglLahir: "1997-12-16",
    noKtp: "3174011408970001",
    pasPhoto: makeAvatarSvg("BS", "#0066FF", "#2563EB"),
    gambarKtp: makeKtpPreviewSvg("Budi Santoso", "3174011408970001", "Jl. Kemang Raya No. 18, Jakarta Selatan"),
    namaBank: "Mandiri",
    noRekening: "1240008912345",
    pemilikRekening: "Budi Santoso",
    username: "budi",
    roleAccount: "karyawan",
    faceMode: "strict",
    faceState: "approved",
    faceSource: "Via HP User",
    faceUpdatedAt: "14 Des 2026 08:42",
    hadirCount: 18,
    jamKerja: 162,
    overtime: 6,
    telatMenit: 0,
    tidakAbsenCount: 0,
    tidakAbsenMasukCount: 0,
    tidakAbsenPulangCount: 0,
    cutiTerpakai: 2,
    jatahCuti: 15,
    skorKinerja: 165.0,
    gajiPokok: 5000000,
    tunjanganJabatan: 750000,
    tunjanganMasaKerja: 300000,
    tunjanganLainnya: 200000,
    bonusBulanIni: 250000,
    jenisGaji: "bulanan",
    gajiMingguan: 0,
  },
  {
    nip: "2026018",
    nik: "1018",
    pinAbsen: "1018",
    nama: "Rina Wijaya",
    jabatan: "Admin Finance",
    divisi: "Keuangan",
    shifting: "N",
    status: "Aktif",
    tglMasuk: "2023-01-15",
    email: "rina.wijaya@grav-tech.demo",
    noHp: "081298765432",
    noTelepon: "0215590112",
    alamat: "Jl. Menteng Dalam No. 12, Jakarta Selatan",
    tempatLahir: "Bandung",
    tglLahir: "1996-05-22",
    noKtp: "3174022205960004",
    pasPhoto: makeAvatarSvg("RW", "#059669", "#10B981"),
    gambarKtp: makeKtpPreviewSvg("Rina Wijaya", "3174022205960004", "Jl. Menteng Dalam No. 12, Jakarta Selatan"),
    namaBank: "BCA",
    noRekening: "5210998877",
    pemilikRekening: "Rina Wijaya",
    username: "rina",
    roleAccount: "karyawan",
    faceMode: "strict",
    faceState: "approved",
    faceSource: "Via Admin",
    faceUpdatedAt: "10 Des 2026 11:20",
    hadirCount: 18,
    jamKerja: 160,
    overtime: 4,
    telatMenit: 35,
    tidakAbsenCount: 0,
    tidakAbsenMasukCount: 0,
    tidakAbsenPulangCount: 0,
    cutiTerpakai: 1,
    jatahCuti: 15,
    skorKinerja: 162.0,
    gajiPokok: 5500000,
    tunjanganJabatan: 900000,
    tunjanganMasaKerja: 450000,
    tunjanganLainnya: 0,
    bonusBulanIni: 500000,
    jenisGaji: "bulanan",
    gajiMingguan: 0,
  },
  {
    nip: "2026029",
    nik: "1029",
    pinAbsen: "1029",
    nama: "Dimas Pratama",
    jabatan: "Teknisi Lapangan",
    divisi: "Engineering",
    shifting: "P8",
    status: "Aktif",
    tglMasuk: "2024-07-10",
    email: "dimas.pratama@grav-tech.demo",
    noHp: "081344556677",
    noTelepon: "",
    alamat: "Jl. Cengkareng Barat No. 45, Jakarta Barat",
    tempatLahir: "Surabaya",
    tglLahir: "1995-09-10",
    noKtp: "3173011009950002",
    pasPhoto: makeAvatarSvg("DP", "#D97706", "#F59E0B"),
    gambarKtp: makeKtpPreviewSvg("Dimas Pratama", "3173011009950002", "Jl. Cengkareng Barat No. 45, Jakarta Barat"),
    namaBank: "BRI",
    noRekening: "034101009988501",
    pemilikRekening: "Dimas Pratama",
    username: "dimas",
    roleAccount: "karyawan",
    faceMode: "trial",
    faceState: "approved",
    faceSource: "Via HP User",
    faceUpdatedAt: "12 Des 2026 09:05",
    hadirCount: 17,
    jamKerja: 154,
    overtime: 5,
    telatMenit: 520,
    tidakAbsenCount: 1,
    tidakAbsenMasukCount: 1,
    tidakAbsenPulangCount: 0,
    cutiTerpakai: 4,
    jatahCuti: 15,
    skorKinerja: 156.5,
    gajiPokok: 4500000,
    tunjanganJabatan: 500000,
    tunjanganMasaKerja: 250000,
    tunjanganLainnya: 185000,
    bonusBulanIni: 0,
    jenisGaji: "mingguan",
    gajiMingguan: 1000000,
  },
  {
    nip: "2026052",
    nik: "1052",
    pinAbsen: "1052",
    nama: "Siti Rahmawati",
    jabatan: "Customer Support",
    divisi: "Layanan",
    shifting: "P8",
    status: "Aktif",
    tglMasuk: "2025-02-04",
    email: "siti.rahma@grav-tech.demo",
    noHp: "081566778899",
    noTelepon: "",
    alamat: "Jl. Daan Mogot KM 11, Jakarta Barat",
    tempatLahir: "Yogyakarta",
    tglLahir: "1999-12-16",
    noKtp: "3173021903990005",
    pasPhoto: makeAvatarSvg("SR", "#7C3AED", "#8B5CF6"),
    gambarKtp: makeKtpPreviewSvg("Siti Rahmawati", "3173021903990005", "Jl. Daan Mogot KM 11, Jakarta Barat"),
    namaBank: "BNI",
    noRekening: "0887766554",
    pemilikRekening: "Siti Rahmawati",
    username: "siti",
    roleAccount: "karyawan",
    faceMode: "strict",
    faceState: "approved",
    faceSource: "Via HP User",
    faceUpdatedAt: "09 Des 2026 07:55",
    hadirCount: 18,
    jamKerja: 161,
    overtime: 2,
    telatMenit: 12,
    tidakAbsenCount: 0,
    tidakAbsenMasukCount: 0,
    tidakAbsenPulangCount: 0,
    cutiTerpakai: 0,
    jatahCuti: 15,
    skorKinerja: 162.0,
    gajiPokok: 4600000,
    tunjanganJabatan: 550000,
    tunjanganMasaKerja: 200000,
    tunjanganLainnya: 0,
    bonusBulanIni: 150000,
    jenisGaji: "bulanan",
    gajiMingguan: 0,
  },
  {
    nip: "2026063",
    nik: "1063",
    pinAbsen: "1063",
    nama: "Andi Saputra",
    jabatan: "Warehouse Lead",
    divisi: "Logistik",
    shifting: "M",
    status: "Aktif",
    tglMasuk: "2022-11-12",
    email: "andi.saputra@grav-tech.demo",
    noHp: "081788990011",
    noTelepon: "0215409988",
    alamat: "Jl. Kapuk Raya No. 7, Jakarta Utara",
    tempatLahir: "Semarang",
    tglLahir: "1994-04-02",
    noKtp: "3172010204940008",
    pasPhoto: makeAvatarSvg("AS", "#E11D48", "#F43F5E"),
    gambarKtp: makeKtpPreviewSvg("Andi Saputra", "3172010204940008", "Jl. Kapuk Raya No. 7, Jakarta Utara"),
    namaBank: "BCA",
    noRekening: "8810223344",
    pemilikRekening: "Andi Saputra",
    username: "andi",
    roleAccount: "karyawan",
    faceMode: "trial",
    faceState: "pending",
    faceSource: "Via HP User",
    faceUpdatedAt: "16 Des 2026 08:30",
    hadirCount: 15,
    jamKerja: 138,
    overtime: 3,
    telatMenit: 660,
    tidakAbsenCount: 3,
    tidakAbsenMasukCount: 2,
    tidakAbsenPulangCount: 1,
    cutiTerpakai: 15,
    jatahCuti: 15,
    skorKinerja: 139.5,
    gajiPokok: 4800000,
    tunjanganJabatan: 600000,
    tunjanganMasaKerja: 400000,
    tunjanganLainnya: 0,
    bonusBulanIni: 0,
    jenisGaji: "bulanan",
    gajiMingguan: 0,
  },
  {
    nip: "2026085",
    nik: "1085",
    pinAbsen: "1085",
    nama: "Fajar Nugroho",
    jabatan: "Staff Gudang",
    divisi: "Logistik",
    shifting: "P",
    status: "Aktif",
    tglMasuk: "2026-11-15",
    email: "fajar.n@grav-tech.demo",
    noHp: "081900112233",
    noTelepon: "",
    alamat: "Jl. Taman Palem Lestari, Jakarta Barat",
    tempatLahir: "Bekasi",
    tglLahir: "2001-01-25",
    noKtp: "3275012501010003",
    pasPhoto: makeAvatarSvg("FN", "#0284C7", "#38BDF8"),
    gambarKtp: makeKtpPreviewSvg("Fajar Nugroho", "3275012501010003", "Jl. Taman Palem Lestari, Jakarta Barat"),
    namaBank: "SeaBank",
    noRekening: "901234567890",
    pemilikRekening: "Fajar Nugroho",
    username: "",
    roleAccount: "karyawan",
    faceMode: "off",
    faceState: "unregistered",
    hadirCount: 16,
    jamKerja: 144,
    overtime: 0,
    telatMenit: 25,
    tidakAbsenCount: 0,
    tidakAbsenMasukCount: 0,
    tidakAbsenPulangCount: 0,
    cutiTerpakai: 0,
    jatahCuti: 0,
    skorKinerja: 144.0,
    gajiPokok: 0,
    tunjanganJabatan: 0,
    tunjanganMasaKerja: 0,
    tunjanganLainnya: 0,
    bonusBulanIni: 0,
    jenisGaji: "bulanan",
    gajiMingguan: 0,
  },
];

export const INITIAL_ABSENSI: AbsensiHarianRow[] = [
  {
    id: 1,
    nip: "2026041",
    nama: "Budi Santoso",
    jabatan: "Staff Operasional",
    shift: "N",
    tanggal: "2026-12-16",
    masuk: "08:55:12",
    pulang: "18:04:20",
    terlambatMenit: 0,
    durasi: "9j 09m",
    lokasi: "Kantor Pusat · Ruko Toho Blok L8 (11m)",
    lokasiPulang: "Kantor Pusat · Ruko Toho Blok L8 (14m)",
    koordinat: "-6.130190, 106.751421",
    koordinatPulang: "-6.130192, 106.751419",
    jarakMeter: 11,
    dalamKantor: true,
    tipe: "masuk",
    faceConfidence: 99.4,
    livenessOk: true,
    verifStatus: "Approved",
    verifPulangStatus: "Approved",
    fotoMasuk: makeSelfieSampleSvg("Budi S.", "Masuk", "#10B981"),
    fotoPulang: makeSelfieSampleSvg("Budi S.", "Pulang", "#0066FF"),
  },
  {
    id: 2,
    nip: "2026018",
    nama: "Rina Wijaya",
    jabatan: "Admin Finance",
    shift: "N",
    tanggal: "2026-12-16",
    masuk: "08:52:40",
    pulang: "18:01:05",
    terlambatMenit: 0,
    durasi: "9j 08m",
    lokasi: "Kantor Pusat · Dalam Radius 18m",
    lokasiPulang: "Kantor Pusat · Dalam Radius 19m",
    koordinat: "-6.130210, 106.751390",
    koordinatPulang: "-6.130205, 106.751395",
    jarakMeter: 18,
    dalamKantor: true,
    tipe: "masuk",
    faceConfidence: 98.7,
    livenessOk: true,
    verifStatus: "Approved",
    verifPulangStatus: "Approved",
    fotoMasuk: makeSelfieSampleSvg("Rina W.", "Masuk", "#10B981"),
    fotoPulang: makeSelfieSampleSvg("Rina W.", "Pulang", "#0066FF"),
  },
  {
    id: 3,
    nip: "2026029",
    nama: "Dimas Pratama",
    jabatan: "Teknisi Lapangan",
    shift: "P8",
    tanggal: "2026-12-16",
    masuk: "08:16:28",
    pulang: "17:05:11",
    terlambatMenit: 16,
    durasi: "8j 48m",
    lokasi: "Luar Kantor · Kunjungan Klien PIK (420m)",
    lokasiPulang: "Kantor Pusat · Dalam Radius 35m",
    koordinat: "-6.133900, 106.754120",
    koordinatPulang: "-6.130250, 106.751480",
    jarakMeter: 420,
    dalamKantor: false,
    tipe: "masuk",
    faceConfidence: 96.2,
    livenessOk: true,
    verifStatus: "Pending",
    verifPulangStatus: "Approved",
    fotoMasuk: makeSelfieSampleSvg("Dimas P.", "Masuk", "#F59E0B"),
    fotoPulang: makeSelfieSampleSvg("Dimas P.", "Pulang", "#10B981"),
  },
  {
    id: 4,
    nip: "2026063",
    nama: "Andi Saputra",
    jabatan: "Warehouse Lead",
    shift: "M",
    tanggal: "2026-12-16",
    masuk: "08:44:02",
    pulang: "-",
    terlambatMenit: 14,
    durasi: "Belum pulang",
    lokasi: "Area Gudang Kapuk · Luar Radius 215m",
    koordinat: "-6.131900, 106.752800",
    jarakMeter: 215,
    dalamKantor: false,
    tipe: "masuk",
    faceConfidence: 95.1,
    livenessOk: true,
    verifStatus: "Pending",
    verifPulangStatus: "Pending",
    fotoMasuk: makeSelfieSampleSvg("Andi S.", "Masuk", "#F59E0B"),
  },
  {
    id: 5,
    nip: "2026041",
    nama: "Budi Santoso",
    jabatan: "Staff Operasional",
    shift: "N",
    tanggal: "2026-12-15",
    masuk: "08:58:10",
    pulang: "18:02:44",
    terlambatMenit: 0,
    durasi: "9j 04m",
    lokasi: "Kantor Pusat · Dalam Radius 9m",
    lokasiPulang: "Kantor Pusat · Dalam Radius 12m",
    koordinat: "-6.130190, 106.751421",
    jarakMeter: 9,
    dalamKantor: true,
    tipe: "masuk",
    faceConfidence: 99.1,
    livenessOk: true,
    verifStatus: "Approved",
    verifPulangStatus: "Approved",
    fotoMasuk: makeSelfieSampleSvg("Budi S.", "Masuk", "#10B981"),
    fotoPulang: makeSelfieSampleSvg("Budi S.", "Pulang", "#0066FF"),
  },
  {
    id: 6,
    nip: "2026029",
    nama: "Dimas Pratama",
    jabatan: "Teknisi Lapangan",
    shift: "P8",
    tanggal: "2026-12-15",
    masuk: "08:42:00",
    pulang: "17:10:05",
    terlambatMenit: 42,
    durasi: "8j 28m",
    lokasi: "Kantor Pusat · Dalam Radius 20m",
    koordinat: "-6.130210, 106.751400",
    jarakMeter: 20,
    dalamKantor: true,
    tipe: "masuk",
    faceConfidence: 97.4,
    livenessOk: true,
    verifStatus: "Approved",
    verifPulangStatus: "Approved",
    fotoMasuk: makeSelfieSampleSvg("Dimas P.", "Masuk", "#10B981"),
    fotoPulang: makeSelfieSampleSvg("Dimas P.", "Pulang", "#0066FF"),
  },
];

export const INITIAL_REQUEST_JAM: RequestJamRow[] = [
  { id: 1, nip: "2026041", nama: "Budi Santoso", tanggal: "2026-12-10", jam: "09:00", keterangan: "Kantor (Ya) · Masuk Shift Siang (09:00)" },
  { id: 2, nip: "2026029", nama: "Dimas Pratama", tanggal: "2026-12-08", jam: "18:00", keterangan: "Kantor (Ya) · Pulang Shift Kantor (18:00)" },
];

export const INITIAL_SHIFT_OVERRIDES: ShiftOverrideRow[] = [
  { id: 1, nip: "2026029", nama: "Dimas Pratama", tglMulai: "2026-12-14", tglSelesai: "2026-12-19", shift: "W" },
  { id: 2, nip: "2026052", nama: "Siti Rahmawati", tglMulai: "2026-12-01", tglSelesai: "2026-12-07", shift: "N" },
];

export const INITIAL_JATAH_CUTI: JatahCutiTahunRow[] = [
  { tahun: 2027, jumlah: 15, hariLiburNonMinggu: 16 },
  { tahun: 2026, jumlah: 12, hariLiburNonMinggu: 15 },
];

export const INITIAL_CUTI: CutiRequestRow[] = [
  {
    id: 501,
    nip: "2026041",
    nama: "Budi Santoso",
    jabatan: "Staff Operasional",
    tglPengajuan: "15 Des 2026",
    jenis: "Cuti Hak",
    tglMulai: "2026-12-28",
    tglSelesai: "2026-12-29",
    durasiHari: 2,
    alasan: "Keperluan keluarga akhir tahun",
    potongCuti: true,
    bukti: "surat_izin_keluarga.pdf",
    status: "Pending",
  },
  {
    id: 502,
    nip: "2026029",
    nama: "Dimas Pratama",
    jabatan: "Teknisi Lapangan",
    tglPengajuan: "16 Des 2026",
    jenis: "Cuti Lainnya",
    tglMulai: "2026-12-18",
    tglSelesai: "2026-12-18",
    durasiHari: 1,
    alasan: "Urusan keluarga mendesak",
    potongCuti: true,
    status: "Pending",
  },
  {
    id: 489,
    nip: "2026052",
    nama: "Siti Rahmawati",
    jabatan: "Customer Support",
    tglPengajuan: "09 Des 2026",
    jenis: "Cuti Khusus",
    tglMulai: "2026-12-10",
    tglSelesai: "2026-12-10",
    durasiHari: 1,
    alasan: "Pemeriksaan kesehatan rutin (surat klinik)",
    potongCuti: false,
    bukti: "resep_klinik.jpg",
    status: "Disetujui",
    locked: true,
  },
];

export const INITIAL_CASHBON: CashbonRequestRow[] = [
  {
    id: 301,
    nip: "2026029",
    nama: "Dimas Pratama",
    jabatan: "Teknisi Lapangan",
    tanggalAmbil: "2026-12-15",
    tglMulaiBayar: "2026-12-26",
    jumlah: 1500000,
    cicilanBulan: 2,
    sudahDibayar: 0,
    alasan: "Servis kendaraan operasional pribadi",
    status: "Disetujui",
    createdAt: "15 Des 2026, 10:20",
    riwayatBayar: [],
  },
  {
    id: 300,
    nip: "2026063",
    nama: "Andi Saputra",
    jabatan: "Warehouse Lead",
    tanggalAmbil: "2026-11-10",
    tglMulaiBayar: "2026-11-28",
    jumlah: 2000000,
    cicilanBulan: 4,
    sudahDibayar: 500000,
    alasan: "Biaya pendidikan anak",
    status: "Disetujui",
    createdAt: "10 Nov 2026, 14:05",
    riwayatBayar: [
      { ke: 1, tanggal: "28 Nov 2026", jumlah: 500000 },
    ],
  },
  {
    id: 298,
    nip: "2026041",
    nama: "Budi Santoso",
    jabatan: "Staff Operasional",
    tanggalAmbil: "2026-10-05",
    tglMulaiBayar: "2026-10-31",
    jumlah: 1000000,
    cicilanBulan: 2,
    sudahDibayar: 1000000,
    alasan: "Dana darurat keluarga",
    status: "Lunas",
    createdAt: "05 Okt 2026, 09:15",
    riwayatBayar: [
      { ke: 1, tanggal: "31 Okt 2026", jumlah: 500000 },
      { ke: 2, tanggal: "28 Nov 2026", jumlah: 500000 },
    ],
  },
];

export const INITIAL_KEUANGAN_ITEMS: BiayaOrDendaRow[] = [
  { id: 1, nip: "2026029", nama: "Dimas Pratama", nik: "1029", tanggal: "2026-12-12", jumlah: 185000, keterangan: "Reimburse BBM & Parkir Klien", jenis: "ganti" },
  { id: 2, nip: "2026041", nama: "Budi Santoso", nik: "1041", tanggal: "2026-12-14", jumlah: 200000, keterangan: "Reimburse Transport Dinas", jenis: "ganti" },
  { id: 3, nip: "2026018", nama: "Rina Wijaya", nik: "1018", tanggal: "2026-12-15", jumlah: 500000, keterangan: "Bonus Closing Audit Q4", jenis: "bonus" },
  { id: 4, nip: "2026041", nama: "Budi Santoso", nik: "1041", tanggal: "2026-12-15", jumlah: 250000, keterangan: "Insentif Kinerja Terbaik Des 2026", jenis: "bonus" },
  { id: 5, nip: "2026052", nama: "Siti Rahmawati", nik: "1052", tanggal: "2026-12-15", jumlah: 150000, keterangan: "Bonus SLA Customer Support", jenis: "bonus" },
  { id: 6, nip: "2026063", nama: "Andi Saputra", nik: "1063", tanggal: "2026-12-14", jumlah: 50000, keterangan: "Keterlambatan & Lupa Absen (Des 2026)", jenis: "denda" },
];

export const INITIAL_PENGUMUMAN: PengumumanRow[] = [
  {
    id: 101,
    kategori: "Informasi",
    judul: "Kebijakan Baru Potongan Cuti & Keterlambatan 2027",
    isi: "Mulai 1 Januari 2027, setiap karyawan memperoleh 12 cuti tahunan + 3 hari bonus (15 hari) dengan konversi keterlambatan 480 menit = 1 hari cuti, kuota bonus 300 menit, dan pro-rate Gaji Pokok ÷ 25.",
    tanggal: "15 Des 2026 • 14:51 WIB",
    steps: [
      "1. Jatah Cuti Tahunan 12 hari + 3 hari bonus gratis (total 15 hari untuk masa kerja >= 6 bulan).",
      "2. Akumulasi terlambat dihitung mulai menit ke-1: 480 menit = potong 1 hari cuti (sisa dibawa ke bulan berikutnya).",
      "3. Lupa absen masuk = potong 1 hari cuti (lupa absen pulang tidak memotong cuti tahunan).",
    ],
  },
  {
    id: 102,
    kategori: "Penting",
    judul: "Pembaruan Aplikasi iOS & Android Wajib Face Recognition",
    isi: "Seluruh karyawan wajib mendaftarkan 3 pose wajah (depan, kiri, kanan) pada menu Profil sebelum 24 Desember 2026 untuk kelancaran absensi tahun 2027.",
    tanggal: "11 Des 2026 • 10:15 WIB",
    coverImage: "/img/loewix-logo.png",
    mediaLink: "https://ssll.id-giti.com/app-android.php",
    mediaLabel: "Panduan & Download Aplikasi Android / iOS",
    steps: [
      "1. Pastikan aplikasi versi terbaru terpasang pada HP Android atau iPhone Anda.",
      "2. Buka menu Profil -> Verifikasi Wajah dan ambil 3 pose foto yang terang.",
      "3. Tunggu konfirmasi persetujuan dari tim HRD sebelum tanggal 24 Des 2026.",
    ],
  },
  {
    id: 103,
    kategori: "Acara",
    judul: "Townhall Akhir Tahun & Apresiasi Tim Q4 2026",
    isi: "Dilaksanakan Jumat, 18 Desember 2026 pukul 14:00 WIB di Auditorium Lantai 8. Diharapkan hadir tepat waktu.",
    tanggal: "08 Des 2026 • 13:45 WIB",
  },
];

export const INITIAL_CALENDAR_EVENTS: CalendarEventItem[] = [
  { id: "e0", date: "2026-12-16", dayNum: 16, title: "Ulang Tahun Budi Santoso & Siti R.", type: "ultah" },
  { id: "e1", date: "2026-12-18", dayNum: 18, title: "Townhall Akhir Tahun Q4", type: "acara" },
  { id: "e2", date: "2026-12-25", dayNum: 25, title: "Hari Raya Natal (Libur Nasional)", type: "libur" },
  { id: "e3", date: "2026-12-26", dayNum: 26, title: "Pembayaran Gaji Desember 2026", type: "acara" },
  { id: "e4", date: "2026-12-31", dayNum: 31, title: "Cuti Bersama Tutup Tahun", type: "libur" },
  { id: "e5", date: "2027-01-01", dayNum: 1, title: "Tahun Baru 2027 (Libur Nasional)", type: "libur" },
];

export const INITIAL_WISHES: BirthdayWishRow[] = [
  { id: 1, pengirim: "Rina Wijaya", jabatan: "Admin Finance", targetNama: "Budi Santoso", pesan: "Selamat ulang tahun Budi! Sukses & sehat selalu!", waktu: "09:12 WIB" },
  { id: 2, pengirim: "Siti Rahmawati", jabatan: "Customer Support", targetNama: "Budi Santoso", pesan: "Barakallah fii umrik, semoga makin lancar rezekinya!", waktu: "10:05 WIB" },
];

export const INITIAL_CURHATAN: CurhatanPostRow[] = [
  {
    id: 1,
    author: "Siti Rahmawati",
    jabatan: "Customer Support",
    waktu: "2 jam lalu",
    isi: "Seneng banget absen sekarang tinggal scan wajah sekali langsung masuk, nggak perlu antre mesin fingerprint lagi pagi-pagi! Buat rekan-rekan yang belum daftar 3 pose wajah segera lengkapi ya supaya verifikasi cepat disetujui HRD.",
    likes: 7,
    likedByMe: false,
    comments: [
      { id: 1, author: "Rina Wijaya", waktu: "1 jam lalu", isi: "Setuju! Cepat banget deteksinya sekarang." },
    ],
  },
  {
    id: 2,
    author: "Dimas Pratama",
    jabatan: "Teknisi Lapangan",
    waktu: "Kemarin • 17:40",
    isi: "Semangat buat tim lapangan hari ini, jangan lupa cek radius GPS sebelum absen pulang ya guys!",
    likes: 5,
    likedByMe: true,
    mediaKind: "image",
    mediaUrl: makeSvgDataUrl(
      `<svg xmlns="http://www.w3.org/2000/svg" width="560" height="240" viewBox="0 0 560 240"><defs><linearGradient id="p" x1="0" y1="0" x2="1" y2="1"><stop offset="0%" stop-color="#0066FF"/><stop offset="100%" stop-color="#10B981"/></linearGradient></defs><rect width="560" height="240" rx="16" fill="url(#p)"/><text x="280" y="112" font-family="-apple-system,sans-serif" font-size="22" font-weight="700" fill="#fff" text-anchor="middle">Tim Teknisi Lapangan · Gravitti Tech</text><text x="280" y="144" font-family="-apple-system,sans-serif" font-size="13" fill="rgba(255,255,255,0.85)" text-anchor="middle">Contoh Lampiran Foto Curhatan Karyawan</text></svg>`
    ),
    comments: [],
  },
];

export function formatIDR(n: number): string {
  return "Rp " + Math.round(n).toLocaleString("id-ID");
}

/** Aturan Denda <= 2026 bertingkat sesuai PHP: 20m free (atau 60m Wahyu), 21-80 @300, 81-140 @600, >140 @2000 */
export function calcTieredLegacyLateFine(telatMenit: number, freeMinutes = 20): number {
  if (telatMenit <= freeMinutes) return 0;
  let rem = telatMenit - freeMinutes;
  let fine = 0;
  const tier1 = Math.min(rem, 60); // 21-80
  fine += tier1 * 300;
  rem -= tier1;
  if (rem > 0) {
    const tier2 = Math.min(rem, 60); // 81-140
    fine += tier2 * 600;
    rem -= tier2;
  }
  if (rem > 0) {
    fine += rem * 2000;
  }
  return fine;
}

/** Hitung tanggal Sabtu terakhir pada bulan/tahun tertentu sesuai slip-gaji.php */
export function getLastSaturdayLabel(month1to12: number, year: number): string {
  const d = new Date(year, month1to12, 0);
  while (d.getDay() !== 6) {
    d.setDate(d.getDate() - 1);
  }
  return `${d.getDate()} ${MONTH_NAMES[month1to12 - 1]} ${year}`;
}

/** Hitung lama masa kerja & estimasi TMK sederhana sesuai profile */
export function estimateTunjanganMasaKerja(tglMasuk: string): number {
  const start = new Date(tglMasuk);
  const now = new Date("2026-12-16");
  const months = (now.getFullYear() - start.getFullYear()) * 12 + (now.getMonth() - start.getMonth());
  if (months < 6) return 0;
  if (months < 24) return 200000;
  if (months < 48) return 300000;
  return 450000;
}

/** Hitung jumlah hari kerja (kecuali Minggu) antara tglMulai dan tglSelesai */
export function countWorkdays(startDate: string, endDate: string): number {
  if (!startDate) return 0;
  const s = new Date(startDate);
  const e = endDate ? new Date(endDate) : new Date(startDate);
  if (e < s) return 0;
  let count = 0;
  const cur = new Date(s);
  while (cur <= e && count < 60) {
    if (cur.getDay() !== 0) count++;
    cur.setDate(cur.getDate() + 1);
  }
  return Math.max(1, count);
}
