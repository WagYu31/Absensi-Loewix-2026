"use client";

import React, { useMemo, useRef, useState } from "react";
import {
  ArrowDownUp,
  Award,
  BarChart3,
  Cake,
  ChevronLeft,
  ChevronRight,
  FileText,
  Heart,
  HelpCircle,
  Mail,
  MessageCircle,
  MessageSquarePlus,
  Phone,
  Plus,
  Printer,
  Send,
  Sparkles,
  Upload,
  Wallet,
  X,
} from "lucide-react";
import {
  BirthdayWishRow,
  CashbonRequestRow,
  CurhatanPostRow,
  HELP_CONTACTS,
  INITIAL_CALENDAR_EVENTS,
  KaryawanRow,
  MONTH_NAMES,
  MOTIVATIONAL_QUOTES,
  formatIDR,
  makeAvatarSvg,
} from "@/data/mockDatabase";
import {
  DisciplineMixedChart,
  LeaveBarChart,
  ProductivityDualBarChart,
} from "@/components/AnalyticsCharts";

// ============================================================
// 1. STATISTIK GRAFIK & PERINGKAT KINERJA KARYAWAN (grafik-kinerja.php & peringkat-kinerja.php)
// ============================================================
export function KaryawanKinerjaView({ karyawan }: { karyawan: KaryawanRow[] }) {
  const [mode, setMode] = useState<"grafik" | "peringkat">("peringkat");
  const [typeFilter, setTypeFilter] = useState<"bulanan" | "tahunan">("bulanan");
  const [bulanIdx, setBulanIdx] = useState(11);
  const [tahun, setTahun] = useState(2026);
  const [tab, setTab] = useState<"performance" | "terlambat" | "cuti">("performance");
  const [sortBy, setSortBy] = useState<"score" | "jam" | "lembur" | "telat" | "tidakAbsen">("score");
  const [sortAsc, setSortAsc] = useState(false);

  const aktif = useMemo(() => karyawan.filter((k) => k.status === "Aktif"), [karyawan]);

  const sorted = useMemo(() => {
    const dir = sortAsc ? 1 : -1;
    return [...aktif].sort((a, b) => {
      if (tab === "performance") {
        if (sortBy === "jam") return (a.jamKerja - b.jamKerja) * dir;
        if (sortBy === "lembur") return (a.overtime - b.overtime) * dir;
        return (a.skorKinerja - b.skorKinerja) * dir;
      }
      if (tab === "terlambat") {
        if (sortBy === "tidakAbsen") return (a.tidakAbsenCount - b.tidakAbsenCount) * dir;
        return (a.telatMenit - b.telatMenit) * dir;
      }
      return (a.cutiTerpakai - b.cutiTerpakai) * dir;
    });
  }, [aktif, tab, sortBy, sortAsc]);

  const topPerf = [...aktif].sort((a, b) => b.skorKinerja - a.skorKinerja);
  const topTelat = [...aktif].sort((a, b) => b.telatMenit - a.telatMenit);
  const topCuti = [...aktif].sort((a, b) => b.cutiTerpakai - b.cutiTerpakai);

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-2 rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm dark:border-white/10 dark:bg-[#131822]">
        <div className="flex flex-wrap items-center gap-2 text-xs">
          <select value={typeFilter} onChange={(e) => setTypeFilter(e.target.value as "bulanan" | "tahunan")} className="rounded-xl border border-slate-200 px-3 py-1.5 font-semibold">
            <option value="bulanan">Bulanan</option>
            <option value="tahunan">Tahunan</option>
          </select>
          {typeFilter === "bulanan" && (
            <select value={bulanIdx} onChange={(e) => setBulanIdx(Number(e.target.value))} className="rounded-xl border border-slate-200 px-3 py-1.5 font-semibold">
              {MONTH_NAMES.map((m, i) => <option key={m} value={i}>{m}</option>)}
            </select>
          )}
          <select value={tahun} onChange={(e) => setTahun(Number(e.target.value))} className="rounded-xl border border-slate-200 px-3 py-1.5 font-semibold">
            {[2027, 2026].map((y) => <option key={y} value={y}>{y}</option>)}
          </select>
        </div>
        <div className="flex rounded-xl bg-slate-100 p-1 text-xs font-bold dark:bg-white/5">
          <button
            type="button"
            onClick={() => setMode("grafik")}
            className={`inline-flex items-center gap-1 rounded-lg px-3 py-1.5 ${mode === "grafik" ? "bg-white text-[#0066FF] shadow-sm dark:bg-slate-800" : "text-slate-500"}`}
          >
            <BarChart3 className="h-3.5 w-3.5" /> Statistik Grafik
          </button>
          <button
            type="button"
            onClick={() => setMode("peringkat")}
            className={`inline-flex items-center gap-1 rounded-lg px-3 py-1.5 ${mode === "peringkat" ? "bg-white text-[#0066FF] shadow-sm dark:bg-slate-800" : "text-slate-500"}`}
          >
            <Award className="h-3.5 w-3.5" /> Peringkat Kinerja
          </button>
        </div>
      </div>

      {mode === "grafik" ? (
        <div className="space-y-4">
          <div className="rounded-xl border border-blue-200 bg-blue-50/70 px-4 py-3 text-xs italic text-blue-800 dark:border-blue-500/20 dark:bg-blue-500/10 dark:text-sky-200">
            “{MOTIVATIONAL_QUOTES[bulanIdx % MOTIVATIONAL_QUOTES.length]}”
          </div>
          <div className="grid gap-4 lg:grid-cols-2">
            <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
              <h3 className="mb-2 text-sm font-bold">Produktivitas Tim ({MONTH_NAMES[bulanIdx]} {tahun})</h3>
              <ProductivityDualBarChart data={topPerf} />
            </div>
            <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
              <h3 className="mb-2 text-sm font-bold">Kedisiplinan &amp; Keterlambatan (Pasal 36)</h3>
              <DisciplineMixedChart data={topTelat} />
            </div>
          </div>
          <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
            <h3 className="mb-2 text-sm font-bold">Penggunaan Cuti Tim (Pasal 10)</h3>
            <LeaveBarChart data={topCuti} />
          </div>
        </div>
      ) : (
        <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <div className="mb-4 flex flex-wrap items-center justify-between gap-2">
            <div className="flex flex-wrap gap-1.5">
              {[
                { id: "performance" as const, label: "Ranking Performance" },
                { id: "terlambat" as const, label: "Terlambat (Pasal 36)" },
                { id: "cuti" as const, label: "Penggunaan Cuti" },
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
            {tab === "performance" && (
              <div className="flex gap-1.5 text-[11px] font-bold">
                {(["score", "jam", "lembur"] as const).map((s) => (
                  <button
                    key={s}
                    type="button"
                    onClick={() => {
                      if (sortBy === s) setSortAsc((p) => !p);
                      else {
                        setSortBy(s);
                        setSortAsc(false);
                      }
                    }}
                    className={`inline-flex items-center gap-1 rounded-lg border px-2.5 py-1 uppercase ${sortBy === s ? "border-[#0066FF] bg-blue-50 text-[#0066FF]" : "border-slate-200 text-slate-500"}`}
                  >
                    {s} <ArrowDownUp className="h-3 w-3" />
                  </button>
                ))}
              </div>
            )}
          </div>

          {tab === "terlambat" && (
            <div className="mb-3 rounded-xl border border-amber-200 bg-amber-50 p-3 text-xs text-amber-800">
              <strong>Pasal 36:</strong> Terlambat &gt;5x, dispensasi non-dinas &gt;10j, atau &gt;2x tidak absen dalam sebulan termasuk pelanggaran tata tertib.
            </div>
          )}

          <div className="space-y-2.5">
            {sorted.map((k, idx) => (
              <div
                key={k.nip}
                className={`flex items-center justify-between rounded-xl border p-3.5 ${
                  k.nip === "2026041"
                    ? "border-[#0066FF]/40 bg-blue-50/60 dark:border-blue-500/30 dark:bg-blue-500/10"
                    : "border-slate-100 bg-slate-50/60 dark:border-white/5 dark:bg-white/5"
                }`}
              >
                <div className="flex items-center gap-3">
                  <span
                    className={`flex h-7 w-7 items-center justify-center rounded-full text-xs font-extrabold ${
                      idx === 0 ? "bg-amber-400 text-amber-950" : idx === 1 ? "bg-slate-300 text-slate-800" : "bg-slate-200 text-slate-700"
                    }`}
                  >
                    #{idx + 1}
                  </span>
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img src={k.pasPhoto || makeAvatarSvg(k.nama.slice(0, 2))} alt={k.nama} className="h-9 w-9 rounded-full" />
                  <div>
                    <p className="text-xs font-bold text-slate-900 dark:text-white">
                      {k.nama}{" "}
                      {k.nip === "2026041" && (
                        <span className="ml-1 rounded bg-[#0066FF] px-1.5 py-0.5 text-[10px] text-white">Saya</span>
                      )}
                    </p>
                    <p className="text-[11px] text-slate-500">
                      {k.jabatan} · {k.jamKerja}j Kerja • +{k.overtime}j Lembur
                    </p>
                  </div>
                </div>
                <div className="text-right">
                  {tab === "performance" ? (
                    <span className="text-sm font-extrabold text-[#0066FF]">{k.skorKinerja} pts</span>
                  ) : tab === "terlambat" ? (
                    <span className="text-xs font-bold text-rose-600">{k.telatMenit} mnt · {k.tidakAbsenCount}x lupa</span>
                  ) : (
                    <span className="text-xs font-bold text-violet-700">{k.cutiTerpakai} hari</span>
                  )}
                </div>
              </div>
            ))}
          </div>
        </div>
      )}
    </div>
  );
}

// ============================================================
// 2. KALENDER KERJA & UCAPAN ULANG TAHUN KARYAWAN (kalender_kerja.php)
// ============================================================
export function KaryawanKalenderView({
  wishes,
  onAddWish,
  karyawan,
}: {
  wishes: BirthdayWishRow[];
  onAddWish: (pesan: string) => void;
  karyawan?: KaryawanRow[];
}) {
  const [viewMonth, setViewMonth] = useState(11);
  const [viewYear, setViewYear] = useState(2026);
  const [mode, setMode] = useState<"month" | "list">("month");
  const [wishModalTarget, setWishModalTarget] = useState<string | null>(null);
  const [pesan, setPesan] = useState("");
  const [selectedEventTitle, setSelectedEventTitle] = useState<string | null>(null);

  const birthdayEmployees = useMemo(() => {
    const found = (karyawan || []).filter((k) => Number(k.tglLahir.split("-")[1]) - 1 === viewMonth && Number(k.tglLahir.split("-")[2]) === 16);
    return found.length ? found : [{ nip: "2026041", nama: "Budi Santoso", jabatan: "Staff Operasional", pasPhoto: makeAvatarSvg("BS") } as KaryawanRow];
  }, [karyawan, viewMonth]);

  const monthPrefix = `${viewYear}-${String(viewMonth + 1).padStart(2, "0")}`;
  const daysInMonth = new Date(viewYear, viewMonth + 1, 0).getDate();
  const firstDow = new Date(viewYear, viewMonth, 1).getDay();
  const monthEvents = INITIAL_CALENDAR_EVENTS.filter((e) => e.date.startsWith(monthPrefix));

  return (
    <div className="space-y-5">
      <div className="rounded-2xl border border-amber-200/80 bg-gradient-to-r from-amber-50 to-orange-50/70 p-5 dark:border-amber-500/20 dark:from-amber-500/10">
        <div className="mb-3 flex items-center gap-2 text-amber-800 dark:text-amber-300">
          <Cake className="h-5 w-5" />
          <p className="text-sm font-extrabold">Ulang Tahun Hari Ini ({birthdayEmployees.length} Rekan)</p>
        </div>
        <div className="grid gap-3 md:grid-cols-2">
          {birthdayEmployees.map((b) => (
            <div key={b.nip} className="flex items-center justify-between rounded-xl bg-white/90 p-3 shadow-sm dark:bg-slate-900">
              <div className="flex items-center gap-2.5">
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img src={b.pasPhoto || makeAvatarSvg("BS")} alt={b.nama} className="h-10 w-10 rounded-full" />
                <div>
                  <p className="text-xs font-extrabold">{b.nama}</p>
                  <p className="text-[11px] text-slate-500">{b.jabatan}</p>
                </div>
              </div>
              <button
                type="button"
                onClick={() => setWishModalTarget(b.nama)}
                className="rounded-xl bg-amber-500 px-3 py-1.5 text-xs font-bold text-white"
              >
                Kirim Ucapan
              </button>
            </div>
          ))}
        </div>
      </div>

      <div className="grid gap-5 lg:grid-cols-3">
        <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822] lg:col-span-2">
          <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
            <div className="flex items-center gap-2">
              <button type="button" onClick={() => (viewMonth === 0 ? (setViewMonth(11), setViewYear((y) => y - 1)) : setViewMonth((m) => m - 1))} className="rounded-lg border p-1.5">
                <ChevronLeft className="h-4 w-4" />
              </button>
              <span className="min-w-[130px] text-center text-sm font-extrabold">{MONTH_NAMES[viewMonth]} {viewYear}</span>
              <button type="button" onClick={() => (viewMonth === 11 ? (setViewMonth(0), setViewYear((y) => y + 1)) : setViewMonth((m) => m + 1))} className="rounded-lg border p-1.5">
                <ChevronRight className="h-4 w-4" />
              </button>
              <button type="button" onClick={() => { setViewMonth(11); setViewYear(2026); }} className="rounded-lg border px-2.5 py-1 text-xs font-bold">Hari Ini</button>
            </div>
            <div className="flex rounded-xl bg-slate-100 p-0.5 text-xs font-bold">
              <button type="button" onClick={() => setMode("month")} className={`rounded-lg px-2.5 py-1 ${mode === "month" ? "bg-white text-[#0066FF] shadow-sm" : "text-slate-500"}`}>Bulan</button>
              <button type="button" onClick={() => setMode("list")} className={`rounded-lg px-2.5 py-1 ${mode === "list" ? "bg-white text-[#0066FF] shadow-sm" : "text-slate-500"}`}>Daftar</button>
            </div>
          </div>

          <div className="mb-3 flex flex-wrap gap-3 text-[11px] font-semibold">
            <span className="text-rose-600">● Hari Libur Nasional</span>
            <span className="text-amber-600">● Acara Spesial</span>
            <span className="text-[#0066FF]">● Ulang Tahun Karyawan</span>
          </div>

          {selectedEventTitle && (
            <div className="mb-3 rounded-xl bg-blue-50 px-3 py-2 text-xs font-semibold text-[#0066FF]">
              Detail Agenda: {selectedEventTitle}
            </div>
          )}

          {mode === "month" ? (
            <div className="grid grid-cols-7 gap-1 text-xs">
              {["Min", "Sen", "Sel", "Rab", "Kam", "Jum", "Sab"].map((h) => (
                <div key={h} className="py-1 text-center text-[11px] font-bold text-slate-400">{h}</div>
              ))}
              {Array.from({ length: firstDow }).map((_, i) => <div key={i} />)}
              {Array.from({ length: daysInMonth }, (_, i) => i + 1).map((d) => {
                const dStr = `${monthPrefix}-${String(d).padStart(2, "0")}`;
                const dayEvs = monthEvents.filter((e) => e.date === dStr);
                return (
                  <div key={d} className="min-h-[60px] rounded-xl border border-slate-100 bg-slate-50/50 p-1">
                    <span className="text-[11px] font-bold">{d}</span>
                    {dayEvs.map((ev) => (
                      <button
                        key={ev.id}
                        type="button"
                        onClick={() => setSelectedEventTitle(`${ev.title} (${ev.date})`)}
                        className={`mt-0.5 block w-full truncate rounded px-1 py-0.5 text-left text-[9px] font-bold text-white ${
                          ev.type === "libur" ? "bg-rose-500" : ev.type === "ultah" ? "bg-[#0066FF]" : "bg-amber-500"
                        }`}
                      >
                        {ev.title}
                      </button>
                    ))}
                  </div>
                );
              })}
            </div>
          ) : (
            <div className="space-y-2 text-xs">
              {monthEvents.map((ev) => (
                <div key={ev.id} className="flex justify-between rounded-xl bg-slate-50 p-3">
                  <span className="font-bold">{ev.title}</span>
                  <span className="text-slate-500">{ev.date}</span>
                </div>
              ))}
            </div>
          )}
        </div>

        <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <h3 className="mb-3 text-sm font-bold">Dinding Ucapan Rekan ({wishes.length})</h3>
          <div className="space-y-2.5">
            {wishes.map((w) => (
              <div key={w.id} className="rounded-xl bg-slate-50 p-3 text-xs dark:bg-white/5">
                <div className="flex justify-between">
                  <strong className="text-slate-900 dark:text-white">{w.pengirim}</strong>
                  <span className="text-[10px] text-slate-400">{w.waktu}</span>
                </div>
                <p className="mt-1 text-slate-600 dark:text-slate-300">“{w.pesan}”</p>
              </div>
            ))}
          </div>
        </div>
      </div>

      {wishModalTarget && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4 backdrop-blur-sm">
          <div className="w-full max-w-md rounded-2xl border border-slate-200 bg-white p-6 shadow-2xl dark:border-white/10 dark:bg-[#131822]">
            <div className="flex items-center justify-between">
              <h3 className="text-sm font-bold">Kirim Ucapan Untuk {wishModalTarget}</h3>
              <button type="button" onClick={() => setWishModalTarget(null)}><X className="h-4 w-4" /></button>
            </div>
            <div className="mt-3 flex flex-wrap gap-1.5">
              {["Selamat ulang tahun! Panjang umur & sehat selalu!", "Sukses terus karier & rezekinya!"].map((chip) => (
                <button key={chip} type="button" onClick={() => setPesan(chip)} className="rounded-lg bg-amber-50 px-2.5 py-1 text-[11px] font-semibold text-amber-800">{chip}</button>
              ))}
            </div>
            <textarea rows={3} value={pesan} onChange={(e) => setPesan(e.target.value)} placeholder="Tulis pesan ucapan..." className="mt-3 w-full rounded-xl border border-slate-200 px-3 py-2 text-xs" />
            <div className="mt-4 flex justify-end gap-2">
              <button type="button" onClick={() => setWishModalTarget(null)} className="rounded-xl border border-slate-200 px-3.5 py-2 text-xs font-bold">Batal</button>
              <button
                type="button"
                onClick={() => {
                  if (!pesan.trim()) return;
                  onAddWish(pesan.trim());
                  setPesan("");
                  setWishModalTarget(null);
                }}
                className="rounded-xl bg-amber-500 px-4 py-2 text-xs font-bold text-white"
              >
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
// 3. PENGAJUAN CASHBON KARYAWAN (cashbon.php & pengajuan-cashbon.php)
// ============================================================
export function KaryawanCashbonView({
  myCashbons,
  onSubmitCashbon,
}: {
  myCashbons: CashbonRequestRow[];
  onSubmitCashbon: (jumlah: number, cicilan: number, alasan: string) => void;
}) {
  const [jumlah, setJumlah] = useState("1500000");
  const [cicilan, setCicilan] = useState("2");
  const [alasan, setAlasan] = useState("");
  const [sent, setSent] = useState(false);
  const skDialogRef = useRef<HTMLDialogElement>(null);

  return (
    <div className="grid gap-5 lg:grid-cols-3">
      <div className="space-y-4">
        <form
          onSubmit={(e) => {
            e.preventDefault();
            onSubmitCashbon(Number(jumlah) || 500000, Number(cicilan) || 1, alasan || "Keperluan keluarga");
            setAlasan("");
            setSent(true);
            setTimeout(() => setSent(false), 3000);
          }}
          className="space-y-3 rounded-2xl border border-slate-200/80 bg-white p-5 text-xs shadow-sm dark:border-white/10 dark:bg-[#131822]"
        >
          <div className="flex items-center justify-between">
            <h3 className="flex items-center gap-2 text-sm font-bold"><Wallet className="h-4 w-4 text-[#0066FF]" /> Ajukan Cashbon</h3>
            <button type="button" onClick={() => skDialogRef.current?.showModal()} className="font-bold text-[#0066FF] hover:underline">
              S&amp;K Cashbon
            </button>
          </div>
          {sent && <div className="rounded-xl bg-emerald-50 p-2.5 font-semibold text-emerald-700">Pengajuan berhasil dikirim!</div>}
          <label className="block font-semibold">
            Jumlah Pinjaman (Rp) *
            <input type="number" min={50000} step={50000} required value={jumlah} onChange={(e) => setJumlah(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
            <span className="mt-0.5 block text-[10px] text-slate-400">Minimal Rp 50.000, kelipatan Rp 50.000</span>
          </label>
          <label className="block font-semibold">
            Rencana Cicilan (1–24 Bulan) *
            <select value={cicilan} onChange={(e) => setCicilan(e.target.value)} className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2">
              {Array.from({ length: 24 }, (_, i) => i + 1).map((m) => (
                <option key={m} value={m}>{m} Bulan</option>
              ))}
            </select>
          </label>
          <label className="block font-semibold">
            Keterangan / Alasan Pengajuan *
            <textarea rows={2} required value={alasan} onChange={(e) => setAlasan(e.target.value)} placeholder="Contoh: Biaya pengobatan" className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2" />
          </label>
          <button type="submit" className="w-full rounded-xl bg-[#0066FF] py-2.5 font-bold text-white">Kirim Pengajuan</button>
        </form>

        <div className="rounded-2xl border border-amber-200 bg-amber-50 p-4 text-xs">
          <p className="font-bold text-amber-900">Penting Diketahui!</p>
          <p className="mt-1 text-amber-800">Cicilan otomatis dipotong dari slip gaji bulanan tanpa bunga (0%).</p>
          <button type="button" onClick={() => skDialogRef.current?.showModal()} className="mt-2 font-bold text-[#0066FF] hover:underline">
            Baca Syarat &amp; Ketentuan Cashbon &rarr;
          </button>
        </div>
      </div>

      <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822] lg:col-span-2">
        <h3 className="mb-3 text-sm font-bold">Riwayat Pengajuan Cashbon ({myCashbons.length})</h3>
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-slate-200 text-slate-500">
              <tr>
                <th className="px-2.5 py-2">No.</th>
                <th className="px-2.5 py-2">Tgl. Pengajuan</th>
                <th className="px-2.5 py-2">Jumlah</th>
                <th className="px-2.5 py-2">Cicilan</th>
                <th className="px-2.5 py-2">Keterangan</th>
                <th className="px-2.5 py-2 text-right">Status</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {myCashbons.map((c, idx) => (
                <tr key={c.id}>
                  <td className="px-2.5 py-2.5">{idx + 1}</td>
                  <td className="px-2.5 py-2.5">{c.tanggalAmbil}</td>
                  <td className="px-2.5 py-2.5 font-bold">{formatIDR(c.jumlah)}</td>
                  <td className="px-2.5 py-2.5">{c.cicilanBulan} Bln</td>
                  <td className="px-2.5 py-2.5">{c.alasan}</td>
                  <td className="px-2.5 py-2.5 text-right">
                    <span className={`rounded-full px-2.5 py-0.5 text-[10px] font-bold ${c.status === "Lunas" || c.status === "Disetujui" ? "bg-emerald-50 text-emerald-700" : "bg-amber-50 text-amber-700"}`}>
                      {c.status}
                    </span>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>

      {/* 8-Section Syarat & Ketentuan Cashbon Modal */}
      <dialog ref={skDialogRef} className="w-full max-w-xl rounded-2xl border border-slate-200 bg-white p-6 text-xs shadow-2xl">
        <div className="flex items-center justify-between border-b pb-3">
          <h4 className="text-base font-bold">Syarat &amp; Ketentuan Cashbon (8 Poin)</h4>
          <button type="button" onClick={() => skDialogRef.current?.close()}><X className="h-4 w-4" /></button>
        </div>
        <div className="mt-3 max-h-[65vh] space-y-2.5 overflow-y-auto text-slate-600">
          <p><strong>1. Tujuan Penggunaan:</strong> Untuk kebutuhan mendesak/darurat karyawan aktif.</p>
          <p><strong>2. Plafon Pinjaman:</strong> Disesuaikan dengan gaji pokok dan evaluasi HRD/Owner.</p>
          <p><strong>3. Periode Cicilan:</strong> Fleksibel mulai 1 hingga 24 bulan.</p>
          <p><strong>4. Biaya dan Bunga:</strong> Bebas bunga 0% dan tanpa biaya administrasi.</p>
          <p><strong>5. Metode Pengembalian:</strong> Pemotongan gaji bulanan otomatis pada tanggal pembayaran gaji.</p>
          <p><strong>6. Syarat Pengaju:</strong> Karyawan aktif, masa kerja memadai, tidak memiliki tunggakan bermasalah, dan menyertakan alasan jelas.</p>
          <p><strong>7. Proses Persetujuan:</strong> Diverifikasi langsung oleh Owner / Super Admin.</p>
          <p><strong>8. Dokumen Pendukung:</strong> Bisa diminta HRD bila diperlukan untuk plafon besar.</p>
        </div>
      </dialog>
    </div>
  );
}

// ============================================================
// 4. CURHATAN TIM LENGKAP (curhatan.php — Media Upload, Hemat Data & Komentar)
// ============================================================
export function KaryawanCurhatanView({
  posts,
  onAddPost,
  onToggleLike,
  onAddComment,
}: {
  posts: CurhatanPostRow[];
  onAddPost: (isi: string, mediaUrl?: string, mediaKind?: "image" | "video") => void;
  onToggleLike: (id: number) => void;
  onAddComment?: (id: number, text: string) => void;
}) {
  const [isi, setIsi] = useState("");
  const [mediaUrl, setMediaUrl] = useState<string>("");
  const [hematData, setHematData] = useState(false);
  const [detailPost, setDetailPost] = useState<CurhatanPostRow | null>(null);
  const [commentText, setCommentText] = useState("");

  return (
    <div className="mx-auto max-w-2xl space-y-4">
      <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
        <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
          <div className="flex items-center gap-2">
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src={makeAvatarSvg("BS")} alt="Budi" className="h-8 w-8 rounded-full" />
            <h3 className="text-sm font-bold">Apa yang Anda pikirkan, Budi?</h3>
          </div>
          <label className="flex cursor-pointer items-center gap-1.5 text-xs font-semibold text-slate-600">
            <input type="checkbox" checked={hematData} onChange={(e) => setHematData(e.target.checked)} className="h-3.5 w-3.5 rounded text-[#0066FF]" />
            Mode Hemat Data ({hematData ? "Foto Disembunyikan" : "Aktif"})
          </label>
        </div>
        <form
          onSubmit={(e) => {
            e.preventDefault();
            if (!isi.trim()) return;
            onAddPost(isi.trim(), mediaUrl || undefined, mediaUrl ? "image" : undefined);
            setIsi("");
            setMediaUrl("");
          }}
          className="space-y-2.5"
        >
          <textarea
            rows={2}
            value={isi}
            onChange={(e) => setIsi(e.target.value)}
            placeholder="Bagikan cerita kerja, apresiasi rekan, atau masukan positif..."
            className="w-full rounded-xl border border-slate-200 bg-slate-50 px-3 py-2 text-xs outline-none focus:border-[#0066FF] dark:border-white/10 dark:bg-white/5"
          />
          <div className="flex flex-wrap items-center justify-between gap-2">
            <label className="inline-flex cursor-pointer items-center gap-1.5 rounded-xl border border-slate-200 px-3 py-1.5 text-xs font-semibold text-slate-600 hover:bg-slate-50">
              <Upload className="h-3.5 w-3.5" /> {mediaUrl ? "Gambar Siap" : "Lampirkan Foto/Video"}
              <input
                type="file"
                accept="image/*"
                onChange={(e) => {
                  const file = e.target.files?.[0];
                  if (!file) return;
                  const r = new FileReader();
                  r.onload = () => typeof r.result === "string" && setMediaUrl(r.result);
                  r.readAsDataURL(file);
                }}
                className="hidden"
              />
            </label>
            <button type="submit" className="inline-flex items-center gap-1.5 rounded-xl bg-[#0066FF] px-4 py-2 text-xs font-bold text-white">
              <MessageSquarePlus className="h-3.5 w-3.5" /> Kirim Postingan
            </button>
          </div>
        </form>
      </div>

      {posts.map((p) => (
        <div key={p.id} className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <div className="flex items-center justify-between">
            <div className="flex items-center gap-2.5">
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <img src={makeAvatarSvg(p.author.slice(0, 2).toUpperCase())} alt={p.author} className="h-8 w-8 rounded-full" />
              <div>
                <p className="text-xs font-extrabold">{p.author}</p>
                <p className="text-[11px] text-slate-400">{p.jabatan} · {p.waktu}</p>
              </div>
            </div>
            <button
              type="button"
              onClick={() => onToggleLike(p.id)}
              className={`inline-flex items-center gap-1 rounded-full px-3 py-1 text-xs font-bold ${p.likedByMe ? "bg-rose-50 text-rose-600" : "bg-slate-100 text-slate-600"}`}
            >
              <Heart className={`h-3.5 w-3.5 ${p.likedByMe ? "fill-rose-500 text-rose-500" : ""}`} />
              {p.likes}
            </button>
          </div>
          <p className="mt-3 text-xs leading-relaxed text-slate-700 dark:text-slate-200">
            {p.isi.length > 140 ? `${p.isi.slice(0, 140)}... ` : p.isi}
            {p.isi.length > 140 && (
              <button type="button" onClick={() => setDetailPost(p)} className="font-bold text-[#0066FF]">
                Read more
              </button>
            )}
          </p>

          {p.mediaUrl && !hematData && (
            // eslint-disable-next-line @next/next/no-img-element
            <img src={p.mediaUrl} alt="media" className="mt-3 max-h-60 w-full rounded-xl object-cover" />
          )}
          {p.mediaUrl && hematData && (
            <p className="mt-2 rounded-lg bg-slate-100 px-3 py-2 text-[11px] text-slate-500">
              Media disembunyikan (Mode Hemat Data aktif).
            </p>
          )}

          <div className="mt-3 flex items-center justify-between border-t border-slate-100 pt-2.5 text-[11px] dark:border-white/5">
            <button type="button" onClick={() => setDetailPost(p)} className="inline-flex items-center gap-1 font-bold text-slate-500 hover:text-[#0066FF]">
              <MessageCircle className="h-3.5 w-3.5" /> Komentar ({p.comments?.length || 0})
            </button>
          </div>
        </div>
      ))}

      {detailPost && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4 backdrop-blur-sm">
          <div className="w-full max-w-lg rounded-2xl border border-slate-200 bg-white p-6 shadow-2xl dark:border-white/10 dark:bg-[#131822]">
            <div className="flex items-center justify-between border-b pb-2">
              <h4 className="text-sm font-bold">Postingan {detailPost.author}</h4>
              <button type="button" onClick={() => setDetailPost(null)}><X className="h-4 w-4" /></button>
            </div>
            <p className="mt-3 text-xs leading-relaxed">{detailPost.isi}</p>
            <div className="mt-4 space-y-2 border-t pt-3">
              {(detailPost.comments || []).map((c) => (
                <div key={c.id} className="rounded-lg bg-slate-50 p-2 text-xs">
                  <strong>{c.author}:</strong> {c.isi}
                </div>
              ))}
              {onAddComment && (
                <form
                  onSubmit={(e) => {
                    e.preventDefault();
                    if (!commentText.trim()) return;
                    onAddComment(detailPost.id, commentText.trim());
                    setDetailPost((prev) =>
                      prev
                        ? {
                            ...prev,
                            comments: [...(prev.comments || []), { id: Date.now(), author: "Budi Santoso", waktu: "Baru saja", isi: commentText.trim() }],
                          }
                        : prev
                    );
                    setCommentText("");
                  }}
                  className="flex gap-2"
                >
                  <input value={commentText} onChange={(e) => setCommentText(e.target.value)} placeholder="Tulis komentar..." className="flex-1 rounded-xl border border-slate-200 px-3 py-1.5 text-xs" />
                  <button type="submit" className="rounded-xl bg-[#0066FF] px-3 py-1.5 text-xs font-bold text-white">Kirim</button>
                </form>
              )}
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

// ============================================================
// 5. PUSAT BANTUAN (help.php LENGKAP)
// ============================================================
export function KaryawanHelpView() {
  return (
    <div className="grid gap-4 sm:grid-cols-2">
      {HELP_CONTACTS.map((c) => (
        <div key={c.role} className="flex flex-col justify-between rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm dark:border-white/10 dark:bg-[#131822]">
          <div>
            <div className="flex items-start justify-between gap-2">
              <div className="flex items-center gap-2.5">
                <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-blue-50 text-[#0066FF]">
                  <HelpCircle className="h-5 w-5" />
                </div>
                <div>
                  <h4 className="text-sm font-bold text-slate-900 dark:text-white">{c.role}</h4>
                  <p className="text-xs font-semibold text-slate-600">{c.name}</p>
                </div>
              </div>
              <span className="rounded-full bg-blue-50 px-2.5 py-0.5 text-[11px] font-extrabold text-[#0066FF]">{c.ext}</span>
            </div>
            <p className="mt-2 text-xs text-slate-500">{c.desc}</p>
            <p className="mt-3 text-[11px] font-bold uppercase tracking-wider text-slate-400">Area Tanggung Jawab:</p>
            <ul className="mt-1 list-disc space-y-0.5 pl-4 text-xs text-slate-600 dark:text-slate-300">
              {c.responsibilities.map((r) => (
                <li key={r}>{r}</li>
              ))}
            </ul>
            {"emergencies" in c && Array.isArray(c.emergencies) && (
              <div className="mt-3 space-y-1.5 rounded-xl border border-rose-200 bg-rose-50 p-3 text-xs text-rose-800">
                {c.emergencies.map((em) => (
                  <div key={em.label} className="flex justify-between font-bold">
                    <span>{em.label}</span>
                    <span>{em.ext}</span>
                  </div>
                ))}
              </div>
            )}
          </div>
          <div className="mt-4 flex gap-2 border-t border-slate-100 pt-3">
            <a href={`mailto:${c.email}`} className="inline-flex flex-1 items-center justify-center gap-1 rounded-xl border border-slate-200 py-2 text-xs font-bold text-slate-700 hover:bg-slate-50">
              <Mail className="h-3.5 w-3.5" /> Email
            </a>
            <a href={`tel:${c.phone}`} className="inline-flex flex-1 items-center justify-center gap-1 rounded-xl bg-[#0066FF] py-2 text-xs font-bold text-white">
              <Phone className="h-3.5 w-3.5" /> Panggil
            </a>
          </div>
        </div>
      ))}
    </div>
  );
}
