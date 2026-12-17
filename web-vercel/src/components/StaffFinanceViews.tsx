"use client";

import React, { useMemo, useState } from "react";
import {
  Download,
  Eye,
  FileSpreadsheet,
  Lock,
  Plus,
  Printer,
  RotateCcw,
  Scissors,
  Trash2,
  Unlock,
  Wallet,
  X,
} from "lucide-react";
import {
  BiayaOrDendaRow,
  CashbonRequestRow,
  KaryawanRow,
  MONTH_NAMES,
  formatIDR,
  getLastSaturdayLabel,
} from "@/data/mockDatabase";

const IZIN_PULANG_OPTIONS = [
  { label: "- Tidak ada -", minutes: 0 },
  { label: "17.30 (30m)", minutes: 30 },
  { label: "17.00 (1j / 60m)", minutes: 60 },
  { label: "16.00 (2j / 120m)", minutes: 120 },
  { label: "15.00 (3j / 180m)", minutes: 180 },
  { label: "14.00 (4j / 240m)", minutes: 240 },
  { label: "12.00 / 13.00 (5j / 300m)", minutes: 300 },
  { label: "11.00 (6j / 360m)", minutes: 360 },
  { label: "10.00 (7j / 420m)", minutes: 420 },
  { label: "09.00 (8j / 480m)", minutes: 480 },
];

