"use client";

import React, { useEffect, useState } from "react";
import Link from "next/link";
import {
  Award,
  BarChart3,
  Calendar,
  CalendarCheck,
  Camera,
  ChevronDown,
  Clock,
  IdCard,
  LogOut,
  Megaphone,
  Menu,
  Receipt,
  ScanFace,
  Scissors,
  ShieldCheck,
  Smartphone,
  TrendingUp,
  User,
  Users,
  Wallet,
  X,
} from "lucide-react";
import ThemeToggle from "@/components/ThemeToggle";
import {
  INITIAL_ABSENSI,
  INITIAL_CALENDAR_EVENTS,
  INITIAL_CASHBON,
  INITIAL_CUTI,
  INITIAL_JATAH_CUTI,
  INITIAL_KARYAWAN,
  INITIAL_KEUANGAN_ITEMS,
  INITIAL_PENGUMUMAN,
  INITIAL_REQUEST_JAM,
  INITIAL_SHIFT_OVERRIDES,
  INITIAL_WISHES,
} from "@/data/mockDatabase";
import {
  DataKaryawanFullView,
  GrafikAndPeringkatView,
  KalenderAndBirthdayView,
  PengumumanFullView,
  StaffSelfProfileView,
} from "@/components/StaffCoreAndOrgViews";
import {
  CutiManagementFullView,
  DataAbsensiAndValidasiView,
  ShiftingFullView,
  VerifikasiWajahFullView,
} from "@/components/StaffOperationsViews";
import {
  CashbonSuperAdminView,
  DendaAndSimulasi2027View,
  KeuanganItemCrudView,
  PenggajianSuperAdminView,
} from "@/components/StaffFinanceViews";

type StaffMenu =
  | "grafik-kinerja"
  | "data-karyawan"
  | "kalender"
  | "pengumuman"
  | "absen"
  | "data-absensi"
  | "verifikasi-wajah"
  | "shifting"
  | "cuti-karyawan"
  | "kelola-jatah-cuti"
  | "tunjangan-karyawan"
  | "denda"
  | "bonus"
  | "cashbon"
  | "penggajian"
  | "profile";

interface SubMenuItem {
  id: StaffMenu;
  label: string;
  icon: React.ComponentType<{ className?: string }>;
  badge?: number;
  superAdminOnly?: boolean;
}

