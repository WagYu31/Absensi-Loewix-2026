"use client";

import React, { useState } from "react";
import { X } from "lucide-react";
import { KaryawanRow } from "@/data/mockDatabase";

/** 1. Dual-Bar Chart (Total Jam Kerja + Overtime Lembur) matching grafik-kinerja.php */
export function ProductivityDualBarChart({ data }: { data: KaryawanRow[] }) {
  const [hoverIdx, setHoverIdx] = useState<number | null>(null);
  const maxVal = Math.max(180, ...data.map((k) => Math.max(k.jamKerja, k.overtime)));

  return (
    <div className="space-y-3">
      <div className="flex flex-wrap items-center gap-4 text-[11px] font-semibold text-slate-600 dark:text-slate-300">
        <span className="inline-flex items-center gap-1.5">
          <span className="h-2.5 w-2.5 rounded-sm bg-blue-600" />
          Total Jam Kerja
        </span>
        <span className="inline-flex items-center gap-1.5">
          <span className="h-2.5 w-2.5 rounded-sm bg-amber-500" />
          Overtime / Lembur (Jam)
        </span>
      </div>

      <div className="relative overflow-x-auto pb-2">
        <div className="flex min-w-[460px] items-end gap-4 border-b border-l border-slate-200 px-3 pt-6 dark:border-slate-800" style={{ height: 220 }}>
          {data.map((k, idx) => {
            const hWork = Math.max(8, Math.round((k.jamKerja / maxVal) * 155));
            const hOt = Math.max(4, Math.round(((k.overtime * 6) / maxVal) * 155)); // scaled for clear visibility beside work hours
            const isHovered = hoverIdx === idx;
            return (
              <div
                key={k.nip}
                onMouseEnter={() => setHoverIdx(idx)}
                onMouseLeave={() => setHoverIdx(null)}
                className="relative flex flex-1 flex-col items-center gap-1.5"
              >
                {isHovered && (
                  <div className="absolute -top-6 z-10 whitespace-nowrap rounded-lg bg-slate-900 px-2.5 py-1 text-[10px] font-semibold text-white shadow-lg dark:bg-slate-800">
                    {k.nama.split(" ")[0]}: {k.jamKerja}j kerja • {k.overtime}j OT
                  </div>
                )}
                <div className="flex items-end gap-1">
                  <div
                    title={`Jam Kerja: ${k.jamKerja} Jam`}
                    className="w-5 rounded-t-md bg-gradient-to-t from-blue-600 to-sky-400 transition-all hover:opacity-90"
                    style={{ height: hWork }}
                  />
                  <div
                    title={`Overtime: ${k.overtime} Jam`}
                    className="w-4 rounded-t-md bg-gradient-to-t from-amber-500 to-amber-300 transition-all hover:opacity-90"
                    style={{ height: hOt }}
                  />
                </div>
                <span className="w-full truncate text-center text-[10px] font-semibold text-slate-600 dark:text-slate-300">
                  {k.nama.split(" ")[0]}
                </span>
              </div>
            );
          })}
        </div>
      </div>
    </div>
  );
}

