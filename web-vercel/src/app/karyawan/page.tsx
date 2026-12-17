"use client";

import React, { useEffect, useMemo, useRef, useState } from "react";
import Link from "next/link";
import {
  Award,
  Bell,
  Calendar,
  CalendarPlus,
  Camera,
  CheckCircle2,
  ChevronDown,
  Clock,
  Eye,
  EyeOff,
  FileSpreadsheet,
  FileText,
  HelpCircle,
  Home,
  Info,
  KeyRound,
  LogOut,
  MapPin,
  Menu,
  MessageSquareHeart,
  PanelLeftClose,
  PanelLeftOpen,
  Printer,
  RefreshCw,
  ScanFace,
  ShieldCheck,
  Smartphone,
  Upload,
  User,
  Wallet,
  X,
} from "lucide-react";
import ThemeToggle from "@/components/ThemeToggle";
import {
  BANK_OPTIONS,
  CurhatanPostRow,
  INITIAL_ABSENSI,
  INITIAL_CASHBON,
  INITIAL_CURHATAN,
  INITIAL_CUTI,
  INITIAL_KARYAWAN,
  INITIAL_KEUANGAN_ITEMS,
  INITIAL_PENGUMUMAN,
  INITIAL_WISHES,
  MONTH_NAMES,
  PengumumanRow,
  calcTieredLegacyLateFine,
  countWorkdays,
  formatIDR,
  getLastSaturdayLabel,
  makeKtpPreviewSvg,
  makeSelfieSampleSvg,
} from "@/data/mockDatabase";
import {
  KaryawanCashbonView,
  KaryawanCurhatanView,
  KaryawanHelpView,
  KaryawanKalenderView,
  KaryawanKinerjaView,
} from "@/components/KaryawanExtraViews";
import { LightboxImageModal } from "@/components/AnalyticsCharts";

type KarTab =
  | "home"
  | "absensi"
  | "riwayat"
  | "kalender"
  | "cuti"
  | "kinerja"
  | "gaji"
  | "cashbon"
  | "curhatan"
  | "help"
  | "profile"
  | "semua-pengumuman";