// ============================================================
// 1. BIAYA PENGGANTI & BONUS KARYAWAN (tunjangan-karyawan.php & sa-bonus.php)
// ============================================================
export function KeuanganItemCrudView({
  mode,
  karyawan,
  items,
  setItems,
  payrollLocked,
}: {
  mode: "ganti" | "bonus";
  karyawan: KaryawanRow[];
  items: BiayaOrDendaRow[];
  setItems: React.Dispatch<React.SetStateAction<BiayaOrDendaRow[]>>;
  payrollLocked: boolean;
}) {
  const [bulanIdx, setBulanIdx] = useState(11);
  const [tahun, setTahun] = useState(2026);
  const [nip, setNip] = useState(karyawan[0]?.nip || "");
  const [tgl, setTgl] = useState("2026-12-16");
  const [jumlah, setJumlah] = useState("");
  const [ket, setKet] = useState("");
  const [formOpen, setFormOpen] = useState(true);
  const [banner, setBanner] = useState<string | null>(null);

  const list = items.filter((i) => i.jenis === mode);
  const total = list.reduce((s, x) => s + x.jumlah, 0);

  const isLockedDate = payrollLocked && tgl.startsWith("2026-12");

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (isLockedDate) {
      setBanner("Periode Desember 2026 sedang dikunci oleh Super Admin. Buka kunci Penggajian terlebih dahulu.");
      return;
    }
    const k = karyawan.find((x) => x.nip === nip);
    if (!k || !jumlah) return;
    setItems((p) => [
      {
        id: Date.now(),
        nip: k.nip,
        nama: k.nama,
        nik: k.nik,
        tanggal: tgl,
        jumlah: Number(jumlah) || 0,
        keterangan: ket.trim() || (mode === "bonus" ? "Bonus Kinerja" : "Biaya Pengganti"),
        jenis: mode,
      },
      ...p,
    ]);
    setJumlah("");
    setKet("");
    setBanner(`${mode === "bonus" ? "Bonus" : "Biaya Pengganti"} untuk ${k.nama} berhasil ditambahkan.`);
  };

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
        <div className="flex flex-wrap items-center gap-2 text-xs">
          <select value={bulanIdx} onChange={(e) => setBulanIdx(Number(e.target.value))} className="rounded-xl border border-slate-200 px-3 py-2 font-semibold">
            {MONTH_NAMES.map((m, idx) => <option key={m} value={idx}>{m}</option>)}
          </select>
          <select value={tahun} onChange={(e) => setTahun(Number(e.target.value))} className="rounded-xl border border-slate-200 px-3 py-2 font-semibold">
            {[2027, 2026, 2025].map((y) => <option key={y} value={y}>{y}</option>)}
          </select>
          <span className="rounded-xl bg-blue-50 px-3 py-2 font-bold text-[#0066FF]">
            Total {mode === "bonus" ? "Bonus" : "Pengganti"}: {formatIDR(total)}
          </span>
        </div>

        <div className="flex gap-2">
          <button
            type="button"
            onClick={() => setFormOpen((p) => !p)}
            className="inline-flex items-center gap-1 rounded-xl border border-slate-200 px-3 py-2 text-xs font-bold"
          >
            <Plus className="h-3.5 w-3.5" /> {formOpen ? "Tutup Form" : "Tambah Data"}
          </button>
          <button
            type="button"
            onClick={() => window.print()}
            className="inline-flex items-center gap-1.5 rounded-xl bg-slate-800 px-3.5 py-2 text-xs font-bold text-white"
          >
            <Printer className="h-3.5 w-3.5" /> Cetak Laporan
          </button>
        </div>
      </div>

      {banner && (
        <div className="rounded-xl border border-amber-200 bg-amber-50 px-4 py-2.5 text-xs font-semibold text-amber-800">
          {banner}
        </div>
      )}

      <div className="grid gap-5 lg:grid-cols-3">
        {formOpen && (
          <form onSubmit={handleSubmit} className="space-y-3 rounded-2xl border border-slate-200/80 bg-white p-5 text-xs shadow-sm dark:border-white/10 dark:bg-[#131822]">
            <h3 className="text-sm font-bold text-slate-900 dark:text-white">
              Input {mode === "bonus" ? "Bonus Karyawan (sa-bonus)" : "Biaya Pengganti"}
            </h3>
            {isLockedDate && (
              <p className="rounded-lg bg-rose-50 p-2 text-[11px] font-bold text-rose-600">
                Periode {MONTH_NAMES[bulanIdx]} {tahun} terkunci!
              </p>
            )}
            <label className="block font-semibold">
              Karyawan
              <select value={nip} onChange={(e) => setNip(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2">
                {karyawan.map((k) => <option key={k.nip} value={k.nip}>{k.nama} (NIK {k.nik})</option>)}
              </select>
            </label>
            <label className="block font-semibold">
              Tanggal
              <input type="date" value={tgl} onChange={(e) => setTgl(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
            </label>
            <label className="block font-semibold">
              Jumlah (Rp)
              <input type="number" required value={jumlah} onChange={(e) => setJumlah(e.target.value)} placeholder="150000" className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
            </label>
            <label className="block font-semibold">
              Keterangan
              <input value={ket} onChange={(e) => setKet(e.target.value)} placeholder="Detail keterangan..." className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
            </label>
            <button type="submit" disabled={isLockedDate} className="w-full rounded-xl bg-[#0066FF] py-2.5 font-bold text-white disabled:opacity-40">
              Simpan Data
            </button>
          </form>
        )}

        <div className={`rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822] ${formOpen ? "lg:col-span-2" : "lg:col-span-3"}`}>
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-slate-200 text-slate-500">
                <tr>
                  <th className="px-3 py-2">NIK</th>
                  <th className="px-3 py-2">Nama Karyawan</th>
                  <th className="px-3 py-2">Tanggal</th>
                  <th className="px-3 py-2">Keterangan</th>
                  <th className="px-3 py-2 text-right">Jumlah</th>
                  <th className="px-3 py-2 text-right">Aksi</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {list.map((i) => (
                  <tr key={i.id}>
                    <td className="px-3 py-2.5 font-mono">{i.nik}</td>
                    <td className="px-3 py-2.5 font-bold">{i.nama}</td>
                    <td className="px-3 py-2.5">{i.tanggal}</td>
                    <td className="px-3 py-2.5">{i.keterangan}</td>
                    <td className="px-3 py-2.5 text-right font-bold text-emerald-600">{formatIDR(i.jumlah)}</td>
                    <td className="px-3 py-2.5 text-right">
                      <button
                        type="button"
                        disabled={payrollLocked}
                        onClick={() => setItems((p) => p.filter((x) => x.id !== i.id))}
                        className="rounded-lg bg-rose-50 px-2 py-1 text-[11px] font-bold text-rose-600 disabled:opacity-40"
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
    </div>
  );
}

// ============================================================
// 2. DENDA KARYAWAN & SIMULASI ATURAN 2027 LENGKAP (denda.php + simulasi_aturan_2027.php)
// ============================================================
interface SimMonthInput {
  telat: number;
  pulangCepatMenit: number;
  lupaM: number;
  lupaP: number;
  cutiManual: number;
  izinKhusus: number;
}

const DEFAULT_12_MONTHS: SimMonthInput[] = Array.from({ length: 12 }, () => ({
  telat: 0,
  pulangCepatMenit: 0,
  lupaM: 0,
  lupaP: 0,
  cutiManual: 0,
  izinKhusus: 0,
}));

export function DendaAndSimulasi2027View({
  karyawan,
  items,
  setItems,
  payrollLocked,
}: {
  karyawan: KaryawanRow[];
  items: BiayaOrDendaRow[];
  setItems: React.Dispatch<React.SetStateAction<BiayaOrDendaRow[]>>;
  payrollLocked: boolean;
}) {
  const [tab, setTab] = useState<"denda" | "simulasi">("simulasi");
  const [bulanIdx, setBulanIdx] = useState(11);
  const [tahun, setTahun] = useState(2026);
  const [filterNip, setFilterNip] = useState("ALL");
  const [searchDenda, setSearchDenda] = useState("");
  const [nip, setNip] = useState(karyawan[0]?.nip || "");
  const [tgl, setTgl] = useState("2026-12-16");
  const [jumlah, setJumlah] = useState("");
  const [ket, setKet] = useState("");

  // Simulasi 2027 State
  const [sampleKarNip, setSampleKarNip] = useState("");
  const [gajiPokokSim, setGajiPokokSim] = useState(5000000);
  const [eligible6Bln, setEligible6Bln] = useState(true);
  const [simRows, setSimRows] = useState<SimMonthInput[]>(() => {
    const copy = DEFAULT_12_MONTHS.map((r) => ({ ...r }));
    copy[0] = { telat: 480, pulangCepatMenit: 0, lupaM: 0, lupaP: 0, cutiManual: 0, izinKhusus: 0 };
    copy[1] = { telat: 600, pulangCepatMenit: 300, lupaM: 0, lupaP: 1, cutiManual: 0, izinKhusus: 0 };
    return copy;
  });

  const dendaList = items.filter(
    (i) =>
      i.jenis === "denda" &&
      (filterNip === "ALL" || i.nip === filterNip) &&
      (i.nama.toLowerCase().includes(searchDenda.toLowerCase()) || i.nik.includes(searchDenda))
  );

  const totalDendaRp = dendaList.reduce((s, x) => s + x.jumlah, 0);
  const uniquePeople = new Set(dendaList.map((d) => d.nip)).size;

  const applyPreset = (type: "telatCarry" | "carryPulang12" | "cuti3Bln1" | "karyawanBaru") => {
    const blank = DEFAULT_12_MONTHS.map((r) => ({ ...r }));
    if (type === "telatCarry") {
      setEligible6Bln(true);
      blank[0].telat = 480;
      blank[1].telat = 600;
    } else if (type === "carryPulang12") {
      setEligible6Bln(true);
      blank[0].telat = 480;
      blank[1].telat = 600;
      blank[1].pulangCepatMenit = 300;
      blank[1].lupaP = 1;
    } else if (type === "cuti3Bln1") {
      setEligible6Bln(true);
      blank[0].cutiManual = 3;
      blank[0].telat = 480;
    } else {
      setEligible6Bln(false);
      blank[0].telat = 350;
      blank[1].cutiManual = 1;
    }
    setSimRows(blank);
  };

  const simResults = useMemo(() => {
    const jatahAwal = eligible6Bln ? 15 : 0;
    let sisaCuti = jatahAwal;
    let carryMenit = 0;
    let free300UsedTotal = 0;
    let free300Activated = false;
    const batasBulanan = [3, 4, 5, 6, 6, 6, 6, 6, 6, 6, 6, 6];
    const tarifHarian = gajiPokokSim / 25;

    return simRows.map((row, idx) => {
      const capBln = batasBulanan[idx];
      const carryIn = carryMenit;
      const totalMenit = carryIn + row.telat + row.pulangCepatMenit;
      let hariAbsenFromMenit = Math.floor(totalMenit / 480);
      let carryOut = totalMenit % 480;

      // Free 300m aktif begitu jatah 15 hari habis
      let freeUsedThisMonth = 0;
      if (sisaCuti <= 0) {
        free300Activated = true;
      }
      if (free300Activated && free300UsedTotal < 300 && totalMenit > 0) {
        const availFree = 300 - free300UsedTotal;
        const absorb = Math.min(availFree, totalMenit);
        freeUsedThisMonth = absorb;
        free300UsedTotal += absorb;
        const afterFree = Math.max(0, totalMenit - absorb);
        hariAbsenFromMenit = Math.floor(afterFree / 480);
        carryOut = afterFree % 480;
      }

      carryMenit = carryOut;
      const potDariLupa = row.lupaM; // Lupa pulang tdk memotong
      const totalCutiTerpakaiBln = hariAbsenFromMenit + potDariLupa + row.cutiManual;

      const potJatah = Math.min(sisaCuti, totalCutiTerpakaiBln);
      sisaCuti -= potJatah;
      if (sisaCuti <= 0) free300Activated = true;

      const lewatJatah = Math.max(0, totalCutiTerpakaiBln - potJatah);
      const lewatCap = Math.max(0, totalCutiTerpakaiBln - capBln);
      const prorateHari = Math.max(lewatJatah, lewatCap);
      const prorateRp = prorateHari * tarifHarian;

      return {
        bulan: MONTH_NAMES[idx],
        capBln,
        carryIn,
        totalMenit,
        carryOut,
        totalCutiTerpakaiBln,
        sisaCutiSetelah: sisaCuti,
        freeActivated: free300Activated,
        freeSisa: Math.max(0, 300 - free300UsedTotal),
        freeUsedThisMonth,
        prorateHari,
        prorateRp,
      };
    });
  }, [simRows, eligible6Bln, gajiPokokSim]);

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap gap-2 rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
        <button
          type="button"
          onClick={() => setTab("simulasi")}
          className={`rounded-xl px-4 py-2 text-xs font-bold ${
            tab === "simulasi" ? "bg-[#0066FF] text-white" : "bg-slate-100 text-slate-600 dark:bg-white/5"
          }`}
        >
          Simulasi Aturan Cuti & Denda 2027
        </button>
        <button
          type="button"
          onClick={() => setTab("denda")}
          className={`rounded-xl px-4 py-2 text-xs font-bold ${
            tab === "denda" ? "bg-[#0066FF] text-white" : "bg-slate-100 text-slate-600 dark:bg-white/5"
          }`}
        >
          Input & Konversi Denda (denda.php)
        </button>
      </div>

      {tab === "denda" ? (
        <div className="space-y-5">
          {/* 3 KPI Summary Cards */}
          <div className="grid gap-3 sm:grid-cols-3">
            <div className="rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
              <p className="text-xs text-slate-500">Total Denda Periode Ini</p>
              <p className="mt-1 text-2xl font-extrabold text-rose-600">{formatIDR(totalDendaRp)}</p>
            </div>
            <div className="rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
              <p className="text-xs text-slate-500">Karyawan Terkena Denda</p>
              <p className="mt-1 text-2xl font-extrabold text-slate-900 dark:text-white">{uniquePeople} Orang</p>
            </div>
            <div className="rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
              <p className="text-xs text-slate-500">Total Record Denda</p>
              <p className="mt-1 text-2xl font-extrabold text-amber-600">{dendaList.length} Kejadian</p>
            </div>
          </div>

          <div className="grid gap-5 lg:grid-cols-3">
            <form
              onSubmit={(e) => {
                e.preventDefault();
                if (payrollLocked) return;
                const k = karyawan.find((x) => x.nip === nip);
                if (!k || !jumlah) return;
                setItems((p) => [
                  { id: Date.now(), nip: k.nip, nama: k.nama, nik: k.nik, tanggal: tgl, jumlah: Number(jumlah), keterangan: ket || "Denda Kedisiplinan", jenis: "denda" },
                  ...p,
                ]);
                setJumlah("");
                setKet("");
              }}
              className="space-y-3 rounded-2xl border border-slate-200/80 bg-white p-5 text-xs shadow-sm dark:border-white/10 dark:bg-[#131822]"
            >
              <h3 className="text-sm font-bold">Tambah Denda Manual</h3>
              <label className="block font-semibold">
                Karyawan
                <select value={nip} onChange={(e) => setNip(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2">
                  {karyawan.map((k) => <option key={k.nip} value={k.nip}>{k.nama}</option>)}
                </select>
              </label>
              <label className="block font-semibold">
                Tanggal Denda
                <input type="date" value={tgl} onChange={(e) => setTgl(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
              </label>
              <label className="block font-semibold">
                Nominal Denda (Rp)
                <input type="number" required value={jumlah} onChange={(e) => setJumlah(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
              </label>
              <label className="block font-semibold">
                Keterangan
                <input value={ket} onChange={(e) => setKet(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
              </label>
              <button type="submit" disabled={payrollLocked} className="w-full rounded-xl bg-rose-600 py-2.5 font-bold text-white disabled:opacity-40">
                Simpan Denda
              </button>
            </form>

            <div className="space-y-4 rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822] lg:col-span-2">
              <div className="flex flex-wrap items-center justify-between gap-2 text-xs">
                <div className="flex flex-wrap gap-2">
                  <select value={bulanIdx} onChange={(e) => setBulanIdx(Number(e.target.value))} className="rounded-xl border border-slate-200 px-2.5 py-1.5">
                    {MONTH_NAMES.map((m, i) => <option key={m} value={i}>{m}</option>)}
                  </select>
                  <select value={tahun} onChange={(e) => setTahun(Number(e.target.value))} className="rounded-xl border border-slate-200 px-2.5 py-1.5">
                    {[2027, 2026].map((y) => <option key={y} value={y}>{y}</option>)}
                  </select>
                  <select value={filterNip} onChange={(e) => setFilterNip(e.target.value)} className="rounded-xl border border-slate-200 px-2.5 py-1.5">
                    <option value="ALL">-- Semua Karyawan --</option>
                    {karyawan.map((k) => <option key={k.nip} value={k.nip}>{k.nama}</option>)}
                  </select>
                  <input value={searchDenda} onChange={(e) => setSearchDenda(e.target.value)} placeholder="Cari nama/NIK..." className="rounded-xl border border-slate-200 px-2.5 py-1.5" />
                </div>
                <button type="button" onClick={() => window.print()} className="inline-flex items-center gap-1 rounded-xl bg-slate-800 px-3 py-1.5 font-bold text-white">
                  <Printer className="h-3.5 w-3.5" /> Cetak
                </button>
              </div>

              <table className="w-full text-left text-xs">
                <thead className="border-b border-slate-200 text-slate-500">
                  <tr>
                    <th className="px-2.5 py-2">No</th>
                    <th className="px-2.5 py-2">NIK</th>
                    <th className="px-2.5 py-2">Nama</th>
                    <th className="px-2.5 py-2">Tanggal</th>
                    <th className="px-2.5 py-2">Keterangan</th>
                    <th className="px-2.5 py-2 text-right">Jumlah</th>
                    <th className="px-2.5 py-2 text-right">Aksi</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100">
                  {dendaList.map((d, idx) => (
                    <tr key={d.id}>
                      <td className="px-2.5 py-2">{idx + 1}</td>
                      <td className="px-2.5 py-2 font-mono">{d.nik}</td>
                      <td className="px-2.5 py-2 font-bold">{d.nama}</td>
                      <td className="px-2.5 py-2">{d.tanggal}</td>
                      <td className="px-2.5 py-2">{d.keterangan}</td>
                      <td className="px-2.5 py-2 text-right font-bold text-rose-600">{formatIDR(d.jumlah)}</td>
                      <td className="px-2.5 py-2 text-right">
                        <button type="button" onClick={() => setItems((p) => p.filter((x) => x.id !== d.id))} className="text-rose-600 hover:underline">Hapus</button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>

              {/* 7-col Table: Konversi Potong Cuti dari Absensi */}
              <div className="pt-3">
                <h4 className="mb-2 text-xs font-extrabold uppercase tracking-wider text-[#0066FF]">
                  Konversi Potong Cuti dari Absensi ({MONTH_NAMES[bulanIdx]} {tahun})
                </h4>
                <table className="w-full text-left text-xs">
                  <thead className="bg-blue-50/80 text-slate-600">
                    <tr>
                      <th className="px-2.5 py-2">No</th>
                      <th className="px-2.5 py-2">NIK</th>
                      <th className="px-2.5 py-2">Nama Karyawan</th>
                      <th className="px-2.5 py-2">Telat (+Carry)</th>
                      <th className="px-2.5 py-2">Lupa (Msk / Plg)</th>
                      <th className="px-2.5 py-2">Total Potong Cuti</th>
                      <th className="px-2.5 py-2 text-right">Sisa Dibawa</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-slate-100">
                    {karyawan.map((k, idx) => (
                      <tr key={k.nip}>
                        <td className="px-2.5 py-2">{idx + 1}</td>
                        <td className="px-2.5 py-2 font-mono">{k.nik}</td>
                        <td className="px-2.5 py-2 font-bold">{k.nama}</td>
                        <td className="px-2.5 py-2">{k.telatMenit} mnt</td>
                        <td className="px-2.5 py-2">M:{k.tidakAbsenMasukCount ?? k.tidakAbsenCount} / P:{k.tidakAbsenPulangCount ?? 0}</td>
                        <td className="px-2.5 py-2 font-bold text-rose-600">
                          {Math.floor(k.telatMenit / 480) + (k.tidakAbsenMasukCount ?? k.tidakAbsenCount)} Hari
                        </td>
                        <td className="px-2.5 py-2 text-right font-mono">{k.telatMenit % 480} mnt</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          </div>
        </div>
      ) : (
        /* Simulasi Aturan 2027 Lengkap (12 kolom incl Izin Pulang Cepat + Lupa Plg + Free 300m + Pro-rate) */
        <div className="space-y-4 rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <div className="grid gap-3 text-xs md:grid-cols-4">
            <label className="font-semibold text-slate-600">
              Ambil Contoh Gaji dari Karyawan
              <select
                value={sampleKarNip}
                onChange={(e) => {
                  setSampleKarNip(e.target.value);
                  const found = karyawan.find((k) => k.nip === e.target.value);
                  if (found) {
                    if (found.gajiPokok > 0) setGajiPokokSim(found.gajiPokok);
                    setEligible6Bln(found.jatahCuti >= 15);
                  }
                }}
                className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2"
              >
                <option value="">-- Manual Input --</option>
                {karyawan.map((k) => (
                  <option key={k.nip} value={k.nip}>{k.nama} ({formatIDR(k.gajiPokok)})</option>
                ))}
              </select>
            </label>
            <label className="font-semibold text-slate-600">
              Gaji Pokok (Dasar ÷ 25 = {formatIDR(gajiPokokSim / 25)}/hr)
              <input
                type="number"
                value={gajiPokokSim}
                onChange={(e) => setGajiPokokSim(Number(e.target.value) || 0)}
                className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 font-bold"
              />
            </label>
            <label className="font-semibold text-slate-600">
              Status Masa Kerja
              <select
                value={eligible6Bln ? "yes" : "no"}
                onChange={(e) => setEligible6Bln(e.target.value === "yes")}
                className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 font-semibold"
              >
                <option value="yes">&ge; 6 Bulan (Jatah 12 + 3 = 15 hari)</option>
                <option value="no">&lt; 6 Bulan (Jatah 0 hari)</option>
              </select>
            </label>
            <div className="flex flex-wrap items-end gap-1.5">
              <button type="button" onClick={() => applyPreset("telatCarry")} className="rounded-lg bg-blue-50 px-2.5 py-1.5 font-bold text-[#0066FF]">1. Telat 480 + 600</button>
              <button type="button" onClick={() => applyPreset("carryPulang12")} className="rounded-lg bg-indigo-50 px-2.5 py-1.5 font-bold text-indigo-700">2. Carry + Pulang Jam 12.00</button>
              <button type="button" onClick={() => applyPreset("cuti3Bln1")} className="rounded-lg bg-amber-50 px-2.5 py-1.5 font-bold text-amber-700">3. Cuti 3 + Telat Jan</button>
              <button type="button" onClick={() => applyPreset("karyawanBaru")} className="rounded-lg bg-slate-100 px-2.5 py-1.5 font-bold text-slate-700">4. Karyawan Baru</button>
            </div>
          </div>

          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-slate-200 bg-slate-50/80 text-slate-600 dark:border-white/10 dark:bg-white/5">
                <tr>
                  <th className="px-2 py-2">Bulan</th>
                  <th className="px-2 py-2">Telat (m)</th>
                  <th className="px-2 py-2">Izin Pulang Cepat</th>
                  <th className="px-2 py-2">Lupa Msk</th>
                  <th className="px-2 py-2">Lupa Plg</th>
                  <th className="px-2 py-2">Cuti Manual</th>
                  <th className="px-2 py-2">Carry Masuk</th>
                  <th className="px-2 py-2">Masuk Kuota Bln</th>
                  <th className="px-2 py-2">Carry Keluar</th>
                  <th className="px-2 py-2">Sisa Cuti</th>
                  <th className="px-2 py-2">Free 300m</th>
                  <th className="px-2 py-2 text-right">Pro-rate (Rp)</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100 dark:divide-white/5">
                {simRows.map((row, idx) => {
                  const res = simResults[idx];
                  return (
                    <tr key={res.bulan}>
                      <td className="px-2 py-2 font-bold">{res.bulan}</td>
                      <td className="px-2 py-2">
                        <input
                          type="number"
                          value={row.telat}
                          onChange={(e) => {
                            const v = Number(e.target.value) || 0;
                            setSimRows((p) => p.map((r, i) => (i === idx ? { ...r, telat: v } : r)));
                          }}
                          className="w-16 rounded border border-slate-200 px-1.5 py-1"
                        />
                      </td>
                      <td className="px-2 py-2">
                        <select
                          value={row.pulangCepatMenit}
                          onChange={(e) => {
                            const v = Number(e.target.value) || 0;
                            setSimRows((p) => p.map((r, i) => (i === idx ? { ...r, pulangCepatMenit: v } : r)));
                          }}
                          className="rounded border border-slate-200 px-1.5 py-1 text-[11px]"
                        >
                          {IZIN_PULANG_OPTIONS.map((o) => (
                            <option key={o.minutes} value={o.minutes}>{o.label}</option>
                          ))}
                        </select>
                      </td>
                      <td className="px-2 py-2">
                        <input
                          type="number"
                          value={row.lupaM}
                          onChange={(e) => {
                            const v = Number(e.target.value) || 0;
                            setSimRows((p) => p.map((r, i) => (i === idx ? { ...r, lupaM: v } : r)));
                          }}
                          className="w-12 rounded border border-slate-200 px-1.5 py-1"
                        />
                      </td>
                      <td className="px-2 py-2">
                        <input
                          type="number"
                          value={row.lupaP}
                          onChange={(e) => {
                            const v = Number(e.target.value) || 0;
                            setSimRows((p) => p.map((r, i) => (i === idx ? { ...r, lupaP: v } : r)));
                          }}
                          className="w-12 rounded border border-slate-200 px-1.5 py-1"
                        />
                      </td>
                      <td className="px-2 py-2">
                        <input
                          type="number"
                          value={row.cutiManual}
                          onChange={(e) => {
                            const v = Number(e.target.value) || 0;
                            setSimRows((p) => p.map((r, i) => (i === idx ? { ...r, cutiManual: v } : r)));
                          }}
                          className="w-12 rounded border border-slate-200 px-1.5 py-1"
                        />
                      </td>
                      <td className="px-2 py-2 font-mono">{res.carryIn}m</td>
                      <td className="px-2 py-2 font-semibold">
                        <span className={res.totalCutiTerpakaiBln > res.capBln ? "text-rose-600" : ""}>
                          {res.totalCutiTerpakaiBln} / {res.capBln} hr
                        </span>
                      </td>
                      <td className="px-2 py-2 font-mono text-amber-600">{res.carryOut}m</td>
                      <td className="px-2 py-2 font-extrabold text-emerald-600">{res.sisaCutiSetelah} hr</td>
                      <td className="px-2 py-2">
                        <span className={`rounded px-1.5 py-0.5 text-[10px] font-bold ${res.freeActivated ? "bg-emerald-50 text-emerald-700" : "bg-slate-100 text-slate-400"}`}>
                          {res.freeActivated ? `Aktif (${res.freeSisa}m)` : "Belum"}
                        </span>
                      </td>
                      <td className="px-2 py-2 text-right font-bold text-rose-600">
                        {res.prorateHari > 0 ? `${res.prorateHari} hr • ${formatIDR(res.prorateRp)}` : "-"}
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
// 3. CASHBON SUPER ADMIN (cashbon.php + view-detail-cashbon.php)
// ============================================================
export function CashbonSuperAdminView({
  karyawan,
  cashbonList,
  setCashbonList,
  payrollLocked,
}: {
  karyawan: KaryawanRow[];
  cashbonList: CashbonRequestRow[];
  setCashbonList: React.Dispatch<React.SetStateAction<CashbonRequestRow[]>>;
  payrollLocked: boolean;
}) {
  const [filterNip, setFilterNip] = useState("ALL");
  const [search, setSearch] = useState("");
  const [newNip, setNewNip] = useState(karyawan[0]?.nip || "");
  const [tglAmbil, setTglAmbil] = useState("2026-12-16");
  const [tglMulaiBayar, setTglMulaiBayar] = useState("2026-12-26");
  const [jumlah, setJumlah] = useState("");
  const [cicilan, setCicilan] = useState("2");
  const [alasan, setAlasan] = useState("");
  const [detailId, setDetailId] = useState<number | null>(null);

  const filtered = cashbonList.filter(
    (c) =>
      (filterNip === "ALL" || c.nip === filterNip) &&
      (c.nama.toLowerCase().includes(search.toLowerCase()) || c.nip.includes(search))
  );

  const detail = cashbonList.find((c) => c.id === detailId) || null;

  return (
    <div className="space-y-5">
      <div className="grid gap-5 lg:grid-cols-3">
        <form
          onSubmit={(e) => {
            e.preventDefault();
            if (payrollLocked) return;
            const k = karyawan.find((x) => x.nip === newNip);
            if (!k || !jumlah) return;
            setCashbonList((p) => [
              {
                id: Date.now(),
                nip: k.nip,
                nama: k.nama,
                jabatan: k.jabatan,
                tanggalAmbil: tglAmbil,
                tglMulaiBayar,
                jumlah: Number(jumlah) || 0,
                cicilanBulan: Number(cicilan) || 1,
                sudahDibayar: 0,
                alasan: alasan || "Pinjaman karyawan",
                status: "Disetujui",
                riwayatBayar: [],
              },
              ...p,
            ]);
            setJumlah("");
            setAlasan("");
          }}
          className="space-y-3 rounded-2xl border border-slate-200/80 bg-white p-5 text-xs shadow-sm dark:border-white/10 dark:bg-[#131822]"
        >
          <h3 className="text-sm font-bold">Tambah Cashbon Karyawan (cashbon.php)</h3>
          <label className="block font-semibold">
            Karyawan
            <select value={newNip} onChange={(e) => setNewNip(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2">
              {karyawan.map((k) => <option key={k.nip} value={k.nip}>{k.nama}</option>)}
            </select>
          </label>
          <label className="block font-semibold">
            Tanggal Ambil Cashbon
            <input type="date" value={tglAmbil} onChange={(e) => setTglAmbil(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
          </label>
          <label className="block font-semibold">
            Tanggal Mulai Pembayaran
            <input type="date" value={tglMulaiBayar} onChange={(e) => setTglMulaiBayar(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
          </label>
          <label className="block font-semibold">
            Total Pinjaman (Rp)
            <input type="number" required value={jumlah} onChange={(e) => setJumlah(e.target.value)} placeholder="1500000" className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
          </label>
          <label className="block font-semibold">
            Rencana Cicilan (Bulan)
            <select value={cicilan} onChange={(e) => setCicilan(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2">
              {Array.from({ length: 12 }, (_, i) => i + 1).map((m) => <option key={m} value={m}>{m} Bulan</option>)}
            </select>
          </label>
          <label className="block font-semibold">
            Keterangan
            <input value={alasan} onChange={(e) => setAlasan(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
          </label>
          <button type="submit" disabled={payrollLocked} className="w-full rounded-xl bg-[#0066FF] py-2.5 font-bold text-white disabled:opacity-40">
            Simpan Cashbon
          </button>
        </form>

        <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822] lg:col-span-2">
          <div className="mb-3 flex flex-wrap items-center justify-between gap-2 text-xs">
            <select value={filterNip} onChange={(e) => setFilterNip(e.target.value)} className="rounded-xl border border-slate-200 px-3 py-1.5">
              <option value="ALL">-- Semua Karyawan --</option>
              {karyawan.map((k) => <option key={k.nip} value={k.nip}>{k.nama}</option>)}
            </select>
            <input value={search} onChange={(e) => setSearch(e.target.value)} placeholder="Cari nama/NIK..." className="rounded-xl border border-slate-200 px-3 py-1.5" />
          </div>

          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-slate-200 text-slate-500">
                <tr>
                  <th className="px-2.5 py-2">No</th>
                  <th className="px-2.5 py-2">Nama Karyawan</th>
                  <th className="px-2.5 py-2">Tgl Ambil</th>
                  <th className="px-2.5 py-2">Total Pinjaman</th>
                  <th className="px-2.5 py-2">Cicilan / Bln</th>
                  <th className="px-2.5 py-2">Sisa</th>
                  <th className="px-2.5 py-2 text-right">Aksi</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {filtered.map((c, idx) => {
                  const perBln = c.jumlah / Math.max(1, c.cicilanBulan);
                  const sisa = Math.max(0, c.jumlah - c.sudahDibayar);
                  return (
                    <tr key={c.id}>
                      <td className="px-2.5 py-2.5">{idx + 1}</td>
                      <td className="px-2.5 py-2.5 font-bold">{c.nama}</td>
                      <td className="px-2.5 py-2.5">{c.tanggalAmbil}</td>
                      <td className="px-2.5 py-2.5 font-bold">{formatIDR(c.jumlah)}</td>
                      <td className="px-2.5 py-2.5">{formatIDR(perBln)} ({c.cicilanBulan}x)</td>
                      <td className="px-2.5 py-2.5">
                        {sisa === 0 ? (
                          <span className="rounded-full bg-emerald-50 px-2 py-0.5 text-[10px] font-bold text-emerald-700">LUNAS</span>
                        ) : (
                          <span className="font-bold text-amber-600">{formatIDR(sisa)}</span>
                        )}
                      </td>
                      <td className="px-2.5 py-2.5 text-right">
                        <button type="button" onClick={() => setDetailId(c.id)} className="rounded-lg bg-blue-50 px-2.5 py-1 text-[11px] font-bold text-[#0066FF]">
                          Detail
                        </button>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </div>
      </div>

      {/* Modal Detail Cashbon (view-detail-cashbon.php) */}
      {detail && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/55 p-4 backdrop-blur-sm">
          <div className="max-h-[90vh] w-full max-w-2xl overflow-y-auto rounded-2xl border border-slate-200 bg-white p-6 shadow-2xl dark:border-white/10 dark:bg-[#131822]">
            <div className="flex items-center justify-between border-b border-slate-100 pb-3">
              <h3 className="text-base font-extrabold">Detail Pinjaman Cashbon — {detail.nama}</h3>
              <div className="flex items-center gap-2">
                <button type="button" onClick={() => window.print()} className="inline-flex items-center gap-1 rounded-lg bg-slate-800 px-2.5 py-1 text-xs font-bold text-white">
                  <Printer className="h-3.5 w-3.5" /> Cetak
                </button>
                <button type="button" onClick={() => setDetailId(null)} className="text-slate-400"><X className="h-4 w-4" /></button>
              </div>
            </div>

            <div className="mt-4 grid gap-3 text-xs sm:grid-cols-3">
              <div className="rounded-xl bg-slate-50 p-3">
                <p className="text-slate-400">Total Pinjaman</p>
                <p className="mt-1 text-base font-extrabold">{formatIDR(detail.jumlah)}</p>
              </div>
              <div className="rounded-xl bg-slate-50 p-3">
                <p className="text-slate-400">Sisa Pinjaman</p>
                <p className="mt-1 text-base font-extrabold text-amber-600">{formatIDR(Math.max(0, detail.jumlah - detail.sudahDibayar))}</p>
              </div>
              <div className="rounded-xl bg-slate-50 p-3">
                <p className="text-slate-400">Progress Lunas</p>
                <p className="mt-1 text-base font-extrabold text-emerald-600">{Math.round((detail.sudahDibayar / detail.jumlah) * 100)}%</p>
              </div>
            </div>

            <div className="mt-4 rounded-xl border border-slate-200 p-4 text-xs">
              <p className="mb-2 font-bold text-slate-400">RINCIAN PINJAMAN</p>
              <div className="grid grid-cols-2 gap-2">
                <p>NIP / Jabatan: <strong>{detail.nip} • {detail.jabatan}</strong></p>
                <p>Tanggal Ambil: <strong>{detail.tanggalAmbil}</strong></p>
                <p>Cicilan/Bln: <strong>{formatIDR(detail.jumlah / detail.cicilanBulan)} ({detail.cicilanBulan}x)</strong></p>
                <p>Mulai Bayar: <strong>{detail.tglMulaiBayar}</strong></p>
                <p className="col-span-2">Keterangan: {detail.alasan}</p>
              </div>
            </div>

            <div className="mt-4">
              <p className="mb-2 text-xs font-bold text-slate-400">RIWAYAT PEMBAYARAN</p>
              <table className="w-full text-left text-xs">
                <thead className="border-b border-slate-200 text-slate-500">
                  <tr>
                    <th className="px-3 py-2">Cicilan Ke-</th>
                    <th className="px-3 py-2">Tanggal Bayar</th>
                    <th className="px-3 py-2 text-right">Jumlah Dibayar</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100">
                  {(detail.riwayatBayar || []).map((b) => (
                    <tr key={b.ke}>
                      <td className="px-3 py-2 font-bold">Cicilan #{b.ke}</td>
                      <td className="px-3 py-2">{b.tanggal}</td>
                      <td className="px-3 py-2 text-right font-bold text-emerald-600">{formatIDR(b.jumlah)}</td>
                    </tr>
                  ))}
                  {(detail.riwayatBayar || []).length === 0 && (
                    <tr><td colSpan={3} className="px-3 py-4 text-center text-slate-400">Belum ada riwayat cicilan terpotong.</td></tr>
                  )}
                </tbody>
              </table>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

// ============================================================
// 4. PENGGAJIAN & SLIP GAJI SUPER ADMIN (penggajian.php + slip-gaji.php)
// ============================================================
export function PenggajianSuperAdminView({
  karyawan,
  items,
  cashbonList,
  payrollLocked,
  setPayrollLocked,
}: {
  karyawan: KaryawanRow[];
  items: BiayaOrDendaRow[];
  cashbonList: CashbonRequestRow[];
  payrollLocked: boolean;
  setPayrollLocked: React.Dispatch<React.SetStateAction<boolean>>;
}) {
  const [bulanIdx, setBulanIdx] = useState(11);
  const [tahun, setTahun] = useState(2026);
  const [filterNip, setFilterNip] = useState("ALL");
  const [search, setSearch] = useState("");
  const [deletedNips, setDeletedNips] = useState<string[]>([]);
  const [slipNip, setSlipNip] = useState<string | null>(null);
  const [banner, setBanner] = useState<string | null>(null);

  const rows = useMemo(() => {
    return karyawan
      .filter((k) => k.status === "Aktif" && !deletedNips.includes(k.nip))
      .filter((k) => (filterNip === "ALL" || k.nip === filterNip) && (k.nama.toLowerCase().includes(search.toLowerCase()) || k.nik.includes(search)))
      .map((k) => {
        const ganti = items.filter((i) => i.nip === k.nip && i.jenis === "ganti").reduce((s, x) => s + x.jumlah, 0);
        const bonus = items.filter((i) => i.nip === k.nip && i.jenis === "bonus").reduce((s, x) => s + x.jumlah, 0);
        const denda = items.filter((i) => i.nip === k.nip && i.jenis === "denda").reduce((s, x) => s + x.jumlah, 0);
        const potCutiHari = Math.max(0, k.cutiTerpakai + Math.floor(k.telatMenit / 480) - k.jatahCuti);
        const dendaCuti = potCutiHari * Math.round(k.gajiPokok / 25);
        const cb = cashbonList.find((c) => c.nip === k.nip && c.status === "Disetujui");
        const bayarCashbon = cb ? Math.round(cb.jumlah / Math.max(1, cb.cicilanBulan)) : 0;
        const totalPendapatan = k.gajiPokok + k.tunjanganJabatan + k.tunjanganMasaKerja + bonus + ganti;
        const totalPotongan = denda + dendaCuti + bayarCashbon + k.gajiMingguan;
        const gajiNet = Math.max(0, totalPendapatan - totalPotongan);
        return { k, ganti, bonus, denda, potCutiHari, dendaCuti, bayarCashbon, totalPendapatan, totalPotongan, gajiNet };
      });
  }, [karyawan, items, cashbonList, deletedNips, filterNip, search]);

  const exportCsv = (ext: "csv" | "xls") => {
    const header = [
      "NIK",
      "Nama Karyawan",
      "Gaji Pokok",
      "Gaji Mingguan",
      "Total Tunjangan",
      "Total Denda",
      "Total Denda Cuti",
      "Bayar Cashbon",
      "Total Gaji Net",
      "Bank",
      "No Rekening",
      "Nama Pemilik Rekening",
    ].join(",");
    const lines = rows.map((r) =>
      [
        r.k.nik,
        `"${r.k.nama}"`,
        r.k.gajiPokok,
        r.k.gajiMingguan,
        r.k.tunjanganJabatan + r.k.tunjanganMasaKerja + r.ganti + r.bonus,
        r.denda,
        r.dendaCuti,
        r.bayarCashbon,
        r.gajiNet,
        r.k.namaBank,
        `"${r.k.noRekening}"`,
        `"${r.k.pemilikRekening}"`,
      ].join(",")
    );
    const blob = new Blob([[header, ...lines].join("\n")], { type: ext === "xls" ? "application/vnd.ms-excel" : "text/csv;charset=utf-8;" });
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = `Penggajian_${MONTH_NAMES[bulanIdx]}_${tahun}.${ext}`;
    a.click();
    URL.revokeObjectURL(url);
  };

  const slipRow = rows.find((r) => r.k.nip === slipNip) || null;

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
        <div className="flex flex-wrap items-center gap-2 text-xs">
          <select value={bulanIdx} onChange={(e) => setBulanIdx(Number(e.target.value))} className="rounded-xl border border-slate-200 px-3 py-2 font-semibold">
            {MONTH_NAMES.map((m, i) => <option key={m} value={i}>{m}</option>)}
          </select>
          <select value={tahun} onChange={(e) => setTahun(Number(e.target.value))} className="rounded-xl border border-slate-200 px-3 py-2 font-semibold">
            {[2027, 2026].map((y) => <option key={y} value={y}>{y}</option>)}
          </select>
          <select value={filterNip} onChange={(e) => setFilterNip(e.target.value)} className="rounded-xl border border-slate-200 px-3 py-2 font-semibold">
            <option value="ALL">-- Semua Karyawan --</option>
            {karyawan.map((k) => <option key={k.nip} value={k.nip}>{k.nama}</option>)}
          </select>
          <input value={search} onChange={(e) => setSearch(e.target.value)} placeholder="Cari nama/NIK..." className="rounded-xl border border-slate-200 px-3 py-2" />
        </div>

        <div className="flex flex-wrap items-center gap-2 text-xs">
          <button
            type="button"
            onClick={() => {
              setDeletedNips([]);
              setBanner(`Kalkulasi ulang penggajian ${MONTH_NAMES[bulanIdx]} ${tahun} berhasil diperbarui.`);
            }}
            className="rounded-xl bg-[#0066FF] px-3.5 py-2 font-bold text-white"
          >
            Generate Data
          </button>
          <button
            type="button"
            onClick={() => setPayrollLocked((p) => !p)}
            className={`inline-flex items-center gap-1 rounded-xl px-3.5 py-2 font-bold text-white ${payrollLocked ? "bg-amber-600" : "bg-slate-700"}`}
          >
            {payrollLocked ? <Unlock className="h-3.5 w-3.5" /> : <Lock className="h-3.5 w-3.5" />}
            {payrollLocked ? "Buka Kunci" : "Kunci Gaji"}
          </button>
          <button type="button" onClick={() => exportCsv("xls")} className="inline-flex items-center gap-1 rounded-xl bg-emerald-600 px-3 py-2 font-bold text-white">
            <FileSpreadsheet className="h-3.5 w-3.5" /> Excel (.xls)
          </button>
          <button type="button" onClick={() => exportCsv("csv")} className="inline-flex items-center gap-1 rounded-xl border border-slate-200 px-3 py-2 font-bold">
            <Download className="h-3.5 w-3.5" /> CSV
          </button>
          <button type="button" onClick={() => window.print()} className="inline-flex items-center gap-1 rounded-xl border border-slate-200 px-3 py-2 font-bold">
            <Printer className="h-3.5 w-3.5" /> Print
          </button>
        </div>
      </div>

      {banner && <div className="rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-2 text-xs font-semibold text-emerald-700">{banner}</div>}

      {/* 11-Col Payroll Table */}
      <div className="overflow-hidden rounded-2xl border border-slate-200/80 bg-white shadow-sm dark:border-white/10 dark:bg-[#131822]">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-slate-200 bg-slate-50/70 text-slate-500 dark:border-white/10 dark:bg-white/5">
              <tr>
                <th className="px-2.5 py-3">No</th>
                <th className="px-2.5 py-3">NIK</th>
                <th className="px-2.5 py-3">Nama Karyawan</th>
                <th className="px-2.5 py-3">Gaji Pokok</th>
                <th className="px-2.5 py-3">Gaji Mingguan</th>
                <th className="px-2.5 py-3">Total Tunjangan</th>
                <th className="px-2.5 py-3">Total Denda</th>
                <th className="px-2.5 py-3">Denda Cuti</th>
                <th className="px-2.5 py-3">Bayar Cashbon</th>
                <th className="px-2.5 py-3 text-right">Total Gaji Net</th>
                <th className="px-2.5 py-3 text-right">Aksi</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100 dark:divide-white/5">
              {rows.map((r, idx) => (
                <tr key={r.k.nip}>
                  <td className="px-2.5 py-2.5">{idx + 1}</td>
                  <td className="px-2.5 py-2.5 font-mono">{r.k.nik}</td>
                  <td className="px-2.5 py-2.5 font-bold text-slate-900 dark:text-white">{r.k.nama}</td>
                  <td className="px-2.5 py-2.5">{formatIDR(r.k.gajiPokok)}</td>
                  <td className="px-2.5 py-2.5">{formatIDR(r.k.gajiMingguan)}</td>
                  <td className="px-2.5 py-2.5 text-emerald-600">{formatIDR(r.k.tunjanganJabatan + r.k.tunjanganMasaKerja + r.ganti + r.bonus)}</td>
                  <td className="px-2.5 py-2.5 text-rose-600">{formatIDR(r.denda)}</td>
                  <td className="px-2.5 py-2.5 text-rose-600">{formatIDR(r.dendaCuti)}</td>
                  <td className="px-2.5 py-2.5 text-amber-600">{formatIDR(r.bayarCashbon)}</td>
                  <td className="px-2.5 py-2.5 text-right font-extrabold text-[#0066FF]">{formatIDR(r.gajiNet)}</td>
                  <td className="px-2.5 py-2.5 text-right">
                    <div className="inline-flex gap-1">
                      <button type="button" onClick={() => setSlipNip(r.k.nip)} className="rounded-lg bg-blue-50 p-1.5 text-[#0066FF]" title="Lihat Slip Gaji">
                        <Eye className="h-3.5 w-3.5" />
                      </button>
                      <button
                        type="button"
                        disabled={payrollLocked}
                        onClick={() => setDeletedNips((p) => [...p, r.k.nip])}
                        className="rounded-lg bg-rose-50 p-1.5 text-rose-600 disabled:opacity-40"
                        title="Hapus Data Gaji"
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
      </div>

      {/* Formal Slip Gaji Modal (slip-gaji.php 100%) */}
      {slipRow && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/60 p-4 backdrop-blur-sm">
          <div className="max-h-[92vh] w-full max-w-2xl overflow-y-auto rounded-2xl border border-slate-200 bg-white p-6 shadow-2xl dark:border-white/10 dark:bg-[#131822]">
            <div className="flex items-start justify-between border-b border-slate-200 pb-4">
              <div>
                <h3 className="text-lg font-extrabold text-slate-900 dark:text-white">SLIP GAJI RESMI — Gravitti Technology</h3>
                <p className="text-[11px] text-slate-500">Jl. Ruko Toho Pantai Indah Blok L No. 8, Kapuk, Jakarta Utara 14470</p>
                <p className="mt-1 text-xs font-bold text-[#0066FF]">
                  Periode: {MONTH_NAMES[bulanIdx]} {tahun} • Tgl Pembayaran: {getLastSaturdayLabel(bulanIdx + 1, tahun)}
                </p>
              </div>
              <div className="flex gap-1.5">
                <button type="button" onClick={() => window.print()} className="rounded-lg bg-slate-800 px-3 py-1.5 text-xs font-bold text-white">Cetak</button>
                <button type="button" onClick={() => setSlipNip(null)} className="rounded-lg p-1.5 text-slate-400"><X className="h-4 w-4" /></button>
              </div>
            </div>

            <div className="mt-4 grid grid-cols-2 gap-2 rounded-xl bg-slate-50 p-3.5 text-xs dark:bg-white/5">
              <p>Nama: <strong>{slipRow.k.nama}</strong></p>
              <p>NIK / NIP: <strong>{slipRow.k.nik} / {slipRow.k.nip}</strong></p>
              <p>Jabatan: <strong>{slipRow.k.jabatan}</strong></p>
              <p>Bank: <strong>{slipRow.k.namaBank} · {slipRow.k.noRekening}</strong></p>
            </div>

            <div className="mt-4 grid gap-4 md:grid-cols-2 text-xs">
              <div className="rounded-xl border border-emerald-200 p-4">
                <p className="mb-2 font-extrabold text-emerald-700">PENDAPATAN (A)</p>
                <div className="space-y-1.5">
                  <div className="flex justify-between"><span>Gaji Pokok</span><strong>{formatIDR(slipRow.k.gajiPokok)}</strong></div>
                  <div className="flex justify-between"><span>Tunjangan Jabatan</span><strong>{formatIDR(slipRow.k.tunjanganJabatan)}</strong></div>
                  <div className="flex justify-between"><span>Tunjangan Masa Kerja</span><strong>{formatIDR(slipRow.k.tunjanganMasaKerja)}</strong></div>
                  <div className="flex justify-between"><span>Bonus</span><strong>{formatIDR(slipRow.bonus)}</strong></div>
                  <div className="flex justify-between"><span>Pendapatan Lain (Ganti)</span><strong>{formatIDR(slipRow.ganti)}</strong></div>
                  <div className="flex justify-between border-t border-emerald-100 pt-2 font-extrabold text-emerald-700">
                    <span>Subtotal Pendapatan</span>
                    <span>{formatIDR(slipRow.totalPendapatan)}</span>
                  </div>
                </div>
              </div>

              <div className="rounded-xl border border-rose-200 p-4">
                <p className="mb-2 font-extrabold text-rose-700">POTONGAN (B)</p>
                <div className="space-y-1.5">
                  <div className="flex justify-between"><span>Denda</span><strong>{formatIDR(slipRow.denda)}</strong></div>
                  <div className="flex justify-between"><span>Denda Cuti ({slipRow.potCutiHari} hr lebih)</span><strong>{formatIDR(slipRow.dendaCuti)}</strong></div>
                  <div className="flex justify-between"><span>Bayar Cashbon</span><strong>{formatIDR(slipRow.bayarCashbon)}</strong></div>
                  <div className="flex justify-between"><span>Gaji Mingguan Dibayar</span><strong>{formatIDR(slipRow.k.gajiMingguan)}</strong></div>
                  <div className="flex justify-between border-t border-rose-100 pt-2 font-extrabold text-rose-700">
                    <span>Subtotal Potongan</span>
                    <span>{formatIDR(slipRow.totalPotongan)}</span>
                  </div>
                </div>
              </div>
            </div>

            <div className="mt-4 flex items-center justify-between rounded-xl bg-emerald-600 px-4 py-3 text-white">
              <span className="text-xs font-bold uppercase">GAJI DITERIMA (A - B)</span>
              <span className="text-lg font-extrabold">{formatIDR(slipRow.gajiNet)}</span>
            </div>

            <p className="mt-3 text-center text-[10px] text-slate-400">
              Ini adalah slip gaji yang sah dan diterbitkan secara digital oleh Gravitti Technology • Dicetak pada 16 Des 2026.
            </p>
          </div>
        </div>
      )}
    </div>
  );
}
