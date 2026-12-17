"use client";

import React, { useMemo, useState } from "react";
import {
  ArrowDownUp,
  Award,
  BarChart3,
  Cake,
  Calendar,
  ChevronLeft,
  ChevronRight,
  Edit3,
  Eye,
  EyeOff,
  FileImage,
  KeyRound,
  Lock,
  Mail,
  Megaphone,
  MessageCircle,
  Phone,
  Plus,
  RotateCcw,
  Save,
  Search,
  Send,
  ShieldAlert,
  Smartphone,
  Sparkles,
  Trash2,
  Trophy,
  Upload,
  UserPlus,
  X,
} from "lucide-react";
import {
  BANK_OPTIONS,
  BirthdayWishRow,
  CalendarEventItem,
  KaryawanRow,
  MONTH_NAMES,
  MOTIVATIONAL_QUOTES,
  PengumumanRow,
  SHIFT_LIST,
  estimateTunjanganMasaKerja,
  formatIDR,
  makeAvatarSvg,
  makeKtpPreviewSvg,
} from "@/data/mockDatabase";
import {
  DisciplineMixedChart,
  LeaveBarChart,
  LightboxImageModal,
  ProductivityDualBarChart,
} from "@/components/AnalyticsCharts";

const EMOJI_BOARD = [
  "📢", "🎉", "✅", "⏰", "📌", "⚠️", "🚀", "💼",
  "🗓️", "🏆", "👏", "🙌", "💡", "📄", "📱", "💻",
  "🛡️", "🔒", "💰", "💸", "🎂", "🎁", "❤️", "🙏",
  "🔥", "✨", "🌟", "📝", "📍", "🏢", "☀️", "🤝",
];

const GIF_STICKERS = [
  { id: "g1", label: "Pengumuman Penting", emoji: "📣✨", desc: "Highlight Info Kantor" },
  { id: "g2", label: "Semangat Pagi", emoji: "🚀🔥", desc: "Motivasi Produktivitas" },
  { id: "g3", label: "Apresiasi Tim", emoji: "🏆🎊", desc: "Best Performance" },
  { id: "g4", label: "Update Aplikasi", emoji: "📲✅", desc: "Wajib Android/iOS" },
  { id: "g5", label: "Libur Nasional", emoji: "🗓️🌴", desc: "Tanggal Merah" },
  { id: "g6", label: "Gajian Tiba", emoji: "💳💰", desc: "Payroll Approved" },
];