export default function KaryawanPortalPage() {
  const [activeTab, setActiveTab] = useState<KarTab>("home");
  useEffect(() => {
    if (typeof window !== "undefined") {
      const t = new URLSearchParams(window.location.search).get("tab") as KarTab | null;
      if (t) setActiveTab(t);
    }
  }, []);
  const [mobileMenu, setMobileMenu] = useState(false);
  const [sidebarCollapsed, setSidebarCollapsed] = useState(false);
  const [hideSalary, setHideSalary] = useState(true);
  const [showRincian, setShowRincian] = useState(false);
  const [collapseKehadiran, setCollapseKehadiran] = useState(true);
  const [activeAnn, setActiveAnn] = useState<PengumumanRow | null>(null);
  const [annPage, setAnnPage] = useState(1);

  // Live clock for absensi.php
  const [clockText, setClockText] = useState("14:55:08");
  useEffect(() => {
    const t = setInterval(() => {
      const now = new Date();
      setClockText(now.toTimeString().slice(0, 8));
    }, 1000);
    return () => clearInterval(t);
  }, []);

  // Logged-in demo employee = Budi Santoso
  const [me, setMe] = useState(INITIAL_KARYAWAN[0]);
  const [profileEditMode, setProfileEditMode] = useState(false);
  const [profileDraft, setProfileDraft] = useState(INITIAL_KARYAWAN[0]);
  const [pwModalOpen, setPwModalOpen] = useState(false);
  const [pwForm, setPwForm] = useState({ oldPw: "", newPw: "", confirmPw: "" });
  const [photoModalOpen, setPhotoModalOpen] = useState(false);

  // Presensi state
  const [dalamRadius, setDalamRadius] = useState(true);
  const [absenMasukDone, setAbsenMasukDone] = useState(true);
  const [absenMasukJam, setAbsenMasukJam] = useState("08:55:12");
  const [absenPulangDone, setAbsenPulangDone] = useState(false);
  const [absenPulangJam, setAbsenPulangJam] = useState("");
  const [cameraModalMode, setCameraModalMode] = useState<"masuk" | "pulang" | null>(null);
  const [cameraCaptured, setCameraCaptured] = useState<string>("");
  const [presensiMsg, setPresensiMsg] = useState<string | null>(null);
  const checkoutLockRef = useRef<HTMLDialogElement>(null);

  // Riwayat & Denda state
  const [riwayatSubTab, setRiwayatSubTab] = useState<"foto" | "denda">("denda");
  const [ruleMode, setRuleMode] = useState<"2027" | "legacy">("2027");
  const [riwBulanIdx, setRiwBulanIdx] = useState(11);
  const [riwTahun, setRiwTahun] = useState(2026);
  const [lightbox, setLightbox] = useState<{ src: string; title: string } | null>(null);
  const dendaDetailRef = useRef<HTMLDialogElement>(null);

  // Slip Gaji filter
  const [gajiBulanIdx, setGajiBulanIdx] = useState(11);
  const [gajiTahun, setGajiTahun] = useState(2026);

  // Cuti, Cashbon, Wishes, Curhatan
  const [cutiList, setCutiList] = useState(INITIAL_CUTI);
  const [cutiTahunFilter, setCutiTahunFilter] = useState(2026);
  const [cutiJenis, setCutiJenis] = useState<"Cuti Hak" | "Cuti Khusus" | "Cuti Lainnya">("Cuti Lainnya");
  const [cutiMulai, setCutiMulai] = useState("2026-12-22");
  const [cutiSelesai, setCutiSelesai] = useState("2026-12-23");
  const [cutiAlasan, setCutiAlasan] = useState("");
  const [cutiBukti, setCutiBukti] = useState("");
  const [cutiMsg, setCutiMsg] = useState<string | null>(null);
  const skCutiRef = useRef<HTMLDialogElement>(null);

  const [cashbons, setCashbons] = useState(INITIAL_CASHBON);
  const [wishes, setWishes] = useState(INITIAL_WISHES);
  const [curhatan, setCurhatan] = useState<CurhatanPostRow[]>(INITIAL_CURHATAN);

  const greetingText = useMemo(() => {
    const h = Number(clockText.split(":")[0]) || 12;
    if (h < 11) return "Selamat Pagi";
    if (h < 15) return "Selamat Siang";
    if (h < 18) return "Selamat Sore";
    return "Selamat Malam";
  }, [clockText]);

  // Exact net pay parity matching slip-gaji.php
  const myBonus = INITIAL_KEUANGAN_ITEMS.filter((i) => i.nip === me.nip && i.jenis === "bonus").reduce((s, x) => s + x.jumlah, 0);
  const myGanti = INITIAL_KEUANGAN_ITEMS.filter((i) => i.nip === me.nip && i.jenis === "ganti").reduce((s, x) => s + x.jumlah, 0);
  const myDenda = INITIAL_KEUANGAN_ITEMS.filter((i) => i.nip === me.nip && i.jenis === "denda").reduce((s, x) => s + x.jumlah, 0);
  const myActiveCb = cashbons.find((c) => c.nip === me.nip && c.status === "Disetujui");
  const myBayarCashbon = myActiveCb ? Math.round(myActiveCb.jumlah / Math.max(1, myActiveCb.cicilanBulan)) : 0;
  const totalPendapatan = me.gajiPokok + me.tunjanganJabatan + me.tunjanganMasaKerja + myBonus + myGanti;
  const totalPotongan = myDenda + myBayarCashbon + me.gajiMingguan;
  const gajiBersih = Math.max(0, totalPendapatan - totalPotongan);

  const menuGroups: { group: string; items: { id: KarTab; label: string; icon: React.ComponentType<{ className?: string }> }[] }[] = [
    {
      group: "Utama",
      items: [
        { id: "home", label: "Dashboard", icon: Home },
        { id: "absensi", label: "Absensi Online", icon: ScanFace },
        { id: "kinerja", label: "Statistik Kinerja", icon: Award },
      ],
    },
    {
      group: "Kehadiran & Cuti",
      items: [
        { id: "riwayat", label: "Riwayat & Denda", icon: Calendar },
        { id: "kalender", label: "Kalender Kerja", icon: FileSpreadsheet },
        { id: "cuti", label: "Pengajuan Cuti", icon: CalendarPlus },
      ],
    },
    {
      group: "Keuangan & Profil",
      items: [
        { id: "gaji", label: "Slip Gaji", icon: FileText },
        { id: "cashbon", label: "Cashbon", icon: Wallet },
        { id: "curhatan", label: "Curhatan Tim", icon: MessageSquareHeart },
        { id: "help", label: "Pusat Bantuan", icon: HelpCircle },
        { id: "profile", label: "Profil Saya", icon: User },
      ],
    },
  ];

  const handleSubmitCuti = (e: React.FormEvent) => {
    e.preventDefault();
    if (!cutiAlasan.trim()) return;
    const durasi = countWorkdays(cutiMulai, cutiSelesai);
    setCutiList((p) => [
      {
        id: Date.now(),
        nip: me.nip,
        nama: me.nama,
        jabatan: me.jabatan,
        tglPengajuan: "16 Des 2026",
        jenis: cutiJenis,
        tglMulai: cutiMulai,
        tglSelesai: cutiSelesai,
        durasiHari: durasi,
        alasan: cutiAlasan.trim(),
        potongCuti: cutiJenis !== "Cuti Khusus",
        bukti: cutiBukti || undefined,
        status: "Pending",
      },
      ...p,
    ]);
    setCutiAlasan("");
    setCutiMsg(`Pengajuan cuti (${durasi} hari kerja) berhasil dikirim ke HRD untuk disetujui!`);
    setTimeout(() => setCutiMsg(null), 4000);
  };

  const sidebarNav = (
    <div className="flex h-full flex-col justify-between border-r border-slate-200/80 bg-white text-slate-700 dark:border-white/10 dark:bg-[#10141D] dark:text-slate-200">
      <div>
        <div className="flex h-16 items-center justify-between border-b border-slate-100 px-4 dark:border-white/10">
          <div className="inline-flex items-center rounded-xl border border-slate-100 bg-slate-50/70 px-3 py-1.5 dark:border-white/10 dark:bg-white">
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src="/img/giti.png" alt="Gravitti Technology" className="h-6 w-auto object-contain" />
          </div>
          <button
            type="button"
            onClick={() => setSidebarCollapsed(true)}
            className="hidden h-9 w-9 items-center justify-center rounded-xl border border-slate-200/80 bg-slate-50 text-slate-500 transition hover:bg-slate-100 hover:text-slate-900 dark:border-white/10 dark:bg-white/5 dark:text-slate-300 lg:inline-flex"
            title="Sembunyikan Sidebar"
          >
            <Menu className="h-4 w-4" />
          </button>
        </div>

        <div className="border-b border-slate-100 px-4 py-2.5 dark:border-white/10">
          <span className="inline-flex items-center gap-1.5 rounded-full bg-emerald-50 px-2.5 py-1 text-[11px] font-bold text-emerald-700 dark:bg-emerald-500/15 dark:text-emerald-400">
            Portal Karyawan · {me.nama.split(" ")[0]}
          </span>
        </div>

        <nav className="sidebar-scroll space-y-4 px-3 py-3">
          {menuGroups.map((g) => (
            <div key={g.group}>
              <p className="mb-1 px-3 text-[10px] font-bold uppercase tracking-widest text-slate-400">{g.group}</p>
              <div className="space-y-0.5">
                {g.items.map((item) => {
                  const Icon = item.icon;
                  const active = activeTab === item.id;
                  return (
                    <button
                      key={item.id}
                      type="button"
                      onClick={() => {
                        setActiveTab(item.id);
                        setMobileMenu(false);
                      }}
                      className={`flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-[13px] font-semibold transition ${
                        active
                          ? "bg-[#0066FF]/10 text-[#0066FF] dark:bg-blue-500/15 dark:text-sky-400"
                          : "text-slate-600 hover:bg-slate-100/80 hover:text-slate-900 dark:text-slate-300 dark:hover:bg-white/[0.05] dark:hover:text-white"
                      }`}
                    >
                      <Icon className="h-4 w-4 shrink-0" />
                      {item.label}
                    </button>
                  );
                })}
              </div>
            </div>
          ))}
        </nav>
      </div>

      <div className="space-y-1.5 border-t border-slate-100 p-3 dark:border-white/[0.08]">
        <button
          type="button"
          onClick={() => setPresensiMsg("PWA Install: Tambahkan ke Layar Utama lewat browser Safari / Chrome.")}
          className="flex w-full items-center gap-2 rounded-xl border border-emerald-200 bg-emerald-50 px-3 py-2 text-xs font-bold text-emerald-700 hover:bg-emerald-100 dark:border-emerald-500/20 dark:bg-emerald-500/10 dark:text-emerald-400"
        >
          <Smartphone className="h-3.5 w-3.5" /> Install App
        </button>
        <Link
          href="/staff?role=superadmin"
          className="flex items-center gap-2 rounded-xl border border-slate-200/80 bg-slate-50 px-3 py-2 text-xs font-bold text-slate-700 hover:bg-slate-100 dark:border-white/10 dark:bg-white/[0.05] dark:text-slate-200"
        >
          <ShieldCheck className="h-3.5 w-3.5 text-[#0066FF]" />
          Panel Staff / Super Admin
        </Link>
        <Link
          href="/"
          onClick={(e) => {
            if (!window.confirm("Keluar dari Portal Karyawan ke halaman Login?")) e.preventDefault();
          }}
          className="flex items-center gap-2 rounded-xl px-3 py-2 text-xs font-bold text-rose-600 hover:bg-rose-50 dark:text-rose-400 dark:hover:bg-rose-500/10"
        >
          <LogOut className="h-3.5 w-3.5" />
          Log Out
        </Link>
      </div>
    </div>
  );

  const activeTitle =
    activeTab === "semua-pengumuman"
      ? "Semua Pengumuman"
      : menuGroups.flatMap((g) => g.items).find((m) => m.id === activeTab)?.label ?? "Dashboard";

  return (
    <div className="flex min-h-screen bg-[#F4F6F9] dark:bg-[#0B0E14]">
      {!sidebarCollapsed && (
        <aside className="sticky top-0 hidden h-screen w-[256px] shrink-0 overflow-y-auto lg:block">
          {sidebarNav}
        </aside>
      )}
      {sidebarCollapsed && (
        <button
          type="button"
          onClick={() => setSidebarCollapsed(false)}
          title="Buka Sidebar"
          className="fixed left-4 top-3.5 z-40 hidden h-10 w-10 items-center justify-center rounded-xl border border-slate-200 bg-white text-slate-700 shadow-md transition hover:scale-105 dark:border-white/15 dark:bg-[#10141D] dark:text-white lg:flex"
        >
          <Menu className="h-4 w-4" />
        </button>
      )}

      <div className="flex min-w-0 flex-1 flex-col">
        <header className="sticky top-0 z-30 border-b border-slate-200/80 bg-white/85 px-4 py-3 backdrop-blur-xl dark:border-white/10 dark:bg-[#10141D]/85 sm:px-6">
          <div className={`mx-auto flex max-w-5xl items-center justify-between gap-3 ${sidebarCollapsed ? "lg:pl-12" : ""}`}>
            <div className="flex items-center gap-3">
              <button
                type="button"
                onClick={() => setMobileMenu(true)}
                className="rounded-xl border border-slate-200 p-2 text-slate-600 dark:border-white/10 dark:text-slate-200 lg:hidden"
              >
                <Menu className="h-4 w-4" />
              </button>
              <div>
                <h1 className="text-base font-extrabold tracking-tight text-slate-900 dark:text-white">{activeTitle}</h1>
                <p className="text-[11px] text-slate-500">ssll.id-giti.com/karyawan &rarr; Vercel Preview</p>
              </div>
            </div>
            <div className="flex items-center gap-2">
              <Link
                href="/staff?role=superadmin"
                className="hidden rounded-xl border border-slate-200 bg-white px-3 py-1.5 text-xs font-bold text-slate-700 hover:bg-slate-50 dark:border-white/10 dark:bg-white/5 dark:text-slate-200 sm:inline-flex"
              >
                Panel Super Admin
              </Link>
              <ThemeToggle />
            </div>
          </div>
        </header>

        <main className="mx-auto w-full max-w-5xl flex-1 p-4 pb-24 sm:p-6">
          {presensiMsg && (
            <div className="mb-4 flex items-center justify-between rounded-xl border border-blue-200 bg-blue-50 px-4 py-2.5 text-xs font-semibold text-[#0066FF]">
              <span>{presensiMsg}</span>
              <button type="button" onClick={() => setPresensiMsg(null)}>×</button>
            </div>
          )}

          {/* 1. HOME DASHBOARD */}
          {activeTab === "home" && (
            <div className="space-y-5">
              <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
                <div className="flex flex-wrap items-center justify-between gap-3">
                  <div className="flex items-center gap-3">
                    <div className="relative">
                      {/* eslint-disable-next-line @next/next/no-img-element */}
                      <img src={me.pasPhoto} alt={me.nama} className="h-12 w-12 rounded-full object-cover ring-2 ring-emerald-500/40" />
                      <span className="absolute bottom-0 right-0 h-3 w-3 rounded-full border-2 border-white bg-emerald-500" />
                    </div>
                    <div>
                      <h2 className="text-base font-extrabold text-slate-900 dark:text-white">
                        {greetingText}, {me.nama}
                      </h2>
                      <p className="text-xs font-medium text-slate-500">
                        NIK {me.nik} · {me.jabatan} · <span className="font-bold text-emerald-600">{me.status}</span>
                      </p>
                    </div>
                  </div>
                  <button
                    type="button"
                    onClick={() => setActiveTab("absensi")}
                    className="inline-flex items-center gap-1.5 rounded-xl bg-[#0066FF] px-4 py-2 text-xs font-bold text-white"
                  >
                    <ScanFace className="h-4 w-4" /> Presensi Sekarang
                  </button>
                </div>

                {/* Emerald Salary Card */}
                <div className="mt-4 rounded-2xl bg-gradient-to-br from-[#00A86B] to-[#007D50] p-5 text-white shadow-md">
                  <div className="flex items-center justify-between gap-2">
                    <div>
                      <p className="text-[11px] font-bold uppercase tracking-wider text-emerald-100">
                        INFO GAJI BULAN INI · DESEMBER 2026
                      </p>
                      <span className="mt-0.5 inline-block rounded-full bg-white/20 px-2 py-0.5 text-[10px] font-bold">
                        Status: Proses Akumulasi
                      </span>
                    </div>
                    <div className="flex items-center gap-2">
                      <button
                        type="button"
                        onClick={() => setShowRincian((p) => !p)}
                        className="inline-flex items-center gap-1 rounded-full bg-white/20 px-3 py-1 text-xs font-bold hover:bg-white/30"
                      >
                        Rincian <ChevronDown className="h-3.5 w-3.5" />
                      </button>
                      <button
                        type="button"
                        onClick={() => setHideSalary((p) => !p)}
                        className="rounded-full bg-white/20 p-1.5 hover:bg-white/30"
                        aria-label="Sembunyikan nominal"
                      >
                        {hideSalary ? <Eye className="h-4 w-4" /> : <EyeOff className="h-4 w-4" />}
                      </button>
                    </div>
                  </div>
                  <p className="mt-3 text-3xl font-extrabold tracking-tight">
                    {hideSalary ? "Rp ••••••••" : formatIDR(gajiBersih)}
                  </p>
                  {showRincian && (
                    <div className="mt-3 grid grid-cols-2 gap-2 rounded-xl bg-black/15 p-3 text-xs sm:grid-cols-4">
                      <div>Gaji Pokok: <strong>{hideSalary ? "•••" : formatIDR(me.gajiPokok)}</strong></div>
                      <div>Tunjangan & Bonus: <strong>{hideSalary ? "•••" : formatIDR(me.tunjanganJabatan + me.tunjanganMasaKerja + myBonus + myGanti)}</strong></div>
                      <div>Potongan: <strong>{hideSalary ? "•••" : formatIDR(totalPotongan)}</strong></div>
                      <button type="button" onClick={() => setActiveTab("gaji")} className="text-left font-bold underline">
                        Detail Slip Gaji &rarr;
                      </button>
                    </div>
                  )}
                  <div className="mt-4 flex flex-wrap items-center justify-between gap-2 border-t border-white/15 pt-3 text-[11px] font-bold tracking-wide text-emerald-50">
                    <span>{me.nama.toUpperCase()} · NIP {me.nip}</span>
                    <span>TGL BAYAR: {getLastSaturdayLabel(12, 2026).toUpperCase()}</span>
                  </div>
                </div>
              </div>

              {/* Ringkasan Kehadiran Collapsible Card (home.php) */}
              <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
                <div className="flex items-center justify-between">
                  <button
                    type="button"
                    onClick={() => setCollapseKehadiran((p) => !p)}
                    className="flex items-center gap-2 text-sm font-bold text-slate-900 dark:text-white"
                  >
                    <span>Ringkasan Kehadiran (Desember 2026)</span>
                    <ChevronDown className={`h-4 w-4 transition-transform ${collapseKehadiran ? "" : "-rotate-90"}`} />
                  </button>
                  <button
                    type="button"
                    onClick={() => setActiveTab("riwayat")}
                    className="text-xs font-bold text-[#0066FF] hover:underline"
                  >
                    Lihat Histori Absen Lengkap &rarr;
                  </button>
                </div>
                {collapseKehadiran && (
                  <div className="mt-4 grid gap-3 sm:grid-cols-4">
                    <div className="rounded-xl bg-slate-50 p-3 dark:bg-white/5">
                      <p className="text-[11px] text-slate-400">Hari Kerja</p>
                      <p className="mt-1 text-lg font-extrabold text-slate-900 dark:text-white">25 Hari</p>
                      <p className="text-[10px] text-slate-400">Efektif Bulan Ini</p>
                    </div>
                    <div className="rounded-xl bg-slate-50 p-3 dark:bg-white/5">
                      <p className="text-[11px] text-slate-400">Kehadiran</p>
                      <p className="mt-1 text-lg font-extrabold text-emerald-600">{me.hadirCount} Hari</p>
                      <p className="text-[10px] text-slate-400">Total Hadir</p>
                    </div>
                    <div className="rounded-xl bg-slate-50 p-3 dark:bg-white/5">
                      <p className="text-[11px] text-slate-400">Cuti / Izin</p>
                      <p className="mt-1 text-lg font-extrabold text-[#0066FF]">{me.cutiTerpakai} Hari</p>
                      <p className="text-[10px] text-slate-400">Izin Disetujui</p>
                    </div>
                    <div className="rounded-xl bg-slate-50 p-3 dark:bg-white/5">
                      <p className="text-[11px] text-slate-400">Terlambat</p>
                      <p className="mt-1 text-lg font-extrabold text-amber-600">{me.telatMenit} Mnt</p>
                      <p className="text-[10px] text-slate-400">Akumulasi Menit</p>
                    </div>
                  </div>
                )}
              </div>

              {/* Akses Cepat 8 Menu with Subtitles */}
              <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
                <p className="mb-3 text-xs font-bold uppercase tracking-wider text-slate-400">
                  Akses Cepat Menu Karyawan
                </p>
                <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-4">
                  {[
                    { id: "profile" as const, label: "Profil Saya", sub: "Data & Kepegawaian", icon: User },
                    { id: "absensi" as const, label: "Absen Masuk", sub: "Kamera Presensi", icon: ScanFace },
                    { id: "gaji" as const, label: "Slip Gaji", sub: "Slip & Rincian", icon: FileText },
                    { id: "cuti" as const, label: "Ajukan Cuti", sub: "Izin & Sakit", icon: CalendarPlus },
                    { id: "kalender" as const, label: "Kalender", sub: "Libur & Agenda", icon: Calendar },
                    { id: "kinerja" as const, label: "Kinerja Saya", sub: "Performa & Skor", icon: Award },
                    { id: "help" as const, label: "Bantuan", sub: "Panduan & CS", icon: HelpCircle },
                  ].map((q) => {
                    const Icon = q.icon;
                    return (
                      <button
                        key={q.id}
                        type="button"
                        onClick={() => setActiveTab(q.id)}
                        className="flex flex-col items-center justify-center rounded-xl border border-slate-200/80 bg-slate-50/70 p-3.5 text-center transition hover:border-[#0066FF]/40 hover:bg-blue-50/50 dark:border-white/10 dark:bg-white/5"
                      >
                        <Icon className="h-5 w-5 text-[#0066FF]" />
                        <span className="mt-1.5 text-xs font-bold text-slate-700 dark:text-slate-200">{q.label}</span>
                        <span className="text-[10px] text-slate-400">{q.sub}</span>
                      </button>
                    );
                  })}
                  <button
                    type="button"
                    onClick={() => setPresensiMsg("Aplikasi PWA siap dipasang via menu Bagikan -> Tambah ke Layar Utama.")}
                    className="flex flex-col items-center justify-center rounded-xl border border-emerald-200 bg-emerald-50/60 p-3.5 text-center transition hover:bg-emerald-50"
                  >
                    <Smartphone className="h-5 w-5 text-emerald-600" />
                    <span className="mt-1.5 text-xs font-bold text-emerald-800">Install HP</span>
                    <span className="text-[10px] text-emerald-600">Aplikasi PWA</span>
                  </button>
                </div>
              </div>

              {/* Pengumuman Terbaru + Lihat Semua > */}
              <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
                <div className="mb-3 flex items-center justify-between">
                  <div className="flex items-center gap-2">
                    <span className="h-2 w-2 animate-ping rounded-full bg-rose-500" />
                    <h3 className="text-sm font-bold text-slate-900 dark:text-white">
                      Pengumuman Terbaru (Klik untuk Baca)
                    </h3>
                  </div>
                  <button
                    type="button"
                    onClick={() => setActiveTab("semua-pengumuman")}
                    className="text-xs font-bold text-[#0066FF] hover:underline"
                  >
                    Lihat Semua &gt;
                  </button>
                </div>
                <div className="space-y-2.5">
                  {INITIAL_PENGUMUMAN.map((p) => (
                    <button
                      key={p.id}
                      type="button"
                      onClick={() => setActiveAnn(p)}
                      className="flex w-full items-center justify-between gap-3 rounded-xl border border-slate-200/70 bg-slate-50/70 p-3.5 text-left transition hover:border-[#0066FF]/40 hover:bg-blue-50/40 dark:border-white/10 dark:bg-white/5"
                    >
                      <div>
                        <span className="text-[10px] font-extrabold uppercase text-[#0066FF]">{p.kategori}</span>
                        <p className="text-xs font-bold text-slate-900 dark:text-white">{p.judul}</p>
                      </div>
                      <span className="shrink-0 text-[11px] text-slate-400">{p.tanggal}</span>
                    </button>
                  ))}
                </div>
              </div>
            </div>
          )}

          {/* SEMUA PENGUMUMAN (pengumuman.php) */}
          {activeTab === "semua-pengumuman" && (
            <div className="space-y-4 rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
              <div className="flex items-center justify-between">
                <h3 className="text-sm font-bold">Semua Pengumuman Kantor ({INITIAL_PENGUMUMAN.length})</h3>
                <button type="button" onClick={() => setActiveTab("home")} className="text-xs font-bold text-[#0066FF]">
                  &larr; Kembali ke Home
                </button>
              </div>
              <div className="space-y-3">
                {INITIAL_PENGUMUMAN.slice((annPage - 1) * 5, annPage * 5).map((p) => (
                  <div
                    key={p.id}
                    onClick={() => setActiveAnn(p)}
                    className="cursor-pointer rounded-xl border border-slate-200 p-4 hover:border-[#0066FF]"
                  >
                    <div className="flex items-center justify-between text-[11px]">
                      <span className="font-bold text-[#0066FF]">{p.kategori}</span>
                      <span className="text-slate-400">{p.tanggal}</span>
                    </div>
                    <h4 className="mt-1 text-sm font-bold">{p.judul}</h4>
                    <p className="mt-1 line-clamp-2 text-xs text-slate-500">{p.isi}</p>
                  </div>
                ))}
              </div>
              <div className="flex justify-end gap-2 text-xs">
                <button type="button" disabled={annPage <= 1} onClick={() => setAnnPage(1)} className="rounded-lg border px-2.5 py-1 disabled:opacity-40">Sebelumnya</button>
                <button type="button" onClick={() => setAnnPage(1)} className="rounded-lg bg-[#0066FF] px-2.5 py-1 font-bold text-white">1</button>
              </div>
            </div>
          )}

          {/* 2. PRESENSI ONLINE (absensi.php LENGKAP) */}
          {activeTab === "absensi" && (
            <div className="grid gap-5 lg:grid-cols-3">
              <div className="space-y-4 rounded-2xl border border-slate-200/80 bg-white p-6 shadow-sm dark:border-white/10 dark:bg-[#131822] lg:col-span-2">
                <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-100 pb-4 dark:border-white/10">
                  <div>
                    <p className="text-xs font-semibold text-slate-500">Waktu Server WIB (Live) · Rabu, 16 Desember 2026</p>
                    <p className="font-mono text-2xl font-extrabold text-slate-900 dark:text-white">{clockText} WIB</p>
                  </div>
                  <div className="flex items-center gap-2">
                    <button
                      type="button"
                      onClick={() => setDalamRadius((p) => !p)}
                      className={`rounded-full px-3 py-1 text-xs font-bold ${dalamRadius ? "bg-emerald-50 text-emerald-700" : "bg-amber-100 text-amber-800"}`}
                    >
                      <MapPin className="mr-1 inline h-3.5 w-3.5" />
                      {dalamRadius ? "Dalam Radius 11m / 150m" : "Luar Kantor (Simulasi 420m)"}
                    </button>
                  </div>
                </div>

                {!dalamRadius && (
                  <div className="rounded-xl border border-amber-300 bg-amber-50 p-3 text-xs font-semibold text-amber-800">
                    Peringatan Lokasi: Anda berada di luar radius kantor (420m). Absensi tetap dapat dikirim dengan catatan verifikasi manual HRD.
                  </div>
                )}

                <div className="rounded-xl border border-slate-200 bg-slate-50/70 p-4 text-xs dark:border-white/10 dark:bg-white/5">
                  <p>Shift Aktif: <strong>{me.shifting} — Shift Normal (09:00 - 18:00 WIB)</strong></p>
                  <p className="mt-1 text-slate-500">Face Recognition: <strong className="text-emerald-600">Mode {me.faceMode.toUpperCase()} · Terverifikasi</strong></p>
                </div>

                <div className="grid gap-3 sm:grid-cols-2">
                  <button
                    type="button"
                    onClick={() => {
                      setCameraCaptured(makeSelfieSampleSvg(me.nama, "Masuk", "#10B981"));
                      setCameraModalMode("masuk");
                    }}
                    className={`rounded-2xl py-4 text-xs font-bold text-white shadow-sm ${absenMasukDone ? "bg-emerald-600" : "bg-[#0066FF] hover:bg-blue-700"}`}
                  >
                    {absenMasukDone ? `✓ Masuk Tercatat (${absenMasukJam})` : "Kamera Selfie Absen Masuk"}
                  </button>
                  <button
                    type="button"
                    onClick={() => checkoutLockRef.current?.showModal()}
                    className={`rounded-2xl py-4 text-xs font-bold shadow-sm ${
                      absenPulangDone ? "bg-emerald-600 text-white" : "border border-slate-200 bg-slate-100 text-slate-700"
                    }`}
                  >
                    {absenPulangDone ? `✓ Pulang Tercatat (${absenPulangJam})` : "Absen Pulang (Cek Jam Kunci)"}
                  </button>
                </div>

                <button
                  type="button"
                  onClick={() => setActiveTab("riwayat")}
                  className="w-full rounded-xl bg-amber-500 py-3 text-xs font-extrabold uppercase tracking-wider text-white shadow hover:bg-amber-600"
                >
                  CEK ABSEN KAMU DISINI &rarr;
                </button>
              </div>

              <div className="space-y-4">
                <div className="rounded-2xl border border-slate-200/80 bg-white p-5 text-xs shadow-sm dark:border-white/10 dark:bg-[#131822]">
                  <h3 className="mb-3 text-sm font-bold">Status Absen Hari Ini</h3>
                  <div className="space-y-2.5">
                    <div className="rounded-xl bg-emerald-50 p-3">
                      <p className="font-bold text-emerald-700">Absen Masuk</p>
                      <p className="mt-0.5 font-mono font-extrabold text-slate-900">{absenMasukDone ? `${absenMasukJam} WIB` : "Belum Absen"}</p>
                      <p className="text-[11px] text-slate-500">Kantor Pusat · Dalam Radius 11m</p>
                    </div>
                    <div className="rounded-xl bg-slate-50 p-3">
                      <p className="font-bold text-slate-700">Absen Pulang</p>
                      <p className="mt-0.5 font-mono font-extrabold text-slate-900">{absenPulangDone ? `${absenPulangJam} WIB` : "Belum Absen"}</p>
                      <p className="text-[11px] text-slate-500">Buka mulai 15:00 WIB (Sabtu 13:00)</p>
                    </div>
                  </div>
                </div>

                <div className="rounded-2xl border border-slate-200/80 bg-white p-5 text-xs shadow-sm dark:border-white/10 dark:bg-[#131822]">
                  <h3 className="mb-2 text-sm font-bold">Ketentuan Presensi</h3>
                  <ul className="list-disc space-y-1 pl-4 text-slate-600">
                    <li>Pastikan GPS aktif &amp; berada dalam radius 150 meter kantor.</li>
                    <li>Foto selfie wajib jelas menghadap depan tanpa masker/topi.</li>
                    <li>Absen pulang terkunci sebelum pukul 15:00 WIB.</li>
                  </ul>
                </div>
              </div>
            </div>
          )}

          {/* 3. RIWAYAT & REKAP DENDA (riwayat-absen.php + absen.php LENGKAP) */}
          {activeTab === "riwayat" && (
            <div className="space-y-4">
              <div className="flex flex-wrap items-center justify-between gap-2 rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
                <div className="flex gap-1.5">
                  <button
                    type="button"
                    onClick={() => setRiwayatSubTab("denda")}
                    className={`rounded-xl px-3.5 py-2 text-xs font-bold ${riwayatSubTab === "denda" ? "bg-[#0066FF] text-white" : "bg-slate-100 text-slate-600"}`}
                  >
                    Rekap &amp; Denda Bulanan (absen.php)
                  </button>
                  <button
                    type="button"
                    onClick={() => setRiwayatSubTab("foto")}
                    className={`rounded-xl px-3.5 py-2 text-xs font-bold ${riwayatSubTab === "foto" ? "bg-[#0066FF] text-white" : "bg-slate-100 text-slate-600"}`}
                  >
                    Riwayat Foto Presensi (riwayat-absen.php)
                  </button>
                </div>

                <div className="flex flex-wrap items-center gap-2 text-xs">
                  <select value={riwBulanIdx} onChange={(e) => setRiwBulanIdx(Number(e.target.value))} className="rounded-xl border border-slate-200 px-2.5 py-1.5">
                    {MONTH_NAMES.map((m, i) => <option key={m} value={i}>{m}</option>)}
                  </select>
                  <select value={riwTahun} onChange={(e) => setRiwTahun(Number(e.target.value))} className="rounded-xl border border-slate-200 px-2.5 py-1.5">
                    {[2027, 2026].map((y) => <option key={y} value={y}>{y}</option>)}
                  </select>
                  <button type="button" onClick={() => window.print()} className="inline-flex items-center gap-1 rounded-xl bg-slate-800 px-3 py-1.5 font-bold text-white">
                    <Printer className="h-3.5 w-3.5" /> Cetak
                  </button>
                </div>
              </div>

              {riwayatSubTab === "denda" ? (
                <div className="space-y-4">
                  <div className="flex items-center justify-between rounded-xl bg-white p-3 text-xs shadow-sm dark:bg-[#131822]">
                    <span className="font-bold">Mode Aturan Rekap:</span>
                    <div className="flex gap-1.5">
                      <button type="button" onClick={() => setRuleMode("2027")} className={`rounded-lg px-3 py-1 font-bold ${ruleMode === "2027" ? "bg-[#0066FF] text-white" : "bg-slate-100 text-slate-600"}`}>Mulai 1 Jan 2027</button>
                      <button type="button" onClick={() => setRuleMode("legacy")} className={`rounded-lg px-3 py-1 font-bold ${ruleMode === "legacy" ? "bg-amber-500 text-white" : "bg-slate-100 text-slate-600"}`}>Aturan &le; Des 2026</button>
                    </div>
                  </div>

                  {/* 3 Clickable Summary Cards */}
                  <div className="grid gap-3 sm:grid-cols-3">
                    <button type="button" onClick={() => dendaDetailRef.current?.showModal()} className="rounded-2xl border border-slate-200 bg-white p-4 text-left hover:border-[#0066FF]">
                      <p className="text-xs text-slate-400">Total Terlambat</p>
                      <p className="mt-1 text-xl font-extrabold text-rose-600">{me.telatMenit} Menit</p>
                      <p className="text-[11px] text-slate-500">
                        {ruleMode === "2027" ? `Potong 0 Hari • Sisa ${me.telatMenit}/480m` : `Denda: ${formatIDR(calcTieredLegacyLateFine(me.telatMenit))}`}
                      </p>
                    </button>
                    <button type="button" onClick={() => dendaDetailRef.current?.showModal()} className="rounded-2xl border border-slate-200 bg-white p-4 text-left hover:border-[#0066FF]">
                      <p className="text-xs text-slate-400">Total Tidak Absen</p>
                      <p className="mt-1 text-xl font-extrabold text-amber-600">{me.tidakAbsenCount} Kali</p>
                      <p className="text-[11px] text-slate-500">Lupa pulang tidak memotong cuti</p>
                    </button>
                    <button type="button" onClick={() => dendaDetailRef.current?.showModal()} className="rounded-2xl border border-blue-200 bg-blue-50/70 p-4 text-left">
                      <p className="text-xs text-[#0066FF]">Klik Lihat Rincian Skema</p>
                      <p className="mt-1 text-xl font-extrabold text-[#0066FF]">Rp 0 · Bebas Denda</p>
                      <p className="text-[11px] text-[#0066FF]">Klik untuk Rincian Tanggal &amp; Simulasi</p>
                    </button>
                  </div>

                  {/* Day-by-Day Table */}
                  <div className="overflow-hidden rounded-2xl border border-slate-200/80 bg-white shadow-sm dark:border-white/10 dark:bg-[#131822]">
                    <table className="w-full text-left text-xs">
                      <thead className="bg-[#0066FF] text-white">
                        <tr>
                          <th className="px-3 py-2.5">No</th>
                          <th className="px-3 py-2.5">Tanggal</th>
                          <th className="px-3 py-2.5">Shift</th>
                          <th className="px-3 py-2.5">Masuk</th>
                          <th className="px-3 py-2.5">Pulang</th>
                          <th className="px-3 py-2.5">Terlambat</th>
                          <th className="px-3 py-2.5">Jam Kerja</th>
                          <th className="px-3 py-2.5">Keterangan</th>
                        </tr>
                      </thead>
                      <tbody className="divide-y divide-slate-100">
                        <tr><td className="px-3 py-2">1</td><td className="px-3 py-2">Sen, 14/12/26</td><td className="px-3 py-2">N</td><td className="px-3 py-2">08:54</td><td className="px-3 py-2">18:01</td><td className="px-3 py-2">0m</td><td className="px-3 py-2">9j 07m</td><td className="px-3 py-2 text-emerald-600 font-bold">Tepat Waktu</td></tr>
                        <tr><td className="px-3 py-2">2</td><td className="px-3 py-2">Sel, 15/12/26</td><td className="px-3 py-2">N</td><td className="px-3 py-2">08:58</td><td className="px-3 py-2">18:02</td><td className="px-3 py-2">0m</td><td className="px-3 py-2">9j 04m</td><td className="px-3 py-2 text-emerald-600 font-bold">Tepat Waktu</td></tr>
                        <tr><td className="px-3 py-2">3</td><td className="px-3 py-2">Rab, 16/12/26</td><td className="px-3 py-2">N</td><td className="px-3 py-2">08:55</td><td className="px-3 py-2">18:04</td><td className="px-3 py-2">0m</td><td className="px-3 py-2">9j 09m</td><td className="px-3 py-2 text-emerald-600 font-bold">Tepat Waktu</td></tr>
                      </tbody>
                    </table>
                  </div>
                </div>
              ) : (
                /* Riwayat Foto Presensi (riwayat-absen.php) */
                <div className="space-y-4">
                  <div className="grid gap-3 sm:grid-cols-4 text-xs">
                    <div className="rounded-2xl bg-white p-4 shadow-sm"><p className="text-slate-400">Total Hadir</p><p className="text-xl font-extrabold">{me.hadirCount} Hari</p></div>
                    <div className="rounded-2xl bg-white p-4 shadow-sm"><p className="text-slate-400">Terlambat</p><p className="text-xl font-extrabold text-amber-600">0 Kali</p></div>
                    <div className="rounded-2xl bg-white p-4 shadow-sm"><p className="text-slate-400">Total Jam Kerja</p><p className="text-xl font-extrabold text-[#0066FF]">{me.jamKerja}j 00m</p></div>
                    <div className="rounded-2xl bg-white p-4 shadow-sm"><p className="text-slate-400">Periode Laporan</p><p className="text-base font-extrabold">{MONTH_NAMES[riwBulanIdx]} {riwTahun}</p></div>
                  </div>
                  <div className="rounded-2xl bg-white p-4 shadow-sm">
                    <table className="w-full text-left text-xs">
                      <thead className="border-b text-slate-500">
                        <tr>
                          <th className="px-3 py-2">Tanggal</th>
                          <th className="px-3 py-2">Masuk (Check-In)</th>
                          <th className="px-3 py-2">Pulang (Check-Out)</th>
                          <th className="px-3 py-2">Durasi</th>
                        </tr>
                      </thead>
                      <tbody className="divide-y divide-slate-100">
                        {INITIAL_ABSENSI.filter((a) => a.nip === me.nip).map((a) => (
                          <tr key={a.id}>
                            <td className="px-3 py-3 font-bold">{a.tanggal}</td>
                            <td className="px-3 py-3">
                              <div className="flex items-center gap-2">
                                <button type="button" onClick={() => setLightbox({ src: a.fotoMasuk || makeSelfieSampleSvg(me.nama, "Masuk"), title: `Selfie Masuk ${a.tanggal}` })}>
                                  {/* eslint-disable-next-line @next/next/no-img-element */}
                                  <img src={a.fotoMasuk || makeSelfieSampleSvg(me.nama, "Masuk")} alt="in" className="h-10 w-10 rounded-lg object-cover" />
                                </button>
                                <div>
                                  <p className="font-mono font-bold">{a.masuk}</p>
                                  <p className="text-[10px] text-emerald-600">{a.verifStatus}</p>
                                </div>
                              </div>
                            </td>
                            <td className="px-3 py-3">
                              <div className="flex items-center gap-2">
                                <button type="button" onClick={() => setLightbox({ src: a.fotoPulang || makeSelfieSampleSvg(me.nama, "Pulang"), title: `Selfie Pulang ${a.tanggal}` })}>
                                  {/* eslint-disable-next-line @next/next/no-img-element */}
                                  <img src={a.fotoPulang || makeSelfieSampleSvg(me.nama, "Pulang")} alt="out" className="h-10 w-10 rounded-lg object-cover" />
                                </button>
                                <div>
                                  <p className="font-mono font-bold">{a.pulang}</p>
                                  <p className="text-[10px] text-emerald-600">{a.verifPulangStatus}</p>
                                </div>
                              </div>
                            </td>
                            <td className="px-3 py-3 font-bold">{a.durasi}</td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                </div>
              )}
            </div>
          )}

          {/* 4. KALENDER */}
          {activeTab === "kalender" && (
            <KaryawanKalenderView
              wishes={wishes}
              karyawan={INITIAL_KARYAWAN}
              onAddWish={(pesan) =>
                setWishes((p) => [
                  { id: Date.now(), pengirim: me.nama, jabatan: me.jabatan, pesan, waktu: "Baru saja" },
                  ...p,
                ])
              }
            />
          )}

          {/* 5. PENGAJUAN CUTI (cuti.php & pengajuan-cuti.php LENGKAP) */}
          {activeTab === "cuti" && (
            <div className="space-y-5">
              <div className="flex flex-wrap items-center justify-between gap-2 rounded-xl bg-blue-50 px-4 py-3 text-xs text-blue-900">
                <span>
                  <strong>Batas Gabungan Bulanan (+2):</strong> Maks <strong>6 hr/bln</strong> • Terpakai: <strong>{me.cutiTerpakai} hr</strong> • Sisa hak bln ini: <strong>{Math.max(0, 6 - me.cutiTerpakai)} hr</strong>
                </span>
                <select value={cutiTahunFilter} onChange={(e) => setCutiTahunFilter(Number(e.target.value))} className="rounded-lg border border-blue-200 bg-white px-2.5 py-1 font-bold">
                  <option value={2027}>Tahun 2027</option>
                  <option value={2026}>Tahun 2026</option>
                </select>
              </div>

              <div className="grid grid-cols-2 gap-3 sm:grid-cols-3 lg:grid-cols-6">
                {[
                  { label: "Total Jatah Cuti", val: `${me.jatahCuti} Hr`, color: "text-slate-900" },
                  { label: "Cuti Hak", val: `${me.cutiTerpakai} Hr`, color: "text-[#0066FF]" },
                  { label: "Cuti Khusus", val: "0 Hr", color: "text-emerald-600" },
                  { label: "Cuti Lainnya", val: "0 Hr", color: "text-amber-600" },
                  { label: "Terpakai Total", val: `${me.cutiTerpakai} Hr`, color: "text-rose-600" },
                  { label: "Sisa Cuti", val: `${Math.max(0, me.jatahCuti - me.cutiTerpakai)} Hr`, color: "text-emerald-600" },
                ].map((s) => (
                  <div key={s.label} className="rounded-2xl border border-slate-200/80 bg-white p-3.5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
                    <p className="text-[11px] font-medium text-slate-400">{s.label}</p>
                    <p className={`mt-1 text-xl font-extrabold ${s.color}`}>{s.val}</p>
                  </div>
                ))}
              </div>

              <div className="grid gap-5 lg:grid-cols-3">
                <form onSubmit={handleSubmitCuti} className="space-y-3 rounded-2xl border border-slate-200/80 bg-white p-5 text-xs shadow-sm dark:border-white/10 dark:bg-[#131822]">
                  <div className="flex items-center justify-between">
                    <h3 className="text-sm font-bold">Form Pengajuan Cuti</h3>
                    <button type="button" onClick={() => skCutiRef.current?.showModal()} className="inline-flex items-center gap-1 font-bold text-[#0066FF] hover:underline">
                      <Info className="h-3.5 w-3.5" /> S&amp;K
                    </button>
                  </div>
                  {cutiMsg && <div className="rounded-xl bg-emerald-50 p-2.5 font-semibold text-emerald-700">{cutiMsg}</div>}
                  <label className="block font-semibold">
                    Jenis Cuti
                    <select value={cutiJenis} onChange={(e) => setCutiJenis(e.target.value as typeof cutiJenis)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2">
                      <option value="Cuti Khusus">Cuti Khusus</option>
                      <option value="Cuti Lainnya">Cuti Lainnya (Potong Jatah/Gaji)</option>
                      <option value="Cuti Hak">Cuti Hak</option>
                    </select>
                  </label>
                  <label className="block font-semibold">
                    Tanggal Mulai
                    <input type="date" value={cutiMulai} onChange={(e) => setCutiMulai(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
                  </label>
                  <label className="block font-semibold">
                    Tanggal Selesai
                    <input type="date" value={cutiSelesai} onChange={(e) => setCutiSelesai(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
                  </label>
                  <label className="block font-semibold">
                    Alasan / Keterangan *
                    <textarea rows={2} required value={cutiAlasan} onChange={(e) => setCutiAlasan(e.target.value)} placeholder="Contoh: Acara keluarga..." className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
                  </label>
                  <label className="block font-semibold">
                    Lampiran Bukti (Opsional · JPG/PNG/PDF/DOCX maks 5MB)
                    <input type="file" accept=".jpg,.jpeg,.png,.pdf,.doc,.docx" onChange={(e) => setCutiBukti(e.target.files?.[0]?.name || "")} className="mt-1 block w-full text-[11px]" />
                  </label>
                  <button type="submit" className="w-full rounded-xl bg-[#0066FF] py-2.5 font-bold text-white">
                    Kirim Pengajuan ({countWorkdays(cutiMulai, cutiSelesai)} Hari Kerja)
                  </button>
                </form>

                <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822] lg:col-span-2">
                  <h3 className="mb-3 text-sm font-bold">Riwayat Pengajuan Cuti Saya</h3>
                  <div className="space-y-2.5">
                    {cutiList
                      .filter((c) => c.nip === me.nip)
                      .map((c) => (
                        <div key={c.id} className="flex flex-wrap items-center justify-between gap-2 rounded-xl border border-slate-100 bg-slate-50/70 p-3.5 text-xs dark:border-white/5 dark:bg-white/5">
                          <div>
                            <p className="font-bold text-slate-900 dark:text-white">
                              {c.jenis} ({c.tglMulai} s/d {c.tglSelesai} · {c.durasiHari} hr)
                            </p>
                            <p className="text-slate-500">{c.alasan}</p>
                            {c.bukti && <span className="mt-1 inline-block text-[10px] font-bold text-[#0066FF]">Lampiran: {c.bukti}</span>}
                          </div>
                          <span className={`rounded-full px-2.5 py-0.5 text-[10px] font-bold ${c.status === "Disetujui" ? "bg-emerald-50 text-emerald-700" : c.status === "Ditolak" ? "bg-rose-50 text-rose-700" : "bg-amber-50 text-amber-700"}`}>
                            {c.status}
                          </span>
                        </div>
                      ))}
                  </div>
                </div>
              </div>
            </div>
          )}

          {/* 6. STATISTIK KINERJA */}
          {activeTab === "kinerja" && <KaryawanKinerjaView karyawan={INITIAL_KARYAWAN} />}

          {/* 7. SLIP GAJI (riwayat-gaji.php LENGKAP) */}
          {activeTab === "gaji" && (
            <div className="mx-auto max-w-2xl rounded-2xl border border-slate-200/80 bg-white p-6 shadow-sm dark:border-white/10 dark:bg-[#131822]">
              <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-200 pb-4">
                <div>
                  <h3 className="text-base font-extrabold">SLIP GAJI — Gravitti Technology</h3>
                  <p className="text-[11px] text-slate-400">Jl. Ruko Toho Pantai Indah Blok L No. 8, Kapuk, Jakarta Utara 14470</p>
                </div>
                <div className="flex items-center gap-2 text-xs">
                  <select value={gajiBulanIdx} onChange={(e) => setGajiBulanIdx(Number(e.target.value))} className="rounded-lg border px-2 py-1">
                    {MONTH_NAMES.map((m, i) => <option key={m} value={i}>{m}</option>)}
                  </select>
                  <select value={gajiTahun} onChange={(e) => setGajiTahun(Number(e.target.value))} className="rounded-lg border px-2 py-1">
                    {[2026, 2025].map((y) => <option key={y} value={y}>{y}</option>)}
                  </select>
                  <button type="button" onClick={() => window.print()} className="inline-flex items-center gap-1 rounded-xl bg-slate-800 px-3 py-1.5 font-bold text-white">
                    <Printer className="h-3.5 w-3.5" /> Cetak
                  </button>
                </div>
              </div>

              <div className="mt-4 grid grid-cols-2 gap-2 rounded-xl bg-slate-50 p-3 text-xs">
                <p>Nama: <strong>{me.nama}</strong></p>
                <p>Jabatan: <strong>{me.jabatan}</strong></p>
                <p>NIK / NIP: <strong>{me.nik} / {me.nip}</strong></p>
                <p>Tgl Pembayaran: <strong>{getLastSaturdayLabel(gajiBulanIdx + 1, gajiTahun)}</strong></p>
              </div>

              <div className="mt-4 grid gap-4 text-xs sm:grid-cols-2">
                <div className="rounded-xl border border-emerald-200 p-4 space-y-1.5">
                  <p className="font-extrabold text-emerald-700">PENDAPATAN (A)</p>
                  <div className="flex justify-between"><span>Gaji Pokok</span><strong>{formatIDR(me.gajiPokok)}</strong></div>
                  <div className="flex justify-between"><span>Tunjangan Jabatan</span><strong>{formatIDR(me.tunjanganJabatan)}</strong></div>
                  <div className="flex justify-between"><span>Tunjangan Masa Kerja</span><strong>{formatIDR(me.tunjanganMasaKerja)}</strong></div>
                  <div className="flex justify-between"><span>Bonus</span><strong>{formatIDR(myBonus)}</strong></div>
                  <div className="flex justify-between"><span>Pendapatan Lain (Ganti)</span><strong>{formatIDR(myGanti)}</strong></div>
                  <div className="flex justify-between border-t pt-2 font-extrabold text-emerald-700"><span>Subtotal Pendapatan</span><span>{formatIDR(totalPendapatan)}</span></div>
                </div>
                <div className="rounded-xl border border-rose-200 p-4 space-y-1.5">
                  <p className="font-extrabold text-rose-700">POTONGAN (B)</p>
                  <div className="flex justify-between"><span>Denda</span><strong>{formatIDR(myDenda)}</strong></div>
                  <div className="flex justify-between"><span>Denda Cuti (0 hr lebih)</span><strong>Rp 0</strong></div>
                  <div className="flex justify-between"><span>Bayar Cashbon</span><strong>{formatIDR(myBayarCashbon)}</strong></div>
                  <div className="flex justify-between"><span>Gaji Mingguan Dibayar</span><strong>{formatIDR(me.gajiMingguan)}</strong></div>
                  <div className="flex justify-between border-t pt-2 font-extrabold text-rose-700"><span>Subtotal Potongan</span><span>{formatIDR(totalPotongan)}</span></div>
                </div>
              </div>

              <div className="mt-4 flex items-center justify-between rounded-xl bg-emerald-600 px-4 py-3 text-white">
                <span className="text-xs font-bold uppercase">GAJI DITERIMA (A - B)</span>
                <span className="text-lg font-extrabold">{formatIDR(gajiBersih)}</span>
              </div>
              <p className="mt-3 text-center text-[10px] text-slate-400">
                Ini adalah slip gaji yang sah dan diterbitkan secara digital oleh Gravitti Technology • Dicetak oleh {me.nama}.
              </p>
            </div>
          )}

          {/* 8. CASHBON */}
          {activeTab === "cashbon" && (
            <KaryawanCashbonView
              myCashbons={cashbons.filter((c) => c.nip === me.nip)}
              onSubmitCashbon={(jumlah, cicilan, alasan) =>
                setCashbons((p) => [
                  {
                    id: Date.now(),
                    nip: me.nip,
                    nama: me.nama,
                    jabatan: me.jabatan,
                    tanggalAmbil: "2026-12-16",
                    tglMulaiBayar: "2026-12-26",
                    jumlah,
                    cicilanBulan: cicilan,
                    sudahDibayar: 0,
                    alasan,
                    status: "Pending",
                  },
                  ...p,
                ])
              }
            />
          )}

          {/* 9. CURHATAN TIM */}
          {activeTab === "curhatan" && (
            <KaryawanCurhatanView
              posts={curhatan}
              onAddPost={(isi, mediaUrl, mediaKind) =>
                setCurhatan((p) => [
                  { id: Date.now(), author: me.nama, jabatan: me.jabatan, waktu: "Baru saja", isi, likes: 0, likedByMe: false, mediaUrl, mediaKind, comments: [] },
                  ...p,
                ])
              }
              onToggleLike={(id) =>
                setCurhatan((p) =>
                  p.map((x) =>
                    x.id === id ? { ...x, likedByMe: !x.likedByMe, likes: x.likedByMe ? x.likes - 1 : x.likes + 1 } : x
                  )
                )
              }
              onAddComment={(id, text) =>
                setCurhatan((p) =>
                  p.map((x) =>
                    x.id === id
                      ? { ...x, comments: [...(x.comments || []), { id: Date.now(), author: me.nama, waktu: "Baru saja", isi: text }] }
                      : x
                  )
                )
              }
            />
          )}

          {/* 10. PUSAT BANTUAN */}
          {activeTab === "help" && <KaryawanHelpView />}

          {/* 11. PROFIL SAYA & EDIT PROFIL 14 FIELD (profile.php & edit-profile.php) */}
          {activeTab === "profile" && (
            profileEditMode ? (
              <form
                onSubmit={(e) => {
                  e.preventDefault();
                  setMe(profileDraft);
                  setProfileEditMode(false);
                  setPresensiMsg("Profil Anda berhasil diperbarui.");
                }}
                className="mx-auto max-w-3xl space-y-4 rounded-2xl border border-slate-200/80 bg-white p-6 text-xs shadow-sm dark:border-white/10 dark:bg-[#131822]"
              >
                <div className="flex items-center justify-between border-b pb-3">
                  <h3 className="text-base font-bold">Edit Profil Karyawan (edit-profile.php)</h3>
                  <button type="button" onClick={() => setProfileEditMode(false)} className="font-bold text-slate-500">Batal</button>
                </div>
                <div className="grid gap-3 sm:grid-cols-2">
                  <label className="font-semibold">Nama Lengkap *<input required value={profileDraft.nama} onChange={(e) => setProfileDraft((p) => ({ ...p, nama: e.target.value }))} className="mt-1 w-full rounded-xl border px-3 py-2" /></label>
                  <label className="font-semibold">NIK (Read-Only)<input disabled value={profileDraft.nik} className="mt-1 w-full rounded-xl border bg-slate-100 px-3 py-2 font-mono text-slate-500" /></label>
                  <label className="font-semibold">Tempat Lahir<input value={profileDraft.tempatLahir} onChange={(e) => setProfileDraft((p) => ({ ...p, tempatLahir: e.target.value }))} className="mt-1 w-full rounded-xl border px-3 py-2" /></label>
                  <label className="font-semibold">Tanggal Lahir<input type="date" value={profileDraft.tglLahir} onChange={(e) => setProfileDraft((p) => ({ ...p, tglLahir: e.target.value }))} className="mt-1 w-full rounded-xl border px-3 py-2" /></label>
                  <label className="font-semibold">Nomor KTP (16 Digit)<input value={profileDraft.noKtp} onChange={(e) => setProfileDraft((p) => ({ ...p, noKtp: e.target.value }))} className="mt-1 w-full rounded-xl border px-3 py-2 font-mono" /></label>
                  <label className="font-semibold">Upload Scan KTP Baru
                    <input
                      type="file"
                      accept="image/*"
                      onChange={(e) => {
                        const f = e.target.files?.[0];
                        if (!f) return;
                        const r = new FileReader();
                        r.onload = () => typeof r.result === "string" && setProfileDraft((p) => ({ ...p, gambarKtp: r.result as string }));
                        r.readAsDataURL(f);
                      }}
                      className="mt-1 block w-full text-[11px]"
                    />
                  </label>
                  <label className="font-semibold">Email *<input type="email" required value={profileDraft.email} onChange={(e) => setProfileDraft((p) => ({ ...p, email: e.target.value }))} className="mt-1 w-full rounded-xl border px-3 py-2" /></label>
                  <label className="font-semibold">Nomor Handphone *<input required value={profileDraft.noHp} onChange={(e) => setProfileDraft((p) => ({ ...p, noHp: e.target.value }))} className="mt-1 w-full rounded-xl border px-3 py-2" /></label>
                  <label className="font-semibold">Nomor Telepon (Opsional)<input value={profileDraft.noTelepon} onChange={(e) => setProfileDraft((p) => ({ ...p, noTelepon: e.target.value }))} className="mt-1 w-full rounded-xl border px-3 py-2" /></label>
                  <label className="font-semibold sm:col-span-2">Alamat Lengkap *<textarea rows={2} required value={profileDraft.alamat} onChange={(e) => setProfileDraft((p) => ({ ...p, alamat: e.target.value }))} className="mt-1 w-full rounded-xl border px-3 py-2" /></label>
                  <label className="font-semibold">Nama Bank
                    <select value={profileDraft.namaBank} onChange={(e) => setProfileDraft((p) => ({ ...p, namaBank: e.target.value }))} className="mt-1 w-full rounded-xl border px-3 py-2">
                      {BANK_OPTIONS.map((b) => <option key={b} value={b}>{b}</option>)}
                    </select>
                  </label>
                  <label className="font-semibold">Nomor Rekening<input value={profileDraft.noRekening} onChange={(e) => setProfileDraft((p) => ({ ...p, noRekening: e.target.value }))} className="mt-1 w-full rounded-xl border px-3 py-2 font-mono" /></label>
                  <label className="font-semibold sm:col-span-2">Atas Nama Rekening<input value={profileDraft.pemilikRekening} onChange={(e) => setProfileDraft((p) => ({ ...p, pemilikRekening: e.target.value }))} className="mt-1 w-full rounded-xl border px-3 py-2" /></label>
                </div>
                <div className="flex justify-end gap-2 pt-2">
                  <button type="button" onClick={() => setProfileEditMode(false)} className="rounded-xl border px-4 py-2 font-bold">Batal</button>
                  <button type="submit" className="rounded-xl bg-[#0066FF] px-4 py-2 font-bold text-white">Simpan Perubahan</button>
                </div>
              </form>
            ) : (
              <div className="grid gap-5 lg:grid-cols-3">
                <div className="rounded-2xl border border-slate-200/80 bg-white p-6 text-center shadow-sm dark:border-white/10 dark:bg-[#131822]">
                  <div className="relative mx-auto inline-block">
                    {/* eslint-disable-next-line @next/next/no-img-element */}
                    <img src={me.pasPhoto} alt={me.nama} className="h-24 w-24 rounded-full object-cover shadow" />
                    <button type="button" onClick={() => setPhotoModalOpen(true)} className="absolute bottom-0 right-0 rounded-full bg-[#0066FF] p-1.5 text-white shadow"><Upload className="h-3.5 w-3.5" /></button>
                  </div>
                  <h3 className="mt-3 text-base font-extrabold">{me.nama}</h3>
                  <p className="text-xs text-slate-500">{me.jabatan} • NIP {me.nip}</p>
                  <div className="mt-4 space-y-2">
                    <button type="button" onClick={() => { setProfileDraft(me); setProfileEditMode(true); }} className="w-full rounded-xl bg-[#0066FF] py-2 text-xs font-bold text-white">Edit Profil (14 Field)</button>
                    <button type="button" onClick={() => setPwModalOpen(true)} className="inline-flex w-full items-center justify-center gap-1 rounded-xl border border-slate-200 py-2 text-xs font-bold"><KeyRound className="h-3.5 w-3.5" /> Ubah Password</button>
                  </div>
                </div>

                <div className="space-y-4 lg:col-span-2">
                  <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
                    <div className="mb-3 flex items-center justify-between">
                      <h4 className="text-xs font-extrabold uppercase text-slate-400">Ringkasan Finansial &amp; Privasi</h4>
                      <button type="button" onClick={() => setHideSalary((p) => !p)} className="inline-flex items-center gap-1 text-xs font-bold text-[#0066FF]">
                        {hideSalary ? <Eye className="h-3.5 w-3.5" /> : <EyeOff className="h-3.5 w-3.5" />}
                        {hideSalary ? "Tampilkan Data Sensitif" : "Sembunyikan"}
                      </button>
                    </div>
                    <div className="grid gap-3 text-xs sm:grid-cols-3">
                      <div className="rounded-xl bg-slate-50 p-3"><p className="text-slate-400">Gaji Pokok</p><p className="mt-1 font-extrabold">{hideSalary ? "Rp ••••••••" : formatIDR(me.gajiPokok)}</p></div>
                      <div className="rounded-xl bg-slate-50 p-3"><p className="text-slate-400">Tunjangan Jabatan</p><p className="mt-1 font-extrabold">{hideSalary ? "Rp ••••••" : formatIDR(me.tunjanganJabatan)}</p></div>
                      <div className="rounded-xl bg-slate-50 p-3"><p className="text-slate-400">Tunjangan Masa Kerja</p><p className="mt-1 font-extrabold text-emerald-600">{hideSalary ? "Rp ••••••" : formatIDR(me.tunjanganMasaKerja)}</p></div>
                    </div>
                  </div>

                  <div className="grid gap-4 md:grid-cols-2 text-xs">
                    <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822] space-y-1.5">
                      <h4 className="mb-2 font-extrabold uppercase text-slate-400">Informasi Dasar &amp; Kontak</h4>
                      <p>NIK: <strong>{me.nik}</strong></p>
                      <p>TTL: {me.tempatLahir}, {me.tglLahir}</p>
                      <p>HP: <a href={`tel:${me.noHp}`} className="font-bold text-[#0066FF]">{me.noHp}</a></p>
                      <p>Email: <strong>{hideSalary ? "••••••@grav-tech.demo" : me.email}</strong></p>
                      <p>Alamat: {me.alamat}</p>
                    </div>
                    <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822] space-y-1.5">
                      <h4 className="mb-2 font-extrabold uppercase text-slate-400">Kepegawaian, Bank &amp; KTP</h4>
                      <p>Tgl Masuk: <strong>{me.tglMasuk}</strong> • Shift {me.shifting}</p>
                      <p>Bank: <strong>{me.namaBank} · {hideSalary ? "••••••••" : me.noRekening}</strong></p>
                      <p>Pemilik Rekening: {me.pemilikRekening}</p>
                      <p>No KTP: <span className="font-mono">{hideSalary ? "3174••••••••••••" : me.noKtp}</span></p>
                      <button
                        type="button"
                        onClick={() =>
                          setLightbox({
                            src: me.gambarKtp || makeKtpPreviewSvg(me.nama, me.noKtp, me.alamat),
                            title: `Scan KTP — ${me.nama}`,
                          })
                        }
                        className="font-bold text-[#0066FF] hover:underline"
                      >
                        Lihat Scan KTP &rarr;
                      </button>
                    </div>
                  </div>
                </div>
              </div>
            )
          )}
        </main>

        {/* Bottom Tab Bar on Mobile w/ Elevated Floating Center Presensi Button */}
        <nav className="fixed inset-x-0 bottom-0 z-30 flex items-center justify-around border-t border-slate-200/80 bg-white/95 py-2 backdrop-blur-md dark:border-white/10 dark:bg-[#10141D]/95 lg:hidden">
          {[
            { id: "home" as const, label: "Home", icon: Home },
            { id: "riwayat" as const, label: "Absen", icon: Calendar },
            { id: "absensi" as const, label: "Presensi", icon: ScanFace, fab: true },
            { id: "gaji" as const, label: "Gaji", icon: FileText },
            { id: "profile" as const, label: "Profil", icon: User },
          ].map((m) => {
            const Icon = m.icon;
            const active = activeTab === m.id;
            return (
              <button
                key={m.id}
                type="button"
                onClick={() => setActiveTab(m.id)}
                className={`flex flex-col items-center gap-0.5 text-[10px] font-bold ${
                  m.fab ? "-mt-6" : ""
                } ${active ? "text-[#0066FF]" : "text-slate-500"}`}
              >
                {m.fab ? (
                  <span className="flex h-12 w-12 items-center justify-center rounded-full bg-[#0066FF] text-white shadow-lg shadow-blue-500/30">
                    <Icon className="h-5 w-5" />
                  </span>
                ) : (
                  <Icon className="h-4 w-4" />
                )}
                {m.label}
              </button>
            );
          })}
        </nav>
      </div>

      {/* Camera Selfie Modal (#cameraModal) */}
      {cameraModalMode && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/60 p-4 backdrop-blur-sm">
          <div className="w-full max-w-sm rounded-2xl border border-slate-200 bg-white p-6 text-center shadow-2xl dark:border-white/10 dark:bg-[#131822]">
            <h3 className="text-sm font-bold">Kamera Presensi Selfie ({cameraModalMode.toUpperCase()})</h3>
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src={cameraCaptured} alt="selfie" className="mx-auto mt-3 h-52 w-52 rounded-2xl object-cover" />
            <div className="mt-4 flex flex-wrap justify-center gap-2 text-xs">
              <button type="button" onClick={() => setCameraCaptured(makeSelfieSampleSvg(me.nama, "Depan", "#0066FF"))} className="inline-flex items-center gap-1 rounded-xl border px-3 py-2 font-bold">
                <RefreshCw className="h-3.5 w-3.5" /> Foto Ulang
              </button>
              <button type="button" onClick={() => setCameraModalMode(null)} className="rounded-xl border px-3 py-2 font-bold">Batal</button>
              <button
                type="button"
                onClick={() => {
                  setAbsenMasukDone(true);
                  setAbsenMasukJam(clockText);
                  setCameraModalMode(null);
                  setPresensiMsg(`Absen masuk terverifikasi Face Recognition (99.4%) pada ${clockText} WIB.`);
                }}
                className="rounded-xl bg-[#0066FF] px-4 py-2 font-bold text-white"
              >
                Upload &amp; Kirim
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Modal Detail Pengumuman */}
      {activeAnn && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4 backdrop-blur-sm">
          <div className="max-h-[90vh] w-full max-w-lg overflow-y-auto rounded-2xl border border-slate-200 bg-white p-6 shadow-2xl dark:border-white/10 dark:bg-[#131822]">
            <div className="flex items-start justify-between gap-2">
              <div>
                <span className="rounded-full bg-blue-50 px-2.5 py-0.5 text-[10px] font-bold text-[#0066FF]">{activeAnn.kategori}</span>
                <h3 className="mt-2 text-base font-extrabold">{activeAnn.judul}</h3>
                <p className="text-[11px] text-slate-400">{activeAnn.tanggal}</p>
              </div>
              <button type="button" onClick={() => setActiveAnn(null)}><X className="h-4 w-4" /></button>
            </div>
            {activeAnn.coverImage && (
              // eslint-disable-next-line @next/next/no-img-element
              <img src={activeAnn.coverImage} alt="cover" className="mt-3 max-h-48 w-full rounded-xl object-contain bg-slate-50 p-2" />
            )}
            <p className="mt-3 text-xs leading-relaxed text-slate-600 dark:text-slate-300">{activeAnn.isi}</p>
            {activeAnn.steps && (
              <div className="mt-3 space-y-1.5 rounded-xl bg-slate-50 p-3 text-xs">
                {activeAnn.steps.map((s) => (
                  <p key={s} className="font-medium text-slate-700">{s}</p>
                ))}
              </div>
            )}
            <button type="button" onClick={() => setActiveAnn(null)} className="mt-5 w-full rounded-xl bg-[#0066FF] py-2 text-xs font-bold text-white">Selesai</button>
          </div>
        </div>
      )}

      {/* Checkout Lock Dialog with SVG Progress Ring */}
      <dialog ref={checkoutLockRef} className="w-full max-w-sm rounded-2xl border border-slate-200 bg-white p-6 text-center shadow-2xl">
        <div className="mx-auto flex h-16 w-16 items-center justify-center rounded-full border-4 border-amber-400 bg-amber-50 text-amber-700 font-extrabold text-sm">
          82%
        </div>
        <h3 className="mt-3 text-base font-bold">Absen Pulang Terkunci Sebelum 15:00</h3>
        <p className="mt-1 text-xs text-slate-500">Dalam preview Vercel, Anda dapat mencatat simulasi pulang langsung:</p>
        <div className="mt-4 flex justify-center gap-2">
          <button type="button" onClick={() => checkoutLockRef.current?.close()} className="rounded-xl border px-3 py-2 text-xs font-bold">Mengerti</button>
          <button
            type="button"
            onClick={() => {
              setAbsenPulangDone(true);
              setAbsenPulangJam(clockText);
              checkoutLockRef.current?.close();
            }}
            className="rounded-xl bg-[#0066FF] px-3 py-2 text-xs font-bold text-white"
          >
            Simulasi Pulang ({clockText})
          </button>
        </div>
      </dialog>

      {/* Modal Detail Denda Rincian (#modalDetailDenda) */}
      <dialog ref={dendaDetailRef} className="w-full max-w-xl rounded-2xl border border-slate-200 bg-white p-6 text-xs shadow-2xl">
        <div className="flex items-center justify-between border-b pb-2">
          <h4 className="text-sm font-bold">Rincian Tanggal &amp; Simulasi Skema Perhitungan</h4>
          <button type="button" onClick={() => dendaDetailRef.current?.close()}><X className="h-4 w-4" /></button>
        </div>
        <div className="mt-3 space-y-2 text-slate-600">
          <p><strong>1. Kuota Gratis:</strong> Mulai 2027 toleransi 20m dihapus; keterlambatan langsung masuk konversi 480 menit = 1 hari cuti.</p>
          <p><strong>2. Lupa Absen:</strong> Hanya lupa absen masuk yang memotong 1 hari cuti (lupa pulang tidak memotong).</p>
          <p><strong>3. Setelah Cuti 15 Hari Habis:</strong> Aktif kuota pengaman Free 300 menit, setelahnya pro-rate Gapok ÷ 25.</p>
        </div>
      </dialog>

      {/* Modal S&K Cuti */}
      <dialog ref={skCutiRef} className="w-full max-w-md rounded-2xl border border-slate-200 bg-white p-6 text-xs shadow-2xl">
        <div className="flex items-center justify-between border-b pb-2">
          <h4 className="text-sm font-bold">Syarat &amp; Ketentuan Cuti Karyawan</h4>
          <button type="button" onClick={() => skCutiRef.current?.close()}><X className="h-4 w-4" /></button>
        </div>
        <div className="mt-3 space-y-2">
          <div className="rounded-lg bg-blue-50 p-2.5"><strong>1. Cuti Hak:</strong> Total 15 hr/tahun (12 + 3 bonus).</div>
          <div className="rounded-lg bg-emerald-50 p-2.5"><strong>2. Cuti Khusus:</strong> Sakit (surat dokter), menikah, melahirkan/duka inti.</div>
          <div className="rounded-lg bg-amber-50 p-2.5"><strong>3. Cuti Lainnya &amp; +2 Rule:</strong> Batas +2/bln (Jan 3 .. Apr-Des 6 hr/bln).</div>
        </div>
      </dialog>

      {/* Modal Password */}
      {pwModalOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4">
          <form
            onSubmit={(e) => {
              e.preventDefault();
              setPwModalOpen(false);
              setPwForm({ oldPw: "", newPw: "", confirmPw: "" });
              setPresensiMsg("Password akun berhasil diubah.");
            }}
            className="w-full max-w-sm space-y-3 rounded-2xl bg-white p-6 text-xs shadow-2xl"
          >
            <h4 className="text-sm font-bold">Ubah Password Karyawan</h4>
            <input type="password" required placeholder="Password Lama" value={pwForm.oldPw} onChange={(e) => setPwForm((p) => ({ ...p, oldPw: e.target.value }))} className="w-full rounded-xl border px-3 py-2" />
            <input type="password" required minLength={6} placeholder="Password Baru (min 6)" value={pwForm.newPw} onChange={(e) => setPwForm((p) => ({ ...p, newPw: e.target.value }))} className="w-full rounded-xl border px-3 py-2" />
            <input type="password" required placeholder="Konfirmasi Password Baru" value={pwForm.confirmPw} onChange={(e) => setPwForm((p) => ({ ...p, confirmPw: e.target.value }))} className="w-full rounded-xl border px-3 py-2" />
            <div className="flex justify-end gap-2">
              <button type="button" onClick={() => setPwModalOpen(false)} className="rounded-xl border px-3 py-1.5 font-bold">Batal</button>
              <button type="submit" className="rounded-xl bg-[#0066FF] px-3 py-1.5 font-bold text-white">Simpan</button>
            </div>
          </form>
        </div>
      )}

      {/* Modal Foto Profil */}
      {photoModalOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4">
          <div className="w-full max-w-sm rounded-2xl bg-white p-6 text-xs shadow-2xl">
            <div className="flex items-center justify-between"><h4 className="font-bold">Upload Foto Profil Baru</h4><button type="button" onClick={() => setPhotoModalOpen(false)}><X className="h-4 w-4" /></button></div>
            <input
              type="file"
              accept="image/*"
              onChange={(e) => {
                const f = e.target.files?.[0];
                if (!f) return;
                const r = new FileReader();
                r.onload = () => {
                  if (typeof r.result === "string") {
                    setMe((p) => ({ ...p, pasPhoto: r.result as string }));
                    setPhotoModalOpen(false);
                  }
                };
                r.readAsDataURL(f);
              }}
              className="mt-4 block w-full"
            />
          </div>
        </div>
      )}

      {mobileMenu && (
        <div className="fixed inset-0 z-50 flex lg:hidden">
          <div className="fixed inset-0 bg-slate-950/50 backdrop-blur-sm" onClick={() => setMobileMenu(false)} />
          <div className="relative z-10 h-full w-72 overflow-y-auto bg-white shadow-2xl dark:bg-[#10141D]">
            <button
              type="button"
              onClick={() => setMobileMenu(false)}
              className="absolute right-3 top-4 rounded-lg p-1 text-slate-400 hover:text-slate-700"
            >
              <X className="h-5 w-5" />
            </button>
            {sidebarNav}
          </div>
        </div>
      )}

      <LightboxImageModal src={lightbox?.src || null} title={lightbox?.title || ""} onClose={() => setLightbox(null)} />
    </div>
  );
}