/** 2. Mixed Dual-Y-Axis Chart (Area Line Terlambat Menit + Emerald Bars Tidak Absen) matching #disciplineChart */
export function DisciplineMixedChart({ data }: { data: KaryawanRow[] }) {
  const [hoverIdx, setHoverIdx] = useState<number | null>(null);
  const w = 520;
  const h = 210;
  const padX = 36;
  const padY = 24;
  const plotW = w - padX * 2;
  const plotH = h - padY * 2;
  const maxMin = Math.max(120, ...data.map((k) => k.telatMenit));
  const maxAbs = Math.max(3, ...data.map((k) => k.tidakAbsenCount));
  const stepX = data.length > 1 ? plotW / (data.length - 1) : plotW / 2;

  const linePts = data.map((k, idx) => {
    const x = padX + (data.length > 1 ? idx * stepX : plotW / 2);
    const y = padY + plotH - (k.telatMenit / maxMin) * plotH;
    return { x, y, k };
  });

  const polyline = linePts.map((p) => `${p.x},${p.y}`).join(" ");
  const area = linePts.length
    ? `${linePts[0].x},${padY + plotH} ${polyline} ${linePts[linePts.length - 1].x},${padY + plotH}`
    : "";

  return (
    <div className="space-y-2">
      <div className="flex flex-wrap items-center gap-4 text-[11px] font-semibold text-slate-600 dark:text-slate-300">
        <span className="inline-flex items-center gap-1.5">
          <span className="h-2.5 w-2.5 rounded-full bg-rose-500" />
          Total Terlambat (Menit)
        </span>
        <span className="inline-flex items-center gap-1.5">
          <span className="h-2.5 w-2.5 rounded-sm bg-emerald-500" />
          Tidak Absen (Kali)
        </span>
      </div>

      <div className="relative overflow-x-auto">
        <svg viewBox={`0 0 ${w} ${h + 22}`} className="w-full min-w-[440px]">
          <defs>
            <linearGradient id="roseArea" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="#F43F5E" stopOpacity="0.28" />
              <stop offset="100%" stopColor="#F43F5E" stopOpacity="0.02" />
            </linearGradient>
          </defs>
          {[0, 0.25, 0.5, 0.75, 1].map((t) => {
            const y = padY + plotH * t;
            return (
              <line
                key={t}
                x1={padX}
                x2={w - padX}
                y1={y}
                y2={y}
                stroke="currentColor"
                className="text-slate-200 dark:text-slate-800"
                strokeDasharray="3 3"
              />
            );
          })}

          {area && <polygon points={area} fill="url(#roseArea)" />}

          {/* Emerald bars for Tidak Absen (right axis) */}
          {linePts.map((p, idx) => {
            const barH = (p.k.tidakAbsenCount / maxAbs) * (plotH * 0.85);
            return (
              <rect
                key={`bar-${p.k.nip}`}
                x={p.x - 10}
                y={padY + plotH - barH}
                width={20}
                height={Math.max(2, barH)}
                rx={4}
                fill="#10B981"
                fillOpacity={hoverIdx === idx ? 0.95 : 0.72}
              />
            );
          })}

          {/* Smooth line for Terlambat */}
          {polyline && (
            <polyline
              fill="none"
              stroke="#E11D48"
              strokeWidth="2.5"
              strokeLinejoin="round"
              strokeLinecap="round"
              points={polyline}
            />
          )}

          {linePts.map((p, idx) => (
            <g
              key={p.k.nip}
              onMouseEnter={() => setHoverIdx(idx)}
              onMouseLeave={() => setHoverIdx(null)}
              className="cursor-pointer"
            >
              <circle cx={p.x} cy={p.y} r={hoverIdx === idx ? 5.5 : 4} fill="#E11D48" stroke="#fff" strokeWidth="1.5" />
              <text x={p.x} y={h + 10} textAnchor="middle" className="fill-slate-600 text-[10px] font-semibold dark:fill-slate-300">
                {p.k.nama.split(" ")[0]}
              </text>
              {hoverIdx === idx && (
                <text x={p.x} y={Math.max(14, p.y - 10)} textAnchor="middle" className="fill-slate-900 text-[10px] font-bold dark:fill-white">
                  {p.k.telatMenit}m / {p.k.tidakAbsenCount}x
                </text>
              )}
            </g>
          ))}
        </svg>
      </div>
    </div>
  );
}

/** 3. Purple Gradient Bar Chart (Total Cuti Hari) matching #leaveChart */
export function LeaveBarChart({ data }: { data: KaryawanRow[] }) {
  const maxCuti = Math.max(5, ...data.map((k) => k.cutiTerpakai));
  return (
    <div className="space-y-3">
      <div className="flex items-center gap-2 text-[11px] font-semibold text-slate-600 dark:text-slate-300">
        <span className="h-2.5 w-2.5 rounded-sm bg-violet-600" />
        Total Cuti Diambil (Hari)
      </div>
      <div className="flex items-end gap-4 overflow-x-auto border-b border-l border-slate-200 px-3 pt-6 pb-2 dark:border-slate-800" style={{ height: 195 }}>
        {data.map((k) => {
          const barH = Math.max(4, Math.round((k.cutiTerpakai / maxCuti) * 135));
          return (
            <div key={k.nip} className="flex min-w-[54px] flex-1 flex-col items-center gap-1.5">
              <span className="text-[10px] font-bold text-violet-600 dark:text-violet-400">
                {k.cutiTerpakai} hr
              </span>
              <div
                className="w-7 rounded-t-md bg-gradient-to-t from-violet-600 to-purple-400"
                style={{ height: barH }}
              />
              <span className="w-full truncate text-center text-[10px] font-semibold text-slate-600 dark:text-slate-300">
                {k.nama.split(" ")[0]}
              </span>
            </div>
          );
        })}
      </div>
    </div>
  );
}

/** Shared Lightbox Dialog for Previewing KTP, Selfie Presensi, Pengumuman Covers, & Face Scans */
export function LightboxImageModal({
  src,
  title,
  subtitle,
  onClose,
}: {
  src: string | null;
  title: string;
  subtitle?: string;
  onClose: () => void;
}) {
  if (!src) return null;
  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/70 p-4 backdrop-blur-sm"
      onClick={onClose}
    >
      <div
        className="w-full max-w-lg rounded-2xl border border-slate-200 bg-white p-5 shadow-2xl dark:border-slate-800 dark:bg-slate-900"
        onClick={(e) => e.stopPropagation()}
      >
        <div className="flex items-start justify-between gap-3">
          <div>
            <h3 className="text-sm font-bold text-slate-900 dark:text-white">{title}</h3>
            {subtitle && <p className="text-xs text-slate-500">{subtitle}</p>}
          </div>
          <button
            type="button"
            onClick={onClose}
            className="rounded-lg p-1.5 text-slate-400 hover:bg-slate-100 dark:hover:bg-slate-800"
          >
            <X className="h-4 w-4" />
          </button>
        </div>
        <div className="mt-4 overflow-hidden rounded-xl border border-slate-200 bg-slate-50 dark:border-slate-800 dark:bg-slate-950">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src={src} alt={title} className="mx-auto max-h-[65vh] w-full object-contain" />
        </div>
      </div>
    </div>
  );
}
