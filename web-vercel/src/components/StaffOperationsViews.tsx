"use client";

import React, { useMemo, useState } from "react";
import {
  Camera,
  Check,
  Clock,
  Edit3,
  ExternalLink,
  FileSpreadsheet,
  FileText,
  Lock,
  MapPin,
  Plus,
  RefreshCw,
  RotateCcw,
  Save,
  ScanFace,
  ShieldCheck,
  Trash2,
  Upload,
  X,
} from "lucide-react";
import {
  AbsensiHarianRow,
  CutiRequestRow,
  JatahCutiTahunRow,
  KaryawanRow,
  MONTH_NAMES,
  REQUEST_JAM_PRESETS,
  RequestJamRow,
  SHIFT_LIST,
  SHIFT_OVERRIDE_OPTIONS,
  ShiftOverrideRow,
  calcTieredLegacyLateFine,
  countWorkdays,
  formatIDR,
  makeAvatarSvg,
  makeSelfieSampleSvg,
} from "@/data/mockDatabase";
import { LightboxImageModal } from "@/components/AnalyticsCharts";

// ============================================================
// 1. DATA ABSENSI, DETAIL ABSEN HARIAN, UPLOAD EXCEL, VALIDASI FOTO, REQUEST JAM
// ============================================================
export function DataAbsensiAndValidasiView({
  initialTab = "rekap",
  karyawan,
  absensi,
  setAbsensi,
  requestJam,
  setRequestJam,
}: {
  initialTab?: "rekap" | "validasi" | "request";
  karyawan: KaryawanRow[];
  absensi: AbsensiHarianRow[];
  setAbsensi: React.Dispatch<React.SetStateAction<AbsensiHarianRow[]>>;
  requestJam: RequestJamRow[];
  setRequestJam: React.Dispatch<React.SetStateAction<RequestJamRow[]>>;
}) {
  const [subTab, setSubTab] = useState<"rekap" | "validasi" | "request">(initialTab);
  const [ruleMode, setRuleMode] = useState<"2027" | "legacy">("2027");
  const [bulanIdx, setBulanIdx] = useState(11);
  const [tahun, setTahun] = useState(2026);
  const [filterNip, setFilterNip] = useState("ALL");
  const [filterShift, setFilterShift] = useState("ALL");
  const [searchRekap, setSearchRekap] = useState("");

  // Validasi Foto state (data-absensi.php)
  const [locFilter, setLocFilter] = useState<"all" | "dalam" | "luar">("all");
  const [tipeFilter, setTipeFilter] = useState<"all" | "masuk" | "pulang">("all");
  const [selectedDay, setSelectedDay] = useState<number>(16);
  const [searchVal, setSearchVal] = useState("");

  // Modals
  const [detailNip, setDetailNip] = useState<string | null>(null);
  const [detailFinesOpen, setDetailFinesOpen] = useState(false);
  const [uploadModalOpen, setUploadModalOpen] = useState(false);
  const [uploadResult, setUploadResult] = useState<string | null>(null);
  const [lightbox, setLightbox] = useState<{ src: string; title: string; subtitle?: string } | null>(null);
  const [editJamTarget, setEditJamTarget] = useState<{ id: number; nama: string; masuk: string; pulang: string } | null>(null);

  // Request jam form (request_jam.php)
  const [reqNip, setReqNip] = useState(karyawan[0]?.nip || "");
  const [reqTgl, setReqTgl] = useState("2026-12-16");
  const [reqJam, setReqJam] = useState("09:00");
  const [reqLokasi, setReqLokasi] = useState<"Ya" | "Tidak">("Ya");
  const [reqBulan, setReqBulan] = useState(11);
  const [reqTahun, setReqTahun] = useState(2026);

  const [banner, setBanner] = useState<string | null>(null);

  const rekapFiltered = karyawan.filter((k) => {
    const matchNip = filterNip === "ALL" || k.nip === filterNip;
    const matchShift = filterShift === "ALL" || k.shifting === filterShift;
    const matchQ =
      k.nama.toLowerCase().includes(searchRekap.toLowerCase()) ||
      k.nik.includes(searchRekap);
    return k.status === "Aktif" && matchNip && matchShift && matchQ;
  });

  const validasiFiltered = absensi.filter((a) => {
    const matchLoc = locFilter === "all" || (locFilter === "dalam" ? a.dalamKantor : !a.dalamKantor);
    const matchNip = filterNip === "ALL" || a.nip === filterNip;
    const matchTipe = tipeFilter === "all" || (tipeFilter === "masuk" ? Boolean(a.masuk) : a.pulang !== "-");
    const dayOfRow = Number(a.tanggal.split("-")[2]);
    const matchDay = dayOfRow === selectedDay || selectedDay === 0;
    const matchQ = a.nama.toLowerCase().includes(searchVal.toLowerCase()) || a.nip.includes(searchVal);
    return matchLoc && matchNip && matchTipe && matchDay && matchQ;
  });

  const detailKar = karyawan.find((k) => k.nip === detailNip) || null;
  const dailySampleRows = useMemo(() => {
    if (!detailKar) return [];
    return [
      { no: 1, tanggal: "Sel, 01/12/26", shift: detailKar.shifting, masuk: "09:13", pulang: "18:01", terlambat: 13, jamKerja: "8j 47m", ket: "" },
      { no: 2, tanggal: "Rab, 02/12/26", shift: detailKar.shifting, masuk: "09:33", pulang: "18:00", terlambat: 33, jamKerja: "8j 27m", ket: "" },
      { no: 3, tanggal: "Kam, 03/12/26", shift: detailKar.shifting, masuk: "09:02", pulang: "18:00", terlambat: 2, jamKerja: "8j 58m", ket: "" },
      { no: 4, tanggal: "Sab, 05/12/26", shift: "-", masuk: "-", pulang: "-", terlambat: 0, jamKerja: "-", ket: "Tidak hadir tanpa keterangan" },
      { no: 5, tanggal: "Sen, 07/12/26", shift: "-", masuk: "-", pulang: "-", terlambat: 0, jamKerja: "-", ket: "Cuti: sakit" },
      { no: 6, tanggal: "Sel, 15/12/26", shift: detailKar.shifting, masuk: "08:58", pulang: "18:02", terlambat: 0, jamKerja: "9j 04m", ket: "" },
      { no: 7, tanggal: "Rab, 16/12/26", shift: detailKar.shifting, masuk: "08:55", pulang: "18:04", terlambat: 0, jamKerja: "9j 09m", ket: "" },
    ];
  }, [detailKar]);

  const workingDaysInDec = Array.from({ length: 31 }, (_, i) => i + 1).filter(
    (d) => new Date(2026, 11, d).getDay() !== 0
  );

  return (
    <div className="space-y-5">
      {/* Top 3 Quick Action Cards (absen.php) */}
      <div className="grid gap-3 md:grid-cols-3">
        <button
          type="button"
          onClick={() => setUploadModalOpen(true)}
          className="flex items-center gap-3 rounded-2xl border border-slate-200/80 bg-white p-4 text-left shadow-sm transition hover:border-[#0066FF]/40 dark:border-white/10 dark:bg-[#131822]"
        >
          <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-emerald-50 text-emerald-600 dark:bg-emerald-500/15">
            <FileSpreadsheet className="h-5 w-5" />
          </div>
          <div>
            <p className="text-xs font-extrabold text-slate-900 dark:text-white">Upload Absensi (.xls/.xlsx)</p>
            <p className="text-[11px] text-slate-500">Impor data mesin fingerprint massal</p>
          </div>
        </button>
        <button
          type="button"
          onClick={() => setSubTab("request")}
          className={`flex items-center gap-3 rounded-2xl border p-4 text-left shadow-sm transition ${
            subTab === "request"
              ? "border-[#0066FF] bg-blue-50/40 dark:bg-blue-500/10"
              : "border-slate-200/80 bg-white dark:border-white/10 dark:bg-[#131822]"
          }`}
        >
          <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-blue-50 text-[#0066FF] dark:bg-blue-500/15">
            <Clock className="h-5 w-5" />
          </div>
          <div>
            <p className="text-xs font-extrabold text-slate-900 dark:text-white">Request Jam Absen</p>
            <p className="text-[11px] text-slate-500">{requestJam.length} catatan input manual</p>
          </div>
        </button>
        <button
          type="button"
          onClick={() => setSubTab("validasi")}
          className={`flex items-center gap-3 rounded-2xl border p-4 text-left shadow-sm transition ${
            subTab === "validasi"
              ? "border-[#0066FF] bg-blue-50/40 dark:bg-blue-500/10"
              : "border-slate-200/80 bg-white dark:border-white/10 dark:bg-[#131822]"
          }`}
        >
          <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-amber-50 text-amber-600 dark:bg-amber-500/15">
            <Camera className="h-5 w-5" />
          </div>
          <div>
            <p className="text-xs font-extrabold text-slate-900 dark:text-white">Verifikasi Foto Absensi</p>
            <p className="text-[11px] text-slate-500">
              {absensi.filter((a) => a.verifStatus === "Pending").length} butuh validasi foto & GPS
            </p>
          </div>
        </button>
      </div>

      {/* Sub-navigation tabs */}
      <div className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-slate-200/80 bg-white p-3.5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
        <div className="flex flex-wrap gap-1.5">
          {[
            { id: "rekap" as const, label: "Rekap Absensi (absen.php)" },
            { id: "validasi" as const, label: "Validasi Foto (data-absensi.php)" },
            { id: "request" as const, label: "Request Jam Absen" },
          ].map((t) => (
            <button
              key={t.id}
              type="button"
              onClick={() => setSubTab(t.id)}
              className={`rounded-xl px-3.5 py-2 text-xs font-bold transition ${
                subTab === t.id ? "bg-[#0066FF] text-white" : "bg-slate-100 text-slate-600 dark:bg-white/5 dark:text-slate-300"
              }`}
            >
              {t.label}
            </button>
          ))}
        </div>

        {subTab === "rekap" && (
          <div className="flex items-center gap-1.5 rounded-xl bg-slate-100 p-1 text-xs font-bold dark:bg-white/5">
            <button
              type="button"
              onClick={() => setRuleMode("2027")}
              className={`rounded-lg px-2.5 py-1 ${ruleMode === "2027" ? "bg-white text-[#0066FF] shadow-sm dark:bg-slate-800" : "text-slate-500"}`}
            >
              Skema 2027 (Cuti)
            </button>
            <button
              type="button"
              onClick={() => setRuleMode("legacy")}
              className={`rounded-lg px-2.5 py-1 ${ruleMode === "legacy" ? "bg-white text-amber-600 shadow-sm dark:bg-slate-800" : "text-slate-500"}`}
            >
              Skema &le; 2026 (Denda Rp)
            </button>
          </div>
        )}
      </div>

      {banner && (
        <div className="flex items-center justify-between rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-2.5 text-xs font-semibold text-emerald-700">
          <span>{banner}</span>
          <button type="button" onClick={() => setBanner(null)}>×</button>
        </div>
      )}

      {/* TAB 1: REKAP ABSENSI (11-col grouped table + 5 filters) */}
      {subTab === "rekap" && (
        <div className="space-y-4">
          {ruleMode === "2027" && (
            <div className="rounded-xl border border-blue-200 bg-blue-50/70 px-4 py-3 text-xs text-blue-900 dark:border-blue-500/20 dark:bg-blue-500/10 dark:text-sky-200">
              <strong>Kebijakan Baru 2027:</strong> Jatah 12 cuti + 3 free = <strong>15 hari</strong>. Konversi terlambat{" "}
              <strong>480 menit = 1 hari cuti</strong> (sisa carried over). <strong>Lupa absen masuk</strong> potong 1 cuti (lupa pulang tidak memotong). Setelah jatah habis, aktif kuota <strong>Free 300 menit</strong>, selebihnya pro-rate <strong>Gapok ÷ 25</strong>.
            </div>
          )}

          <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
            <div className="mb-4 flex flex-wrap items-center gap-2">
              <select
                value={bulanIdx}
                onChange={(e) => setBulanIdx(Number(e.target.value))}
                className="rounded-xl border border-slate-200 bg-slate-50 px-3 py-2 text-xs font-semibold dark:border-white/10 dark:bg-white/5"
              >
                {MONTH_NAMES.map((m, idx) => (
                  <option key={m} value={idx}>{m}</option>
                ))}
              </select>
              <select
                value={tahun}
                onChange={(e) => setTahun(Number(e.target.value))}
                className="rounded-xl border border-slate-200 bg-slate-50 px-3 py-2 text-xs font-semibold dark:border-white/10 dark:bg-white/5"
              >
                {[2027, 2026, 2025, 2024].map((y) => (
                  <option key={y} value={y}>{y}</option>
                ))}
              </select>
              <select
                value={filterNip}
                onChange={(e) => setFilterNip(e.target.value)}
                className="rounded-xl border border-slate-200 bg-slate-50 px-3 py-2 text-xs font-semibold dark:border-white/10 dark:bg-white/5"
              >
                <option value="ALL">-- Semua Karyawan --</option>
                {karyawan.map((k) => (
                  <option key={k.nip} value={k.nip}>{k.nama}</option>
                ))}
              </select>
              <select
                value={filterShift}
                onChange={(e) => setFilterShift(e.target.value)}
                className="rounded-xl border border-slate-200 bg-slate-50 px-3 py-2 text-xs font-semibold dark:border-white/10 dark:bg-white/5"
              >
                <option value="ALL">-- Semua Shift --</option>
                {SHIFT_LIST.map((s) => (
                  <option key={s.code} value={s.code}>{s.code} ({s.shortLabel})</option>
                ))}
              </select>
              <input
                value={searchRekap}
                onChange={(e) => setSearchRekap(e.target.value)}
                placeholder="Cari cepat nama/NIK..."
                className="rounded-xl border border-slate-200 bg-slate-50 px-3 py-2 text-xs dark:border-white/10 dark:bg-white/5"
              />
              <button
                type="button"
                onClick={() => {
                  setFilterNip("ALL");
                  setFilterShift("ALL");
                  setSearchRekap("");
                }}
                className="inline-flex items-center gap-1 rounded-xl border border-slate-200 px-3 py-2 text-xs font-bold text-slate-600"
              >
                <RotateCcw className="h-3.5 w-3.5" /> Reset
              </button>
            </div>

            <div className="overflow-x-auto">
              <table className="w-full border-collapse text-left text-xs">
                <thead className="border-b border-slate-200 bg-slate-50/80 text-slate-600 dark:border-white/10 dark:bg-white/5">
                  <tr>
                    <th rowSpan={2} className="border-r border-slate-200/70 px-3 py-2 font-semibold dark:border-white/10">NIK</th>
                    <th rowSpan={2} className="border-r border-slate-200/70 px-3 py-2 font-semibold dark:border-white/10">Nama Karyawan</th>
                    <th rowSpan={2} className="border-r border-slate-200/70 px-3 py-2 font-semibold dark:border-white/10">Shift</th>
                    <th colSpan={2} className="border-b border-r border-slate-200/70 px-3 py-1.5 text-center font-bold text-rose-600 dark:border-white/10">
                      Terlambat
                    </th>
                    <th colSpan={2} className="border-b border-r border-slate-200/70 px-3 py-1.5 text-center font-bold text-amber-600 dark:border-white/10">
                      Tidak Absen
                    </th>
                    <th rowSpan={2} className="px-3 py-2 text-center font-semibold">Hadir</th>
                    <th rowSpan={2} className="px-3 py-2 text-center font-semibold">Cuti</th>
                    <th rowSpan={2} className="px-3 py-2 text-center font-semibold">Alfa</th>
                    <th rowSpan={2} className="px-3 py-2 text-right font-semibold">
                      {ruleMode === "2027" ? "Total Potong Cuti" : "Total Denda (Rp)"}
                    </th>
                  </tr>
                  <tr>
                    <th className="px-3 py-1.5 text-[11px] font-semibold">Menit (+Sisa)</th>
                    <th className="border-r border-slate-200/70 px-3 py-1.5 text-[11px] font-semibold dark:border-white/10">
                      {ruleMode === "2027" ? "Potong Cuti & Sisa" : "Rupiah"}
                    </th>
                    <th className="px-3 py-1.5 text-[11px] font-semibold">Jumlah (M / P)</th>
                    <th className="border-r border-slate-200/70 px-3 py-1.5 text-[11px] font-semibold dark:border-white/10">
                      {ruleMode === "2027" ? "Potong Cuti" : "Rupiah"}
                    </th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100 dark:divide-white/5">
                  {rekapFiltered.map((k) => {
                    const potCutiTelat = Math.floor(k.telatMenit / 480);
                    const sisaMenit = k.telatMenit % 480;
                    const missM = k.tidakAbsenMasukCount ?? k.tidakAbsenCount;
                    const missP = k.tidakAbsenPulangCount ?? 0;
                    const potCutiMiss = missM;
                    const totalCutiAbsen = potCutiTelat + potCutiMiss;
                    const alfa = Math.max(0, 22 - k.hadirCount - Math.min(k.cutiTerpakai, 3));
                    const dendaTelatRp = calcTieredLegacyLateFine(k.telatMenit, 20);
                    const dendaMissRp = k.tidakAbsenCount * 25000;
                    const totalDendaRp = dendaTelatRp + dendaMissRp;

                    return (
                      <tr key={k.nip} className="hover:bg-slate-50/70 dark:hover:bg-white/[0.02]">
                        <td className="px-3 py-2.5 font-mono text-slate-500">{k.nik}</td>
                        <td className="px-3 py-2.5">
                          <button
                            type="button"
                            onClick={() => setDetailNip(k.nip)}
                            className="flex items-center gap-2 text-left font-bold text-[#0066FF] hover:underline"
                          >
                            {/* eslint-disable-next-line @next/next/no-img-element */}
                            <img src={k.pasPhoto || makeAvatarSvg(k.nama.slice(0, 2))} alt={k.nama} className="h-7 w-7 rounded-full" />
                            <span>{k.nama}</span>
                          </button>
                        </td>
                        <td className="px-3 py-2.5 font-mono">{k.shifting}</td>
                        <td className="px-3 py-2.5 font-semibold text-rose-600">{k.telatMenit}m</td>
                        <td className="px-3 py-2.5">
                          {ruleMode === "2027"
                            ? `${potCutiTelat} hr (sisa ${sisaMenit}m)`
                            : formatIDR(dendaTelatRp)}
                        </td>
                        <td className="px-3 py-2.5">
                          M:{missM} · P:{missP}
                        </td>
                        <td className="px-3 py-2.5">
                          {ruleMode === "2027" ? `${potCutiMiss} hr` : formatIDR(dendaMissRp)}
                        </td>
                        <td className="px-3 py-2.5 text-center font-semibold">{k.hadirCount}</td>
                        <td className="px-3 py-2.5 text-center">{k.cutiTerpakai}</td>
                        <td className="px-3 py-2.5 text-center text-rose-600">{alfa}</td>
                        <td className="px-3 py-2.5 text-right font-extrabold">
                          {ruleMode === "2027" ? (
                            <span className="text-rose-600">{totalCutiAbsen} Hari</span>
                          ) : (
                            <span className="text-amber-600">{formatIDR(totalDendaRp)}</span>
                          )}
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>
          </div>
        </div>
      )}

      {/* TAB 2: VALIDASI FOTO (data-absensi.php w/ Sync, Working-Days Picker, Masuk/Pulang Split, Zoom & Edit Jam) */}
      {subTab === "validasi" && (
        <div className="space-y-4 rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div>
              <h3 className="text-sm font-bold text-slate-900 dark:text-white">Verifikasi Foto Presensi Harian</h3>
              <p className="text-xs text-slate-500">Pilih tanggal kerja untuk memeriksa pasangan Absen Masuk & Pulang.</p>
            </div>
            <button
              type="button"
              onClick={() => setBanner("Sync Foto Presensi berhasil menyinkronkan foto mobile terbaru.")}
              className="inline-flex items-center gap-1.5 rounded-xl bg-emerald-600 px-3.5 py-2 text-xs font-bold text-white"
            >
              <RefreshCw className="h-3.5 w-3.5" /> Sync Foto Presensi
            </button>
          </div>

          {/* Working Days Date Picker */}
          <div>
            <div className="mb-1.5 flex items-center justify-between text-[11px] font-semibold text-slate-500">
              <span>Pilih Hari Kerja ({MONTH_NAMES[bulanIdx]} {tahun}):</span>
              <button
                type="button"
                onClick={() => setSelectedDay(0)}
                className={`rounded-lg px-2 py-0.5 font-bold ${selectedDay === 0 ? "bg-[#0066FF] text-white" : "bg-slate-100 text-slate-600"}`}
              >
                Tampilkan Semua Tanggal
              </button>
            </div>
            <div className="grid grid-cols-9 gap-1.5 sm:grid-cols-14">
              {workingDaysInDec.map((d) => {
                const count = absensi.filter((a) => Number(a.tanggal.split("-")[2]) === d).length;
                return (
                  <button
                    key={d}
                    type="button"
                    onClick={() => setSelectedDay(d)}
                    className={`relative rounded-xl border py-1.5 text-center text-xs font-bold transition ${
                      selectedDay === d
                        ? "border-[#0066FF] bg-[#0066FF] text-white"
                        : "border-slate-200 bg-slate-50 text-slate-700 hover:border-[#0066FF] dark:border-white/10 dark:bg-white/5 dark:text-slate-200"
                    }`}
                  >
                    {d}
                    {count > 0 && (
                      <span
                        className="absolute right-1 top-1 h-1.5 w-1.5 rounded-full bg-emerald-500"
                        title={`${count} foto`}
                      />
                    )}
                  </button>
                );
              })}
            </div>
          </div>

          {/* Filter Controls */}
          <div className="flex flex-wrap items-center gap-2">
            <select
              value={filterNip}
              onChange={(e) => setFilterNip(e.target.value)}
              className="rounded-xl border border-slate-200 bg-slate-50 px-3 py-1.5 text-xs font-semibold dark:border-white/10 dark:bg-white/5"
            >
              <option value="ALL">Semua Karyawan</option>
              {karyawan.map((k) => (
                <option key={k.nip} value={k.nip}>{k.nama}</option>
              ))}
            </select>
            <select
              value={locFilter}
              onChange={(e) => setLocFilter(e.target.value as typeof locFilter)}
              className="rounded-xl border border-slate-200 bg-slate-50 px-3 py-1.5 text-xs font-semibold dark:border-white/10 dark:bg-white/5"
            >
              <option value="all">Semua Lokasi</option>
              <option value="dalam">Di Kantor (&le;150m)</option>
              <option value="luar">Luar Kantor (&gt;150m)</option>
            </select>
            <select
              value={tipeFilter}
              onChange={(e) => setTipeFilter(e.target.value as typeof tipeFilter)}
              className="rounded-xl border border-slate-200 bg-slate-50 px-3 py-1.5 text-xs font-semibold dark:border-white/10 dark:bg-white/5"
            >
              <option value="all">Semua Tipe</option>
              <option value="masuk">Hanya Masuk</option>
              <option value="pulang">Hanya Pulang</option>
            </select>
            <input
              value={searchVal}
              onChange={(e) => setSearchVal(e.target.value)}
              placeholder="Cari nama/NIP..."
              className="rounded-xl border border-slate-200 bg-slate-50 px-3 py-1.5 text-xs dark:border-white/10 dark:bg-white/5"
            />
            <button
              type="button"
              onClick={() => {
                setFilterNip("ALL");
                setLocFilter("all");
                setTipeFilter("all");
                setSelectedDay(16);
                setSearchVal("");
              }}
              className="rounded-xl border border-slate-200 px-3 py-1.5 text-xs font-bold text-slate-600"
            >
              Reset
            </button>
          </div>

          {/* Employee Cards w/ Side-by-Side ABSEN MASUK & ABSEN PULANG */}
          <div className="space-y-4">
            {validasiFiltered.map((a) => (
              <div key={a.id} className="rounded-2xl border border-slate-200/80 bg-slate-50/50 p-4 dark:border-white/10 dark:bg-white/[0.02]">
                <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
                  <div className="flex items-center gap-2.5">
                    {/* eslint-disable-next-line @next/next/no-img-element */}
                    <img src={makeAvatarSvg(a.nama.slice(0, 2).toUpperCase())} alt={a.nama} className="h-9 w-9 rounded-full" />
                    <div>
                      <p className="text-xs font-extrabold text-slate-900 dark:text-white">{a.nama}</p>
                      <p className="text-[11px] text-slate-500">
                        NIP {a.nip} • {a.jabatan} • Tanggal {a.tanggal}
                      </p>
                    </div>
                  </div>
                  <button
                    type="button"
                    onClick={() => setEditJamTarget({ id: a.id, nama: a.nama, masuk: a.masuk, pulang: a.pulang })}
                    className="inline-flex items-center gap-1 rounded-xl border border-slate-200 bg-white px-2.5 py-1 text-[11px] font-bold text-slate-700"
                  >
                    <Edit3 className="h-3 w-3" /> Edit Jam
                  </button>
                </div>

                <div className="grid gap-3 md:grid-cols-2">
                  {/* ABSEN MASUK BOX */}
                  <div className="flex gap-3 rounded-xl border border-slate-200 bg-white p-3 dark:border-white/10 dark:bg-slate-900">
                    <button
                      type="button"
                      onClick={() =>
                        setLightbox({
                          src: a.fotoMasuk || makeSelfieSampleSvg(a.nama, "Masuk"),
                          title: `Foto Absen Masuk — ${a.nama}`,
                          subtitle: `${a.tanggal} • ${a.masuk} WIB`,
                        })
                      }
                      className="shrink-0 overflow-hidden rounded-xl border border-slate-200"
                    >
                      {/* eslint-disable-next-line @next/next/no-img-element */}
                      <img src={a.fotoMasuk || makeSelfieSampleSvg(a.nama, "Masuk")} alt="masuk" className="h-20 w-20 object-cover" />
                    </button>
                    <div className="min-w-0 flex-1 text-xs">
                      <div className="flex items-center justify-between gap-1">
                        <span className="font-extrabold text-emerald-700">ABSEN MASUK</span>
                        <span className="rounded bg-blue-50 px-1.5 py-0.5 text-[10px] font-bold text-[#0066FF]">
                          Face {a.faceConfidence}%
                        </span>
                      </div>
                      <p className="mt-0.5 font-mono font-bold text-slate-900 dark:text-white">{a.masuk} WIB</p>
                      <p className="truncate text-[11px] text-slate-500">{a.lokasi}</p>
                      <a
                        href={`https://www.google.com/maps?q=${a.koordinat}`}
                        target="_blank"
                        rel="noreferrer"
                        className="mt-1 inline-flex items-center gap-1 text-[11px] font-semibold text-[#0066FF] hover:underline"
                      >
                        <MapPin className="h-3 w-3" /> Google Maps <ExternalLink className="h-2.5 w-2.5" />
                      </a>
                      <div className="mt-2 flex gap-1.5">
                        <button
                          type="button"
                          disabled={a.verifStatus === "Approved"}
                          onClick={() => setAbsensi((p) => p.map((r) => (r.id === a.id ? { ...r, verifStatus: "Approved" } : r)))}
                          className="rounded-lg bg-emerald-600 px-2.5 py-1 text-[10px] font-bold text-white disabled:opacity-40"
                        >
                          {a.verifStatus === "Approved" ? "APPROVED" : "Approve"}
                        </button>
                        <button
                          type="button"
                          disabled={a.verifStatus === "Rejected"}
                          onClick={() => setAbsensi((p) => p.map((r) => (r.id === a.id ? { ...r, verifStatus: "Rejected" } : r)))}
                          className="rounded-lg bg-rose-50 px-2.5 py-1 text-[10px] font-bold text-rose-600 disabled:opacity-40"
                        >
                          {a.verifStatus === "Rejected" ? "REJECTED" : "Reject"}
                        </button>
                      </div>
                    </div>
                  </div>

                  {/* ABSEN PULANG BOX */}
                  <div className="flex gap-3 rounded-xl border border-slate-200 bg-white p-3 dark:border-white/10 dark:bg-slate-900">
                    {a.pulang !== "-" ? (
                      <button
                        type="button"
                        onClick={() =>
                          setLightbox({
                            src: a.fotoPulang || makeSelfieSampleSvg(a.nama, "Pulang"),
                            title: `Foto Absen Pulang — ${a.nama}`,
                            subtitle: `${a.tanggal} • ${a.pulang} WIB`,
                          })
                        }
                        className="shrink-0 overflow-hidden rounded-xl border border-slate-200"
                      >
                        {/* eslint-disable-next-line @next/next/no-img-element */}
                        <img src={a.fotoPulang || makeSelfieSampleSvg(a.nama, "Pulang")} alt="pulang" className="h-20 w-20 object-cover" />
                      </button>
                    ) : (
                      <div className="flex h-20 w-20 shrink-0 items-center justify-center rounded-xl bg-slate-100 text-[10px] font-bold text-slate-400">
                        Belum Pulang
                      </div>
                    )}
                    <div className="min-w-0 flex-1 text-xs">
                      <div className="flex items-center justify-between gap-1">
                        <span className="font-extrabold text-[#0066FF]">ABSEN PULANG</span>
                        <span className="text-[10px] font-semibold text-slate-400">Durasi {a.durasi}</span>
                      </div>
                      <p className="mt-0.5 font-mono font-bold text-slate-900 dark:text-white">{a.pulang} WIB</p>
                      <p className="truncate text-[11px] text-slate-500">{a.lokasiPulang || a.lokasi}</p>
                      {a.koordinatPulang && (
                        <a
                          href={`https://www.google.com/maps?q=${a.koordinatPulang}`}
                          target="_blank"
                          rel="noreferrer"
                          className="mt-1 inline-flex items-center gap-1 text-[11px] font-semibold text-[#0066FF] hover:underline"
                        >
                          <MapPin className="h-3 w-3" /> Google Maps <ExternalLink className="h-2.5 w-2.5" />
                        </a>
                      )}
                      {a.pulang !== "-" && (
                        <div className="mt-2 flex gap-1.5">
                          <button
                            type="button"
                            disabled={a.verifPulangStatus === "Approved"}
                            onClick={() => setAbsensi((p) => p.map((r) => (r.id === a.id ? { ...r, verifPulangStatus: "Approved" } : r)))}
                            className="rounded-lg bg-emerald-600 px-2.5 py-1 text-[10px] font-bold text-white disabled:opacity-40"
                          >
                            {a.verifPulangStatus === "Approved" ? "APPROVED" : "Approve"}
                          </button>
                          <button
                            type="button"
                            disabled={a.verifPulangStatus === "Rejected"}
                            onClick={() => setAbsensi((p) => p.map((r) => (r.id === a.id ? { ...r, verifPulangStatus: "Rejected" } : r)))}
                            className="rounded-lg bg-rose-50 px-2.5 py-1 text-[10px] font-bold text-rose-600 disabled:opacity-40"
                          >
                            {a.verifPulangStatus === "Rejected" ? "REJECTED" : "Reject"}
                          </button>
                        </div>
                      )}
                    </div>
                  </div>
                </div>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* TAB 3: REQUEST JAM ABSEN (12 presets + Filter Bulan/Tahun + 5-col Table) */}
      {subTab === "request" && (
        <div className="grid gap-5 lg:grid-cols-3">
          <form
            onSubmit={(e) => {
              e.preventDefault();
              const k = karyawan.find((x) => x.nip === reqNip);
              if (!k) return;
              const preset = REQUEST_JAM_PRESETS.find((p) => p.value === reqJam);
              setRequestJam((p) => [
                {
                  id: Date.now(),
                  nip: k.nip,
                  nama: k.nama,
                  tanggal: reqTgl,
                  jam: reqJam.replace("-W", ""),
                  keterangan: `Kantor (${reqLokasi}) · ${preset?.label || reqJam}`,
                },
                ...p,
              ]);
              setBanner(`Request jam absen manual ${k.nama} berhasil ditambahkan.`);
            }}
            className="space-y-3 rounded-2xl border border-slate-200/80 bg-white p-5 text-xs shadow-sm dark:border-white/10 dark:bg-[#131822]"
          >
            <h3 className="text-sm font-bold text-slate-900 dark:text-white">Input Request Jam Absen</h3>
            <label className="block font-semibold text-slate-600">
              Karyawan
              <select
                value={reqNip}
                onChange={(e) => setReqNip(e.target.value)}
                className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
              >
                {karyawan.map((k) => (
                  <option key={k.nip} value={k.nip}>{k.nama} (NIK {k.nik})</option>
                ))}
              </select>
            </label>
            <label className="block font-semibold text-slate-600">
              Tanggal
              <input
                type="date"
                value={reqTgl}
                onChange={(e) => setReqTgl(e.target.value)}
                className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
              />
            </label>
            <label className="block font-semibold text-slate-600">
              Absen Manual di Jam (14 Preset Shift)
              <select
                value={reqJam}
                onChange={(e) => setReqJam(e.target.value)}
                className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
              >
                {REQUEST_JAM_PRESETS.map((p) => (
                  <option key={p.value} value={p.value}>{p.label}</option>
                ))}
              </select>
            </label>
            <label className="block font-semibold text-slate-600">
              Absen di Lokasi Kantor?
              <select
                value={reqLokasi}
                onChange={(e) => setReqLokasi(e.target.value as "Ya" | "Tidak")}
                className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
              >
                <option value="Ya">Ya (Sesuai Radius Kantor)</option>
                <option value="Tidak">Tidak (Luar Kantor / Tugas Luar)</option>
              </select>
            </label>
            <button type="submit" className="w-full rounded-xl bg-[#0066FF] py-2.5 font-bold text-white">
              Simpan Request Jam
            </button>
          </form>

          <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822] lg:col-span-2">
            <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
              <h3 className="text-sm font-bold text-slate-900 dark:text-white">Daftar Request Jam Manual</h3>
              <div className="flex items-center gap-2 text-xs">
                <select value={reqBulan} onChange={(e) => setReqBulan(Number(e.target.value))} className="rounded-lg border border-slate-200 px-2.5 py-1.5">
                  {MONTH_NAMES.map((m, i) => <option key={m} value={i}>{m}</option>)}
                </select>
                <select value={reqTahun} onChange={(e) => setReqTahun(Number(e.target.value))} className="rounded-lg border border-slate-200 px-2.5 py-1.5">
                  {[2027, 2026].map((y) => <option key={y} value={y}>{y}</option>)}
                </select>
              </div>
            </div>
            <div className="overflow-x-auto">
              <table className="w-full text-left text-xs">
                <thead className="border-b border-slate-200 text-slate-500 dark:border-white/10">
                  <tr>
                    <th className="px-3 py-2">No</th>
                    <th className="px-3 py-2">Nama</th>
                    <th className="px-3 py-2">Tanggal</th>
                    <th className="px-3 py-2">Jam</th>
                    <th className="px-3 py-2 text-right">Aksi</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100 dark:divide-white/5">
                  {requestJam.map((r, idx) => (
                    <tr key={r.id}>
                      <td className="px-3 py-2.5">{idx + 1}</td>
                      <td className="px-3 py-2.5">
                        <p className="font-bold text-slate-900 dark:text-white">{r.nama}</p>
                        <p className="text-[11px] text-slate-400">{r.keterangan}</p>
                      </td>
                      <td className="px-3 py-2.5">{r.tanggal}</td>
                      <td className="px-3 py-2.5 font-mono font-bold text-[#0066FF]">{r.jam}</td>
                      <td className="px-3 py-2.5 text-right">
                        <button
                          type="button"
                          onClick={() => setRequestJam((p) => p.filter((x) => x.id !== r.id))}
                          className="rounded-lg bg-rose-50 px-2 py-1 text-[11px] font-bold text-rose-600"
                        >
                          Hapus
                        </button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        </div>
      )}

      {/* Modal Detail Absensi Harian (detail-absen.php) */}
      {detailKar && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/55 p-4 backdrop-blur-sm">
          <div className="max-h-[92vh] w-full max-w-4xl overflow-y-auto rounded-2xl border border-slate-200 bg-white p-6 shadow-2xl dark:border-white/10 dark:bg-[#131822]">
            <div className="flex items-center justify-between border-b border-slate-100 pb-3 dark:border-white/10">
              <div>
                <h3 className="text-base font-extrabold text-slate-900 dark:text-white">
                  Detail Absen Bulanan — {detailKar.nama} (NIK {detailKar.nik})
                </h3>
                <p className="text-xs text-slate-500">
                  Periode {MONTH_NAMES[bulanIdx]} {tahun} · Shift Default {detailKar.shifting}
                </p>
              </div>
              <button type="button" onClick={() => setDetailNip(null)} className="rounded-lg p-1 text-slate-400">
                <X className="h-4 w-4" />
              </button>
            </div>

            {/* 4 Summary Cards */}
            <div className="mt-4 grid gap-3 text-xs sm:grid-cols-4">
              <div className="rounded-xl bg-slate-50 p-3 dark:bg-white/5">
                <p className="text-slate-400">Total Terlambat</p>
                <p className="mt-0.5 text-base font-extrabold text-rose-600">{detailKar.telatMenit} Menit</p>
              </div>
              <div className="rounded-xl bg-slate-50 p-3 dark:bg-white/5">
                <p className="text-slate-400">Total Tidak Absen</p>
                <p className="mt-0.5 text-base font-extrabold text-amber-600">{detailKar.tidakAbsenCount} Kali</p>
              </div>
              <div className="rounded-xl bg-slate-50 p-3 dark:bg-white/5">
                <p className="text-slate-400">Hadir & Cuti</p>
                <p className="mt-0.5 text-base font-extrabold text-emerald-600">
                  {detailKar.hadirCount} Hr • {detailKar.cutiTerpakai} Cuti
                </p>
              </div>
              <button
                type="button"
                onClick={() => setDetailFinesOpen((p) => !p)}
                className="rounded-xl border border-blue-200 bg-blue-50/70 p-3 text-left"
              >
                <p className="text-[#0066FF]">Rincian Skema / Denda</p>
                <p className="mt-0.5 text-base font-extrabold text-[#0066FF]">
                  {ruleMode === "2027"
                    ? `${Math.floor(detailKar.telatMenit / 480) + detailKar.tidakAbsenCount} Hari Cuti`
                    : formatIDR(calcTieredLegacyLateFine(detailKar.telatMenit) + detailKar.tidakAbsenCount * 25000)}
                </p>
              </button>
            </div>

            {detailFinesOpen && (
              <div className="mt-3 rounded-xl border border-amber-200 bg-amber-50/70 p-3 text-xs text-amber-900">
                <strong>Simulasi Rincian Skema Perhitungan:</strong> Telat {detailKar.telatMenit}m → 20m free, 21-80m @ Rp 300/m, 81-140m @ Rp 600/m, &gt;140m @ Rp 2.000/m (atau konversi 480m = 1 cuti pada aturan 2027).
              </div>
            )}

            {/* Day-by-Day Month Attendance Table */}
            <div className="mt-4 overflow-x-auto">
              <table className="w-full text-left text-xs">
                <thead className="bg-[#0066FF] text-white">
                  <tr>
                    <th className="px-3 py-2">No</th>
                    <th className="px-3 py-2">Tanggal</th>
                    <th className="px-3 py-2">Shift</th>
                    <th className="px-3 py-2">Masuk</th>
                    <th className="px-3 py-2">Pulang</th>
                    <th className="px-3 py-2">Terlambat</th>
                    <th className="px-3 py-2">Jam Kerja</th>
                    <th className="px-3 py-2">Keterangan</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100 dark:divide-white/5">
                  {dailySampleRows.map((row) => (
                    <tr key={row.no} className={row.terlambat > 0 ? "bg-rose-50/60 dark:bg-rose-500/5" : ""}>
                      <td className="px-3 py-2">{row.no}</td>
                      <td className="px-3 py-2 font-semibold">{row.tanggal}</td>
                      <td className="px-3 py-2">
                        <span className="rounded bg-slate-100 px-1.5 py-0.5 font-mono text-[11px] font-bold">{row.shift}</span>
                      </td>
                      <td className="px-3 py-2 font-mono">{row.masuk}</td>
                      <td className="px-3 py-2 font-mono">{row.pulang}</td>
                      <td className="px-3 py-2 font-bold text-rose-600">{row.terlambat > 0 ? `${row.terlambat} m` : "-"}</td>
                      <td className="px-3 py-2">{row.jamKerja}</td>
                      <td className="px-3 py-2">
                        {row.ket ? (
                          <span className="rounded-full bg-sky-100 px-2 py-0.5 text-[10px] font-bold text-sky-700">{row.ket}</span>
                        ) : (
                          <span className="text-slate-400">Normal</span>
                        )}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        </div>
      )}

      {/* Modal Upload Absen Excel (upload-absen.php) */}
      {uploadModalOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4 backdrop-blur-sm">
          <div className="w-full max-w-md rounded-2xl border border-slate-200 bg-white p-6 shadow-2xl dark:border-white/10 dark:bg-[#131822]">
            <div className="flex items-center justify-between">
              <h3 className="text-base font-bold text-slate-900 dark:text-white">Upload Absensi (.xls / .xlsx)</h3>
              <button type="button" onClick={() => setUploadModalOpen(false)} className="text-slate-400"><X className="h-4 w-4" /></button>
            </div>
            <p className="mt-2 text-xs text-slate-500">
              Unggah file export mesin fingerprint format `.xls` atau `.xlsx`. Pastikan kolom NIP, Tanggal, dan Jam Scan sesuai template standar.
            </p>
            <input
              type="file"
              accept=".xls,.xlsx,.csv"
              onChange={(e) => {
                const f = e.target.files?.[0];
                if (f) setUploadResult(`File "${f.name}" siap diimpor (simulasi 42 baris absensi diproses).`);
              }}
              className="mt-4 block w-full text-xs"
            />
            {uploadResult && <p className="mt-3 rounded-xl bg-emerald-50 p-3 text-xs font-semibold text-emerald-700">{uploadResult}</p>}
            <div className="mt-5 flex justify-end gap-2">
              <button type="button" onClick={() => setUploadModalOpen(false)} className="rounded-xl border border-slate-200 px-4 py-2 text-xs font-bold">Tutup</button>
              <button
                type="button"
                onClick={() => {
                  setUploadModalOpen(false);
                  setBanner("Impor absensi Excel berhasil disimulasikan.");
                }}
                className="rounded-xl bg-[#0066FF] px-4 py-2 text-xs font-bold text-white"
              >
                Proses Impor
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Modal Edit Jam Absen (edit_jam_absen.php) */}
      {editJamTarget && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4 backdrop-blur-sm">
          <form
            onSubmit={(e) => {
              e.preventDefault();
              setAbsensi((p) =>
                p.map((r) =>
                  r.id === editJamTarget.id ? { ...r, masuk: editJamTarget.masuk, pulang: editJamTarget.pulang } : r
                )
              );
              setBanner(`Jam absen ${editJamTarget.nama} diperbarui.`);
              setEditJamTarget(null);
            }}
            className="w-full max-w-sm rounded-2xl border border-slate-200 bg-white p-6 shadow-2xl dark:border-white/10 dark:bg-[#131822]"
          >
            <h3 className="text-sm font-bold">Edit Jam Absen — {editJamTarget.nama}</h3>
            <div className="mt-4 space-y-3 text-xs">
              <label className="block font-semibold">
                Jam Masuk
                <input
                  value={editJamTarget.masuk}
                  onChange={(e) => setEditJamTarget((p) => (p ? { ...p, masuk: e.target.value } : p))}
                  className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 font-mono"
                />
              </label>
              <label className="block font-semibold">
                Jam Pulang
                <input
                  value={editJamTarget.pulang}
                  onChange={(e) => setEditJamTarget((p) => (p ? { ...p, pulang: e.target.value } : p))}
                  className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 font-mono"
                />
              </label>
            </div>
            <div className="mt-5 flex justify-end gap-2">
              <button type="button" onClick={() => setEditJamTarget(null)} className="rounded-xl border border-slate-200 px-3.5 py-2 text-xs font-bold">Batal</button>
              <button type="submit" className="rounded-xl bg-[#0066FF] px-3.5 py-2 text-xs font-bold text-white">Simpan</button>
            </div>
          </form>
        </div>
      )}

      <LightboxImageModal
        src={lightbox?.src || null}
        title={lightbox?.title || ""}
        subtitle={lightbox?.subtitle}
        onClose={() => setLightbox(null)}
      />
    </div>
  );
}

// ============================================================
// 2. VERIFIKASI WAJAH LENGKAP (verifikasi-wajah.php)
// ============================================================
export function VerifikasiWajahFullView({
  karyawan,
  setKaryawan,
  absensi,
}: {
  karyawan: KaryawanRow[];
  setKaryawan: React.Dispatch<React.SetStateAction<KaryawanRow[]>>;
  absensi: AbsensiHarianRow[];
}) {
  const [tab, setTab] = useState<"peserta" | "persetujuan" | "logs">("peserta");
  const [filterMode, setFilterMode] = useState<"all" | "off" | "trial" | "strict" | "approved" | "unregistered">("all");
  const [search, setSearch] = useState("");
  const [enrollTarget, setEnrollTarget] = useState<KaryawanRow | null>(null);
  const [enrollPreview, setEnrollPreview] = useState<string>("");
  const [lightbox, setLightbox] = useState<{ src: string; title: string } | null>(null);
  const [banner, setBanner] = useState<string | null>(null);

  const pendingApprovals = karyawan.filter((k) => k.faceState === "pending");
  const approvedCount = karyawan.filter((k) => k.faceState === "approved").length;

  const filtered = karyawan.filter((k) => {
    const matchMode =
      filterMode === "all" ||
      (filterMode === "approved" && k.faceState === "approved") ||
      (filterMode === "unregistered" && k.faceState === "unregistered") ||
      k.faceMode === filterMode;
    const matchQ = k.nama.toLowerCase().includes(search.toLowerCase()) || k.nik.includes(search);
    return matchMode && matchQ;
  });

  return (
    <div className="space-y-5">
      {/* Header Status */}
      <div className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
        <div className="flex items-center gap-3">
          <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-emerald-50 text-emerald-600">
            <ScanFace className="h-5 w-5" />
          </div>
          <div>
            <div className="flex items-center gap-2">
              <span className="h-2.5 w-2.5 animate-pulse rounded-full bg-emerald-500" />
              <h3 className="text-sm font-bold text-slate-900 dark:text-white">
                Engine Aktif · OpenCV YuNet + SFace (Threshold 0.38)
              </h3>
            </div>
            <p className="text-xs text-slate-500">Kontrol mode verifikasi wajah per karyawan, pendaftaran admin, & log skor.</p>
          </div>
        </div>
        <div className="flex flex-wrap gap-1.5">
          {[
            { id: "peserta" as const, label: `Peserta & Mode (${karyawan.length})` },
            { id: "persetujuan" as const, label: `Persetujuan (${pendingApprovals.length})` },
            { id: "logs" as const, label: `Log Skor (${absensi.length})` },
          ].map((t) => (
            <button
              key={t.id}
              type="button"
              onClick={() => setTab(t.id)}
              className={`rounded-xl px-3.5 py-2 text-xs font-bold ${
                tab === t.id ? "bg-[#0066FF] text-white" : "bg-slate-100 text-slate-600 dark:bg-white/5 dark:text-slate-300"
              }`}
            >
              {t.label}
            </button>
          ))}
        </div>
      </div>

      {/* 4 KPI Cards */}
      <div className="grid gap-3 sm:grid-cols-4">
        <div className="rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <p className="text-xs text-slate-500">Mode Strict (Wajib)</p>
          <p className="mt-1 text-2xl font-extrabold text-emerald-600">{karyawan.filter((k) => k.faceMode === "strict").length}</p>
        </div>
        <div className="rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <p className="text-xs text-slate-500">Mode Uji Coba (Trial)</p>
          <p className="mt-1 text-2xl font-extrabold text-amber-600">{karyawan.filter((k) => k.faceMode === "trial").length}</p>
        </div>
        <div className="rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <p className="text-xs text-slate-500">Mode OFF</p>
          <p className="mt-1 text-2xl font-extrabold text-slate-600">{karyawan.filter((k) => k.faceMode === "off").length}</p>
        </div>
        <div className="rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <p className="text-xs text-slate-500">Pending / Approved Aktif</p>
          <p className="mt-1 text-2xl font-extrabold text-[#0066FF]">
            {pendingApprovals.length} <span className="text-sm font-bold text-slate-400">/ {approvedCount} aktif</span>
          </p>
        </div>
      </div>

      {/* Mode Explanation Banner */}
      <div className="grid gap-2 rounded-2xl border border-blue-200 bg-blue-50/70 p-3.5 text-[11px] text-blue-900 sm:grid-cols-3 dark:border-blue-500/20 dark:bg-blue-500/10 dark:text-sky-200">
        <div><strong>OFF:</strong> Selfie tanpa pemindaian biometrik.</div>
        <div><strong>Uji Coba (Trial):</strong> Skor dicatat ke log, tetap boleh masuk meski mismatch.</div>
        <div><strong>Wajib (Strict):</strong> Tolak langsung bila wajah tidak cocok (&lt;0.38).</div>
      </div>

      {banner && (
        <div className="rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-2.5 text-xs font-semibold text-emerald-700">
          {banner}
        </div>
      )}

      {tab === "peserta" && (
        <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <div className="mb-4 flex flex-wrap items-center justify-between gap-2">
            <select
              value={filterMode}
              onChange={(e) => setFilterMode(e.target.value as typeof filterMode)}
              className="rounded-xl border border-slate-200 bg-slate-50 px-3 py-2 text-xs font-semibold dark:border-white/10 dark:bg-white/5"
            >
              <option value="all">Semua Mode</option>
              <option value="trial">Hanya Uji Coba</option>
              <option value="strict">Hanya Wajib (Strict)</option>
              <option value="off">Hanya OFF</option>
              <option value="approved">Wajah Terverifikasi</option>
              <option value="unregistered">Belum Daftar Wajah</option>
            </select>
            <input
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Cari nama/NIK..."
              className="rounded-xl border border-slate-200 bg-slate-50 px-3 py-2 text-xs dark:border-white/10 dark:bg-white/5"
            />
          </div>

          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-slate-200 text-slate-500 dark:border-white/10">
                <tr>
                  <th className="px-3 py-2">Karyawan</th>
                  <th className="px-3 py-2">Foto Wajah & Sumber</th>
                  <th className="px-3 py-2">Mode Verifikasi</th>
                  <th className="px-3 py-2 text-right">Aksi Admin</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100 dark:divide-white/5">
                {filtered.map((k) => {
                  const faceThumb = makeSelfieSampleSvg(k.nama.split(" ")[0], "Depan");
                  return (
                    <tr key={k.nip}>
                      <td className="px-3 py-3">
                        <div className="flex items-center gap-2.5">
                          {/* eslint-disable-next-line @next/next/no-img-element */}
                          <img src={k.pasPhoto || makeAvatarSvg(k.nama.slice(0, 2))} alt={k.nama} className="h-9 w-9 rounded-full" />
                          <div>
                            <p className="font-bold text-slate-900 dark:text-white">{k.nama}</p>
                            <p className="text-[11px] text-slate-400">NIK {k.nik} · {k.jabatan}</p>
                          </div>
                        </div>
                      </td>
                      <td className="px-3 py-3">
                        <div className="flex items-center gap-2.5">
                          {k.faceState !== "unregistered" && (
                            <button
                              type="button"
                              onClick={() => setLightbox({ src: faceThumb, title: `Foto Depan — ${k.nama}` })}
                            >
                              {/* eslint-disable-next-line @next/next/no-img-element */}
                              <img src={faceThumb} alt="wajah" className="h-9 w-9 rounded-lg object-cover" />
                            </button>
                          )}
                          <div>
                            <span
                              className={`rounded-full px-2 py-0.5 text-[10px] font-bold ${
                                k.faceState === "approved"
                                  ? "bg-emerald-50 text-emerald-700"
                                  : k.faceState === "pending"
                                  ? "bg-amber-50 text-amber-700"
                                  : "bg-slate-100 text-slate-500"
                              }`}
                            >
                              {k.faceState}
                            </span>
                            {k.faceSource && <p className="mt-0.5 text-[10px] text-slate-400">{k.faceSource}</p>}
                          </div>
                        </div>
                      </td>
                      <td className="px-3 py-3">
                        <div className="inline-flex gap-1">
                          {(["off", "trial", "strict"] as const).map((m) => (
                            <button
                              key={m}
                              type="button"
                              onClick={() => {
                                setKaryawan((p) => p.map((r) => (r.nip === k.nip ? { ...r, faceMode: m } : r)));
                                setBanner(`Mode wajah ${k.nama} diubah ke ${m.toUpperCase()}.`);
                              }}
                              className={`rounded-lg px-2.5 py-1 text-[11px] font-bold uppercase ${
                                k.faceMode === m
                                  ? m === "strict"
                                    ? "bg-emerald-600 text-white"
                                    : m === "trial"
                                    ? "bg-amber-500 text-white"
                                    : "bg-slate-700 text-white"
                                  : "bg-slate-100 text-slate-500 dark:bg-white/5"
                              }`}
                            >
                              {m === "trial" ? "Uji Coba" : m}
                            </button>
                          ))}
                        </div>
                      </td>
                      <td className="px-3 py-3 text-right">
                        <div className="inline-flex gap-1.5">
                          <button
                            type="button"
                            onClick={() => {
                              setEnrollTarget(k);
                              setEnrollPreview(faceThumb);
                            }}
                            className="rounded-lg bg-blue-50 px-2.5 py-1 text-[11px] font-bold text-[#0066FF]"
                          >
                            Daftar Admin
                          </button>
                          <button
                            type="button"
                            onClick={() => {
                              setKaryawan((p) =>
                                p.map((r) => (r.nip === k.nip ? { ...r, faceState: "unregistered" } : r))
                              );
                              setBanner(`Data wajah ${k.nama} direset.`);
                            }}
                            className="rounded-lg bg-rose-50 px-2.5 py-1 text-[11px] font-bold text-rose-600"
                          >
                            Reset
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
      )}

      {tab === "persetujuan" && (
        <div className="space-y-4">
          {pendingApprovals.map((k) => {
            const pDepan = makeSelfieSampleSvg(k.nama.split(" ")[0], "Depan", "#0066FF");
            const pKiri = makeSelfieSampleSvg(k.nama.split(" ")[0], "Kiri", "#10B981");
            const pKanan = makeSelfieSampleSvg(k.nama.split(" ")[0], "Kanan", "#F59E0B");
            return (
              <div
                key={k.nip}
                className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]"
              >
                <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
                  <div>
                    <h4 className="text-sm font-bold text-slate-900 dark:text-white">{k.nama} (NIK {k.nik})</h4>
                    <p className="text-[11px] text-slate-400">Didaftarkan: {k.faceUpdatedAt || "16 Des 2026"}</p>
                  </div>
                  <div className="flex gap-2">
                    <button
                      type="button"
                      onClick={() => {
                        setKaryawan((p) =>
                          p.map((r) => (r.nip === k.nip ? { ...r, faceState: "approved", faceMode: "strict" } : r))
                        );
                        setBanner(`Pendaftaran wajah ${k.nama} disetujui.`);
                      }}
                      className="rounded-xl bg-emerald-600 px-3.5 py-1.5 text-xs font-bold text-white"
                    >
                      Setujui & Aktifkan Strict
                    </button>
                    <button
                      type="button"
                      onClick={() => {
                        const reason = window.prompt(`Alasan penolakan foto wajah ${k.nama}:`, "Pencahayaan kurang / pose miring tertutup");
                        if (reason === null) return;
                        setKaryawan((p) =>
                          p.map((r) => (r.nip === k.nip ? { ...r, faceState: "unregistered" } : r))
                        );
                        setBanner(`Foto wajah ${k.nama} ditolak (${reason}).`);
                      }}
                      className="rounded-xl bg-rose-50 px-3.5 py-1.5 text-xs font-bold text-rose-600"
                    >
                      Tolak (Alasan)
                    </button>
                  </div>
                </div>

                {/* 4 Photos Side-by-Side: Pas Foto Referensi + Depan + Kiri + Kanan */}
                <div className="grid grid-cols-2 gap-3 sm:grid-cols-4">
                  {[
                    { label: "Pas Foto (Referensi)", src: k.pasPhoto || makeAvatarSvg(k.nama.slice(0, 2)) },
                    { label: "Pose Depan", src: pDepan },
                    { label: "Pose Kiri", src: pKiri },
                    { label: "Pose Kanan", src: pKanan },
                  ].map((item) => (
                    <button
                      key={item.label}
                      type="button"
                      onClick={() => setLightbox({ src: item.src, title: `${item.label} — ${k.nama}` })}
                      className="overflow-hidden rounded-xl border border-slate-200 bg-slate-50 p-2 text-center hover:border-[#0066FF]"
                    >
                      {/* eslint-disable-next-line @next/next/no-img-element */}
                      <img src={item.src} alt={item.label} className="h-28 w-full rounded-lg object-cover" />
                      <p className="mt-1.5 text-[11px] font-bold text-slate-600">{item.label}</p>
                    </button>
                  ))}
                </div>
              </div>
            );
          })}
          {pendingApprovals.length === 0 && (
            <div className="rounded-2xl border border-slate-200 bg-white p-8 text-center text-xs text-slate-400">
              Tidak ada pengajuan pendaftaran wajah yang menunggu persetujuan.
            </div>
          )}
        </div>
      )}

      {tab === "logs" && (
        <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-slate-200 text-slate-500 dark:border-white/10">
                <tr>
                  <th className="px-3 py-2">Waktu</th>
                  <th className="px-3 py-2">Karyawan</th>
                  <th className="px-3 py-2">Tipe</th>
                  <th className="px-3 py-2">Foto Absen</th>
                  <th className="px-3 py-2">Skor Kemiripan</th>
                  <th className="px-3 py-2">Status & Liveness</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100 dark:divide-white/5">
                {absensi.map((a) => (
                  <tr key={a.id}>
                    <td className="px-3 py-2.5 text-slate-500">
                      {a.tanggal} • {a.masuk}
                    </td>
                    <td className="px-3 py-2.5 font-bold text-slate-900 dark:text-white">{a.nama}</td>
                    <td className="px-3 py-2.5">
                      <span className="rounded bg-blue-50 px-2 py-0.5 text-[10px] font-bold uppercase text-[#0066FF]">
                        {a.tipe}
                      </span>
                    </td>
                    <td className="px-3 py-2.5">
                      <button
                        type="button"
                        onClick={() =>
                          setLightbox({
                            src: a.fotoMasuk || makeSelfieSampleSvg(a.nama, "Masuk"),
                            title: `Log Selfie — ${a.nama}`,
                          })
                        }
                      >
                        {/* eslint-disable-next-line @next/next/no-img-element */}
                        <img
                          src={a.fotoMasuk || makeSelfieSampleSvg(a.nama, "Masuk")}
                          alt="log"
                          className="h-9 w-9 rounded-lg object-cover"
                        />
                      </button>
                    </td>
                    <td className="px-3 py-2.5 font-mono font-bold text-emerald-600">
                      {a.faceConfidence}% (cos {(a.faceConfidence / 100 * 0.62).toFixed(3)})
                    </td>
                    <td className="px-3 py-2.5">
                      <span className="rounded-full bg-emerald-50 px-2.5 py-0.5 text-[10px] font-bold text-emerald-700">
                        matched • Liveness OK
                      </span>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* Modal Daftar Admin (#adminEnrollModal) */}
      {enrollTarget && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4 backdrop-blur-sm">
          <div className="w-full max-w-md rounded-2xl border border-slate-200 bg-white p-6 shadow-2xl dark:border-white/10 dark:bg-[#131822]">
            <div className="flex items-center justify-between">
              <h3 className="text-sm font-bold">Daftar Wajah Via Admin — {enrollTarget.nama}</h3>
              <button type="button" onClick={() => setEnrollTarget(null)} className="text-slate-400"><X className="h-4 w-4" /></button>
            </div>
            <div className="mt-4 space-y-3 text-xs">
              {enrollPreview && (
                // eslint-disable-next-line @next/next/no-img-element
                <img src={enrollPreview} alt="preview" className="mx-auto h-40 w-40 rounded-2xl object-cover" />
              )}
              <input
                type="file"
                accept="image/*"
                onChange={(e) => {
                  const file = e.target.files?.[0];
                  if (!file) return;
                  const r = new FileReader();
                  r.onload = () => typeof r.result === "string" && setEnrollPreview(r.result);
                  r.readAsDataURL(file);
                }}
                className="block w-full"
              />
            </div>
            <div className="mt-5 flex justify-end gap-2">
              <button type="button" onClick={() => setEnrollTarget(null)} className="rounded-xl border border-slate-200 px-3.5 py-2 text-xs font-bold">Batal</button>
              <button
                type="button"
                onClick={() => {
                  setKaryawan((p) =>
                    p.map((r) =>
                      r.nip === enrollTarget.nip
                        ? { ...r, faceState: "approved", faceMode: "strict", faceSource: "Via Admin" }
                        : r
                    )
                  );
                  setBanner(`Wajah ${enrollTarget.nama} berhasil didaftarkan via Admin & langsung Aktif Strict.`);
                  setEnrollTarget(null);
                }}
                className="rounded-xl bg-[#0066FF] px-3.5 py-2 text-xs font-bold text-white"
              >
                Simpan & Aktifkan Wajah
              </button>
            </div>
          </div>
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
// 3. JADWAL SHIFTING (shifting.php + shift-req.php)
// ============================================================
export function ShiftingFullView({
  karyawan,
  setKaryawan,
  overrides,
  setOverrides,
}: {
  karyawan: KaryawanRow[];
  setKaryawan: React.Dispatch<React.SetStateAction<KaryawanRow[]>>;
  overrides: ShiftOverrideRow[];
  setOverrides: React.Dispatch<React.SetStateAction<ShiftOverrideRow[]>>;
}) {
  const [tab, setTab] = useState<"default" | "req">("default");
  const [filterShift, setFilterShift] = useState("ALL");
  const [search, setSearch] = useState("");
  const [draftShifts, setDraftShifts] = useState<Record<string, string>>({});

  // shift-req state
  const [ovBulan, setOvBulan] = useState(11);
  const [ovTahun, setOvTahun] = useState(2026);
  const [ovNip, setOvNip] = useState(karyawan[0]?.nip || "");
  const [ovMulai, setOvMulai] = useState("2026-12-21");
  const [ovSelesai, setOvSelesai] = useState("2026-12-26");
  const [ovCode, setOvCode] = useState("W");
  const [banner, setBanner] = useState<string | null>(null);

  const filteredDefault = karyawan.filter((k) => {
    const activeShift = draftShifts[k.nip] ?? k.shifting;
    const matchS = filterShift === "ALL" || activeShift === filterShift;
    const matchQ =
      k.nama.toLowerCase().includes(search.toLowerCase()) ||
      k.nik.includes(search) ||
      k.pinAbsen.includes(search);
    return matchS && matchQ;
  });

  const saveAllShifts = () => {
    setKaryawan((prev) =>
      prev.map((k) => (draftShifts[k.nip] ? { ...k, shifting: draftShifts[k.nip] } : k))
    );
    setDraftShifts({});
    setBanner("Perubahan jadwal shifting default berhasil disimpan.");
  };

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-2 rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
        <div className="flex gap-2">
          <button
            type="button"
            onClick={() => setTab("default")}
            className={`rounded-xl px-4 py-2 text-xs font-bold ${
              tab === "default" ? "bg-[#0066FF] text-white" : "bg-slate-100 text-slate-600 dark:bg-white/5"
            }`}
          >
            Atur Shifting Default (shifting.php)
          </button>
          <button
            type="button"
            onClick={() => setTab("req")}
            className={`rounded-xl px-4 py-2 text-xs font-bold ${
              tab === "req" ? "bg-[#0066FF] text-white" : "bg-slate-100 text-slate-600 dark:bg-white/5"
            }`}
          >
            Shift Sementara ({overrides.length})
          </button>
        </div>
        {tab === "default" && (
          <button
            type="button"
            onClick={saveAllShifts}
            className="inline-flex items-center gap-1.5 rounded-xl bg-emerald-600 px-4 py-2 text-xs font-bold text-white"
          >
            <Save className="h-3.5 w-3.5" /> Simpan Perubahan Shifting
          </button>
        )}
      </div>

      {banner && (
        <div className="rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-2.5 text-xs font-semibold text-emerald-700">
          {banner}
        </div>
      )}

      {tab === "default" ? (
        <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <div className="mb-4 flex flex-wrap items-center justify-between gap-2">
            <div className="flex flex-wrap items-center gap-2">
              <select
                value={filterShift}
                onChange={(e) => setFilterShift(e.target.value)}
                className="rounded-xl border border-slate-200 bg-slate-50 px-3 py-2 text-xs font-semibold dark:border-white/10 dark:bg-white/5"
              >
                <option value="ALL">Filter Shift Default: Semua</option>
                {SHIFT_LIST.map((s) => (
                  <option key={s.code} value={s.code}>
                    {s.code} — {s.shortLabel}
                  </option>
                ))}
              </select>
              <input
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                placeholder="Pencarian cepat nama / NIK / PIN..."
                className="w-60 rounded-xl border border-slate-200 bg-slate-50 px-3 py-2 text-xs dark:border-white/10 dark:bg-white/5"
              />
              {(filterShift !== "ALL" || search) && (
                <button
                  type="button"
                  onClick={() => {
                    setFilterShift("ALL");
                    setSearch("");
                  }}
                  className="text-xs font-bold text-[#0066FF] hover:underline"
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
                  <th className="px-3 py-2">NIK</th>
                  <th className="px-3 py-2">PIN</th>
                  <th className="px-3 py-2">Karyawan</th>
                  <th className="px-3 py-2">Pilihan Shift Default</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100 dark:divide-white/5">
                {filteredDefault.map((k) => {
                  const cur = draftShifts[k.nip] ?? k.shifting;
                  return (
                    <tr key={k.nip}>
                      <td className="px-3 py-3 font-mono font-bold text-slate-500">{k.nik}</td>
                      <td className="px-3 py-3 font-mono text-slate-500">{k.pinAbsen}</td>
                      <td className="px-3 py-3">
                        <div className="flex items-center gap-2.5">
                          {/* eslint-disable-next-line @next/next/no-img-element */}
                          <img src={k.pasPhoto || makeAvatarSvg(k.nama.slice(0, 2))} alt={k.nama} className="h-8 w-8 rounded-full" />
                          <div>
                            <p className="font-bold text-slate-900 dark:text-white">{k.nama}</p>
                            <p className="text-[11px] text-slate-400">{k.jabatan}</p>
                          </div>
                        </div>
                      </td>
                      <td className="px-3 py-3">
                        <div className="flex flex-wrap gap-1.5">
                          {SHIFT_LIST.slice(0, 6).map((s) => (
                            <button
                              key={s.code}
                              type="button"
                              onClick={() => setDraftShifts((p) => ({ ...p, [k.nip]: s.code }))}
                              className={`rounded-xl px-2.5 py-1.5 text-[11px] font-bold transition ${
                                cur === s.code
                                  ? "bg-[#0066FF] text-white shadow-sm"
                                  : "border border-slate-200 bg-slate-50 text-slate-600 dark:border-white/10 dark:bg-white/5 dark:text-slate-300"
                              }`}
                            >
                              {s.code} · {s.shortLabel}
                            </button>
                          ))}
                        </div>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>

          <div className="mt-4 flex justify-end border-t border-slate-100 pt-4 dark:border-white/10">
            <button
              type="button"
              onClick={saveAllShifts}
              className="inline-flex items-center gap-1.5 rounded-xl bg-emerald-600 px-5 py-2.5 text-xs font-bold text-white"
            >
              <Save className="h-4 w-4" /> Simpan Perubahan
            </button>
          </div>
        </div>
      ) : (
        <div className="grid gap-5 lg:grid-cols-3">
          <form
            onSubmit={(e) => {
              e.preventDefault();
              const k = karyawan.find((x) => x.nip === ovNip);
              if (!k) return;
              setOverrides((p) => [
                { id: Date.now(), nip: k.nip, nama: k.nama, tglMulai: ovMulai, tglSelesai: ovSelesai, shift: ovCode },
                ...p,
              ]);
              setBanner(`Shift sementara ${k.nama} (${ovCode}) berhasil disimpan.`);
            }}
            className="space-y-3 rounded-2xl border border-slate-200/80 bg-white p-5 text-xs shadow-sm dark:border-white/10 dark:bg-[#131822]"
          >
            <h3 className="text-sm font-bold">Tambah Shift Sementara</h3>
            <label className="block font-semibold">
              Karyawan
              <select value={ovNip} onChange={(e) => setOvNip(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2">
                {karyawan.map((k) => <option key={k.nip} value={k.nip}>{k.nama}</option>)}
              </select>
            </label>
            <label className="block font-semibold">
              Tgl Mulai
              <input type="date" value={ovMulai} onChange={(e) => setOvMulai(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
            </label>
            <label className="block font-semibold">
              Tgl Selesai
              <input type="date" value={ovSelesai} onChange={(e) => setOvSelesai(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
            </label>
            <label className="block font-semibold">
              Shifting
              <select value={ovCode} onChange={(e) => setOvCode(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2">
                {SHIFT_OVERRIDE_OPTIONS.map((o) => <option key={o.code} value={o.code}>{o.label}</option>)}
              </select>
            </label>
            <button type="submit" className="w-full rounded-xl bg-[#0066FF] py-2.5 font-bold text-white">Simpan Shift Sementara</button>
          </form>

          <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822] lg:col-span-2">
            <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
              <h3 className="text-sm font-bold">Data Shift Sementara</h3>
              <div className="flex gap-2 text-xs">
                <select value={ovBulan} onChange={(e) => setOvBulan(Number(e.target.value))} className="rounded-lg border border-slate-200 px-2.5 py-1.5">
                  {MONTH_NAMES.map((m, i) => <option key={m} value={i}>{m}</option>)}
                </select>
                <select value={ovTahun} onChange={(e) => setOvTahun(Number(e.target.value))} className="rounded-lg border border-slate-200 px-2.5 py-1.5">
                  {[2027, 2026].map((y) => <option key={y} value={y}>{y}</option>)}
                </select>
              </div>
            </div>
            <table className="w-full text-left text-xs">
              <thead className="border-b border-slate-200 text-slate-500">
                <tr>
                  <th className="px-3 py-2">No</th>
                  <th className="px-3 py-2">Nama Karyawan</th>
                  <th className="px-3 py-2">Tgl Mulai</th>
                  <th className="px-3 py-2">Tgl Selesai</th>
                  <th className="px-3 py-2">Shifting</th>
                  <th className="px-3 py-2 text-right">Aksi</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {overrides.map((o, idx) => {
                  const opt = SHIFT_OVERRIDE_OPTIONS.find((x) => x.code === o.shift);
                  return (
                    <tr key={o.id}>
                      <td className="px-3 py-2.5">{idx + 1}</td>
                      <td className="px-3 py-2.5 font-bold">{o.nama}</td>
                      <td className="px-3 py-2.5">{o.tglMulai}</td>
                      <td className="px-3 py-2.5">{o.tglSelesai}</td>
                      <td className="px-3 py-2.5">
                        <span className={`rounded-full px-2.5 py-0.5 text-[10px] font-bold ${opt?.color || "bg-slate-100"}`}>
                          {opt?.label || o.shift}
                        </span>
                      </td>
                      <td className="px-3 py-2.5 text-right">
                        <button
                          type="button"
                          onClick={() => {
                            if (window.confirm(`Hapus shift sementara ${o.nama}?`)) {
                              setOverrides((p) => p.filter((x) => x.id !== o.id));
                            }
                          }}
                          className="rounded-lg bg-rose-50 px-2 py-1 text-[11px] font-bold text-rose-600"
                        >
                          Hapus
                        </button>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </div>
      )}
    </div>
  );
}

// ============================================================
// 4. CUTI & JATAH CUTI LENGKAP (cuti-karyawan.php, kelola_jatah_cuti.php, input_cuti_manual.php, rekap_cuti.php)
// ============================================================
export function CutiManagementFullView({
  initialTab = "pengajuan",
  karyawan,
  cutiList,
  setCutiList,
  jatahList,
  setJatahList,
}: {
  initialTab?: "pengajuan" | "jatah" | "manual" | "rekap";
  karyawan: KaryawanRow[];
  cutiList: CutiRequestRow[];
  setCutiList: React.Dispatch<React.SetStateAction<CutiRequestRow[]>>;
  jatahList: JatahCutiTahunRow[];
  setJatahList: React.Dispatch<React.SetStateAction<JatahCutiTahunRow[]>>;
}) {
  const [tab, setTab] = useState<"pengajuan" | "jatah" | "manual" | "rekap">(initialTab);
  const [searchCuti, setSearchCuti] = useState("");
  const [statusFilter, setStatusFilter] = useState<"Semua" | "Pending" | "Disetujui" | "Ditolak">("Semua");

  // Approve & Reject modals (#modalTerima & #modalTolak)
  const [approveTarget, setApproveTarget] = useState<{ item: CutiRequestRow; jenis: CutiRequestRow["jenis"] } | null>(null);
  const [rejectTarget, setRejectTarget] = useState<{ item: CutiRequestRow; reason: string } | null>(null);

  // Kelola Jatah Cuti state
  const [jatahTahun, setJatahTahun] = useState("2027");
  const [jatahJumlah, setJatahJumlah] = useState("15");
  const [jatahLibur, setJatahLibur] = useState("16");
  const [jatahSearch, setJatahSearch] = useState("");
  const [editingJatahYear, setEditingJatahYear] = useState<number | null>(null);

  // Input Cuti Manual state
  const [manNip, setManNip] = useState(karyawan[0]?.nip || "");
  const [manJenis, setManJenis] = useState<CutiRequestRow["jenis"]>("Cuti Hak");
  const [manPotongKhusus, setManPotongKhusus] = useState<"Ya" | "Tidak">("Tidak");
  const [manStart, setManStart] = useState("2026-12-21");
  const [manEnd, setManEnd] = useState("2026-12-22");
  const [manAlasan, setManAlasan] = useState("");
  const [manBukti, setManBukti] = useState("");
  const [skModalOpen, setSkModalOpen] = useState(false);

  // Rekap Cuti YTD Filter
  const [rekapMonth, setRekapMonth] = useState("2026-12");
  const [banner, setBanner] = useState<string | null>(null);

  const filteredCuti = cutiList.filter((c) => {
    const matchS = statusFilter === "Semua" || c.status === statusFilter;
    const q = searchCuti.toLowerCase();
    const matchQ =
      c.nama.toLowerCase().includes(q) ||
      c.nip.includes(q) ||
      c.alasan.toLowerCase().includes(q);
    return matchS && matchQ;
  });

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-2 rounded-2xl border border-slate-200/80 bg-white p-3.5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
        <div className="flex flex-wrap gap-1.5">
          {[
            { id: "pengajuan" as const, label: `Pengajuan Cuti (${cutiList.length})` },
            { id: "jatah" as const, label: "Kelola Jatah Cuti" },
            { id: "manual" as const, label: "Input Cuti Manual" },
            { id: "rekap" as const, label: "Rekap Cuti YTD (13 Kolom)" },
          ].map((t) => (
            <button
              key={t.id}
              type="button"
              onClick={() => setTab(t.id)}
              className={`rounded-xl px-3.5 py-2 text-xs font-bold ${
                tab === t.id ? "bg-[#0066FF] text-white" : "bg-slate-100 text-slate-600 dark:bg-white/5 dark:text-slate-300"
              }`}
            >
              {t.label}
            </button>
          ))}
        </div>
        <button
          type="button"
          onClick={() => setSkModalOpen(true)}
          className="rounded-xl border border-blue-200 bg-blue-50 px-3 py-1.5 text-xs font-bold text-[#0066FF]"
        >
          Syarat & Ketentuan Cuti
        </button>
      </div>

      {banner && (
        <div className="rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-2.5 text-xs font-semibold text-emerald-700">
          {banner}
        </div>
      )}

      {/* TAB 1: PENGAJUAN CUTI */}
      {tab === "pengajuan" && (
        <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
            <div className="flex flex-wrap items-center gap-2 text-[11px] font-bold">
              <span className="rounded-full bg-blue-50 px-2.5 py-1 text-[#0066FF]">Cuti Hak</span>
              <span className="rounded-full bg-emerald-50 px-2.5 py-1 text-emerald-700">Cuti Khusus</span>
              <span className="rounded-full bg-amber-50 px-2.5 py-1 text-amber-700">Cuti Lainnya</span>
            </div>
            <div className="flex flex-wrap items-center gap-2 text-xs">
              <select
                value={statusFilter}
                onChange={(e) => setStatusFilter(e.target.value as typeof statusFilter)}
                className="rounded-xl border border-slate-200 bg-slate-50 px-3 py-1.5 font-semibold"
              >
                <option value="Semua">Semua Status</option>
                <option value="Pending">Pending</option>
                <option value="Disetujui">Disetujui</option>
                <option value="Ditolak">Ditolak</option>
              </select>
              <input
                value={searchCuti}
                onChange={(e) => setSearchCuti(e.target.value)}
                placeholder="Cari Nama / NIP / Ket..."
                className="rounded-xl border border-slate-200 bg-slate-50 px-3 py-1.5"
              />
              {(searchCuti || statusFilter !== "Semua") && (
                <button
                  type="button"
                  onClick={() => {
                    setSearchCuti("");
                    setStatusFilter("Semua");
                  }}
                  className="rounded-xl border border-slate-200 px-2.5 py-1.5 font-bold"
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
                  <th className="px-3 py-2">Karyawan</th>
                  <th className="px-3 py-2">Tanggal Cuti</th>
                  <th className="px-3 py-2">Jenis & Alasan</th>
                  <th className="px-3 py-2">Bukti</th>
                  <th className="px-3 py-2">Status</th>
                  <th className="px-3 py-2 text-right">Aksi</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100 dark:divide-white/5">
                {filteredCuti.map((c) => (
                  <tr key={c.id}>
                    <td className="px-3 py-3">
                      <p className="font-bold text-slate-900 dark:text-white">{c.nama}</p>
                      <p className="text-[11px] text-slate-400">NIP {c.nip} • Diajukan {c.tglPengajuan}</p>
                    </td>
                    <td className="px-3 py-3 font-semibold">
                      {c.tglMulai} s/d {c.tglSelesai} ({c.durasiHari} hr)
                    </td>
                    <td className="px-3 py-3">
                      <span
                        className={`rounded-full px-2 py-0.5 text-[10px] font-bold ${
                          c.jenis === "Cuti Khusus"
                            ? "bg-emerald-50 text-emerald-700"
                            : c.jenis === "Cuti Lainnya"
                            ? "bg-amber-50 text-amber-700"
                            : "bg-blue-50 text-[#0066FF]"
                        }`}
                      >
                        {c.jenis}
                      </span>
                      <p className="mt-1 text-slate-600 dark:text-slate-300">{c.alasan}</p>
                    </td>
                    <td className="px-3 py-3">
                      {c.bukti ? (
                        <span className="inline-flex items-center gap-1 rounded bg-slate-100 px-2 py-1 text-[10px] font-bold text-[#0066FF]">
                          <FileText className="h-3 w-3" /> {c.bukti}
                        </span>
                      ) : (
                        <span className="text-slate-400">-</span>
                      )}
                    </td>
                    <td className="px-3 py-3">
                      <span
                        className={`inline-flex items-center gap-1 rounded-full px-2.5 py-0.5 text-[10px] font-bold ${
                          c.status === "Disetujui"
                            ? "bg-emerald-50 text-emerald-700"
                            : c.status === "Ditolak"
                            ? "bg-rose-50 text-rose-700"
                            : "bg-amber-50 text-amber-700"
                        }`}
                      >
                        {c.locked && <Lock className="h-2.5 w-2.5" />}
                        {c.status}
                      </span>
                    </td>
                    <td className="px-3 py-3 text-right">
                      {c.status === "Pending" ? (
                        <div className="inline-flex gap-1.5">
                          <button
                            type="button"
                            onClick={() => setApproveTarget({ item: c, jenis: c.jenis })}
                            className="rounded-lg bg-emerald-600 px-2.5 py-1 text-[11px] font-bold text-white"
                          >
                            Setujui
                          </button>
                          <button
                            type="button"
                            onClick={() => setRejectTarget({ item: c, reason: "" })}
                            className="rounded-lg bg-rose-50 px-2.5 py-1 text-[11px] font-bold text-rose-600"
                          >
                            Tolak
                          </button>
                        </div>
                      ) : (
                        <span className="text-[11px] text-slate-400">Selesai</span>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* TAB 2: KELOLA JATAH CUTI (kelola_jatah_cuti.php) */}
      {tab === "jatah" && (
        <div className="grid gap-5 lg:grid-cols-3">
          <form
            onSubmit={(e) => {
              e.preventDefault();
              const y = Number(jatahTahun);
              const row: JatahCutiTahunRow = {
                tahun: y,
                jumlah: Number(jatahJumlah) || 12,
                hariLiburNonMinggu: Number(jatahLibur) || 15,
              };
              setJatahList((p) => [row, ...p.filter((x) => x.tahun !== y)]);
              setEditingJatahYear(null);
              setBanner(`Jatah cuti tahun ${y} berhasil ${editingJatahYear ? "diperbarui" : "disimpan"}.`);
            }}
            className="space-y-3 rounded-2xl border border-slate-200/80 bg-white p-5 text-xs shadow-sm dark:border-white/10 dark:bg-[#131822]"
          >
            <h3 className="text-sm font-bold">{editingJatahYear ? `Edit Jatah ${editingJatahYear}` : "Atur Jatah Cuti Tahunan"}</h3>
            <label className="block font-semibold">
              Tahun
              <input type="number" value={jatahTahun} onChange={(e) => setJatahTahun(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
            </label>
            <label className="block font-semibold">
              Jumlah Jatah Cuti (Hari)
              <input type="number" value={jatahJumlah} onChange={(e) => setJatahJumlah(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
            </label>
            <label className="block font-semibold">
              Hari Libur Non-Minggu (Kalender)
              <input type="number" value={jatahLibur} onChange={(e) => setJatahLibur(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
            </label>
            <div className="flex gap-2">
              {editingJatahYear && (
                <button type="button" onClick={() => setEditingJatahYear(null)} className="w-1/2 rounded-xl border border-slate-200 py-2 font-bold">
                  Batal
                </button>
              )}
              <button type="submit" className="w-full rounded-xl bg-[#0066FF] py-2.5 font-bold text-white">
                {editingJatahYear ? "Update" : "Simpan"}
              </button>
            </div>
          </form>

          <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822] lg:col-span-2">
            <div className="mb-3 flex items-center justify-between">
              <h3 className="text-sm font-bold">Daftar Kuota Tahunan</h3>
              <input
                value={jatahSearch}
                onChange={(e) => setJatahSearch(e.target.value)}
                placeholder="Cari tahun..."
                className="rounded-xl border border-slate-200 px-3 py-1.5 text-xs"
              />
            </div>
            <table className="w-full text-left text-xs">
              <thead className="border-b border-slate-200 text-slate-500">
                <tr>
                  <th className="px-3 py-2">Tahun</th>
                  <th className="px-3 py-2">Jatah Cuti</th>
                  <th className="px-3 py-2">Libur Non-Minggu</th>
                  <th className="px-3 py-2">Estimasi Hari Kerja Efektif</th>
                  <th className="px-3 py-2 text-right">Aksi</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {jatahList
                  .filter((j) => String(j.tahun).includes(jatahSearch))
                  .map((j) => {
                    const effective = 365 - 52 - j.hariLiburNonMinggu;
                    return (
                      <tr key={j.tahun}>
                        <td className="px-3 py-2.5 font-extrabold text-[#0066FF]">{j.tahun}</td>
                        <td className="px-3 py-2.5 font-bold">{j.jumlah} Hari</td>
                        <td className="px-3 py-2.5">{j.hariLiburNonMinggu} Hari</td>
                        <td className="px-3 py-2.5 font-semibold text-emerald-600">{effective} Hari Kerja</td>
                        <td className="px-3 py-2.5 text-right">
                          <div className="inline-flex gap-1.5">
                            <button
                              type="button"
                              onClick={() => {
                                setEditingJatahYear(j.tahun);
                                setJatahTahun(String(j.tahun));
                                setJatahJumlah(String(j.jumlah));
                                setJatahLibur(String(j.hariLiburNonMinggu));
                              }}
                              className="rounded-lg bg-blue-50 px-2 py-1 text-[11px] font-bold text-[#0066FF]"
                            >
                              Edit
                            </button>
                            <button
                              type="button"
                              onClick={() => setJatahList((p) => p.filter((x) => x.tahun !== j.tahun))}
                              className="rounded-lg bg-rose-50 px-2 py-1 text-[11px] font-bold text-rose-600"
                            >
                              Hapus
                            </button>
                          </div>
                        </td>
                      </tr>
                    );
                  })}
              </tbody>
            </table>
            <p className="mt-3 text-[11px] text-slate-400">
              * Estimasi hari kerja efektif = Total hari kalender dikurangi jumlah hari Minggu dan libur nasional non-Minggu.
            </p>
          </div>
        </div>
      )}

      {/* TAB 3: INPUT CUTI MANUAL (input_cuti_manual.php) */}
      {tab === "manual" && (
        <form
          onSubmit={(e) => {
            e.preventDefault();
            const k = karyawan.find((x) => x.nip === manNip);
            if (!k) return;
            const days = countWorkdays(manStart, manEnd);
            setCutiList((p) => [
              {
                id: Date.now(),
                nip: k.nip,
                nama: k.nama,
                jabatan: k.jabatan,
                tglPengajuan: "16 Des 2026 (Input HRD)",
                jenis: manJenis,
                tglMulai: manStart,
                tglSelesai: manEnd,
                durasiHari: days,
                alasan: manAlasan || "Input manual oleh HRD",
                potongCuti: manJenis === "Cuti Khusus" ? manPotongKhusus === "Ya" : true,
                bukti: manBukti || undefined,
                status: "Disetujui",
              },
              ...p,
            ]);
            setManAlasan("");
            setBanner(`Cuti manual ${k.nama} (${days} hari kerja) berhasil dicatat dan langsung disetujui.`);
            setTab("pengajuan");
          }}
          className="mx-auto max-w-2xl space-y-4 rounded-2xl border border-slate-200/80 bg-white p-6 text-xs shadow-sm dark:border-white/10 dark:bg-[#131822]"
        >
          <h3 className="text-base font-bold text-slate-900 dark:text-white">Input Cuti Manual oleh HRD</h3>
          <div className="grid gap-3 sm:grid-cols-2">
            <label className="font-semibold">
              Karyawan
              <select value={manNip} onChange={(e) => setManNip(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2">
                {karyawan.map((k) => <option key={k.nip} value={k.nip}>{k.nama} (NIK {k.nik})</option>)}
              </select>
            </label>
            <label className="font-semibold">
              Jenis Cuti
              <select value={manJenis} onChange={(e) => setManJenis(e.target.value as CutiRequestRow["jenis"])} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2">
                <option value="Cuti Hak">Cuti Hak</option>
                <option value="Cuti Khusus">Cuti Khusus</option>
                <option value="Cuti Lainnya">Cuti Lainnya</option>
              </select>
            </label>
            <label className="font-semibold">
              Tanggal Mulai Cuti *
              <input type="date" required value={manStart} onChange={(e) => setManStart(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
            </label>
            <label className="font-semibold">
              Tanggal Selesai Cuti *
              <input type="date" required value={manEnd} onChange={(e) => setManEnd(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
            </label>
          </div>

          {manJenis === "Cuti Khusus" && (
            <div className="rounded-xl border border-amber-200 bg-amber-50 p-3">
              <p className="font-bold text-amber-900">Potong Gaji? (Khusus Cuti Khusus)</p>
              <div className="mt-2 flex gap-4">
                {(["Ya", "Tidak"] as const).map((opt) => (
                  <label key={opt} className="inline-flex items-center gap-1.5 font-semibold">
                    <input type="radio" checked={manPotongKhusus === opt} onChange={() => setManPotongKhusus(opt)} />
                    {opt}
                  </label>
                ))}
              </div>
            </div>
          )}

          <label className="block font-semibold">
            Keterangan / Alasan *
            <textarea required rows={3} value={manAlasan} onChange={(e) => setManAlasan(e.target.value)} placeholder="Contoh: Izin sakit dengan surat dokter" className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
          </label>
          <label className="block font-semibold">
            Lampiran Bukti (Opsional - JPG, PNG, PDF, DOCX)
            <input type="file" accept=".jpg,.jpeg,.png,.pdf,.doc,.docx" onChange={(e) => setManBukti(e.target.files?.[0]?.name || "")} className="mt-1 block w-full" />
          </label>

          <button type="submit" className="w-full rounded-xl bg-[#0066FF] py-2.5 font-bold text-white">
            Simpan & Setujui Cuti ({countWorkdays(manStart, manEnd)} Hari Kerja)
          </button>
        </form>
      )}

      {/* TAB 4: REKAP CUTI YTD 13 KOLOM (rekap_cuti.php) */}
      {tab === "rekap" && (
        <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <div className="mb-4 flex flex-wrap items-center justify-between gap-2">
            <h3 className="text-sm font-bold">Rekapitulasi Cuti & Kehadiran YTD (rekap_cuti.php)</h3>
            <div className="flex items-center gap-2 text-xs">
              <input type="month" value={rekapMonth} onChange={(e) => setRekapMonth(e.target.value)} className="rounded-xl border border-slate-200 px-3 py-1.5" />
              <span className="rounded-xl bg-[#0066FF] px-3 py-1.5 font-bold text-white">Tampilkan</span>
            </div>
          </div>

          <div className="overflow-x-auto">
            <table className="w-full border-collapse text-left text-xs">
              <thead className="border-b border-slate-200 bg-slate-50/80 text-slate-600 dark:border-white/10 dark:bg-white/5">
                <tr>
                  <th rowSpan={2} className="border-r border-slate-200/70 px-2.5 py-2">No.</th>
                  <th rowSpan={2} className="border-r border-slate-200/70 px-2.5 py-2">NIK</th>
                  <th rowSpan={2} className="border-r border-slate-200/70 px-2.5 py-2">Nama Karyawan</th>
                  <th colSpan={2} className="border-b border-r border-slate-200/70 px-2.5 py-1.5 text-center">Kehadiran (Hari)</th>
                  <th colSpan={3} className="border-b border-r border-slate-200/70 px-2.5 py-1.5 text-center">Jenis Cuti</th>
                  <th colSpan={2} className="border-b border-r border-slate-200/70 px-2.5 py-1.5 text-center">Status Potong</th>
                  <th colSpan={3} className="border-b border-slate-200/70 px-2.5 py-1.5 text-center">Rekap Jatah Cuti</th>
                </tr>
                <tr>
                  <th className="px-2 py-1 text-[11px]">Bln Ini</th>
                  <th className="border-r border-slate-200/70 px-2 py-1 text-[11px]">YTD</th>
                  <th className="px-2 py-1 text-[11px]">Hak</th>
                  <th className="px-2 py-1 text-[11px]">Khusus</th>
                  <th className="border-r border-slate-200/70 px-2 py-1 text-[11px]">Lainnya</th>
                  <th className="px-2 py-1 text-[11px]">Tdk Potong</th>
                  <th className="border-r border-slate-200/70 px-2 py-1 text-[11px]">Terpakai & Rincian</th>
                  <th className="px-2 py-1 text-[11px]">Jatah</th>
                  <th className="px-2 py-1 text-[11px]">Terpakai</th>
                  <th className="px-2 py-1 text-[11px]">Sisa</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100 dark:divide-white/5">
                {karyawan.map((k, idx) => {
                  const absenCuti = Math.floor(k.telatMenit / 480) + k.tidakAbsenCount;
                  const remM = k.telatMenit % 480;
                  const sisa = Math.max(0, k.jatahCuti - k.cutiTerpakai);
                  const prorate = Math.max(0, k.cutiTerpakai + absenCuti - k.jatahCuti);
                  return (
                    <tr key={k.nip}>
                      <td className="px-2.5 py-2.5">{idx + 1}</td>
                      <td className="px-2.5 py-2.5 font-mono">{k.nik}</td>
                      <td className="px-2.5 py-2.5 font-bold">{k.nama}</td>
                      <td className="px-2 py-2.5">{k.hadirCount}</td>
                      <td className="px-2 py-2.5">{k.hadirCount * 11}</td>
                      <td className="px-2 py-2.5">{Math.max(0, k.cutiTerpakai - 1)}</td>
                      <td className="px-2 py-2.5">{k.nip === "2026052" ? 1 : 0}</td>
                      <td className="px-2 py-2.5">{k.cutiTerpakai > 0 ? 1 : 0}</td>
                      <td className="px-2 py-2.5">{k.nip === "2026052" ? 1 : 0}</td>
                      <td className="px-2 py-2.5 text-[11px]">
                        <span className="font-bold text-slate-800">{k.cutiTerpakai} hr</span>{" "}
                        <span className="text-slate-400">
                          • Abs: {absenCuti}hr ({remM}/480m) • Pro-rate {prorate}hr
                        </span>
                      </td>
                      <td className="px-2 py-2.5 font-bold">{k.jatahCuti}</td>
                      <td className="px-2 py-2.5 font-bold text-amber-600">{k.cutiTerpakai}</td>
                      <td className="px-2 py-2.5 font-extrabold text-emerald-600">{sisa}</td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* #modalTerima (Setujui + Reclassify Jenis Cuti) */}
      {approveTarget && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4 backdrop-blur-sm">
          <div className="w-full max-w-sm rounded-2xl border border-slate-200 bg-white p-6 shadow-2xl dark:border-white/10 dark:bg-[#131822]">
            <h3 className="text-sm font-bold">Konfirmasi Setujui Cuti — {approveTarget.item.nama}</h3>
            <p className="mt-1 text-xs text-slate-500">Anda dapat menyesuaikan klasifikasi jenis cuti sebelum menyetujui:</p>
            <select
              value={approveTarget.jenis}
              onChange={(e) => setApproveTarget((p) => (p ? { ...p, jenis: e.target.value as CutiRequestRow["jenis"] } : p))}
              className="mt-3 w-full rounded-xl border border-slate-200 px-3 py-2 text-xs font-semibold"
            >
              <option value="Cuti Hak">Cuti Hak</option>
              <option value="Cuti Khusus">Cuti Khusus (Tidak Potong Jatah)</option>
              <option value="Cuti Lainnya">Cuti Lainnya</option>
            </select>
            <div className="mt-5 flex justify-end gap-2">
              <button type="button" onClick={() => setApproveTarget(null)} className="rounded-xl border border-slate-200 px-3.5 py-2 text-xs font-bold">Batal</button>
              <button
                type="button"
                onClick={() => {
                  setCutiList((p) =>
                    p.map((x) => (x.id === approveTarget.item.id ? { ...x, jenis: approveTarget.jenis, status: "Disetujui" } : x))
                  );
                  setBanner(`Pengajuan cuti ${approveTarget.item.nama} disetujui sebagai ${approveTarget.jenis}.`);
                  setApproveTarget(null);
                }}
                className="rounded-xl bg-emerald-600 px-3.5 py-2 text-xs font-bold text-white"
              >
                Ya, Setujui Cuti
              </button>
            </div>
          </div>
        </div>
      )}

      {/* #modalTolak (Tolak + Alasan) */}
      {rejectTarget && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4 backdrop-blur-sm">
          <div className="w-full max-w-sm rounded-2xl border border-slate-200 bg-white p-6 shadow-2xl dark:border-white/10 dark:bg-[#131822]">
            <h3 className="text-sm font-bold">Tolak Pengajuan Cuti — {rejectTarget.item.nama}</h3>
            <textarea
              rows={3}
              value={rejectTarget.reason}
              onChange={(e) => setRejectTarget((p) => (p ? { ...p, reason: e.target.value } : p))}
              placeholder="Alasan Penolakan (Opsional)..."
              className="mt-3 w-full rounded-xl border border-slate-200 px-3 py-2 text-xs"
            />
            <div className="mt-4 flex justify-end gap-2">
              <button type="button" onClick={() => setRejectTarget(null)} className="rounded-xl border border-slate-200 px-3.5 py-2 text-xs font-bold">Batal</button>
              <button
                type="button"
                onClick={() => {
                  setCutiList((p) =>
                    p.map((x) =>
                      x.id === rejectTarget.item.id
                        ? { ...x, status: "Ditolak", alasanPenolakan: rejectTarget.reason }
                        : x
                    )
                  );
                  setBanner(`Pengajuan cuti ${rejectTarget.item.nama} ditolak.`);
                  setRejectTarget(null);
                }}
                className="rounded-xl bg-rose-600 px-3.5 py-2 text-xs font-bold text-white"
              >
                Tolak Pengajuan
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Modal Syarat & Ketentuan Cuti */}
      {skModalOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4 backdrop-blur-sm">
          <div className="w-full max-w-lg space-y-3 rounded-2xl border border-slate-200 bg-white p-6 text-xs shadow-2xl dark:border-white/10 dark:bg-[#131822]">
            <div className="flex items-center justify-between">
              <h3 className="text-base font-bold">Syarat & Ketentuan Cuti</h3>
              <button type="button" onClick={() => setSkModalOpen(false)} className="text-slate-400"><X className="h-4 w-4" /></button>
            </div>
            <div className="rounded-xl bg-blue-50 p-3"><strong>1. Cuti Hak:</strong> Jatah tahunan (12 + 3 bonus = 15 hari untuk masa kerja &ge; 6 bulan).</div>
            <div className="rounded-xl bg-emerald-50 p-3"><strong>2. Cuti Khusus:</strong> Sakit dengan surat dokter, menikah, kelahiran/duka inti.</div>
            <div className="rounded-xl bg-amber-50 p-3"><strong>3. Cuti Lainnya & Metode +2:</strong> Batas gabungan +2 tiap bulan (Jan 3, Feb 4, Mar 5, Apr-Des 6 hr/bln). Kelebihan dikenakan pro-rate Gaji Pokok ÷ 25. Kontak HRD: Ibu Chika Retno A.</div>
          </div>
        </div>
      )}
    </div>
  );
}