// ============================================================
// 1. DASHBOARD GRAFIK KINERJA & PERINGKAT RINCI (grafik-kinerja.php & peringkat-kinerja.php)
// ============================================================
export function GrafikAndPeringkatView({ karyawan }: { karyawan: KaryawanRow[] }) {
  const [subView, setSubView] = useState<"grafik" | "peringkat">("grafik");
  const [periodeType, setPeriodeType] = useState<"bulanan" | "tahunan">("bulanan");
  const [bulanIdx, setBulanIdx] = useState(11); // Desember
  const [tahun, setTahun] = useState(2026);
  const [quoteIdx, setQuoteIdx] = useState(0);
  const [appliedInfo, setAppliedInfo] = useState<string | null>(null);

  const [peringkatTab, setPeringkatTab] = useState<"performance" | "terlambat" | "cuti">("performance");
  const [sortField, setSortField] = useState<"score" | "jam" | "lembur" | "telat" | "tidakAbsen" | "cuti">("score");
  const [sortAsc, setSortAsc] = useState(false);

  const aktifList = useMemo(() => karyawan.filter((k) => k.status === "Aktif"), [karyawan]);

  const topPerf = useMemo(
    () => [...aktifList].sort((a, b) => b.skorKinerja - a.skorKinerja),
    [aktifList]
  );
  const topTelat = useMemo(
    () => [...aktifList].sort((a, b) => b.telatMenit + b.tidakAbsenCount * 100 - (a.telatMenit + a.tidakAbsenCount * 100)),
    [aktifList]
  );
  const topCuti = useMemo(
    () => [...aktifList].sort((a, b) => b.cutiTerpakai - a.cutiTerpakai),
    [aktifList]
  );

  const totalJam = aktifList.reduce((acc, k) => acc + k.jamKerja, 0);
  const totalTelat = aktifList.reduce((acc, k) => acc + k.telatMenit, 0);
  const totalCuti = aktifList.reduce((acc, k) => acc + k.cutiTerpakai, 0);

  const sortedPeringkat = useMemo(() => {
    const dir = sortAsc ? 1 : -1;
    return [...aktifList].sort((a, b) => {
      if (peringkatTab === "performance") {
        if (sortField === "jam") return (a.jamKerja - b.jamKerja) * dir;
        if (sortField === "lembur") return (a.overtime - b.overtime) * dir;
        return (a.skorKinerja - b.skorKinerja) * dir;
      }
      if (peringkatTab === "terlambat") {
        if (sortField === "tidakAbsen") return (a.tidakAbsenCount - b.tidakAbsenCount) * dir;
        return (a.telatMenit - b.telatMenit) * dir;
      }
      return (a.cutiTerpakai - b.cutiTerpakai) * dir;
    });
  }, [aktifList, peringkatTab, sortField, sortAsc]);

  const toggleSort = (field: typeof sortField) => {
    if (sortField === field) setSortAsc((p) => !p);
    else {
      setSortField(field);
      setSortAsc(false);
    }
  };

  return (
    <div className="space-y-5">
      {/* Header Filter + Switcher */}
      <div className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
        <div className="flex flex-wrap items-center gap-2">
          <select
            value={periodeType}
            onChange={(e) => setPeriodeType(e.target.value as "bulanan" | "tahunan")}
            className="rounded-xl border border-slate-200 bg-slate-50 px-3 py-2 text-xs font-semibold outline-none dark:border-white/10 dark:bg-white/5"
          >
            <option value="bulanan">Bulanan</option>
            <option value="tahunan">Tahunan</option>
          </select>
          {periodeType === "bulanan" && (
            <select
              value={bulanIdx}
              onChange={(e) => setBulanIdx(Number(e.target.value))}
              className="rounded-xl border border-slate-200 bg-slate-50 px-3 py-2 text-xs font-semibold outline-none dark:border-white/10 dark:bg-white/5"
            >
              {MONTH_NAMES.map((m, idx) => (
                <option key={m} value={idx}>
                  {m}
                </option>
              ))}
            </select>
          )}
          <select
            value={tahun}
            onChange={(e) => setTahun(Number(e.target.value))}
            className="rounded-xl border border-slate-200 bg-slate-50 px-3 py-2 text-xs font-semibold outline-none dark:border-white/10 dark:bg-white/5"
          >
            {[2027, 2026, 2025, 2024].map((y) => (
              <option key={y} value={y}>
                {y}
              </option>
            ))}
          </select>
          <button
            type="button"
            onClick={() => {
              setQuoteIdx((q) => (q + 1) % MOTIVATIONAL_QUOTES.length);
              setAppliedInfo(
                `Data diperbarui untuk periode ${periodeType === "bulanan" ? MONTH_NAMES[bulanIdx] + " " : "Tahun "}${tahun}`
              );
            }}
            className="rounded-xl bg-[#0066FF] px-3.5 py-2 text-xs font-bold text-white shadow-sm hover:bg-blue-700"
          >
            Update Data
          </button>
        </div>

        <div className="flex items-center gap-1.5 rounded-xl bg-slate-100 p-1 dark:bg-white/5">
          <button
            type="button"
            onClick={() => setSubView("grafik")}
            className={`inline-flex items-center gap-1.5 rounded-lg px-3.5 py-1.5 text-xs font-bold transition ${
              subView === "grafik" ? "bg-white text-[#0066FF] shadow-sm dark:bg-slate-800 dark:text-sky-400" : "text-slate-600 dark:text-slate-300"
            }`}
          >
            <BarChart3 className="h-3.5 w-3.5" />
            Grafik Kinerja
          </button>
          <button
            type="button"
            onClick={() => setSubView("peringkat")}
            className={`inline-flex items-center gap-1.5 rounded-lg px-3.5 py-1.5 text-xs font-bold transition ${
              subView === "peringkat" ? "bg-white text-[#0066FF] shadow-sm dark:bg-slate-800 dark:text-sky-400" : "text-slate-600 dark:text-slate-300"
            }`}
          >
            <Award className="h-3.5 w-3.5" />
            Peringkat Rinci
          </button>
        </div>
      </div>

      {appliedInfo && (
        <div className="rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-2 text-xs font-semibold text-emerald-700 dark:border-emerald-500/20 dark:bg-emerald-500/10 dark:text-emerald-300">
          {appliedInfo}
        </div>
      )}

      {/* Quote Box */}
      <div className="flex items-center justify-between gap-3 rounded-2xl border border-blue-200/70 bg-blue-50/70 px-4 py-3 text-xs font-medium italic text-blue-800 dark:border-blue-500/20 dark:bg-blue-500/10 dark:text-sky-200">
        <span>“{MOTIVATIONAL_QUOTES[quoteIdx]}”</span>
        <button
          type="button"
          onClick={() => setQuoteIdx((q) => (q + 1) % MOTIVATIONAL_QUOTES.length)}
          className="shrink-0 rounded-lg bg-white/80 px-2 py-1 text-[10px] font-bold not-italic text-blue-700 hover:bg-white dark:bg-white/10 dark:text-sky-300"
        >
          Quote Berikutnya
        </button>
      </div>

      {/* 4 KPI Cards */}
      <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
        <div className="rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <p className="text-xs font-medium text-slate-500">Total Tim Aktif</p>
          <p className="mt-1 text-2xl font-extrabold text-slate-900 dark:text-white">{aktifList.length} Karyawan</p>
          <p className="mt-1 text-[11px] text-slate-400">Non-admin terdaftar</p>
        </div>
        <div className="rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <p className="text-xs font-medium text-slate-500">Total Jam Kerja</p>
          <p className="mt-1 text-2xl font-extrabold text-[#0066FF] dark:text-sky-400">{totalJam} Jam</p>
          <p className="mt-1 text-[11px] text-slate-400">
            Periode {MONTH_NAMES[bulanIdx]} {tahun}
          </p>
        </div>
        <div className="rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <p className="text-xs font-medium text-slate-500">Total Terlambat</p>
          <p className="mt-1 text-2xl font-extrabold text-amber-600 dark:text-amber-400">{totalTelat} Menit</p>
          <p className="mt-1 text-[11px] text-slate-400">Akumulasi keterlambatan tim</p>
        </div>
        <div className="rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <p className="text-xs font-medium text-slate-500">Total Hari Cuti</p>
          <p className="mt-1 text-2xl font-extrabold text-emerald-600 dark:text-emerald-400">{totalCuti} Hari</p>
          <p className="mt-1 text-[11px] text-slate-400">Disetujui & konversi (di luar hari libur)</p>
        </div>
      </div>

      {subView === "grafik" ? (
        <div className="space-y-5">
          {/* 1. Produktivitas Tim (#productivityChart + Top 5 Best Performance) */}
          <div className="grid gap-5 lg:grid-cols-3">
            <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822] lg:col-span-2">
              <h3 className="text-sm font-bold text-slate-900 dark:text-white">
                1. Produktivitas Tim (Jam Kerja & Overtime)
              </h3>
              <p className="mt-0.5 mb-4 text-xs text-slate-500">
                Score = Jam Kerja + 0.5 × Lembur
              </p>
              <ProductivityDualBarChart data={topPerf} />
            </div>

            <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
              <div className="mb-4 flex items-center justify-between">
                <h3 className="text-sm font-bold text-slate-900 dark:text-white">Top 5 Best Performance</h3>
                <Trophy className="h-4 w-4 text-amber-500" />
              </div>
              <div className="space-y-2.5">
                {topPerf.slice(0, 5).map((k, idx) => (
                  <div
                    key={k.nip}
                    className="flex items-center justify-between rounded-xl border border-slate-100 bg-slate-50/70 px-3 py-2 dark:border-white/5 dark:bg-white/5"
                  >
                    <div className="flex items-center gap-2.5">
                      <span
                        className={`flex h-6 w-6 items-center justify-center rounded-full text-[11px] font-extrabold ${
                          idx === 0
                            ? "bg-amber-400 text-amber-950"
                            : idx === 1
                            ? "bg-slate-300 text-slate-800"
                            : idx === 2
                            ? "bg-orange-300 text-orange-950"
                            : "bg-slate-200 text-slate-700 dark:bg-white/10 dark:text-slate-300"
                        }`}
                      >
                        #{idx + 1}
                      </span>
                      <div>
                        <p className="text-xs font-bold text-slate-900 dark:text-white">{k.nama}</p>
                        <p className="text-[10px] text-slate-500">
                          {k.jamKerja}j kerja • +{k.overtime}j OT
                        </p>
                      </div>
                    </div>
                    <span className="rounded-lg bg-blue-50 px-2 py-0.5 text-xs font-extrabold text-[#0066FF] dark:bg-blue-500/15 dark:text-sky-400">
                      {k.skorKinerja}
                    </span>
                  </div>
                ))}
              </div>
            </div>
          </div>

          {/* 2. Kedisiplinan & Keterlambatan (#disciplineChart + Top 5 Sering Terlambat + Pasal 36) */}
          <div className="grid gap-5 lg:grid-cols-3">
            <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822] lg:col-span-2">
              <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
                <div>
                  <h3 className="text-sm font-bold text-slate-900 dark:text-white">
                    2. Kedisiplinan & Keterlambatan
                  </h3>
                  <p className="mt-0.5 text-xs text-slate-500">
                    Mixed Chart: Total Terlambat (Menit) & Tidak Absen (Kali)
                  </p>
                </div>
                <span className="rounded-lg bg-amber-50 px-2.5 py-1 text-[11px] font-bold text-amber-700 dark:bg-amber-500/10 dark:text-amber-300">
                  Pasal 36
                </span>
              </div>
              <DisciplineMixedChart data={topTelat} />
              <div className="mt-4 rounded-xl border border-amber-200 bg-amber-50/70 p-3 text-[11px] text-amber-800 dark:border-amber-500/20 dark:bg-amber-500/10 dark:text-amber-200">
                <p className="font-bold">Ketentuan Pasal 36 (Pelanggaran Tata Tertib Kerja):</p>
                <ul className="mt-1 list-disc space-y-0.5 pl-4">
                  <li>Terlambat &gt; 5 kali dalam sebulan ATAU dispensasi keperluan pribadi non-dinas &gt; 10 jam/bulan.</li>
                  <li>&gt; 2 kali dalam sebulan tidak melakukan Check-In atau Check-Out absensi.</li>
                </ul>
              </div>
            </div>

            <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
              <h3 className="mb-3 text-sm font-bold text-slate-900 dark:text-white">Top 5 Sering Terlambat</h3>
              <div className="space-y-2.5">
                {topTelat.slice(0, 5).map((k, idx) => (
                  <div
                    key={k.nip}
                    className="flex items-center justify-between rounded-xl border border-slate-100 bg-slate-50/70 px-3 py-2 dark:border-white/5 dark:bg-white/5"
                  >
                    <div>
                      <p className="text-xs font-bold text-slate-900 dark:text-white">
                        #{idx + 1} {k.nama}
                      </p>
                      <p
                        className={`text-[11px] font-semibold ${
                          k.tidakAbsenCount > 2 ? "text-rose-600" : "text-slate-500"
                        }`}
                      >
                        Tidak Absen: {k.tidakAbsenCount}x {k.tidakAbsenCount > 2 ? "(Evaluasi SP)" : ""}
                      </p>
                    </div>
                    <span className="text-xs font-extrabold text-rose-600 dark:text-rose-400">
                      {k.telatMenit} mnt
                    </span>
                  </div>
                ))}
              </div>
            </div>
          </div>

          {/* 3. Penggunaan Cuti Tim (#leaveChart + Top 5 Pengambil Cuti + Pasal 10) */}
          <div className="grid gap-5 lg:grid-cols-3">
            <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822] lg:col-span-2">
              <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
                <div>
                  <h3 className="text-sm font-bold text-slate-900 dark:text-white">3. Penggunaan Cuti Tim</h3>
                  <p className="mt-0.5 text-xs text-slate-500">Distribusi total pemakaian cuti (hari) per karyawan</p>
                </div>
                <span className="rounded-lg bg-sky-50 px-2.5 py-1 text-[11px] font-bold text-sky-700 dark:bg-sky-500/10 dark:text-sky-300">
                  Pasal 10
                </span>
              </div>
              <LeaveBarChart data={topCuti} />
              <div className="mt-4 rounded-xl border border-sky-200 bg-sky-50/70 p-3 text-[11px] text-sky-800 dark:border-sky-500/20 dark:bg-sky-500/10 dark:text-sky-200">
                <p className="font-bold">Ketentuan Pasal 10 (Cuti Tahunan & Batas Bulanan +2):</p>
                <p className="mt-1">
                  Pengajuan cuti metode +2 (Jan maks 3 hr, Feb 4 hr, Mar 5 hr, Apr-Des 6 hr/bln). Kelebihan jatah cuti dikenakan pro-rate (Gaji Pokok ÷ 25).
                </p>
              </div>
            </div>

            <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
              <h3 className="mb-3 text-sm font-bold text-slate-900 dark:text-white">Top 5 Pengambil Cuti</h3>
              <div className="space-y-2.5">
                {topCuti.slice(0, 5).map((k, idx) => (
                  <div
                    key={k.nip}
                    className="flex items-center justify-between rounded-xl border border-slate-100 bg-slate-50/70 px-3 py-2 dark:border-white/5 dark:bg-white/5"
                  >
                    <div>
                      <p className="text-xs font-bold text-slate-900 dark:text-white">
                        #{idx + 1} {k.nama}
                      </p>
                      <p className="text-[11px] text-slate-400">
                        NIK {k.nik} • Jatah {k.jatahCuti} hr
                      </p>
                    </div>
                    <span className="rounded-lg bg-violet-50 px-2 py-0.5 text-xs font-extrabold text-violet-700 dark:bg-violet-500/15 dark:text-violet-300">
                      {k.cutiTerpakai} hari
                    </span>
                  </div>
                ))}
              </div>
            </div>
          </div>
        </div>
      ) : (
        /* Peringkat Rinci with Sortable Headers & Tab-specific Rules */
        <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <div className="mb-4 flex flex-wrap items-center justify-between gap-3">
            <div className="flex flex-wrap gap-2">
              {[
                { id: "performance" as const, label: "Ranking Performance", defaultSort: "score" as const },
                { id: "terlambat" as const, label: "Ranking Terlambat", defaultSort: "telat" as const },
                { id: "cuti" as const, label: "Ranking Cuti", defaultSort: "cuti" as const },
              ].map((t) => (
                <button
                  key={t.id}
                  type="button"
                  onClick={() => {
                    setPeringkatTab(t.id);
                    setSortField(t.defaultSort);
                    setSortAsc(false);
                  }}
                  className={`rounded-xl px-3.5 py-2 text-xs font-bold transition ${
                    peringkatTab === t.id
                      ? "bg-[#0066FF] text-white"
                      : "bg-slate-100 text-slate-600 dark:bg-white/5 dark:text-slate-300"
                  }`}
                >
                  {t.label}
                </button>
              ))}
            </div>
          </div>

          {peringkatTab === "terlambat" && (
            <div className="mb-4 rounded-xl border border-amber-200 bg-amber-50 p-3 text-xs text-amber-800 dark:border-amber-500/20 dark:bg-amber-500/10 dark:text-amber-200">
              <strong>Pasal 36:</strong> Evaluasi SP berlaku apabila terlambat &gt; 5x, dispensasi non-dinas &gt; 10 jam/bulan, atau tidak absen &gt; 2x dalam sebulan.
            </div>
          )}
          {peringkatTab === "cuti" && (
            <div className="mb-4 rounded-xl border border-sky-200 bg-sky-50 p-3 text-xs text-sky-800 dark:border-sky-500/20 dark:bg-sky-500/10 dark:text-sky-200">
              <strong>Pasal 10:</strong> Perhitungan akumulasi cuti disetujui di luar hari Minggu dan libur nasional.
            </div>
          )}

          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-slate-200 text-slate-500 dark:border-white/10">
                <tr>
                  <th className="px-3 py-2.5 font-semibold">Rank</th>
                  <th className="px-3 py-2.5 font-semibold">Nama Karyawan</th>
                  <th className="px-3 py-2.5 font-semibold">NIK</th>
                  {peringkatTab === "performance" && (
                    <>
                      <th className="px-3 py-2.5 font-semibold">
                        <button type="button" onClick={() => toggleSort("jam")} className="inline-flex items-center gap-1 hover:text-[#0066FF]">
                          Jam Kerja <ArrowDownUp className="h-3 w-3" />
                        </button>
                      </th>
                      <th className="px-3 py-2.5 font-semibold">
                        <button type="button" onClick={() => toggleSort("lembur")} className="inline-flex items-center gap-1 hover:text-[#0066FF]">
                          Overtime <ArrowDownUp className="h-3 w-3" />
                        </button>
                      </th>
                      <th className="px-3 py-2.5 font-semibold">
                        <button type="button" onClick={() => toggleSort("score")} className="inline-flex items-center gap-1 hover:text-[#0066FF]">
                          Total Score <ArrowDownUp className="h-3 w-3" />
                        </button>
                      </th>
                    </>
                  )}
                  {peringkatTab === "terlambat" && (
                    <>
                      <th className="px-3 py-2.5 font-semibold">
                        <button type="button" onClick={() => toggleSort("tidakAbsen")} className="inline-flex items-center gap-1 hover:text-[#0066FF]">
                          Tidak Absen <ArrowDownUp className="h-3 w-3" />
                        </button>
                      </th>
                      <th className="px-3 py-2.5 font-semibold">
                        <button type="button" onClick={() => toggleSort("telat")} className="inline-flex items-center gap-1 hover:text-[#0066FF]">
                          Total Terlambat <ArrowDownUp className="h-3 w-3" />
                        </button>
                      </th>
                    </>
                  )}
                  {peringkatTab === "cuti" && (
                    <th className="px-3 py-2.5 font-semibold">
                      <button type="button" onClick={() => toggleSort("cuti")} className="inline-flex items-center gap-1 hover:text-[#0066FF]">
                        Total Cuti Disetujui <ArrowDownUp className="h-3 w-3" />
                      </button>
                    </th>
                  )}
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100 dark:divide-white/5">
                {sortedPeringkat.map((k, idx) => (
                  <tr key={k.nip} className="hover:bg-slate-50/70 dark:hover:bg-white/[0.02]">
                    <td className="px-3 py-2.5 font-extrabold">
                      <span
                        className={`inline-flex h-6 w-6 items-center justify-center rounded-full text-[11px] ${
                          idx === 0
                            ? "bg-amber-400 text-amber-950"
                            : idx === 1
                            ? "bg-slate-300 text-slate-800"
                            : idx === 2
                            ? "bg-orange-300 text-orange-950"
                            : "bg-slate-100 text-slate-600 dark:bg-white/10 dark:text-slate-300"
                        }`}
                      >
                        {idx + 1}
                      </span>
                    </td>
                    <td className="px-3 py-2.5">
                      <div className="flex items-center gap-2.5">
                        {/* eslint-disable-next-line @next/next/no-img-element */}
                        <img
                          src={k.pasPhoto || makeAvatarSvg(k.nama.slice(0, 2).toUpperCase())}
                          alt={k.nama}
                          className="h-8 w-8 rounded-full object-cover"
                        />
                        <div>
                          <p className="font-bold text-slate-900 dark:text-white">{k.nama}</p>
                          <p className="text-[11px] text-slate-400">{k.jabatan}</p>
                        </div>
                      </div>
                    </td>
                    <td className="px-3 py-2.5 font-mono text-slate-500">{k.nik}</td>
                    {peringkatTab === "performance" && (
                      <>
                        <td className="px-3 py-2.5 font-semibold">{k.jamKerja} Jam</td>
                        <td className="px-3 py-2.5 font-semibold text-amber-600">{k.overtime} Jam</td>
                        <td className="px-3 py-2.5 font-extrabold text-[#0066FF]">{k.skorKinerja}</td>
                      </>
                    )}
                    {peringkatTab === "terlambat" && (
                      <>
                        <td className="px-3 py-2.5">
                          <span
                            className={`rounded-full px-2.5 py-0.5 text-[11px] font-bold ${
                              k.tidakAbsenCount > 2
                                ? "bg-rose-100 text-rose-700"
                                : k.tidakAbsenCount > 0
                                ? "bg-amber-100 text-amber-700"
                                : "bg-emerald-50 text-emerald-700"
                            }`}
                          >
                            {k.tidakAbsenCount} Kali
                          </span>
                        </td>
                        <td className="px-3 py-2.5 font-bold text-rose-600">{k.telatMenit} Menit</td>
                      </>
                    )}
                    {peringkatTab === "cuti" && (
                      <td className="px-3 py-2.5 font-bold text-violet-700">{k.cutiTerpakai} Hari</td>
                    )}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}
    </div>
  );
}

// ============================================================
// 2. DATA KARYAWAN LENGKAP (data-karyawan.php, data-karyawan-baru.php,
//    view-profile-karyawan.php, edit-profile-karyawan.php, input-gaji.php)
// ============================================================
export function DataKaryawanFullView({
  karyawan,
  setKaryawan,
  isSuperAdmin,
}: {
  karyawan: KaryawanRow[];
  setKaryawan: React.Dispatch<React.SetStateAction<KaryawanRow[]>>;
  isSuperAdmin: boolean;
}) {
  const [search, setSearch] = useState("");
  const [statusFilter, setStatusFilter] = useState<"Semua" | "Aktif" | "Tidak Aktif">("Semua");
  const [showAddModal, setShowAddModal] = useState(false);
  const [showBulkGaji, setShowBulkGaji] = useState(false);
  const [accountModalNip, setAccountModalNip] = useState<string | null>(null);
  const [profileModalNip, setProfileModalNip] = useState<string | null>(null);
  const [profileEditMode, setProfileEditMode] = useState(false);
  const [lightboxImg, setLightboxImg] = useState<{ src: string; title: string; subtitle?: string } | null>(null);
  const [banner, setBanner] = useState<string | null>(null);

  // Add Employee State (matching data-karyawan-baru.php all fields!)
  const [newForm, setNewForm] = useState({
    nama: "",
    tempatLahir: "Jakarta",
    tglLahir: "1998-01-01",
    alamat: "",
    noKtp: "",
    noHp: "",
    noTelepon: "",
    email: "",
    nik: "",
    nip: "2026099",
    pinAbsen: "",
    jabatan: "Staff Operasional",
    shifting: "N",
    tglMasuk: "2026-12-16",
    namaBank: "BCA",
    noRekening: "",
    pemilikRekening: "",
    gajiPokok: "4500000",
    tunjanganJabatan: "500000",
    jenisGaji: "bulanan" as "bulanan" | "mingguan",
    gajiMingguan: "0",
    pasPhoto: "",
    gambarKtp: "",
  });

  // Account Modal State
  const [acctUser, setAcctUser] = useState("");
  const [acctPass, setAcctPass] = useState("");
  const [acctRole, setAcctRole] = useState<"karyawan" | "admin">("karyawan");

  // Full Profile Edit Draft State (matching edit-profile-karyawan.php!)
  const [editDraft, setEditDraft] = useState<KaryawanRow | null>(null);

  // Bulk Gaji Draft Map
  const [bulkDraft, setBulkDraft] = useState<Record<string, { pokok: string; tj: string }>>({});

  const zeroGaji = karyawan.filter((k) => k.status === "Aktif" && k.gajiPokok === 0);

  const filtered = karyawan.filter((k) => {
    const q = search.toLowerCase();
    const matchQ =
      k.nama.toLowerCase().includes(q) ||
      k.nik.toLowerCase().includes(q) ||
      k.nip.toLowerCase().includes(q) ||
      k.jabatan.toLowerCase().includes(q);
    const matchStatus = statusFilter === "Semua" || k.status === statusFilter;
    return matchQ && matchStatus;
  });

  const openAccountModal = (k: KaryawanRow) => {
    setAccountModalNip(k.nip);
    setAcctUser(k.username || k.nama.toLowerCase().split(" ")[0]);
    setAcctPass("");
    setAcctRole(k.roleAccount === "superadmin" ? "admin" : k.roleAccount);
  };

  const openProfileModal = (k: KaryawanRow, edit = false) => {
    setProfileModalNip(k.nip);
    setProfileEditMode(edit);
    setEditDraft({ ...k });
  };

  const handleSaveAccount = (e: React.FormEvent) => {
    e.preventDefault();
    if (!accountModalNip) return;
    setKaryawan((prev) =>
      prev.map((k) =>
        k.nip === accountModalNip
          ? { ...k, username: acctUser.trim(), roleAccount: acctRole }
          : k
      )
    );
    setBanner(`Akun login "${acctUser}" berhasil disimpan / direset.`);
    setAccountModalNip(null);
  };

  const handleAddEmployee = (e: React.FormEvent) => {
    e.preventDefault();
    if (!newForm.nama.trim()) return;
    const nikFinal = newForm.nik.trim() || String(1090 + karyawan.length);
    const pinFinal = newForm.pinAbsen.trim() || nikFinal;
    const initials = newForm.nama
      .split(" ")
      .slice(0, 2)
      .map((s) => s[0]?.toUpperCase() || "K")
      .join("");
    const newRow: KaryawanRow = {
      nip: newForm.nip.trim() || `20260${90 + karyawan.length}`,
      nik: nikFinal,
      pinAbsen: pinFinal,
      nama: newForm.nama.trim(),
      jabatan: newForm.jabatan.trim() || "Staff",
      divisi: "Operasional",
      shifting: newForm.shifting,
      status: "Aktif",
      tglMasuk: newForm.tglMasuk,
      email: newForm.email.trim() || "staff@grav-tech.demo",
      noHp: newForm.noHp.trim() || "081200000000",
      noTelepon: newForm.noTelepon.trim(),
      alamat: newForm.alamat.trim() || "Jakarta",
      tempatLahir: newForm.tempatLahir.trim() || "Jakarta",
      tglLahir: newForm.tglLahir,
      noKtp: newForm.noKtp.trim() || "3174000000000000",
      pasPhoto: newForm.pasPhoto || makeAvatarSvg(initials),
      gambarKtp: newForm.gambarKtp || makeKtpPreviewSvg(newForm.nama.trim(), newForm.noKtp || "3174000000000000", newForm.alamat || "Jakarta"),
      namaBank: newForm.namaBank,
      noRekening: newForm.noRekening.trim() || "00011223344",
      pemilikRekening: newForm.pemilikRekening.trim() || newForm.nama.trim(),
      username: "",
      roleAccount: "karyawan",
      faceMode: "trial",
      faceState: "unregistered",
      hadirCount: 0,
      jamKerja: 0,
      overtime: 0,
      telatMenit: 0,
      tidakAbsenCount: 0,
      cutiTerpakai: 0,
      jatahCuti: 0,
      skorKinerja: 0,
      gajiPokok: isSuperAdmin ? Number(newForm.gajiPokok) || 0 : 0,
      tunjanganJabatan: isSuperAdmin ? Number(newForm.tunjanganJabatan) || 0 : 0,
      tunjanganMasaKerja: 0,
      tunjanganLainnya: 0,
      jenisGaji: newForm.jenisGaji,
      gajiMingguan: Number(newForm.gajiMingguan) || 0,
    };
    setKaryawan((prev) => [newRow, ...prev]);
    setShowAddModal(false);
    setBanner(`Karyawan baru "${newRow.nama}" (NIK ${newRow.nik}, PIN ${newRow.pinAbsen}) berhasil ditambahkan.`);
  };

  const handleSaveProfileChanges = (e: React.FormEvent) => {
    e.preventDefault();
    if (!editDraft) return;
    setKaryawan((prev) =>
      prev.map((k) => (k.nip === editDraft.nip ? { ...editDraft } : k))
    );
    setProfileEditMode(false);
    setBanner(`Perubahan profil ${editDraft.nama} berhasil disimpan.`);
  };

  const readFileAsUrl = (file: File | undefined, cb: (url: string) => void) => {
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      if (typeof reader.result === "string") cb(reader.result);
    };
    reader.readAsDataURL(file);
  };

  const acctTarget = karyawan.find((k) => k.nip === accountModalNip) || null;
  const activeProfile = karyawan.find((k) => k.nip === profileModalNip) || null;

  return (
    <div className="space-y-5">
      {zeroGaji.length > 0 && isSuperAdmin && (
        <div className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-amber-300/80 bg-amber-50 p-4 dark:border-amber-500/30 dark:bg-amber-500/10">
          <div className="flex items-start gap-3">
            <ShieldAlert className="mt-0.5 h-5 w-5 shrink-0 text-amber-600" />
            <div>
              <p className="text-xs font-extrabold text-amber-900 dark:text-amber-300">
                Peringatan: {zeroGaji.length} Karyawan Belum Memiliki Gaji Pokok (Rp 0)
              </p>
              <p className="mt-0.5 text-xs text-amber-700 dark:text-amber-200/80">
                {zeroGaji.map((z) => z.nama).join(", ")}
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={() => {
              const init: Record<string, { pokok: string; tj: string }> = {};
              zeroGaji.forEach((z) => {
                init[z.nip] = { pokok: String(z.gajiPokok), tj: String(z.tunjanganJabatan) };
              });
              setBulkDraft(init);
              setShowBulkGaji(true);
            }}
            className="rounded-xl bg-amber-600 px-3.5 py-2 text-xs font-bold text-white shadow-sm hover:bg-amber-700"
          >
            Input Gaji Sekarang ({zeroGaji.length})
          </button>
        </div>
      )}

      {banner && (
        <div className="flex items-center justify-between rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-2.5 text-xs font-semibold text-emerald-700 dark:border-emerald-500/20 dark:bg-emerald-500/10 dark:text-emerald-300">
          <span>{banner}</span>
          <button type="button" onClick={() => setBanner(null)} className="text-emerald-500">
            ×
          </button>
        </div>
      )}

      {/* Bulk Gaji Form (input-gaji.php) */}
      {showBulkGaji && isSuperAdmin && (
        <form
          onSubmit={(e) => {
            e.preventDefault();
            setKaryawan((prev) =>
              prev.map((k) =>
                bulkDraft[k.nip]
                  ? {
                      ...k,
                      gajiPokok: Number(bulkDraft[k.nip].pokok.replace(/\D/g, "")) || 0,
                      tunjanganJabatan: Number(bulkDraft[k.nip].tj.replace(/\D/g, "")) || 0,
                    }
                  : k
              )
            );
            setShowBulkGaji(false);
            setBanner("Semua gaji masal berhasil disimpan.");
          }}
          className="rounded-2xl border border-blue-200 bg-white p-5 shadow-sm dark:border-blue-500/20 dark:bg-[#131822]"
        >
          <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
            <div>
              <h3 className="text-sm font-bold text-slate-900 dark:text-white">Input Gaji Masal (input-gaji.php)</h3>
              <p className="text-xs text-slate-500">Isi gaji pokok dan tunjangan jabatan lalu klik Simpan Semua Gaji.</p>
            </div>
            <button type="button" onClick={() => setShowBulkGaji(false)} className="text-xs font-bold text-slate-500">
              Tutup
            </button>
          </div>
          <div className="space-y-2.5">
            {karyawan
              .filter((k) => k.status === "Aktif")
              .map((k) => {
                const cur = bulkDraft[k.nip] ?? {
                  pokok: String(k.gajiPokok),
                  tj: String(k.tunjanganJabatan),
                };
                return (
                  <div
                    key={k.nip}
                    className="grid items-center gap-3 rounded-xl border border-slate-100 bg-slate-50/70 p-3 dark:border-white/5 dark:bg-white/5 sm:grid-cols-3"
                  >
                    <div>
                      <p className="text-xs font-bold text-slate-900 dark:text-white">{k.nama}</p>
                      <p className="text-[11px] text-slate-400">
                        NIK {k.nik} · {k.jabatan}
                      </p>
                    </div>
                    <label className="text-[11px] font-semibold text-slate-500">
                      Gaji Pokok (Rp)
                      <input
                        type="number"
                        value={cur.pokok}
                        onChange={(e) =>
                          setBulkDraft((p) => ({
                            ...p,
                            [k.nip]: { ...cur, pokok: e.target.value },
                          }))
                        }
                        className="mt-1 w-full rounded-lg border border-slate-200 bg-white px-2.5 py-1.5 text-xs font-semibold dark:border-white/10 dark:bg-slate-900"
                      />
                    </label>
                    <label className="text-[11px] font-semibold text-slate-500">
                      Tunjangan Jabatan (Rp)
                      <input
                        type="number"
                        value={cur.tj}
                        onChange={(e) =>
                          setBulkDraft((p) => ({
                            ...p,
                            [k.nip]: { ...cur, tj: e.target.value },
                          }))
                        }
                        className="mt-1 w-full rounded-lg border border-slate-200 bg-white px-2.5 py-1.5 text-xs font-semibold dark:border-white/10 dark:bg-slate-900"
                      />
                    </label>
                  </div>
                );
              })}
          </div>
          <div className="mt-4 flex justify-end gap-2">
            <button
              type="button"
              onClick={() => setBulkDraft({})}
              className="rounded-xl border border-slate-200 px-3.5 py-2 text-xs font-bold text-slate-600"
            >
              Reset
            </button>
            <button
              type="submit"
              className="inline-flex items-center gap-1.5 rounded-xl bg-[#0066FF] px-4 py-2 text-xs font-bold text-white"
            >
              <Save className="h-3.5 w-3.5" />
              Simpan Semua Gaji
            </button>
          </div>
        </form>
      )}

      {/* Action & Filter Bar */}
      <div className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
        <div className="flex flex-wrap items-center gap-2.5">
          <div className="relative">
            <Search className="absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" />
            <input
              type="text"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Cari nama, NIK, NIP, jabatan..."
              className="w-60 rounded-xl border border-slate-200 bg-slate-50 py-2 pl-9 pr-3 text-xs outline-none focus:border-[#0066FF] dark:border-white/10 dark:bg-white/5"
            />
          </div>
          <select
            value={statusFilter}
            onChange={(e) => setStatusFilter(e.target.value as typeof statusFilter)}
            className="rounded-xl border border-slate-200 bg-slate-50 px-3 py-2 text-xs font-semibold outline-none dark:border-white/10 dark:bg-white/5"
          >
            <option value="Semua">Status: Semua</option>
            <option value="Aktif">Aktif</option>
            <option value="Tidak Aktif">Tidak Aktif</option>
          </select>
          {(search || statusFilter !== "Semua") && (
            <button
              type="button"
              onClick={() => {
                setSearch("");
                setStatusFilter("Semua");
              }}
              className="inline-flex items-center gap-1 rounded-xl border border-slate-200 px-3 py-2 text-xs font-bold text-slate-600 hover:bg-slate-50"
            >
              <RotateCcw className="h-3.5 w-3.5" />
              Reset Filter
            </button>
          )}
        </div>

        <div className="flex flex-wrap items-center gap-2">
          {isSuperAdmin && (
            <button
              type="button"
              onClick={() => {
                const init: Record<string, { pokok: string; tj: string }> = {};
                karyawan.forEach((k) => {
                  init[k.nip] = { pokok: String(k.gajiPokok), tj: String(k.tunjanganJabatan) };
                });
                setBulkDraft(init);
                setShowBulkGaji((p) => !p);
              }}
              className="rounded-xl border border-slate-200 bg-slate-50 px-3.5 py-2 text-xs font-bold text-slate-700 hover:bg-slate-100 dark:border-white/10 dark:bg-white/5 dark:text-slate-200"
            >
              Input Gaji Masal
            </button>
          )}
          <button
            type="button"
            onClick={() => setShowAddModal(true)}
            className="inline-flex items-center gap-1.5 rounded-xl bg-[#0066FF] px-3.5 py-2 text-xs font-bold text-white shadow-sm hover:bg-blue-700"
          >
            <UserPlus className="h-3.5 w-3.5" />
            Tambah Karyawan
          </button>
        </div>
      </div>

      {/* 8-Column Employee Table matching data-karyawan.php */}
      <div className="overflow-hidden rounded-2xl border border-slate-200/80 bg-white shadow-sm dark:border-white/10 dark:bg-[#131822]">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-slate-200 bg-slate-50/70 text-slate-500 dark:border-white/10 dark:bg-white/[0.02]">
              <tr>
                <th className="px-3.5 py-3 font-semibold">NIK</th>
                <th className="px-3.5 py-3 font-semibold">Nama Karyawan</th>
                <th className="px-3.5 py-3 font-semibold">Jabatan</th>
                <th className="px-3.5 py-3 font-semibold">Tgl. Masuk</th>
                <th className="px-3.5 py-3 font-semibold">No. Handphone</th>
                <th className="px-3.5 py-3 font-semibold">Email</th>
                <th className="px-3.5 py-3 font-semibold">Status</th>
                <th className="px-3.5 py-3 text-right font-semibold">Aksi</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100 dark:divide-white/5">
              {filtered.map((k) => {
                const waDigits = k.noHp.replace(/^0/, "62").replace(/\D/g, "");
                return (
                  <tr key={k.nip} className="hover:bg-slate-50/70 dark:hover:bg-white/[0.02]">
                    <td className="px-3.5 py-3 font-mono font-bold text-slate-700 dark:text-slate-200">{k.nik}</td>
                    <td className="px-3.5 py-3">
                      <div className="flex items-center gap-2.5">
                        {/* eslint-disable-next-line @next/next/no-img-element */}
                        <img
                          src={k.pasPhoto || makeAvatarSvg(k.nama.slice(0, 2).toUpperCase())}
                          alt={k.nama}
                          className="h-9 w-9 rounded-full object-cover"
                        />
                        <div>
                          <p className="font-bold text-slate-900 dark:text-white">{k.nama}</p>
                          <p className="text-[11px] text-slate-400">NIP {k.nip}</p>
                        </div>
                      </div>
                    </td>
                    <td className="px-3.5 py-3">
                      <span className="rounded-lg bg-slate-100 px-2 py-0.5 font-semibold text-slate-700 dark:bg-white/10 dark:text-slate-300">
                        {k.jabatan}
                      </span>
                    </td>
                    <td className="px-3.5 py-3 text-slate-500">{k.tglMasuk}</td>
                    <td className="px-3.5 py-3">
                      <a
                        href={`https://api.whatsapp.com/send?phone=${waDigits}`}
                        target="_blank"
                        rel="noreferrer"
                        className="inline-flex items-center gap-1 font-semibold text-emerald-600 hover:underline dark:text-emerald-400"
                      >
                        <MessageCircle className="h-3 w-3" />
                        {k.noHp}
                      </a>
                    </td>
                    <td className="px-3.5 py-3">
                      <a href={`mailto:${k.email}`} className="text-blue-600 hover:underline dark:text-sky-400">
                        {k.email}
                      </a>
                    </td>
                    <td className="px-3.5 py-3">
                      <button
                        type="button"
                        onClick={() =>
                          setKaryawan((prev) =>
                            prev.map((row) =>
                              row.nip === k.nip
                                ? { ...row, status: row.status === "Aktif" ? "Tidak Aktif" : "Aktif" }
                                : row
                            )
                          )
                        }
                        className={`rounded-full px-2.5 py-0.5 text-[11px] font-bold ${
                          k.status === "Aktif" ? "bg-emerald-50 text-emerald-700" : "bg-slate-200 text-slate-600"
                        }`}
                      >
                        {k.status}
                      </button>
                    </td>
                    <td className="px-3.5 py-3">
                      <div className="flex justify-end gap-1.5">
                        <button
                          type="button"
                          onClick={() => openAccountModal(k)}
                          title="Kelola Akun Login"
                          className="rounded-lg border border-amber-200 bg-amber-50 p-1.5 text-amber-700 hover:bg-amber-100 dark:border-amber-500/20 dark:bg-amber-500/10"
                        >
                          <KeyRound className="h-3.5 w-3.5" />
                        </button>
                        <button
                          type="button"
                          onClick={() => openProfileModal(k, false)}
                          title="Lihat Profil Lengkap"
                          className="rounded-lg border border-blue-200 bg-blue-50 p-1.5 text-[#0066FF] hover:bg-blue-100 dark:border-blue-500/20 dark:bg-blue-500/10"
                        >
                          <Eye className="h-3.5 w-3.5" />
                        </button>
                        <button
                          type="button"
                          onClick={() => {
                            if (window.confirm(`Nonaktifkan / hapus karyawan ${k.nama}?`)) {
                              setKaryawan((prev) => prev.filter((row) => row.nip !== k.nip));
                              setBanner(`Karyawan ${k.nama} telah dihapus dari daftar aktif.`);
                            }
                          }}
                          title="Hapus Karyawan"
                          className="rounded-lg border border-rose-200 bg-rose-50 p-1.5 text-rose-600 hover:bg-rose-100 dark:border-rose-500/20 dark:bg-rose-500/10"
                        >
                          <Trash2 className="h-3.5 w-3.5" />
                        </button>
                      </div>
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      </div>

      {/* Modal 1: Tambah Karyawan Baru (FULL FIELDS matching data-karyawan-baru.php) */}
      {showAddModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4 backdrop-blur-sm">
          <form
            onSubmit={handleAddEmployee}
            className="max-h-[90vh] w-full max-w-3xl overflow-y-auto rounded-2xl border border-slate-200 bg-white p-6 shadow-2xl dark:border-white/10 dark:bg-[#131822]"
          >
            <div className="mb-4 flex items-center justify-between border-b border-slate-100 pb-3 dark:border-white/10">
              <div>
                <h3 className="text-base font-bold text-slate-900 dark:text-white">
                  Tambah Data Karyawan Baru
                </h3>
                <p className="text-xs text-slate-500">Lengkapi seluruh data identitas, kepegawaian, bank & dokumen.</p>
              </div>
              <button type="button" onClick={() => setShowAddModal(false)} className="rounded-lg p-1 text-slate-400 hover:bg-slate-100">
                <X className="h-4 w-4" />
              </button>
            </div>

            <div className="space-y-5 text-xs">
              <div>
                <p className="mb-2 font-bold uppercase tracking-wider text-[#0066FF]">1. Data Pribadi & Identitas</p>
                <div className="grid gap-3 sm:grid-cols-2">
                  <label className="block font-semibold text-slate-600 sm:col-span-2">
                    Nama Lengkap *
                    <input
                      required
                      value={newForm.nama}
                      onChange={(e) => setNewForm((p) => ({ ...p, nama: e.target.value }))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="block font-semibold text-slate-600">
                    Tempat Lahir
                    <input
                      value={newForm.tempatLahir}
                      onChange={(e) => setNewForm((p) => ({ ...p, tempatLahir: e.target.value }))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="block font-semibold text-slate-600">
                    Tanggal Lahir
                    <input
                      type="date"
                      value={newForm.tglLahir}
                      onChange={(e) => setNewForm((p) => ({ ...p, tglLahir: e.target.value }))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="block font-semibold text-slate-600">
                    Nomor KTP (16 Digit)
                    <input
                      value={newForm.noKtp}
                      onChange={(e) => setNewForm((p) => ({ ...p, noKtp: e.target.value }))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 font-mono dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="block font-semibold text-slate-600">
                    Email
                    <input
                      type="email"
                      value={newForm.email}
                      onChange={(e) => setNewForm((p) => ({ ...p, email: e.target.value }))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="block font-semibold text-slate-600 sm:col-span-2">
                    Alamat Lengkap
                    <textarea
                      rows={2}
                      value={newForm.alamat}
                      onChange={(e) => setNewForm((p) => ({ ...p, alamat: e.target.value }))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                </div>
              </div>

              <div>
                <p className="mb-2 font-bold uppercase tracking-wider text-[#0066FF]">2. Kontak & Kepegawaian</p>
                <div className="grid gap-3 sm:grid-cols-3">
                  <label className="block font-semibold text-slate-600">
                    No. Handphone (WA)
                    <input
                      value={newForm.noHp}
                      onChange={(e) => setNewForm((p) => ({ ...p, noHp: e.target.value }))}
                      placeholder="0812..."
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="block font-semibold text-slate-600">
                    No. Telepon Rumah
                    <input
                      value={newForm.noTelepon}
                      onChange={(e) => setNewForm((p) => ({ ...p, noTelepon: e.target.value }))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="block font-semibold text-slate-600">
                    Tanggal Masuk *
                    <input
                      type="date"
                      value={newForm.tglMasuk}
                      onChange={(e) => setNewForm((p) => ({ ...p, tglMasuk: e.target.value }))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="block font-semibold text-slate-600">
                    NIK *
                    <input
                      value={newForm.nik}
                      onChange={(e) => setNewForm((p) => ({ ...p, nik: e.target.value }))}
                      placeholder="1099"
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 font-mono dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="block font-semibold text-slate-600">
                    NIP
                    <input
                      value={newForm.nip}
                      onChange={(e) => setNewForm((p) => ({ ...p, nip: e.target.value }))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 font-mono dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="block font-semibold text-slate-600">
                    PIN Absen *
                    <input
                      value={newForm.pinAbsen}
                      onChange={(e) => setNewForm((p) => ({ ...p, pinAbsen: e.target.value }))}
                      placeholder="PIN mesin absen"
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 font-mono dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="block font-semibold text-slate-600 sm:col-span-2">
                    Jabatan
                    <input
                      value={newForm.jabatan}
                      onChange={(e) => setNewForm((p) => ({ ...p, jabatan: e.target.value }))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="block font-semibold text-slate-600">
                    Shift Default
                    <select
                      value={newForm.shifting}
                      onChange={(e) => setNewForm((p) => ({ ...p, shifting: e.target.value }))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    >
                      {SHIFT_LIST.map((s) => (
                        <option key={s.code} value={s.code}>
                          {s.code} — {s.shortLabel}
                        </option>
                      ))}
                    </select>
                  </label>
                </div>
              </div>

              <div>
                <p className="mb-2 font-bold uppercase tracking-wider text-[#0066FF]">3. Rekening Bank & Finansial</p>
                <div className="grid gap-3 sm:grid-cols-3">
                  <label className="block font-semibold text-slate-600">
                    Nama Bank
                    <select
                      value={newForm.namaBank}
                      onChange={(e) => setNewForm((p) => ({ ...p, namaBank: e.target.value }))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    >
                      {BANK_OPTIONS.map((b) => (
                        <option key={b} value={b}>
                          {b}
                        </option>
                      ))}
                    </select>
                  </label>
                  <label className="block font-semibold text-slate-600">
                    Nomor Rekening
                    <input
                      value={newForm.noRekening}
                      onChange={(e) => setNewForm((p) => ({ ...p, noRekening: e.target.value }))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 font-mono dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="block font-semibold text-slate-600">
                    Atas Nama Rekening
                    <input
                      value={newForm.pemilikRekening}
                      onChange={(e) => setNewForm((p) => ({ ...p, pemilikRekening: e.target.value }))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  {isSuperAdmin && (
                    <>
                      <label className="block font-semibold text-slate-600">
                        Gaji Pokok
                        <input
                          type="number"
                          value={newForm.gajiPokok}
                          onChange={(e) => setNewForm((p) => ({ ...p, gajiPokok: e.target.value }))}
                          className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                        />
                      </label>
                      <label className="block font-semibold text-slate-600">
                        Tunjangan Jabatan
                        <input
                          type="number"
                          value={newForm.tunjanganJabatan}
                          onChange={(e) => setNewForm((p) => ({ ...p, tunjanganJabatan: e.target.value }))}
                          className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                        />
                      </label>
                      <label className="block font-semibold text-slate-600">
                        Jenis Gaji
                        <select
                          value={newForm.jenisGaji}
                          onChange={(e) => setNewForm((p) => ({ ...p, jenisGaji: e.target.value as "bulanan" | "mingguan" }))}
                          className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                        >
                          <option value="bulanan">Bulanan</option>
                          <option value="mingguan">Mingguan</option>
                        </select>
                      </label>
                    </>
                  )}
                </div>
              </div>

              <div>
                <p className="mb-2 font-bold uppercase tracking-wider text-[#0066FF]">4. Unggah Dokumen</p>
                <div className="grid gap-3 sm:grid-cols-2">
                  <label className="block rounded-xl border border-dashed border-slate-300 p-3 font-semibold text-slate-600 dark:border-white/15">
                    Pas Photo (JPG/PNG)
                    <input
                      type="file"
                      accept="image/*"
                      onChange={(e) =>
                        readFileAsUrl(e.target.files?.[0], (url) => setNewForm((p) => ({ ...p, pasPhoto: url })))
                      }
                      className="mt-2 block w-full text-[11px]"
                    />
                  </label>
                  <label className="block rounded-xl border border-dashed border-slate-300 p-3 font-semibold text-slate-600 dark:border-white/15">
                    Gambar Scan KTP
                    <input
                      type="file"
                      accept="image/*"
                      onChange={(e) =>
                        readFileAsUrl(e.target.files?.[0], (url) => setNewForm((p) => ({ ...p, gambarKtp: url })))
                      }
                      className="mt-2 block w-full text-[11px]"
                    />
                  </label>
                </div>
              </div>
            </div>

            <div className="mt-5 flex justify-end gap-2 border-t border-slate-100 pt-4 dark:border-white/10">
              <button
                type="button"
                onClick={() => setShowAddModal(false)}
                className="rounded-xl border border-slate-200 px-4 py-2 text-xs font-bold text-slate-600"
              >
                Batal
              </button>
              <button
                type="submit"
                className="rounded-xl bg-[#0066FF] px-4 py-2 text-xs font-bold text-white"
              >
                Simpan Karyawan
              </button>
            </div>
          </form>
        </div>
      )}

      {/* Modal 2: Kelola Akun Login & Reset Password */}
      {acctTarget && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4 backdrop-blur-sm">
          <form
            onSubmit={handleSaveAccount}
            className="w-full max-w-md rounded-2xl border border-slate-200 bg-white p-6 shadow-2xl dark:border-white/10 dark:bg-[#131822]"
          >
            <div className="flex items-center justify-between">
              <h3 className="text-base font-bold text-slate-900 dark:text-white">Kelola Akun Login</h3>
              <button type="button" onClick={() => setAccountModalNip(null)} className="text-slate-400">
                <X className="h-4 w-4" />
              </button>
            </div>
            <div className="mt-3 flex items-center justify-between rounded-xl border border-blue-200 bg-blue-50/70 p-3 text-xs dark:border-blue-500/20 dark:bg-blue-500/10">
              <div>
                <p className="font-bold text-slate-900 dark:text-white">{acctTarget.nama}</p>
                <p className="text-[11px] text-slate-500">
                  NIK {acctTarget.nik} · NIP {acctTarget.nip}
                </p>
              </div>
              <span
                className={`rounded-full px-2.5 py-0.5 text-[11px] font-bold ${
                  acctTarget.username ? "bg-emerald-100 text-emerald-700" : "bg-amber-100 text-amber-700"
                }`}
              >
                {acctTarget.username ? "Akun Aktif" : "Belum Ada Akun"}
              </span>
            </div>

            <div className="mt-4 space-y-3 text-xs">
              <label className="block font-semibold text-slate-600">
                Username Login
                <input
                  required
                  value={acctUser}
                  onChange={(e) => setAcctUser(e.target.value)}
                  className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                />
              </label>
              <label className="block font-semibold text-slate-600">
                Password Baru (opsional saat reset)
                <input
                  type="password"
                  value={acctPass}
                  onChange={(e) => setAcctPass(e.target.value)}
                  placeholder="Minimal 6 karakter"
                  className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                />
              </label>
              <label className="block font-semibold text-slate-600">
                Role Hak Akses
                <select
                  value={acctRole}
                  onChange={(e) => setAcctRole(e.target.value as "karyawan" | "admin")}
                  className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                >
                  <option value="karyawan">Karyawan</option>
                  <option value="admin">Admin HRD</option>
                </select>
              </label>
            </div>
            <div className="mt-5 flex justify-end gap-2">
              <button
                type="button"
                onClick={() => setAccountModalNip(null)}
                className="rounded-xl border border-slate-200 px-4 py-2 text-xs font-bold text-slate-600"
              >
                Batal
              </button>
              <button type="submit" className="rounded-xl bg-[#0066FF] px-4 py-2 text-xs font-bold text-white">
                Simpan Akun
              </button>
            </div>
          </form>
        </div>
      )}

      {/* Modal 3: LENGKAP Detail & Edit Profil Karyawan (view-profile-karyawan.php + edit-profile-karyawan.php) */}
      {activeProfile && editDraft && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/55 p-4 backdrop-blur-sm">
          <div className="max-h-[92vh] w-full max-w-4xl overflow-y-auto rounded-2xl border border-slate-200 bg-white p-6 shadow-2xl dark:border-white/10 dark:bg-[#131822]">
            <div className="flex flex-wrap items-center justify-between gap-3 border-b border-slate-100 pb-4 dark:border-white/10">
              <div className="flex items-center gap-3">
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img
                  src={editDraft.pasPhoto || makeAvatarSvg(editDraft.nama.slice(0, 2).toUpperCase())}
                  alt={editDraft.nama}
                  className="h-14 w-14 rounded-2xl object-cover shadow-sm"
                />
                <div>
                  <div className="flex flex-wrap items-center gap-2">
                    <h3 className="text-base font-extrabold text-slate-900 dark:text-white">
                      {profileEditMode ? `Edit Profil: ${activeProfile.nama}` : activeProfile.nama}
                    </h3>
                    <span className="rounded-full bg-blue-50 px-2.5 py-0.5 text-[11px] font-bold text-[#0066FF]">
                      {activeProfile.jabatan}
                    </span>
                    <span
                      className={`rounded-full px-2 py-0.5 text-[10px] font-bold ${
                        activeProfile.status === "Aktif" ? "bg-emerald-50 text-emerald-700" : "bg-slate-200 text-slate-600"
                      }`}
                    >
                      {activeProfile.status}
                    </span>
                  </div>
                  <p className="mt-0.5 text-xs text-slate-500">
                    NIK {activeProfile.nik} • NIP {activeProfile.nip} • PIN Absen {activeProfile.pinAbsen}
                  </p>
                </div>
              </div>

              <div className="flex items-center gap-2">
                <button
                  type="button"
                  onClick={() => {
                    setEditDraft({ ...activeProfile });
                    setProfileEditMode((p) => !p);
                  }}
                  className={`inline-flex items-center gap-1.5 rounded-xl px-3.5 py-2 text-xs font-bold ${
                    profileEditMode
                      ? "border border-slate-200 text-slate-600"
                      : "bg-[#0066FF] text-white"
                  }`}
                >
                  <Edit3 className="h-3.5 w-3.5" />
                  {profileEditMode ? "Mode Lihat" : "Edit Profil"}
                </button>
                <button
                  type="button"
                  onClick={() => setProfileModalNip(null)}
                  className="rounded-lg p-1.5 text-slate-400 hover:bg-slate-100"
                >
                  <X className="h-4 w-4" />
                </button>
              </div>
            </div>

            {!profileEditMode ? (
              /* VIEW MODE (view-profile-karyawan.php 100%) */
              <div className="mt-5 grid gap-4 md:grid-cols-2">
                {/* Data Diri & Identitas */}
                <div className="rounded-xl border border-slate-200/80 bg-slate-50/70 p-4 text-xs dark:border-white/10 dark:bg-white/5">
                  <p className="mb-3 font-bold uppercase tracking-wider text-slate-400">Data Diri & Identitas</p>
                  <div className="grid grid-cols-2 gap-3">
                    <div>
                      <p className="text-slate-400">Nama Lengkap</p>
                      <p className="font-bold text-slate-900 dark:text-white">{activeProfile.nama}</p>
                    </div>
                    <div>
                      <p className="text-slate-400">NIK / PIN Absen</p>
                      <p className="font-mono font-bold text-slate-900 dark:text-white">
                        {activeProfile.nik} / PIN {activeProfile.pinAbsen}
                      </p>
                    </div>
                    <div>
                      <p className="text-slate-400">Tempat, Tgl Lahir</p>
                      <p className="font-semibold">{activeProfile.tempatLahir}, {activeProfile.tglLahir}</p>
                    </div>
                    <div>
                      <p className="text-slate-400">Nomor KTP (Klik Preview)</p>
                      <button
                        type="button"
                        onClick={() =>
                          setLightboxImg({
                            src:
                              activeProfile.gambarKtp ||
                              makeKtpPreviewSvg(activeProfile.nama, activeProfile.noKtp, activeProfile.alamat),
                            title: `Scan KTP — ${activeProfile.nama}`,
                            subtitle: `NIK KTP: ${activeProfile.noKtp}`,
                          })
                        }
                        className="inline-flex items-center gap-1 font-mono font-bold text-[#0066FF] hover:underline"
                      >
                        <FileImage className="h-3.5 w-3.5" />
                        {activeProfile.noKtp}
                      </button>
                    </div>
                    <div className="col-span-2">
                      <p className="text-slate-400">Alamat Lengkap</p>
                      <p className="font-semibold text-slate-800 dark:text-slate-200">{activeProfile.alamat}</p>
                    </div>
                  </div>
                </div>

                {/* Kontak & Akun Login */}
                <div className="space-y-4">
                  <div className="rounded-xl border border-slate-200/80 bg-slate-50/70 p-4 text-xs dark:border-white/10 dark:bg-white/5">
                    <p className="mb-3 font-bold uppercase tracking-wider text-slate-400">Kontak & Kepegawaian</p>
                    <div className="grid grid-cols-2 gap-3">
                      <div>
                        <p className="text-slate-400">WhatsApp / Handphone</p>
                        <a
                          href={`https://api.whatsapp.com/send?phone=${activeProfile.noHp.replace(/^0/, "62")}`}
                          target="_blank"
                          rel="noreferrer"
                          className="font-bold text-emerald-600 hover:underline"
                        >
                          {activeProfile.noHp}
                        </a>
                      </div>
                      <div>
                        <p className="text-slate-400">Email</p>
                        <a href={`mailto:${activeProfile.email}`} className="font-semibold text-[#0066FF] hover:underline">
                          {activeProfile.email}
                        </a>
                      </div>
                      <div>
                        <p className="text-slate-400">Tanggal Masuk & Shift</p>
                        <p className="font-semibold">
                          {activeProfile.tglMasuk} • Shift {activeProfile.shifting}
                        </p>
                      </div>
                      <div>
                        <p className="text-slate-400">Rekening Bank</p>
                        <p className="font-bold text-slate-900 dark:text-white">
                          {activeProfile.namaBank} · {activeProfile.noRekening}
                        </p>
                        <p className="text-[11px] text-slate-500">a.n. {activeProfile.pemilikRekening}</p>
                      </div>
                    </div>
                  </div>

                  <div className="flex items-center justify-between rounded-xl border border-slate-200/80 bg-slate-50/70 p-4 text-xs dark:border-white/10 dark:bg-white/5">
                    <div>
                      <p className="font-bold uppercase tracking-wider text-slate-400">Akun Login & Keamanan</p>
                      <p className="mt-1 font-bold text-slate-900 dark:text-white">
                        Username: {activeProfile.username || "(Belum Terdaftar)"} · Role: {activeProfile.roleAccount.toUpperCase()}
                      </p>
                    </div>
                    <button
                      type="button"
                      onClick={() => openAccountModal(activeProfile)}
                      className="rounded-lg border border-amber-200 bg-amber-50 px-3 py-1.5 text-[11px] font-bold text-amber-700"
                    >
                      Reset Password / Ubah Akun
                    </button>
                  </div>
                </div>

                {/* Informasi Finansial — Hanya tampil untuk Super Admin sesuai PHP view-profile-karyawan.php */}
                {isSuperAdmin ? (
                  <div className="rounded-xl border border-blue-200/80 bg-blue-50/40 p-4 text-xs dark:border-blue-500/20 dark:bg-blue-500/5 md:col-span-2">
                    <div className="mb-3 flex items-center justify-between">
                      <p className="font-bold text-[#0066FF]">Informasi Finansial (Khusus Super Admin)</p>
                      <span className="rounded-full bg-blue-100 px-2.5 py-0.5 text-[10px] font-bold text-[#0066FF]">
                        Jenis Pembayaran: {activeProfile.jenisGaji.toUpperCase()}
                      </span>
                    </div>
                    <div className="grid gap-3 sm:grid-cols-4">
                      <div className="rounded-lg bg-white p-3 dark:bg-slate-900">
                        <p className="text-[11px] text-slate-400">Gaji Pokok</p>
                        <p className="mt-0.5 font-extrabold text-slate-900 dark:text-white">
                          {formatIDR(activeProfile.gajiPokok)}
                        </p>
                      </div>
                      <div className="rounded-lg bg-white p-3 dark:bg-slate-900">
                        <p className="text-[11px] text-slate-400">Tunjangan Jabatan</p>
                        <p className="mt-0.5 font-extrabold text-slate-900 dark:text-white">
                          {formatIDR(activeProfile.tunjanganJabatan)}
                        </p>
                      </div>
                      <div className="rounded-lg bg-white p-3 dark:bg-slate-900">
                        <p className="text-[11px] text-slate-400">Tunjangan Masa Kerja</p>
                        <p className="mt-0.5 font-extrabold text-emerald-600">
                          {formatIDR(activeProfile.tunjanganMasaKerja || estimateTunjanganMasaKerja(activeProfile.tglMasuk))}
                        </p>
                      </div>
                      <div className="rounded-lg bg-white p-3 dark:bg-slate-900">
                        <p className="text-[11px] text-slate-400">Gaji Minggu ke-2</p>
                        <p className="mt-0.5 font-extrabold text-slate-900 dark:text-white">
                          {formatIDR(activeProfile.gajiMingguan)}
                        </p>
                      </div>
                    </div>
                  </div>
                ) : (
                  <div className="flex items-center gap-2 rounded-xl border border-slate-200 bg-slate-50 px-4 py-3 text-xs text-slate-500 md:col-span-2">
                    <Lock className="h-4 w-4 text-slate-400" />
                    Informasi Finansial (Gaji Pokok & Tunjangan) hanya dapat diakses oleh Super Admin (Owner).
                  </div>
                )}
              </div>
            ) : (
              /* EDIT MODE (edit-profile-karyawan.php 100%) */
              <form onSubmit={handleSaveProfileChanges} className="mt-5 space-y-5 text-xs">
                <div className="grid gap-3 sm:grid-cols-3">
                  <label className="font-semibold text-slate-600 sm:col-span-2">
                    Nama Lengkap
                    <input
                      value={editDraft.nama}
                      onChange={(e) => setEditDraft((p) => (p ? { ...p, nama: e.target.value } : p))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="font-semibold text-slate-600">
                    NIK
                    <input
                      value={editDraft.nik}
                      onChange={(e) => setEditDraft((p) => (p ? { ...p, nik: e.target.value } : p))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 font-mono dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="font-semibold text-slate-600">
                    Tempat Lahir
                    <input
                      value={editDraft.tempatLahir}
                      onChange={(e) => setEditDraft((p) => (p ? { ...p, tempatLahir: e.target.value } : p))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="font-semibold text-slate-600">
                    Tanggal Lahir
                    <input
                      type="date"
                      value={editDraft.tglLahir}
                      onChange={(e) => setEditDraft((p) => (p ? { ...p, tglLahir: e.target.value } : p))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="font-semibold text-slate-600">
                    Nomor KTP
                    <input
                      value={editDraft.noKtp}
                      onChange={(e) => setEditDraft((p) => (p ? { ...p, noKtp: e.target.value } : p))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 font-mono dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="font-semibold text-slate-600">
                    No. Handphone
                    <input
                      value={editDraft.noHp}
                      onChange={(e) => setEditDraft((p) => (p ? { ...p, noHp: e.target.value } : p))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="font-semibold text-slate-600">
                    Email
                    <input
                      type="email"
                      value={editDraft.email}
                      onChange={(e) => setEditDraft((p) => (p ? { ...p, email: e.target.value } : p))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="font-semibold text-slate-600">
                    Jabatan
                    <input
                      value={editDraft.jabatan}
                      onChange={(e) => setEditDraft((p) => (p ? { ...p, jabatan: e.target.value } : p))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="font-semibold text-slate-600">
                    Tanggal Masuk
                    <input
                      type="date"
                      value={editDraft.tglMasuk}
                      onChange={(e) => setEditDraft((p) => (p ? { ...p, tglMasuk: e.target.value } : p))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="font-semibold text-slate-600 sm:col-span-2">
                    Alamat Lengkap
                    <input
                      value={editDraft.alamat}
                      onChange={(e) => setEditDraft((p) => (p ? { ...p, alamat: e.target.value } : p))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="font-semibold text-slate-600">
                    Nama Bank
                    <select
                      value={editDraft.namaBank}
                      onChange={(e) => setEditDraft((p) => (p ? { ...p, namaBank: e.target.value } : p))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    >
                      {BANK_OPTIONS.map((b) => (
                        <option key={b} value={b}>
                          {b}
                        </option>
                      ))}
                    </select>
                  </label>
                  <label className="font-semibold text-slate-600">
                    Nomor Rekening
                    <input
                      value={editDraft.noRekening}
                      onChange={(e) => setEditDraft((p) => (p ? { ...p, noRekening: e.target.value } : p))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 font-mono dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="font-semibold text-slate-600">
                    Atas Nama Rekening
                    <input
                      value={editDraft.pemilikRekening}
                      onChange={(e) => setEditDraft((p) => (p ? { ...p, pemilikRekening: e.target.value } : p))}
                      className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                    />
                  </label>
                  <label className="font-semibold text-slate-600">
                    Ganti Gambar Scan KTP
                    <input
                      type="file"
                      accept="image/*"
                      onChange={(e) =>
                        readFileAsUrl(e.target.files?.[0], (url) =>
                          setEditDraft((p) => (p ? { ...p, gambarKtp: url } : p))
                        )
                      }
                      className="mt-1 block w-full text-[11px]"
                    />
                  </label>
                </div>

                {isSuperAdmin && (
                  <div className="rounded-xl border border-blue-200 bg-blue-50/40 p-4 dark:border-blue-500/20 dark:bg-blue-500/5">
                    <p className="mb-3 font-bold text-[#0066FF]">Edit Informasi Finansial (Super Admin)</p>
                    <div className="grid gap-3 sm:grid-cols-4">
                      <label className="font-semibold text-slate-600">
                        Gaji Pokok
                        <input
                          type="number"
                          value={editDraft.gajiPokok}
                          onChange={(e) =>
                            setEditDraft((p) => (p ? { ...p, gajiPokok: Number(e.target.value) || 0 } : p))
                          }
                          className="mt-1 w-full rounded-xl border border-slate-200 bg-white px-3 py-2 dark:border-white/10 dark:bg-slate-900"
                        />
                      </label>
                      <label className="font-semibold text-slate-600">
                        Tunjangan Jabatan
                        <input
                          type="number"
                          value={editDraft.tunjanganJabatan}
                          onChange={(e) =>
                            setEditDraft((p) => (p ? { ...p, tunjanganJabatan: Number(e.target.value) || 0 } : p))
                          }
                          className="mt-1 w-full rounded-xl border border-slate-200 bg-white px-3 py-2 dark:border-white/10 dark:bg-slate-900"
                        />
                      </label>
                      <label className="font-semibold text-slate-600">
                        Gaji Minggu ke-2
                        <input
                          type="number"
                          value={editDraft.gajiMingguan}
                          onChange={(e) =>
                            setEditDraft((p) => (p ? { ...p, gajiMingguan: Number(e.target.value) || 0 } : p))
                          }
                          className="mt-1 w-full rounded-xl border border-slate-200 bg-white px-3 py-2 dark:border-white/10 dark:bg-slate-900"
                        />
                      </label>
                      <label className="font-semibold text-slate-600">
                        Jenis Pembayaran
                        <select
                          value={editDraft.jenisGaji}
                          onChange={(e) =>
                            setEditDraft((p) =>
                              p ? { ...p, jenisGaji: e.target.value as "bulanan" | "mingguan" } : p
                            )
                          }
                          className="mt-1 w-full rounded-xl border border-slate-200 bg-white px-3 py-2 dark:border-white/10 dark:bg-slate-900"
                        >
                          <option value="bulanan">Bulanan</option>
                          <option value="mingguan">Mingguan</option>
                        </select>
                      </label>
                    </div>
                  </div>
                )}

                <div className="flex justify-end gap-2">
                  <button
                    type="button"
                    onClick={() => {
                      setEditDraft({ ...activeProfile });
                      setProfileEditMode(false);
                    }}
                    className="rounded-xl border border-slate-200 px-4 py-2 font-bold text-slate-600"
                  >
                    Batal
                  </button>
                  <button
                    type="submit"
                    className="inline-flex items-center gap-1.5 rounded-xl bg-[#0066FF] px-4 py-2 font-bold text-white"
                  >
                    <Save className="h-3.5 w-3.5" />
                    Simpan Perubahan
                  </button>
                </div>
              </form>
            )}
          </div>
        </div>
      )}

      <LightboxImageModal
        src={lightboxImg?.src || null}
        title={lightboxImg?.title || ""}
        subtitle={lightboxImg?.subtitle}
        onClose={() => setLightboxImg(null)}
      />
    </div>
  );
}

// ============================================================
// 3. KALENDER KERJA & UCAPAN ULANG TAHUN (kalender_kerja.php)
// ============================================================
export function KalenderAndBirthdayView({
  events,
  setEvents,
  wishes,
  setWishes,
  karyawan,
}: {
  events: CalendarEventItem[];
  setEvents: React.Dispatch<React.SetStateAction<CalendarEventItem[]>>;
  wishes: BirthdayWishRow[];
  setWishes: React.Dispatch<React.SetStateAction<BirthdayWishRow[]>>;
  karyawan?: KaryawanRow[];
}) {
  const [viewMonth, setViewMonth] = useState(11); // 0-indexed (11 = Des 2026)
  const [viewYear, setViewYear] = useState(2026);
  const [calMode, setCalMode] = useState<"month" | "list">("month");

  const [eventModal, setEventModal] = useState<{
    mode: "add" | "edit";
    id?: string;
    date: string;
    title: string;
    type: "libur" | "acara";
  } | null>(null);

  const [wishModalTarget, setWishModalTarget] = useState<string | null>(null);
  const [wishText, setWishText] = useState("");
  const [celebrateBanner, setCelebrateBanner] = useState(false);

  const birthdayEmployees = useMemo(() => {
    const list = (karyawan || []).filter((k) => {
      const m = Number(k.tglLahir.split("-")[1]) - 1;
      const d = Number(k.tglLahir.split("-")[2]);
      return m === viewMonth && d === 16;
    });
    return list.length
      ? list
      : [
          {
            nip: "2026041",
            nama: "Budi Santoso",
            jabatan: "Staff Operasional",
            tglLahir: "1997-12-16",
            pasPhoto: makeAvatarSvg("BS"),
          } as KaryawanRow,
        ];
  }, [karyawan, viewMonth]);

  const monthPrefix = `${viewYear}-${String(viewMonth + 1).padStart(2, "0")}`;
  const daysInMonth = new Date(viewYear, viewMonth + 1, 0).getDate();
  const firstDayDow = new Date(viewYear, viewMonth, 1).getDay(); // 0=Sun

  const monthEvents = useMemo(() => {
    const base = events.filter((e) => e.date.startsWith(monthPrefix));
    return base;
  }, [events, monthPrefix]);

  const prevMonth = () => {
    if (viewMonth === 0) {
      setViewMonth(11);
      setViewYear((y) => y - 1);
    } else setViewMonth((m) => m - 1);
  };
  const nextMonth = () => {
    if (viewMonth === 11) {
      setViewMonth(0);
      setViewYear((y) => y + 1);
    } else setViewMonth((m) => m + 1);
  };

  const handleSaveEvent = (e: React.FormEvent) => {
    e.preventDefault();
    if (!eventModal || !eventModal.title.trim()) return;
    const dayNum = Number(eventModal.date.split("-")[2]) || 1;
    if (eventModal.mode === "add") {
      setEvents((p) => [
        ...p,
        {
          id: "e-" + Date.now(),
          date: eventModal.date,
          dayNum,
          title: eventModal.title.trim(),
          type: eventModal.type,
        },
      ]);
    } else if (eventModal.id) {
      setEvents((p) =>
        p.map((ev) =>
          ev.id === eventModal.id
            ? { ...ev, date: eventModal.date, dayNum, title: eventModal.title.trim(), type: eventModal.type }
            : ev
        )
      );
    }
    setEventModal(null);
  };

  const submitWish = (text: string) => {
    if (!text.trim()) return;
    setWishes((p) => [
      {
        id: Date.now(),
        pengirim: "Admin HRD",
        jabatan: "Human Resources",
        targetNama: wishModalTarget || birthdayEmployees[0]?.nama,
        pesan: text.trim(),
        waktu: "Baru saja",
      },
      ...p,
    ]);
    setWishText("");
    setWishModalTarget(null);
    setCelebrateBanner(true);
    setTimeout(() => setCelebrateBanner(false), 3500);
  };

  return (
    <div className="space-y-5">
      {/* Multi-Employee Birthday Zone */}
      <div className="rounded-2xl border border-amber-200/80 bg-gradient-to-r from-amber-50 to-orange-50/70 p-5 dark:border-amber-500/20 dark:from-amber-500/10 dark:to-orange-500/5">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex items-center gap-2">
            <Cake className="h-5 w-5 text-amber-600" />
            <h3 className="text-sm font-extrabold text-amber-950 dark:text-amber-200">
              Yang Berulang Tahun ({birthdayEmployees.length} Orang Hari Ini)
            </h3>
          </div>
          {celebrateBanner && (
            <span className="inline-flex items-center gap-1 rounded-full bg-amber-600 px-3 py-1 text-[11px] font-bold text-white shadow-sm">
              <Sparkles className="h-3.5 w-3.5" />
              Ucapan Terkirim! Selamat Ulang Tahun!
            </span>
          )}
        </div>

        <div className="mt-3 grid gap-3 md:grid-cols-2">
          {birthdayEmployees.map((b) => (
            <div
              key={b.nip}
              className="flex flex-wrap items-center justify-between gap-3 rounded-xl bg-white/85 p-3 shadow-sm dark:bg-slate-900/70"
            >
              <div className="flex items-center gap-3">
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img
                  src={b.pasPhoto || makeAvatarSvg(b.nama.slice(0, 2).toUpperCase())}
                  alt={b.nama}
                  className="h-11 w-11 rounded-full object-cover"
                />
                <div>
                  <p className="text-xs font-extrabold text-slate-900 dark:text-white">{b.nama}</p>
                  <p className="text-[11px] text-amber-700 dark:text-amber-300">
                    {b.jabatan} • Tgl Lahir {b.tglLahir}
                  </p>
                </div>
              </div>
              <button
                type="button"
                onClick={() => setWishModalTarget(b.nama)}
                className="rounded-xl bg-amber-500 px-3 py-1.5 text-xs font-bold text-white hover:bg-amber-600"
              >
                Kirim Ucapan
              </button>
            </div>
          ))}
        </div>
      </div>

      {/* Calendar Controls */}
      <div className="grid gap-5 lg:grid-cols-3">
        <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822] lg:col-span-2">
          <div className="mb-4 flex flex-wrap items-center justify-between gap-3">
            <div className="flex items-center gap-2">
              <button type="button" onClick={prevMonth} className="rounded-lg border border-slate-200 p-1.5 hover:bg-slate-50 dark:border-white/10">
                <ChevronLeft className="h-4 w-4" />
              </button>
              <h3 className="min-w-[140px] text-center text-sm font-extrabold text-slate-900 dark:text-white">
                {MONTH_NAMES[viewMonth]} {viewYear}
              </h3>
              <button type="button" onClick={nextMonth} className="rounded-lg border border-slate-200 p-1.5 hover:bg-slate-50 dark:border-white/10">
                <ChevronRight className="h-4 w-4" />
              </button>
              <button
                type="button"
                onClick={() => {
                  setViewMonth(11);
                  setViewYear(2026);
                }}
                className="rounded-lg border border-slate-200 px-2.5 py-1 text-xs font-bold text-slate-600 hover:bg-slate-50 dark:border-white/10 dark:text-slate-300"
              >
                Hari Ini
              </button>
            </div>

            <div className="flex items-center gap-2">
              <div className="flex rounded-xl bg-slate-100 p-0.5 dark:bg-white/5">
                <button
                  type="button"
                  onClick={() => setCalMode("month")}
                  className={`rounded-lg px-2.5 py-1 text-xs font-bold ${
                    calMode === "month" ? "bg-white text-[#0066FF] shadow-sm dark:bg-slate-800" : "text-slate-500"
                  }`}
                >
                  Bulan
                </button>
                <button
                  type="button"
                  onClick={() => setCalMode("list")}
                  className={`rounded-lg px-2.5 py-1 text-xs font-bold ${
                    calMode === "list" ? "bg-white text-[#0066FF] shadow-sm dark:bg-slate-800" : "text-slate-500"
                  }`}
                >
                  Daftar
                </button>
              </div>
              <button
                type="button"
                onClick={() =>
                  setEventModal({ mode: "add", date: `${monthPrefix}-20`, title: "", type: "acara" })
                }
                className="inline-flex items-center gap-1 rounded-xl bg-[#0066FF] px-3 py-1.5 text-xs font-bold text-white"
              >
                <Plus className="h-3.5 w-3.5" /> Tambah Acara
              </button>
            </div>
          </div>

          {/* Legend */}
          <div className="mb-3 flex flex-wrap gap-3 text-[11px] font-semibold">
            <span className="inline-flex items-center gap-1 text-rose-600">
              <span className="h-2.5 w-2.5 rounded-full bg-rose-500" /> Hari Libur (Merah)
            </span>
            <span className="inline-flex items-center gap-1 text-amber-600">
              <span className="h-2.5 w-2.5 rounded-full bg-amber-500" /> Acara Spesial (Oranye)
            </span>
            <span className="inline-flex items-center gap-1 text-[#0066FF]">
              <span className="h-2.5 w-2.5 rounded-full bg-[#0066FF]" /> Ulang Tahun (Biru)
            </span>
          </div>

          {calMode === "month" ? (
            <div className="grid grid-cols-7 gap-1.5 text-center text-xs">
              {["Min", "Sen", "Sel", "Rab", "Kam", "Jum", "Sab"].map((h) => (
                <div key={h} className="py-1.5 text-[11px] font-bold text-slate-400">
                  {h}
                </div>
              ))}
              {Array.from({ length: firstDayDow }).map((_, i) => (
                <div key={`pad-${i}`} />
              ))}
              {Array.from({ length: daysInMonth }, (_, i) => i + 1).map((d) => {
                const dateStr = `${monthPrefix}-${String(d).padStart(2, "0")}`;
                const dayEvs = monthEvents.filter((e) => e.date === dateStr);
                const isSunday = new Date(viewYear, viewMonth, d).getDay() === 0;
                return (
                  <div
                    key={d}
                    onClick={() =>
                      setEventModal({ mode: "add", date: dateStr, title: "", type: "acara" })
                    }
                    className={`min-h-[68px] cursor-pointer rounded-xl border p-1.5 text-left transition hover:border-[#0066FF]/50 ${
                      isSunday
                        ? "border-rose-100 bg-rose-50/40 dark:border-rose-500/10 dark:bg-rose-500/5"
                        : "border-slate-100 bg-slate-50/50 dark:border-white/5 dark:bg-white/[0.02]"
                    }`}
                  >
                    <span className={`text-[11px] font-bold ${isSunday ? "text-rose-600" : "text-slate-700 dark:text-slate-200"}`}>
                      {d}
                    </span>
                    <div className="mt-1 space-y-0.5">
                      {dayEvs.map((ev) => (
                        <button
                          key={ev.id}
                          type="button"
                          onClick={(e) => {
                            e.stopPropagation();
                            setEventModal({
                              mode: "edit",
                              id: ev.id,
                              date: ev.date,
                              title: ev.title,
                              type: ev.type === "libur" ? "libur" : "acara",
                            });
                          }}
                          className={`block w-full truncate rounded px-1 py-0.5 text-left text-[9px] font-bold ${
                            ev.type === "libur"
                              ? "bg-rose-500 text-white"
                              : ev.type === "ultah"
                              ? "bg-[#0066FF] text-white"
                              : "bg-amber-500 text-white"
                          }`}
                          title={ev.title}
                        >
                          {ev.title}
                        </button>
                      ))}
                    </div>
                  </div>
                );
              })}
            </div>
          ) : (
            <div className="space-y-2">
              {monthEvents.map((ev) => (
                <div
                  key={ev.id}
                  onClick={() =>
                    setEventModal({
                      mode: "edit",
                      id: ev.id,
                      date: ev.date,
                      title: ev.title,
                      type: ev.type === "libur" ? "libur" : "acara",
                    })
                  }
                  className="flex cursor-pointer items-center justify-between rounded-xl border border-slate-100 bg-slate-50 px-3.5 py-2.5 text-xs hover:border-[#0066FF]/40 dark:border-white/5 dark:bg-white/5"
                >
                  <div>
                    <p className="font-bold text-slate-900 dark:text-white">{ev.title}</p>
                    <p className="text-[11px] text-slate-400">{ev.date}</p>
                  </div>
                  <span
                    className={`rounded-full px-2.5 py-0.5 text-[10px] font-bold ${
                      ev.type === "libur"
                        ? "bg-rose-100 text-rose-700"
                        : ev.type === "ultah"
                        ? "bg-blue-100 text-[#0066FF]"
                        : "bg-amber-100 text-amber-700"
                    }`}
                  >
                    {ev.type === "libur" ? "Hari Libur" : ev.type === "ultah" ? "Ulang Tahun" : "Acara"}
                  </span>
                </div>
              ))}
            </div>
          )}
        </div>

        {/* Wishes Feed + Event List */}
        <div className="space-y-4">
          <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
            <h3 className="mb-3 text-sm font-bold text-slate-900 dark:text-white">
              Dinding Ucapan ({wishes.length})
            </h3>
            <div className="space-y-2.5">
              {wishes.map((w) => (
                <div key={w.id} className="rounded-xl border border-slate-100 bg-slate-50/70 p-3 text-xs dark:border-white/5 dark:bg-white/5">
                  <div className="flex items-center justify-between">
                    <span className="font-bold text-slate-900 dark:text-white">{w.pengirim}</span>
                    <span className="text-[10px] text-slate-400">{w.waktu}</span>
                  </div>
                  <p className="mt-1 text-slate-600 dark:text-slate-300">“{w.pesan}”</p>
                </div>
              ))}
            </div>
          </div>
        </div>
      </div>

      {/* Edit / Add Event Modal (#eventModal) */}
      {eventModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4 backdrop-blur-sm">
          <form
            onSubmit={handleSaveEvent}
            className="w-full max-w-md rounded-2xl border border-slate-200 bg-white p-6 shadow-2xl dark:border-white/10 dark:bg-[#131822]"
          >
            <div className="flex items-center justify-between">
              <h3 className="text-base font-bold text-slate-900 dark:text-white">
                {eventModal.mode === "add" ? "Tambah Acara Kalender" : "Edit Acara Kalender"}
              </h3>
              <button type="button" onClick={() => setEventModal(null)} className="text-slate-400">
                <X className="h-4 w-4" />
              </button>
            </div>
            <div className="mt-4 space-y-3 text-xs">
              <label className="block font-semibold text-slate-600">
                Tanggal
                <input
                  type="date"
                  required
                  value={eventModal.date}
                  onChange={(e) => setEventModal((p) => (p ? { ...p, date: e.target.value } : p))}
                  className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                />
              </label>
              <label className="block font-semibold text-slate-600">
                Keterangan Acara
                <input
                  required
                  value={eventModal.title}
                  onChange={(e) => setEventModal((p) => (p ? { ...p, title: e.target.value } : p))}
                  placeholder="Contoh: Rapat Evaluasi Q4"
                  className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                />
              </label>
              <label className="block font-semibold text-slate-600">
                Kategori Warna
                <select
                  value={eventModal.type}
                  onChange={(e) => setEventModal((p) => (p ? { ...p, type: e.target.value as "libur" | "acara" } : p))}
                  className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                >
                  <option value="libur">Hari Libur (Merah)</option>
                  <option value="acara">Acara Spesial (Oranye)</option>
                </select>
              </label>
            </div>
            <div className="mt-5 flex justify-between gap-2">
              {eventModal.mode === "edit" && eventModal.id ? (
                <button
                  type="button"
                  onClick={() => {
                    setEvents((p) => p.filter((x) => x.id !== eventModal.id));
                    setEventModal(null);
                  }}
                  className="rounded-xl bg-rose-50 px-3.5 py-2 text-xs font-bold text-rose-600"
                >
                  Hapus
                </button>
              ) : (
                <span />
              )}
              <div className="flex gap-2">
                <button type="button" onClick={() => setEventModal(null)} className="rounded-xl border border-slate-200 px-4 py-2 text-xs font-bold text-slate-600">
                  Batal
                </button>
                <button type="submit" className="rounded-xl bg-[#0066FF] px-4 py-2 text-xs font-bold text-white">
                  Simpan
                </button>
              </div>
            </div>
          </form>
        </div>
      )}

      {/* Modal Ucapan Ulang Tahun (#modalUcapan) */}
      {wishModalTarget && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4 backdrop-blur-sm">
          <div className="w-full max-w-md rounded-2xl border border-slate-200 bg-white p-6 shadow-2xl dark:border-white/10 dark:bg-[#131822]">
            <div className="flex items-center justify-between">
              <h3 className="text-base font-bold text-slate-900 dark:text-white">
                Kirim Ucapan Untuk {wishModalTarget}
              </h3>
              <button type="button" onClick={() => setWishModalTarget(null)} className="text-slate-400">
                <X className="h-4 w-4" />
              </button>
            </div>
            <p className="mt-2 text-xs font-semibold text-slate-500">Pilih Ucapan Cepat:</p>
            <div className="mt-2 flex flex-wrap gap-1.5">
              {[
                "Selamat ulang tahun! Panjang umur & sehat selalu!",
                "Sukses terus karier & rezekinya makin berkah!",
                "Happy Birthday! Semoga tahun ini penuh kebahagiaan!",
              ].map((chip) => (
                <button
                  key={chip}
                  type="button"
                  onClick={() => setWishText(chip)}
                  className="rounded-xl border border-amber-200 bg-amber-50 px-2.5 py-1.5 text-left text-[11px] font-semibold text-amber-800 hover:bg-amber-100"
                >
                  {chip}
                </button>
              ))}
            </div>
            <textarea
              rows={3}
              value={wishText}
              onChange={(e) => setWishText(e.target.value)}
              placeholder="Atau tulis pesan ucapan Anda di sini..."
              className="mt-3 w-full rounded-xl border border-slate-200 px-3 py-2 text-xs outline-none focus:border-[#0066FF] dark:border-white/10 dark:bg-white/5"
            />
            <div className="mt-4 flex justify-end gap-2">
              <button type="button" onClick={() => setWishModalTarget(null)} className="rounded-xl border border-slate-200 px-4 py-2 text-xs font-bold text-slate-600">
                Batal
              </button>
              <button
                type="button"
                onClick={() => submitWish(wishText)}
                className="inline-flex items-center gap-1.5 rounded-xl bg-amber-500 px-4 py-2 text-xs font-bold text-white"
              >
                <Send className="h-3.5 w-3.5" />
                Kirim Ucapan Sekarang
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

// ============================================================
// 4. KELOLA PENGUMUMAN LENGKAP (pengumuman.php + Modal Composer + Lightbox)
// ============================================================
export function PengumumanFullView({
  pengumuman,
  setPengumuman,
}: {
  pengumuman: PengumumanRow[];
  setPengumuman: React.Dispatch<React.SetStateAction<PengumumanRow[]>>;
}) {
  const [search, setSearch] = useState("");
  const [katFilter, setKatFilter] = useState<"Semua" | "Informasi" | "Penting" | "Acara">("Semua");
  const [page, setPage] = useState(1);

  const [composerOpen, setComposerOpen] = useState(false);
  const [editingId, setEditingId] = useState<number | null>(null);
  const [kat, setKat] = useState<"Informasi" | "Penting" | "Acara">("Informasi");
  const [judul, setJudul] = useState("");
  const [isi, setIsi] = useState("");
  const [coverImage, setCoverImage] = useState<string>("");
  const [pickerTab, setPickerTab] = useState<"emoji" | "gif">("emoji");
  const [lightbox, setLightbox] = useState<{ src: string; title: string } | null>(null);

  const filtered = pengumuman.filter((p) => {
    const matchK = katFilter === "Semua" || p.kategori === katFilter;
    const matchS =
      p.judul.toLowerCase().includes(search.toLowerCase()) ||
      p.isi.toLowerCase().includes(search.toLowerCase());
    return matchK && matchS;
  });

  const perPage = 10;
  const paged = filtered.slice((page - 1) * perPage, page * perPage);
  const totalPages = Math.max(1, Math.ceil(filtered.length / perPage));

  const openCreate = () => {
    setEditingId(null);
    setKat("Informasi");
    setJudul("");
    setIsi("");
    setCoverImage("");
    setComposerOpen(true);
  };

  const openEdit = (p: PengumumanRow) => {
    setEditingId(p.id);
    setKat(p.kategori);
    setJudul(p.judul);
    setIsi(p.isi);
    setCoverImage(p.coverImage || "");
    setComposerOpen(true);
  };

  const handlePublish = (e: React.FormEvent) => {
    e.preventDefault();
    if (!judul.trim() || !isi.trim()) return;
    if (editingId) {
      setPengumuman((prev) =>
        prev.map((row) =>
          row.id === editingId
            ? { ...row, kategori: kat, judul: judul.trim(), isi: isi.trim(), coverImage: coverImage || undefined }
            : row
        )
      );
    } else {
      setPengumuman((prev) => [
        {
          id: Date.now(),
          kategori: kat,
          judul: judul.trim(),
          isi: isi.trim(),
          tanggal: "16 Des 2026 • Baru diterbitkan",
          coverImage: coverImage || undefined,
        },
        ...prev,
      ]);
    }
    setComposerOpen(false);
  };

  const handleCoverUpload = (file: File | undefined) => {
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      if (typeof reader.result === "string") setCoverImage(reader.result);
    };
    reader.readAsDataURL(file);
  };

  return (
    <div className="space-y-5">
      <div className="grid gap-3 sm:grid-cols-4">
        <div className="rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <p className="text-xs text-slate-500">Total Pengumuman</p>
          <p className="mt-1 text-2xl font-extrabold text-slate-900 dark:text-white">{pengumuman.length}</p>
        </div>
        <div className="rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <p className="text-xs text-slate-500">Penting / Mendesak</p>
          <p className="mt-1 text-2xl font-extrabold text-rose-600">
            {pengumuman.filter((p) => p.kategori === "Penting").length}
          </p>
        </div>
        <div className="rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <p className="text-xs text-slate-500">Acara / Event</p>
          <p className="mt-1 text-2xl font-extrabold text-amber-600">
            {pengumuman.filter((p) => p.kategori === "Acara").length}
          </p>
        </div>
        <div className="flex items-center justify-center rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <button
            type="button"
            onClick={openCreate}
            className="inline-flex w-full items-center justify-center gap-1.5 rounded-xl bg-[#0066FF] px-4 py-2.5 text-xs font-bold text-white shadow-sm hover:bg-blue-700"
          >
            <Plus className="h-4 w-4" /> Buat Pengumuman Baru
          </button>
        </div>
      </div>

      {/* Filter & 7-Col Table */}
      <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
        <div className="mb-4 flex flex-wrap items-center justify-between gap-2">
          <div className="flex flex-wrap gap-1.5">
            {(["Semua", "Informasi", "Penting", "Acara"] as const).map((k) => (
              <button
                key={k}
                type="button"
                onClick={() => {
                  setKatFilter(k);
                  setPage(1);
                }}
                className={`rounded-xl px-3 py-1.5 text-xs font-bold ${
                  katFilter === k ? "bg-[#0066FF] text-white" : "bg-slate-100 text-slate-600 dark:bg-white/5 dark:text-slate-300"
                }`}
              >
                {k}
              </button>
            ))}
          </div>
          <div className="flex items-center gap-2">
            <input
              value={search}
              onChange={(e) => {
                setSearch(e.target.value);
                setPage(1);
              }}
              placeholder="Cari judul atau isi..."
              className="rounded-xl border border-slate-200 bg-slate-50 px-3 py-1.5 text-xs outline-none dark:border-white/10 dark:bg-white/5"
            />
            {(search || katFilter !== "Semua") && (
              <button
                type="button"
                onClick={() => {
                  setSearch("");
                  setKatFilter("Semua");
                }}
                className="rounded-xl border border-slate-200 px-2.5 py-1.5 text-xs font-bold text-slate-600"
              >
                Reset
              </button>
            )}
          </div>
        </div>

        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-slate-200 text-slate-500 dark:border-white/10">
              <tr>
                <th className="px-3 py-2.5 font-semibold">No.</th>
                <th className="px-3 py-2.5 font-semibold">Cover</th>
                <th className="px-3 py-2.5 font-semibold">Judul Pengumuman</th>
                <th className="px-3 py-2.5 font-semibold">Ringkasan Isi</th>
                <th className="px-3 py-2.5 font-semibold">Kategori</th>
                <th className="px-3 py-2.5 font-semibold">Tanggal Rilis</th>
                <th className="px-3 py-2.5 text-right font-semibold">Aksi</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100 dark:divide-white/5">
              {paged.map((p, idx) => (
                <tr key={p.id} className="hover:bg-slate-50/70 dark:hover:bg-white/[0.02]">
                  <td className="px-3 py-3 text-slate-500">{(page - 1) * perPage + idx + 1}</td>
                  <td className="px-3 py-3">
                    {p.coverImage ? (
                      <button
                        type="button"
                        onClick={() => setLightbox({ src: p.coverImage!, title: p.judul })}
                        className="overflow-hidden rounded-lg border border-slate-200"
                      >
                        {/* eslint-disable-next-line @next/next/no-img-element */}
                        <img src={p.coverImage} alt="cover" className="h-10 w-14 object-cover" />
                      </button>
                    ) : (
                      <span className="inline-flex h-10 w-14 items-center justify-center rounded-lg bg-slate-100 text-[10px] text-slate-400 dark:bg-white/5">
                        No Cover
                      </span>
                    )}
                  </td>
                  <td className="px-3 py-3 font-bold text-slate-900 dark:text-white">{p.judul}</td>
                  <td className="max-w-xs truncate px-3 py-3 text-slate-500">{p.isi}</td>
                  <td className="px-3 py-3">
                    <span
                      className={`rounded-full px-2.5 py-0.5 text-[10px] font-bold ${
                        p.kategori === "Penting"
                          ? "bg-rose-100 text-rose-700"
                          : p.kategori === "Acara"
                          ? "bg-amber-100 text-amber-700"
                          : "bg-blue-100 text-[#0066FF]"
                      }`}
                    >
                      {p.kategori}
                    </span>
                  </td>
                  <td className="px-3 py-3 text-slate-400">{p.tanggal}</td>
                  <td className="px-3 py-3">
                    <div className="flex justify-end gap-1.5">
                      <button
                        type="button"
                        onClick={() => openEdit(p)}
                        className="rounded-lg border border-blue-200 bg-blue-50 p-1.5 text-[#0066FF]"
                        title="Edit"
                      >
                        <Edit3 className="h-3.5 w-3.5" />
                      </button>
                      <button
                        type="button"
                        onClick={() => {
                          if (window.confirm(`Hapus pengumuman "${p.judul}"?`)) {
                            setPengumuman((prev) => prev.filter((x) => x.id !== p.id));
                          }
                        }}
                        className="rounded-lg border border-rose-200 bg-rose-50 p-1.5 text-rose-600"
                        title="Hapus"
                      >
                        <Trash2 className="h-3.5 w-3.5" />
                      </button>
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>

        {/* Pagination */}
        <div className="mt-4 flex items-center justify-between text-xs text-slate-500">
          <span>
            Menampilkan {paged.length} dari {filtered.length} pengumuman
          </span>
          <div className="flex items-center gap-1.5">
            <button
              type="button"
              disabled={page <= 1}
              onClick={() => setPage((p) => Math.max(1, p - 1))}
              className="rounded-lg border border-slate-200 px-2.5 py-1 disabled:opacity-40"
            >
              Sebelumnya
            </button>
            <span>
              Hal {page}/{totalPages}
            </span>
            <button
              type="button"
              disabled={page >= totalPages}
              onClick={() => setPage((p) => Math.min(totalPages, p + 1))}
              className="rounded-lg border border-slate-200 px-2.5 py-1 disabled:opacity-40"
            >
              Berikutnya
            </button>
          </div>
        </div>
      </div>

      {/* Modal Composer Buat / Edit Pengumuman Baru */}
      {composerOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/55 p-4 backdrop-blur-sm">
          <form
            onSubmit={handlePublish}
            className="max-h-[92vh] w-full max-w-4xl overflow-y-auto rounded-2xl border border-slate-200 bg-white p-6 shadow-2xl dark:border-white/10 dark:bg-[#131822]"
          >
            <div className="flex items-center justify-between border-b border-slate-100 pb-3 dark:border-white/10">
              <div className="flex items-center gap-2.5">
                <div className="flex h-9 w-9 items-center justify-center rounded-xl bg-blue-50 text-[#0066FF]">
                  <Megaphone className="h-4 w-4" />
                </div>
                <div>
                  <h3 className="text-base font-bold text-slate-900 dark:text-white">
                    {editingId ? "Edit Pengumuman" : "Buat Pengumuman Baru"}
                  </h3>
                  <p className="text-[11px] text-slate-500">
                    Pengumuman akan tampil langsung di beranda aplikasi karyawan.
                  </p>
                </div>
              </div>
              <button
                type="button"
                onClick={() => setComposerOpen(false)}
                className="rounded-lg p-1 text-slate-400 hover:bg-slate-100"
              >
                <X className="h-4 w-4" />
              </button>
            </div>

            <div className="mt-5 grid gap-5 lg:grid-cols-2">
              <div className="space-y-4 text-xs">
                <div>
                  <p className="mb-1.5 font-bold text-slate-700 dark:text-slate-200">Kategori Pengumuman</p>
                  <div className="grid grid-cols-3 gap-2">
                    {[
                      { id: "Informasi" as const, sub: "Kabar rutin" },
                      { id: "Penting" as const, sub: "Prioritas tinggi" },
                      { id: "Acara" as const, sub: "Agenda / event" },
                    ].map((c) => (
                      <button
                        key={c.id}
                        type="button"
                        onClick={() => setKat(c.id)}
                        className={`rounded-xl border p-2.5 text-left transition ${
                          kat === c.id
                            ? "border-[#0066FF] bg-blue-50/70 text-[#0066FF] dark:bg-blue-500/15"
                            : "border-slate-200 text-slate-600 dark:border-white/10"
                        }`}
                      >
                        <p className="font-bold">{c.id}</p>
                        <p className="text-[10px] opacity-75">{c.sub}</p>
                      </button>
                    ))}
                  </div>
                </div>

                <label className="block font-bold text-slate-700 dark:text-slate-200">
                  <span className="flex justify-between">
                    <span>Judul Pengumuman *</span>
                    <span className="font-normal text-slate-400">{judul.length} / 120</span>
                  </span>
                  <input
                    required
                    maxLength={120}
                    value={judul}
                    onChange={(e) => setJudul(e.target.value)}
                    placeholder="Contoh: Jadwal Penyesuaian Jam Kerja Libur Nasional"
                    className="mt-1.5 w-full rounded-xl border border-slate-200 px-3 py-2 outline-none focus:border-[#0066FF] dark:border-white/10 dark:bg-white/5"
                  />
                </label>

                <div>
                  <div className="mb-1.5 flex items-center justify-between">
                    <span className="font-bold text-slate-700 dark:text-slate-200">Isi Pengumuman *</span>
                    <span className="text-[11px] text-slate-400">{isi.length} karakter</span>
                  </div>
                  <textarea
                    required
                    rows={4}
                    value={isi}
                    onChange={(e) => setIsi(e.target.value)}
                    placeholder="Tulis detail pesan, tanggal berlaku, atau instruksi untuk karyawan..."
                    className="w-full rounded-xl border border-slate-200 px-3 py-2 outline-none focus:border-[#0066FF] dark:border-white/10 dark:bg-white/5"
                  />
                  {/* Emoji & Sticker Board */}
                  <div className="mt-2 rounded-xl border border-slate-200 bg-slate-50 p-2.5 dark:border-white/10 dark:bg-white/5">
                    <div className="mb-2 flex gap-2 border-b border-slate-200 pb-1.5 dark:border-white/10">
                      <button
                        type="button"
                        onClick={() => setPickerTab("emoji")}
                        className={`rounded-md px-2 py-0.5 text-[11px] font-bold ${
                          pickerTab === "emoji" ? "bg-white text-[#0066FF] shadow-sm" : "text-slate-500"
                        }`}
                      >
                        Emoji (32)
                      </button>
                      <button
                        type="button"
                        onClick={() => setPickerTab("gif")}
                        className={`rounded-md px-2 py-0.5 text-[11px] font-bold ${
                          pickerTab === "gif" ? "bg-white text-[#0066FF] shadow-sm" : "text-slate-500"
                        }`}
                      >
                        Stiker Animasi (GIF)
                      </button>
                    </div>
                    {pickerTab === "emoji" ? (
                      <div className="grid grid-cols-8 gap-1">
                        {EMOJI_BOARD.map((em) => (
                          <button
                            key={em}
                            type="button"
                            onClick={() => setIsi((p) => p + em)}
                            className="rounded py-1 text-base hover:bg-white dark:hover:bg-white/10"
                          >
                            {em}
                          </button>
                        ))}
                      </div>
                    ) : (
                      <div className="grid grid-cols-2 gap-1.5">
                        {GIF_STICKERS.map((st) => (
                          <button
                            key={st.id}
                            type="button"
                            onClick={() => setIsi((p) => `${p}\n[${st.emoji} ${st.label}] `)}
                            className="flex items-center gap-2 rounded-lg border border-slate-200 bg-white px-2 py-1.5 text-left hover:border-[#0066FF]"
                          >
                            <span className="text-base">{st.emoji}</span>
                            <div>
                              <p className="text-[11px] font-bold text-slate-800">{st.label}</p>
                              <p className="text-[9px] text-slate-400">{st.desc}</p>
                            </div>
                          </button>
                        ))}
                      </div>
                    )}
                  </div>
                </div>

                {/* Upload Cover Image */}
                <div>
                  <p className="mb-1.5 font-bold text-slate-700 dark:text-slate-200">Lampiran Gambar (Opsional)</p>
                  {coverImage ? (
                    <div className="flex items-center justify-between rounded-xl border border-slate-200 bg-slate-50 p-2.5">
                      <div className="flex items-center gap-2.5">
                        {/* eslint-disable-next-line @next/next/no-img-element */}
                        <img src={coverImage} alt="preview" className="h-12 w-16 rounded-lg object-cover" />
                        <span className="text-[11px] font-semibold text-emerald-700">Gambar terpasang</span>
                      </div>
                      <button
                        type="button"
                        onClick={() => setCoverImage("")}
                        className="rounded-lg bg-rose-50 px-2.5 py-1 text-[11px] font-bold text-rose-600"
                      >
                        Hapus
                      </button>
                    </div>
                  ) : (
                    <label className="flex cursor-pointer flex-col items-center justify-center rounded-xl border-2 border-dashed border-slate-300 bg-slate-50/70 p-4 text-center hover:border-[#0066FF] dark:border-white/15 dark:bg-white/5">
                      <Upload className="h-5 w-5 text-[#0066FF]" />
                      <span className="mt-1 font-bold text-slate-700 dark:text-slate-200">
                        Klik untuk memilih gambar atau seret file ke sini
                      </span>
                      <span className="text-[10px] text-slate-400">
                        Mendukung JPG, PNG, WEBP, atau GIF • Maksimal 5 MB • Ideal 800×600px
                      </span>
                      <input type="file" accept="image/*" onChange={(e) => handleCoverUpload(e.target.files?.[0])} className="hidden" />
                    </label>
                  )}
                </div>
              </div>

              {/* Right Column: Live Real-Time Preview + Tips */}
              <div className="space-y-4">
                <div className="rounded-2xl border border-slate-200 bg-slate-50/80 p-4 dark:border-white/10 dark:bg-white/5">
                  <div className="mb-3 flex items-center justify-between text-[11px] font-bold">
                    <span className="text-slate-500">PRATINJAU KARYAWAN</span>
                    <span className="text-[#0066FF]">REAL-TIME</span>
                  </div>
                  <div className="rounded-xl border border-slate-200 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-slate-900">
                    {coverImage && (
                      // eslint-disable-next-line @next/next/no-img-element
                      <img src={coverImage} alt="cover" className="mb-3 h-36 w-full rounded-lg object-cover" />
                    )}
                    <div className="flex items-center justify-between">
                      <span
                        className={`rounded-full px-2.5 py-0.5 text-[10px] font-bold ${
                          kat === "Penting"
                            ? "bg-rose-100 text-rose-700"
                            : kat === "Acara"
                            ? "bg-amber-100 text-amber-700"
                            : "bg-blue-100 text-[#0066FF]"
                        }`}
                      >
                        • {kat}
                      </span>
                      <span className="text-[11px] text-slate-400">Hari ini • Baru</span>
                    </div>
                    <h4 className="mt-2 text-sm font-bold text-slate-900 dark:text-white">
                      {judul || "Judul pengumuman akan tampil di sini..."}
                    </h4>
                    <p className="mt-1 whitespace-pre-line text-xs text-slate-600 dark:text-slate-300">
                      {isi || "Ketik isi pengumuman di sebelah kiri untuk melihat pratinjau langsung sebelum diterbitkan."}
                    </p>
                  </div>

                  <div className="mt-3 rounded-xl border border-slate-200 bg-white p-3.5 text-xs dark:border-white/10 dark:bg-slate-900">
                    <p className="font-bold text-slate-800 dark:text-white">Tips Pengumuman Efektif</p>
                    <p className="mt-1 text-[11px] text-slate-500">
                      Gunakan kategori <strong>Penting</strong> hanya untuk instruksi mendesak, dan sertakan tanggal/jam berlaku secara jelas pada paragraf pertama.
                    </p>
                  </div>
                </div>
              </div>
            </div>

            <div className="mt-5 flex justify-end gap-2 border-t border-slate-100 pt-4 dark:border-white/10">
              <button
                type="button"
                onClick={() => setComposerOpen(false)}
                className="rounded-xl border border-slate-200 px-4 py-2 text-xs font-bold text-slate-600"
              >
                Batal
              </button>
              <button
                type="submit"
                className="inline-flex items-center gap-1.5 rounded-xl bg-[#0066FF] px-5 py-2 text-xs font-bold text-white"
              >
                <Send className="h-3.5 w-3.5" />
                {editingId ? "Simpan Perubahan" : "Terbitkan"}
              </button>
            </div>
          </form>
        </div>
      )}

      <LightboxImageModal
        src={lightbox?.src || null}
        title={lightbox?.title || ""}
        onClose={() => setLightbox(null)}
      />
    </div>
  );
}

// ============================================================
// 5. PROFIL SAYA & EDIT PROFIL (profile.php & edit-profile.php)
// ============================================================
export function StaffSelfProfileView({
  role,
}: {
  role: "superadmin" | "admin";
}) {
  const [hideSalary, setHideSalary] = useState(true);
  const [editMode, setEditMode] = useState(false);
  const [pwModalOpen, setPwModalOpen] = useState(false);
  const [photoModalOpen, setPhotoModalOpen] = useState(false);
  const [feedback, setFeedback] = useState<string | null>(null);

  const [pwForm, setPwForm] = useState({ oldPw: "", newPw: "", confirmPw: "" });
  const [profileData, setProfileData] = useState({
    nama: role === "superadmin" ? "Owner Gravitti Tech" : "Chika Retno Astriani",
    nik: role === "superadmin" ? "0001" : "0558",
    tempatLahir: "Jakarta",
    tglLahir: "1992-08-17",
    alamat: "Jl. Ruko Toho Pantai Indah Blok L No. 8, Kapuk, Jakarta Utara",
    noHp: "081280008120",
    noTelepon: "0215596100",
    email: role === "superadmin" ? "owner@grav-tech.com" : "hrd@grav-tech.com",
    jabatan: role === "superadmin" ? "Direktur / Owner" : "HRD & Admin Manager",
    tglMasuk: "2020-01-05",
    shifting: "N (Non-Shift)",
    namaBank: "BCA",
    noRekening: "880011223344",
    pemilikRekening: role === "superadmin" ? "Owner Gravitti" : "Chika Retno Astriani",
    noKtp: "3172011708920001",
    pasPhoto: makeAvatarSvg(role === "superadmin" ? "OW" : "CR", "#0066FF", "#1E40AF"),
    gambarKtp: makeKtpPreviewSvg("Chika Retno Astriani", "3172011708920001", "Kapuk Jakarta Utara"),
    gajiPokok: role === "superadmin" ? 25000000 : 8500000,
    tunjanganJabatan: role === "superadmin" ? 5000000 : 1500000,
    tunjanganMasaKerja: 500000,
  });

  if (editMode) {
    return (
      <form
        onSubmit={(e) => {
          e.preventDefault();
          setEditMode(false);
          setFeedback("Perubahan profil akun Anda berhasil disimpan.");
        }}
        className="mx-auto max-w-3xl space-y-5 rounded-2xl border border-slate-200/80 bg-white p-6 shadow-sm dark:border-white/10 dark:bg-[#131822]"
      >
        <div className="flex items-center justify-between border-b border-slate-100 pb-3 dark:border-white/10">
          <h3 className="text-base font-bold text-slate-900 dark:text-white">Edit Profil Staff (edit-profile.php)</h3>
          <button type="button" onClick={() => setEditMode(false)} className="text-xs font-bold text-slate-500">
            Batal
          </button>
        </div>

        <div className="grid gap-3 text-xs sm:grid-cols-2">
          <label className="font-semibold text-slate-600">
            Nama Lengkap *
            <input
              required
              value={profileData.nama}
              onChange={(e) => setProfileData((p) => ({ ...p, nama: e.target.value }))}
              className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
            />
          </label>
          <label className="font-semibold text-slate-600">
            NIK (Read-Only)
            <input
              disabled
              value={profileData.nik}
              className="mt-1 w-full rounded-xl border border-slate-200 bg-slate-100 px-3 py-2 font-mono text-slate-500 dark:border-white/10 dark:bg-white/5"
            />
          </label>
          <label className="font-semibold text-slate-600">
            Tempat Lahir
            <input
              value={profileData.tempatLahir}
              onChange={(e) => setProfileData((p) => ({ ...p, tempatLahir: e.target.value }))}
              className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
            />
          </label>
          <label className="font-semibold text-slate-600">
            Tanggal Lahir
            <input
              type="date"
              value={profileData.tglLahir}
              onChange={(e) => setProfileData((p) => ({ ...p, tglLahir: e.target.value }))}
              className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
            />
          </label>
          <label className="font-semibold text-slate-600">
            Nomor KTP
            <input
              value={profileData.noKtp}
              onChange={(e) => setProfileData((p) => ({ ...p, noKtp: e.target.value }))}
              className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 font-mono dark:border-white/10 dark:bg-white/5"
            />
          </label>
          <label className="font-semibold text-slate-600">
            Email *
            <input
              type="email"
              required
              value={profileData.email}
              onChange={(e) => setProfileData((p) => ({ ...p, email: e.target.value }))}
              className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
            />
          </label>
          <label className="font-semibold text-slate-600">
            No. Handphone *
            <input
              required
              value={profileData.noHp}
              onChange={(e) => setProfileData((p) => ({ ...p, noHp: e.target.value }))}
              className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
            />
          </label>
          <label className="font-semibold text-slate-600">
            No. Telepon (Opsional)
            <input
              value={profileData.noTelepon}
              onChange={(e) => setProfileData((p) => ({ ...p, noTelepon: e.target.value }))}
              className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
            />
          </label>
          <label className="font-semibold text-slate-600 sm:col-span-2">
            Alamat Lengkap *
            <textarea
              rows={2}
              value={profileData.alamat}
              onChange={(e) => setProfileData((p) => ({ ...p, alamat: e.target.value }))}
              className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
            />
          </label>
          <label className="font-semibold text-slate-600">
            Nama Bank
            <select
              value={profileData.namaBank}
              onChange={(e) => setProfileData((p) => ({ ...p, namaBank: e.target.value }))}
              className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
            >
              {BANK_OPTIONS.map((b) => (
                <option key={b} value={b}>
                  {b}
                </option>
              ))}
            </select>
          </label>
          <label className="font-semibold text-slate-600">
            Nomor Rekening
            <input
              value={profileData.noRekening}
              onChange={(e) => setProfileData((p) => ({ ...p, noRekening: e.target.value }))}
              className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 font-mono dark:border-white/10 dark:bg-white/5"
            />
          </label>
        </div>

        <div className="flex justify-end gap-2">
          <button
            type="button"
            onClick={() => setEditMode(false)}
            className="rounded-xl border border-slate-200 px-4 py-2 text-xs font-bold text-slate-600"
          >
            Batal
          </button>
          <button type="submit" className="rounded-xl bg-[#0066FF] px-4 py-2 text-xs font-bold text-white">
            Simpan Perubahan
          </button>
        </div>
      </form>
    );
  }

  return (
    <div className="space-y-5">
      {feedback && (
        <div className="rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-2.5 text-xs font-semibold text-emerald-700">
          {feedback}
        </div>
      )}

      <div className="grid gap-5 lg:grid-cols-3">
        {/* Left Hero Card */}
        <div className="rounded-2xl border border-slate-200/80 bg-white p-6 text-center shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <div className="relative mx-auto inline-block">
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src={profileData.pasPhoto} alt={profileData.nama} className="h-24 w-24 rounded-full object-cover shadow" />
            <button
              type="button"
              onClick={() => setPhotoModalOpen(true)}
              className="absolute bottom-0 right-0 rounded-full bg-[#0066FF] p-1.5 text-white shadow"
              title="Upload Foto Profil Baru"
            >
              <Upload className="h-3.5 w-3.5" />
            </button>
          </div>
          <h3 className="mt-3 text-base font-extrabold text-slate-900 dark:text-white">{profileData.nama}</h3>
          <div className="mt-1.5 flex flex-wrap justify-center gap-1.5">
            <span className="rounded-full bg-blue-50 px-2.5 py-0.5 text-[11px] font-bold text-[#0066FF]">
              {profileData.jabatan}
            </span>
            <span className="rounded-full bg-emerald-50 px-2.5 py-0.5 text-[11px] font-bold text-emerald-700">
              {role === "superadmin" ? "SUPERADMIN" : "ADMIN"}
            </span>
          </div>

          <div className="mt-5 space-y-2">
            <button
              type="button"
              onClick={() => setEditMode(true)}
              className="flex w-full items-center justify-center gap-1.5 rounded-xl bg-[#0066FF] px-4 py-2 text-xs font-bold text-white"
            >
              <Edit3 className="h-3.5 w-3.5" /> Edit Profil
            </button>
            <button
              type="button"
              onClick={() => setPwModalOpen(true)}
              className="flex w-full items-center justify-center gap-1.5 rounded-xl border border-slate-200 px-4 py-2 text-xs font-bold text-slate-700 hover:bg-slate-50 dark:border-white/10 dark:text-slate-200"
            >
              <KeyRound className="h-3.5 w-3.5" /> Ubah Password
            </button>
            <button
              type="button"
              onClick={() => setFeedback("Panduan Install Aplikasi HP tersedia pada menu Pengumuman & Browser Safari/Chrome.")}
              className="flex w-full items-center justify-center gap-1.5 rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-2 text-xs font-bold text-emerald-700"
            >
              <Smartphone className="h-3.5 w-3.5" /> Install Aplikasi HP
            </button>
          </div>
        </div>

        {/* Right Details */}
        <div className="space-y-4 lg:col-span-2">
          <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
            <div className="mb-3 flex items-center justify-between">
              <h4 className="text-xs font-extrabold uppercase tracking-wider text-slate-400">Ringkasan Finansial</h4>
              <button
                type="button"
                onClick={() => setHideSalary((p) => !p)}
                className="inline-flex items-center gap-1 text-xs font-bold text-[#0066FF]"
              >
                {hideSalary ? <Eye className="h-3.5 w-3.5" /> : <EyeOff className="h-3.5 w-3.5" />}
                {hideSalary ? "Tampilkan" : "Sembunyikan"}
              </button>
            </div>
            <div className="grid gap-3 text-xs sm:grid-cols-3">
              <div className="rounded-xl bg-slate-50 p-3 dark:bg-white/5">
                <p className="text-slate-400">Gaji Pokok</p>
                <p className="mt-1 font-extrabold text-slate-900 dark:text-white">
                  {hideSalary ? "Rp ••••••••" : formatIDR(profileData.gajiPokok)}
                </p>
              </div>
              <div className="rounded-xl bg-slate-50 p-3 dark:bg-white/5">
                <p className="text-slate-400">Tunjangan Jabatan</p>
                <p className="mt-1 font-extrabold text-slate-900 dark:text-white">
                  {hideSalary ? "Rp ••••••" : formatIDR(profileData.tunjanganJabatan)}
                </p>
              </div>
              <div className="rounded-xl bg-slate-50 p-3 dark:bg-white/5">
                <p className="text-slate-400">Tunjangan Masa Kerja</p>
                <p className="mt-1 font-extrabold text-emerald-600">
                  {hideSalary ? "Rp ••••••" : formatIDR(profileData.tunjanganMasaKerja)}
                </p>
              </div>
            </div>
          </div>

          <div className="grid gap-4 md:grid-cols-2">
            <div className="rounded-2xl border border-slate-200/80 bg-white p-5 text-xs shadow-sm dark:border-white/10 dark:bg-[#131822]">
              <h4 className="mb-3 font-extrabold uppercase tracking-wider text-slate-400">Informasi Dasar & Kontak</h4>
              <div className="space-y-2">
                <p><span className="text-slate-400">NIK:</span> <strong>{profileData.nik}</strong></p>
                <p><span className="text-slate-400">TTL:</span> {profileData.tempatLahir}, {profileData.tglLahir}</p>
                <p><span className="text-slate-400">HP:</span> <a href={`tel:${profileData.noHp}`} className="font-bold text-[#0066FF]"><Phone className="mr-1 inline h-3 w-3" />{profileData.noHp}</a></p>
                <p><span className="text-slate-400">Email:</span> <a href={`mailto:${profileData.email}`} className="font-bold text-[#0066FF]"><Mail className="mr-1 inline h-3 w-3" />{profileData.email}</a></p>
                <p><span className="text-slate-400">Alamat:</span> {profileData.alamat}</p>
              </div>
            </div>

            <div className="rounded-2xl border border-slate-200/80 bg-white p-5 text-xs shadow-sm dark:border-white/10 dark:bg-[#131822]">
              <h4 className="mb-3 font-extrabold uppercase tracking-wider text-slate-400">Kepegawaian, Bank & KTP</h4>
              <div className="space-y-2">
                <p><span className="text-slate-400">Tgl Masuk:</span> <strong>{profileData.tglMasuk}</strong></p>
                <p><span className="text-slate-400">Shift:</span> {profileData.shifting}</p>
                <p><span className="text-slate-400">Bank:</span> <strong>{profileData.namaBank} • {profileData.noRekening}</strong></p>
                <p><span className="text-slate-400">a.n.:</span> {profileData.pemilikRekening}</p>
                <p><span className="text-slate-400">No KTP:</span> <span className="font-mono">{profileData.noKtp}</span></p>
              </div>
            </div>
          </div>
        </div>
      </div>

      {/* Modal Ubah Password */}
      {pwModalOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4 backdrop-blur-sm">
          <form
            onSubmit={(e) => {
              e.preventDefault();
              if (pwForm.newPw.length < 6 || pwForm.newPw !== pwForm.confirmPw) {
                setFeedback("Password baru minimal 6 karakter dan harus sama dengan konfirmasi.");
                return;
              }
              setPwModalOpen(false);
              setPwForm({ oldPw: "", newPw: "", confirmPw: "" });
              setFeedback("Password berhasil diubah.");
            }}
            className="w-full max-w-sm rounded-2xl border border-slate-200 bg-white p-6 shadow-2xl dark:border-white/10 dark:bg-[#131822]"
          >
            <div className="flex items-center justify-between">
              <h3 className="text-sm font-bold text-slate-900 dark:text-white">Ubah Password Akun</h3>
              <button type="button" onClick={() => setPwModalOpen(false)} className="text-slate-400"><X className="h-4 w-4" /></button>
            </div>
            <div className="mt-4 space-y-3 text-xs">
              <label className="block font-semibold">
                Password Lama
                <input
                  type="password"
                  required
                  value={pwForm.oldPw}
                  onChange={(e) => setPwForm((p) => ({ ...p, oldPw: e.target.value }))}
                  className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                />
              </label>
              <label className="block font-semibold">
                Password Baru (Min. 6 Karakter)
                <input
                  type="password"
                  required
                  minLength={6}
                  value={pwForm.newPw}
                  onChange={(e) => setPwForm((p) => ({ ...p, newPw: e.target.value }))}
                  className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                />
              </label>
              <label className="block font-semibold">
                Konfirmasi Password Baru
                <input
                  type="password"
                  required
                  value={pwForm.confirmPw}
                  onChange={(e) => setPwForm((p) => ({ ...p, confirmPw: e.target.value }))}
                  className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
                />
              </label>
            </div>
            <div className="mt-5 flex justify-end gap-2">
              <button type="button" onClick={() => setPwModalOpen(false)} className="rounded-xl border border-slate-200 px-3.5 py-2 text-xs font-bold">Batal</button>
              <button type="submit" className="rounded-xl bg-[#0066FF] px-3.5 py-2 text-xs font-bold text-white">Simpan Password</button>
            </div>
          </form>
        </div>
      )}

      {/* Upload Photo Modal */}
      {photoModalOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4 backdrop-blur-sm">
          <div className="w-full max-w-sm rounded-2xl border border-slate-200 bg-white p-6 shadow-2xl dark:border-white/10 dark:bg-[#131822]">
            <div className="flex items-center justify-between">
              <h3 className="text-sm font-bold text-slate-900 dark:text-white">Upload Foto Profil Baru</h3>
              <button type="button" onClick={() => setPhotoModalOpen(false)} className="text-slate-400"><X className="h-4 w-4" /></button>
            </div>
            <input
              type="file"
              accept="image/*"
              onChange={(e) => {
                const file = e.target.files?.[0];
                if (!file) return;
                const r = new FileReader();
                r.onload = () => {
                  if (typeof r.result === "string") {
                    setProfileData((p) => ({ ...p, pasPhoto: r.result as string }));
                    setPhotoModalOpen(false);
                    setFeedback("Foto profil baru berhasil diperbarui.");
                  }
                };
                r.readAsDataURL(file);
              }}
              className="mt-4 block w-full text-xs"
            />
          </div>
        </div>
      )}
    </div>
  );
}