export default function StaffWorkspacePage() {
  const [role, setRole] = useState<"superadmin" | "admin">("superadmin");
  const [activeMenu, setActiveMenu] = useState<StaffMenu>("grafik-kinerja");
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
  const [sidebarCollapsed, setSidebarCollapsed] = useState(false);
  const [openSection, setOpenSection] = useState<"Kepegawaian" | "Kehadiran" | "Keuangan" | null>("Kehadiran");

  useEffect(() => {
    if (typeof window !== "undefined") {
      const qs = new URLSearchParams(window.location.search);
      const p = qs.get("role");
      if (p === "admin" || p === "superadmin") setRole(p);
      const m = qs.get("menu") as StaffMenu | null;
      if (m) {
        setActiveMenu(m);
        if (["data-karyawan", "kalender", "pengumuman"].includes(m)) setOpenSection("Kepegawaian");
        else if (["tunjangan-karyawan", "denda", "bonus", "cashbon", "penggajian"].includes(m)) setOpenSection("Keuangan");
        else if (["absen", "data-absensi", "verifikasi-wajah", "shifting", "cuti-karyawan", "kelola-jatah-cuti"].includes(m)) setOpenSection("Kehadiran");
      }
      const saved = window.localStorage.getItem("staffSidebarCollapsed");
      if (saved === "1") setSidebarCollapsed(true);
    }
  }, []);

  const toggleDesktopSidebar = () => {
    setSidebarCollapsed((prev) => {
      const next = !prev;
      if (typeof window !== "undefined") {
        window.localStorage.setItem("staffSidebarCollapsed", next ? "1" : "0");
      }
      return next;
    });
  };

  // Shared live state across all modules
  const [karyawan, setKaryawan] = useState(INITIAL_KARYAWAN);
  const [absensi, setAbsensi] = useState(INITIAL_ABSENSI);
  const [requestJam, setRequestJam] = useState(INITIAL_REQUEST_JAM);
  const [shiftOverrides, setShiftOverrides] = useState(INITIAL_SHIFT_OVERRIDES);
  const [jatahCuti, setJatahCuti] = useState(INITIAL_JATAH_CUTI);
  const [cutiList, setCutiList] = useState(INITIAL_CUTI);
  const [cashbonList, setCashbonList] = useState(INITIAL_CASHBON);
  const [keuanganItems, setKeuanganItems] = useState(INITIAL_KEUANGAN_ITEMS);
  const [pengumuman, setPengumuman] = useState(INITIAL_PENGUMUMAN);
  const [calendarEvents, setCalendarEvents] = useState(INITIAL_CALENDAR_EVENTS);
  const [wishes, setWishes] = useState(INITIAL_WISHES);
  const [payrollLocked, setPayrollLocked] = useState(false);

  const isSuperAdmin = role === "superadmin";
  const pendingValidasi = absensi.filter((a) => a.verifStatus === "Pending").length;
  const pendingFace = karyawan.filter((k) => k.faceState === "pending").length;
  const pendingCuti = cutiList.filter((c) => c.status === "Pending").length;
  const pendingCashbon = cashbonList.filter((c) => c.status === "Pending").length;

  const managementAccordions: {
    id: "Kepegawaian" | "Kehadiran" | "Keuangan";
    label: string;
    icon: React.ComponentType<{ className?: string }>;
    badge?: number;
    items: SubMenuItem[];
  }[] = [
    {
      id: "Kepegawaian",
      label: "Kepegawaian",
      icon: Users,
      items: [
        { id: "data-karyawan", label: "Data Karyawan", icon: Users },
        { id: "kalender", label: "Kalender Kerja", icon: Calendar },
        { id: "pengumuman", label: "Kelola Pengumuman", icon: Megaphone },
      ],
    },
    {
      id: "Kehadiran",
      label: "Kehadiran",
      icon: Clock,
      badge: pendingValidasi + pendingFace + pendingCuti,
      items: [
        { id: "absen", label: "Data Absensi", icon: IdCard },
        { id: "data-absensi", label: "Validasi Absen Manual", icon: Camera, badge: pendingValidasi },
        { id: "verifikasi-wajah", label: "Verifikasi Wajah", icon: ScanFace, badge: pendingFace },
        { id: "shifting", label: "Jadwal Shifting", icon: Clock },
        { id: "kelola-jatah-cuti", label: "Kelola Jatah Cuti", icon: Calendar },
        { id: "cuti-karyawan", label: "Pengajuan Cuti", icon: CalendarCheck, badge: pendingCuti },
      ],
    },
    {
      id: "Keuangan",
      label: "Keuangan",
      icon: Wallet,
      badge: isSuperAdmin ? pendingCashbon : 0,
      items: [
        { id: "tunjangan-karyawan", label: "Biaya Pengganti", icon: TrendingUp },
        { id: "denda", label: "Denda & Simulasi 2027", icon: Scissors },
        { id: "bonus", label: "Bonus Karyawan", icon: Award, superAdminOnly: true },
        { id: "cashbon", label: "Cashbon", icon: Wallet, badge: pendingCashbon, superAdminOnly: true },
        { id: "penggajian", label: "Penggajian", icon: Receipt, superAdminOnly: true },
      ],
    },
  ];

  const handleRoleSwitch = (nextRole: "superadmin" | "admin") => {
    setRole(nextRole);
    if (nextRole === "admin" && (activeMenu === "cashbon" || activeMenu === "penggajian" || activeMenu === "bonus")) {
      setActiveMenu("grafik-kinerja");
    }
  };

  const selectMenu = (id: StaffMenu, parent?: "Kepegawaian" | "Kehadiran" | "Keuangan") => {
    setActiveMenu(id);
    if (parent) setOpenSection(parent);
    setMobileMenuOpen(false);
  };

  const allLabels: Record<StaffMenu, string> = {
    "grafik-kinerja": "Dashboard & Kinerja",
    "data-karyawan": "Data Karyawan",
    kalender: "Kalender Kerja",
    pengumuman: "Kelola Pengumuman",
    absen: "Data Absensi",
    "data-absensi": "Validasi Absen Manual",
    "verifikasi-wajah": "Verifikasi Wajah",
    shifting: "Jadwal Shifting",
    "kelola-jatah-cuti": "Kelola Jatah Cuti",
    "cuti-karyawan": "Pengajuan Cuti",
    "tunjangan-karyawan": "Biaya Pengganti",
    denda: "Denda & Simulasi 2027",
    bonus: "Bonus Karyawan",
    cashbon: "Cashbon",
    penggajian: "Penggajian",
    profile: "Profil Saya",
  };

  const sidebarContent = (
    <div className="flex h-full flex-col justify-between border-r border-slate-200/80 bg-white text-slate-700 dark:border-white/10 dark:bg-[#10141D] dark:text-slate-200">
      {/* Header */}
      <div>
        <div className="flex h-16 items-center justify-between border-b border-slate-100 px-4 dark:border-white/10">
          <div className="inline-flex items-center rounded-xl border border-slate-100 bg-slate-50/70 px-3 py-1.5 dark:border-white/10 dark:bg-white">
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src="/img/giti.png" alt="Gravitti Technology" className="h-6 w-auto object-contain" />
          </div>
          <button
            type="button"
            onClick={toggleDesktopSidebar}
            title="Sembunyikan Sidebar"
            className="hidden h-9 w-9 items-center justify-center rounded-xl border border-slate-200/80 bg-slate-50 text-slate-500 transition hover:bg-slate-100 hover:text-slate-900 dark:border-white/10 dark:bg-white/5 dark:text-slate-300 lg:inline-flex"
          >
            <Menu className="h-4 w-4" />
          </button>
        </div>

        {/* Role Strip */}
        <div className="border-b border-slate-100 px-4 py-2.5 dark:border-white/10">
          <span
            className={`inline-flex items-center gap-1.5 rounded-full px-2.5 py-1 text-[11px] font-bold ${
              isSuperAdmin
                ? "bg-[#0066FF]/10 text-[#0066FF] dark:bg-blue-500/15 dark:text-sky-400"
                : "bg-slate-100 text-slate-600 dark:bg-white/10 dark:text-slate-300"
            }`}
          >
            <ShieldCheck className="h-3.5 w-3.5" />
            {isSuperAdmin ? "Super Admin (Owner)" : "Admin / HRD"}
          </span>
        </div>

        {/* Menu Body */}
        <div className="sidebar-scroll space-y-1.5 px-3 py-3">
          <p className="px-3 pb-1 pt-1 text-[10px] font-bold uppercase tracking-widest text-slate-400">Utama</p>
          <button
            type="button"
            onClick={() => selectMenu("grafik-kinerja")}
            className={`flex w-full items-center gap-3 rounded-xl px-3 py-2.5 text-left text-[13px] font-semibold transition ${
              activeMenu === "grafik-kinerja"
                ? "bg-[#0066FF]/10 text-[#0066FF] dark:bg-blue-500/15 dark:text-sky-400"
                : "text-slate-600 hover:bg-slate-100/80 hover:text-slate-900 dark:text-slate-300 dark:hover:bg-white/[0.05] dark:hover:text-white"
            }`}
          >
            <BarChart3 className="h-4 w-4 shrink-0" />
            <span>Dashboard</span>
          </button>

          <p className="px-3 pb-1 pt-3 text-[10px] font-bold uppercase tracking-widest text-slate-400">Manajemen</p>
          {managementAccordions.map((sec) => {
            const SecIcon = sec.icon;
            const visibleItems = sec.items.filter((i) => !i.superAdminOnly || isSuperAdmin);
            const hasActiveChild = visibleItems.some((i) => i.id === activeMenu);
            const isOpen = openSection === sec.id;
            return (
              <div key={sec.id} className="space-y-0.5">
                <button
                  type="button"
                  onClick={() => setOpenSection((prev) => (prev === sec.id ? null : sec.id))}
                  className={`flex w-full items-center justify-between rounded-xl px-3 py-2.5 text-left text-[13px] font-semibold transition ${
                    hasActiveChild
                      ? "bg-[#0066FF]/10 text-[#0066FF] dark:bg-blue-500/15 dark:text-sky-400"
                      : "text-slate-700 hover:bg-slate-100/80 hover:text-slate-900 dark:text-slate-200 dark:hover:bg-white/[0.05]"
                  }`}
                >
                  <span className="flex items-center gap-3">
                    <SecIcon className="h-4 w-4 shrink-0" />
                    <span>{sec.label}</span>
                  </span>
                  <span className="flex items-center gap-1.5">
                    {!isOpen && typeof sec.badge === "number" && sec.badge > 0 && (
                      <span className="rounded-full bg-rose-500 px-1.5 py-0.5 text-[10px] font-extrabold text-white">
                        {sec.badge}
                      </span>
                    )}
                    <ChevronDown className={`h-3.5 w-3.5 transition-transform duration-200 ${isOpen ? "rotate-180" : ""}`} />
                  </span>
                </button>

                {isOpen && (
                  <div className="space-y-0.5 pl-4">
                    {visibleItems.map((item) => {
                      const Icon = item.icon;
                      const active = activeMenu === item.id;
                      return (
                        <button
                          key={item.id}
                          type="button"
                          onClick={() => selectMenu(item.id, sec.id)}
                          className={`flex w-full items-center justify-between rounded-lg px-3 py-2 text-left text-[12.5px] font-medium transition ${
                            active
                              ? "bg-[#0066FF]/10 font-bold text-[#0066FF] dark:bg-blue-500/15 dark:text-sky-400"
                              : "text-slate-600 hover:bg-slate-100/70 hover:text-slate-900 dark:text-slate-400 dark:hover:bg-white/[0.04] dark:hover:text-white"
                          }`}
                        >
                          <span className="flex items-center gap-2.5">
                            <Icon className="h-3.5 w-3.5 shrink-0 opacity-85" />
                            <span>{item.label}</span>
                          </span>
                          {typeof item.badge === "number" && item.badge > 0 && (
                            <span className="rounded-full bg-rose-500 px-1.5 py-0.5 text-[10px] font-extrabold text-white">
                              {item.badge}
                            </span>
                          )}
                        </button>
                      );
                    })}
                  </div>
                )}
              </div>
            );
          })}

          <p className="px-3 pb-1 pt-3 text-[10px] font-bold uppercase tracking-widest text-slate-400">Pengaturan</p>
          <button
            type="button"
            onClick={() => selectMenu("profile")}
            className={`flex w-full items-center gap-3 rounded-xl px-3 py-2.5 text-left text-[13px] font-semibold transition ${
              activeMenu === "profile"
                ? "bg-[#0066FF]/10 text-[#0066FF] dark:bg-blue-500/15 dark:text-sky-400"
                : "text-slate-600 hover:bg-slate-100/80 hover:text-slate-900 dark:text-slate-300 dark:hover:bg-white/[0.05]"
            }`}
          >
            <User className="h-4 w-4 shrink-0" />
            <span>Profil Saya</span>
          </button>
        </div>
      </div>

      {/* Footer Pinned Cleanly */}
      <div className="space-y-1.5 border-t border-slate-100 p-3 dark:border-white/[0.08]">
        <Link
          href="/karyawan"
          className="flex items-center gap-2.5 rounded-xl border border-slate-200/80 bg-slate-50 px-3 py-2 text-xs font-bold text-slate-700 transition hover:bg-slate-100 dark:border-white/10 dark:bg-white/[0.05] dark:text-slate-200"
        >
          <Smartphone className="h-3.5 w-3.5 text-emerald-600" />
          Buka Portal Karyawan
        </Link>
        <Link
          href="/"
          className="flex items-center gap-2.5 rounded-xl px-3 py-2 text-xs font-bold text-rose-600 transition hover:bg-rose-50 dark:text-rose-400 dark:hover:bg-rose-500/10"
        >
          <LogOut className="h-3.5 w-3.5" />
          Log Out
        </Link>
      </div>
    </div>
  );

  return (
    <div className="flex min-h-screen bg-[#F4F6F9] dark:bg-[#0B0E14]">
      {/* Desktop Clean White Sidebar */}
      {!sidebarCollapsed && (
        <aside className="sticky top-0 hidden h-screen w-[256px] shrink-0 overflow-y-auto lg:block">
          {sidebarContent}
        </aside>
      )}

      {/* Floating Re-open Hamburger when collapsed */}
      {sidebarCollapsed && (
        <button
          type="button"
          onClick={toggleDesktopSidebar}
          title="Buka Sidebar Navigasi"
          className="fixed left-4 top-3.5 z-40 hidden h-10 w-10 items-center justify-center rounded-xl border border-slate-200 bg-white text-slate-700 shadow-md transition hover:scale-105 dark:border-white/15 dark:bg-[#10141D] dark:text-white lg:flex"
        >
          <Menu className="h-4 w-4" />
        </button>
      )}

      <div className="flex min-w-0 flex-1 flex-col">
        <header className="sticky top-0 z-30 border-b border-slate-200/80 bg-white/85 px-4 py-3 backdrop-blur-xl dark:border-white/10 dark:bg-[#10141D]/85 sm:px-6">
          <div className={`mx-auto flex max-w-6xl items-center justify-between gap-3 ${sidebarCollapsed ? "lg:pl-12" : ""}`}>
            <div className="flex items-center gap-3">
              <button
                type="button"
                onClick={() => setMobileMenuOpen(true)}
                className="rounded-xl border border-slate-200 bg-white p-2 text-slate-700 dark:border-white/10 dark:bg-white/5 dark:text-slate-200 lg:hidden"
                aria-label="Buka menu"
              >
                <Menu className="h-4 w-4" />
              </button>
              <div>
                <h1 className="text-base font-extrabold tracking-tight text-slate-900 dark:text-white sm:text-lg">
                  {allLabels[activeMenu]}
                </h1>
                <p className="text-[11px] text-slate-500">ssll.id-giti.com/staff &rarr; Next.js Vercel Migration Preview</p>
              </div>
            </div>

            <div className="flex items-center gap-2">
              <div className="flex items-center rounded-xl border border-slate-200/80 bg-slate-100 p-0.5 text-[11px] font-bold dark:border-white/10 dark:bg-white/5">
                <button
                  type="button"
                  onClick={() => handleRoleSwitch("superadmin")}
                  className={`inline-flex items-center gap-1 rounded-lg px-2.5 py-1 transition ${
                    isSuperAdmin ? "bg-[#0066FF] text-white shadow-sm" : "text-slate-600 dark:text-slate-300"
                  }`}
                >
                  <ShieldCheck className="h-3 w-3" /> Super Admin
                </button>
                <button
                  type="button"
                  onClick={() => handleRoleSwitch("admin")}
                  className={`rounded-lg px-2.5 py-1 transition ${
                    !isSuperAdmin ? "bg-slate-800 text-white shadow-sm dark:bg-slate-700" : "text-slate-600 dark:text-slate-300"
                  }`}
                >
                  Admin HRD
                </button>
              </div>
              <Link
                href="/karyawan"
                className="hidden items-center gap-1.5 rounded-xl border border-slate-200 bg-white px-3 py-1.5 text-xs font-bold text-slate-700 hover:bg-slate-50 dark:border-white/10 dark:bg-white/5 dark:text-slate-200 sm:inline-flex"
              >
                <Receipt className="h-3.5 w-3.5 text-[#0066FF]" /> Portal Karyawan
              </Link>
              <ThemeToggle />
            </div>
          </div>
        </header>

        <main className="mx-auto w-full max-w-6xl flex-1 p-4 pb-24 sm:p-6 lg:pb-8">
          {activeMenu === "grafik-kinerja" && <GrafikAndPeringkatView karyawan={karyawan} />}
          {activeMenu === "data-karyawan" && (
            <DataKaryawanFullView karyawan={karyawan} setKaryawan={setKaryawan} isSuperAdmin={isSuperAdmin} />
          )}
          {activeMenu === "kalender" && (
            <KalenderAndBirthdayView events={calendarEvents} setEvents={setCalendarEvents} wishes={wishes} setWishes={setWishes} karyawan={karyawan} />
          )}
          {activeMenu === "pengumuman" && <PengumumanFullView pengumuman={pengumuman} setPengumuman={setPengumuman} />}
          {activeMenu === "absen" && (
            <DataAbsensiAndValidasiView
              key="absen"
              initialTab="rekap"
              karyawan={karyawan}
              absensi={absensi}
              setAbsensi={setAbsensi}
              requestJam={requestJam}
              setRequestJam={setRequestJam}
            />
          )}
          {activeMenu === "data-absensi" && (
            <DataAbsensiAndValidasiView
              key="data-absensi"
              initialTab="validasi"
              karyawan={karyawan}
              absensi={absensi}
              setAbsensi={setAbsensi}
              requestJam={requestJam}
              setRequestJam={setRequestJam}
            />
          )}
          {activeMenu === "verifikasi-wajah" && (
            <VerifikasiWajahFullView karyawan={karyawan} setKaryawan={setKaryawan} absensi={absensi} />
          )}
          {activeMenu === "shifting" && (
            <ShiftingFullView karyawan={karyawan} setKaryawan={setKaryawan} overrides={shiftOverrides} setOverrides={setShiftOverrides} />
          )}
          {activeMenu === "cuti-karyawan" && (
            <CutiManagementFullView
              key="pengajuan-cuti"
              initialTab="pengajuan"
              karyawan={karyawan}
              cutiList={cutiList}
              setCutiList={setCutiList}
              jatahList={jatahCuti}
              setJatahList={setJatahCuti}
            />
          )}
          {activeMenu === "kelola-jatah-cuti" && (
            <CutiManagementFullView
              key="jatah-cuti"
              initialTab="jatah"
              karyawan={karyawan}
              cutiList={cutiList}
              setCutiList={setCutiList}
              jatahList={jatahCuti}
              setJatahList={setJatahCuti}
            />
          )}
          {activeMenu === "tunjangan-karyawan" && (
            <KeuanganItemCrudView mode="ganti" karyawan={karyawan} items={keuanganItems} setItems={setKeuanganItems} payrollLocked={payrollLocked} />
          )}
          {activeMenu === "bonus" && isSuperAdmin && (
            <KeuanganItemCrudView mode="bonus" karyawan={karyawan} items={keuanganItems} setItems={setKeuanganItems} payrollLocked={payrollLocked} />
          )}
          {activeMenu === "denda" && (
            <DendaAndSimulasi2027View karyawan={karyawan} items={keuanganItems} setItems={setKeuanganItems} payrollLocked={payrollLocked} />
          )}
          {activeMenu === "cashbon" && isSuperAdmin && (
            <CashbonSuperAdminView karyawan={karyawan} cashbonList={cashbonList} setCashbonList={setCashbonList} payrollLocked={payrollLocked} />
          )}
          {activeMenu === "penggajian" && isSuperAdmin && (
            <PenggajianSuperAdminView karyawan={karyawan} items={keuanganItems} cashbonList={cashbonList} payrollLocked={payrollLocked} setPayrollLocked={setPayrollLocked} />
          )}
          {activeMenu === "profile" && <StaffSelfProfileView role={role} />}
        </main>

        {/* Mobile Bottom Nav */}
        <nav className="fixed inset-x-0 bottom-0 z-30 flex items-center justify-around border-t border-slate-200/80 bg-white/95 py-2 backdrop-blur-md dark:border-white/10 dark:bg-[#10141D]/95 lg:hidden">
          {[
            { id: "grafik-kinerja" as const, parent: undefined, label: "Home", icon: BarChart3 },
            { id: "data-karyawan" as const, parent: "Kepegawaian" as const, label: "Staff", icon: Users },
            { id: "data-absensi" as const, parent: "Kehadiran" as const, label: "Absen", icon: Camera },
            { id: isSuperAdmin ? ("penggajian" as const) : ("denda" as const), parent: "Keuangan" as const, label: "Keuangan", icon: Wallet },
            { id: "profile" as const, parent: undefined, label: "Profil", icon: User },
          ].map((b) => {
            const Icon = b.icon;
            const active = activeMenu === b.id;
            return (
              <button
                key={b.label}
                type="button"
                onClick={() => selectMenu(b.id, b.parent)}
                className={`flex flex-col items-center gap-0.5 text-[10px] font-bold ${
                  active ? "text-[#0066FF]" : "text-slate-500"
                }`}
              >
                <Icon className="h-4 w-4" />
                {b.label}
              </button>
            );
          })}
        </nav>
      </div>

      {/* Mobile White Drawer */}
      {mobileMenuOpen && (
        <div className="fixed inset-0 z-50 flex lg:hidden">
          <div className="fixed inset-0 bg-slate-950/50 backdrop-blur-sm" onClick={() => setMobileMenuOpen(false)} />
          <div className="relative z-10 h-full w-72 overflow-y-auto bg-white shadow-2xl dark:bg-[#10141D]">
            <button
              type="button"
              onClick={() => setMobileMenuOpen(false)}
              className="absolute right-3 top-4 rounded-lg p-1 text-slate-400 hover:text-slate-700"
            >
              <X className="h-5 w-5" />
            </button>
            {sidebarContent}
          </div>
        </div>
      )}
    </div>
  );
}
