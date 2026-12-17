"use client";

import React, { useMemo, useRef, useState } from "react";
import { useRouter } from "next/navigation";
import {
  ArrowRight,
  Building2,
  Eye,
  EyeOff,
  Lock,
  Mail,
  ShieldCheck,
  Smartphone,
  User,
  UserCheck,
  UserPlus,
  X,
} from "lucide-react";
import ThemeToggle from "@/components/ThemeToggle";
import { INITIAL_KARYAWAN } from "@/data/mockDatabase";

export default function LoginPage() {
  const router = useRouter();
  const [tab, setTab] = useState<"login" | "signup">("login");
  const [username, setUsername] = useState("");
  const [password, setPassword] = useState("");
  const [showPass, setShowPass] = useState(false);

  const [signupNip, setSignupNip] = useState("");
  const [signupUser, setSignupUser] = useState("");
  const [signupPass, setSignupPass] = useState("");
  const [showSignupPass, setShowSignupPass] = useState(false);

  const [alertBox, setAlertBox] = useState<{ type: "error" | "success"; msg: string } | null>(null);
  const [forgotUser, setForgotUser] = useState("");
  const [forgotEmail, setForgotEmail] = useState("");
  const [forgotStatus, setForgotStatus] = useState<string | null>(null);
  const forgotDialogRef = useRef<HTMLDialogElement>(null);

  const eligibleEmployees = useMemo(
    () => INITIAL_KARYAWAN.filter((k) => k.status === "Aktif" && (!k.username || k.username === "")),
    []
  );

  const handleLogin = (e: React.FormEvent) => {
    e.preventDefault();
    const u = username.trim().toLowerCase();
    if (!u || !password) {
      setAlertBox({ type: "error", msg: "Harap isi username dan password Anda." });
      return;
    }
    if (u === "superadmin" || u === "owner") {
      router.push("/staff?role=superadmin");
      return;
    }
    if (u === "admin" || u === "hrd" || u === "staff") {
      router.push("/staff?role=admin");
      return;
    }
    router.push("/karyawan");
  };

  const handleSignup = (e: React.FormEvent) => {
    e.preventDefault();
    if (!signupNip || !signupUser.trim() || signupPass.length < 6) {
      setAlertBox({
        type: "error",
        msg: "Pilih nama karyawan, isi username, dan buat password minimal 6 karakter.",
      });
      return;
    }
    setAlertBox({
      type: "success",
      msg: `Akun "${signupUser}" berhasil dibuat! Silakan masuk dengan kredensial baru Anda.`,
    });
    setUsername(signupUser);
    setTab("login");
  };

  return (
    <div className="relative flex min-h-screen flex-col items-center justify-center bg-[#F4F6F9] px-4 py-10 text-slate-900 dark:bg-[#0B0E14] dark:text-slate-100">
      <div className="fixed inset-x-0 top-0 z-20 mx-auto flex max-w-5xl items-center justify-between px-4 py-4">
        <div className="inline-flex items-center gap-2 rounded-full border border-slate-200/80 bg-white/80 px-3 py-1.5 text-xs font-semibold text-slate-600 shadow-sm backdrop-blur-md dark:border-white/10 dark:bg-white/5 dark:text-slate-300">
          <span className="h-2 w-2 rounded-full bg-emerald-500" />
          Migrasi Next.js · Vercel Preview
        </div>
        <div className="flex items-center gap-2">
          <button
            type="button"
            onClick={() =>
              setAlertBox({
                type: "success",
                msg: "PWA Install: Gunakan menu Bagikan -> Tambah ke Layar Utama (iOS Safari) atau Install App (Chrome Android).",
              })
            }
            className="hidden items-center gap-1.5 rounded-xl border border-slate-200 bg-white/90 px-3 py-1.5 text-xs font-bold text-slate-700 shadow-sm hover:bg-white dark:border-white/10 dark:bg-white/5 dark:text-slate-200 sm:inline-flex"
          >
            <Smartphone className="h-3.5 w-3.5 text-[#0066FF]" />
            Install Aplikasi
          </button>
          <ThemeToggle />
        </div>
      </div>

      <main className="w-full max-w-[440px]">
        <div className="rounded-[28px] border border-slate-200/90 bg-white p-7 shadow-[0_20px_60px_-15px_rgba(15,23,42,0.08)] dark:border-white/10 dark:bg-[#131822] sm:p-8">
          <div className="flex flex-col items-center text-center">
            <div className="mb-3 rounded-2xl border border-slate-100 bg-white px-5 py-3 shadow-sm dark:border-white/10">
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <img src="/img/giti.png" alt="Gravitti Technology" className="h-10 w-auto object-contain" />
            </div>
            <h1 className="text-xl font-bold tracking-tight text-slate-900 dark:text-white">
              Gravitti Tech · Absensi Loewix
            </h1>
            <p className="mt-1 text-xs font-medium text-slate-500 dark:text-slate-400">
              Silakan masuk untuk melanjutkan
            </p>
          </div>

          <div
            role="tablist"
            aria-label="Mode autentikasi"
            className="mt-6 grid grid-cols-2 rounded-2xl bg-slate-100 p-1 dark:bg-white/5"
          >
            <button
              type="button"
              role="tab"
              aria-selected={tab === "login"}
              onClick={() => {
                setTab("login");
                setAlertBox(null);
              }}
              className={`flex items-center justify-center gap-1.5 rounded-xl py-2.5 text-xs font-semibold transition ${
                tab === "login"
                  ? "bg-white text-[#0066FF] shadow-sm dark:bg-[#1E2533] dark:text-sky-400"
                  : "text-slate-500 hover:text-slate-800 dark:text-slate-400 dark:hover:text-slate-200"
              }`}
            >
              <UserCheck className="h-3.5 w-3.5" />
              Masuk
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={tab === "signup"}
              onClick={() => {
                setTab("signup");
                setAlertBox(null);
              }}
              className={`flex items-center justify-center gap-1.5 rounded-xl py-2.5 text-xs font-semibold transition ${
                tab === "signup"
                  ? "bg-white text-[#0066FF] shadow-sm dark:bg-[#1E2533] dark:text-sky-400"
                  : "text-slate-500 hover:text-slate-800 dark:text-slate-400 dark:hover:text-slate-200"
              }`}
            >
              <UserPlus className="h-3.5 w-3.5" />
              Buat Akun
            </button>
          </div>

          {alertBox && (
            <div
              role="alert"
              className={`mt-4 rounded-xl border px-3.5 py-2.5 text-xs font-medium ${
                alertBox.type === "error"
                  ? "border-rose-200 bg-rose-50 text-rose-700 dark:border-rose-500/20 dark:bg-rose-500/10 dark:text-rose-300"
                  : "border-emerald-200 bg-emerald-50 text-emerald-700 dark:border-emerald-500/20 dark:bg-emerald-500/10 dark:text-emerald-300"
              }`}
            >
              {alertBox.msg}
            </div>
          )}

          {tab === "login" ? (
            <form onSubmit={handleLogin} className="mt-5 space-y-4">
              <div>
                <label
                  htmlFor="login-user"
                  className="mb-1.5 block text-[11px] font-bold uppercase tracking-wider text-slate-500 dark:text-slate-400"
                >
                  Username
                </label>
                <div className="relative">
                  <User className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" />
                  <input
                    id="login-user"
                    type="text"
                    value={username}
                    onChange={(e) => setUsername(e.target.value)}
                    placeholder="Masukkan username (superadmin / admin / budi)"
                    autoComplete="username"
                    className="w-full rounded-xl border border-slate-200 bg-slate-50/70 py-2.5 pl-10 pr-4 text-sm text-slate-900 outline-none transition focus:border-[#0066FF] focus:bg-white focus:ring-4 focus:ring-[#0066FF]/10 dark:border-white/10 dark:bg-white/5 dark:text-white dark:focus:bg-[#181E2B]"
                  />
                </div>
              </div>

              <div>
                <div className="mb-1.5 flex items-center justify-between">
                  <label
                    htmlFor="login-pass"
                    className="text-[11px] font-bold uppercase tracking-wider text-slate-500 dark:text-slate-400"
                  >
                    Password
                  </label>
                  <button
                    type="button"
                    onClick={() => {
                      setForgotStatus(null);
                      forgotDialogRef.current?.showModal();
                    }}
                    className="text-xs font-semibold text-[#0066FF] hover:underline dark:text-sky-400"
                  >
                    Lupa password?
                  </button>
                </div>
                <div className="relative">
                  <Lock className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" />
                  <input
                    id="login-pass"
                    type={showPass ? "text" : "password"}
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    placeholder="Masukkan password"
                    autoComplete="current-password"
                    className="w-full rounded-xl border border-slate-200 bg-slate-50/70 py-2.5 pl-10 pr-11 text-sm text-slate-900 outline-none transition focus:border-[#0066FF] focus:bg-white focus:ring-4 focus:ring-[#0066FF]/10 dark:border-white/10 dark:bg-white/5 dark:text-white dark:focus:bg-[#181E2B]"
                  />
                  <button
                    type="button"
                    aria-label={showPass ? "Sembunyikan password" : "Lihat password"}
                    onClick={() => setShowPass((p) => !p)}
                    className="absolute right-3 top-1/2 -translate-y-1/2 text-slate-400 hover:text-slate-600 dark:hover:text-slate-200"
                  >
                    {showPass ? <Eye className="h-4 w-4" /> : <EyeOff className="h-4 w-4" />}
                  </button>
                </div>
              </div>

              <button
                type="submit"
                className="flex w-full items-center justify-center gap-2 rounded-xl bg-[#0066FF] py-3 text-sm font-semibold text-white shadow-sm shadow-[#0066FF]/20 transition hover:bg-blue-700 active:scale-[0.99]"
              >
                Sign In
                <ArrowRight className="h-4 w-4" />
              </button>
            </form>
          ) : (
            <form onSubmit={handleSignup} className="mt-5 space-y-4">
              <div>
                <label
                  htmlFor="signup-emp"
                  className="mb-1.5 block text-[11px] font-bold uppercase tracking-wider text-slate-500 dark:text-slate-400"
                >
                  Pilih Nama Anda (Belum Punya Akun)
                </label>
                <select
                  id="signup-emp"
                  value={signupNip}
                  onChange={(e) => setSignupNip(e.target.value)}
                  className="w-full rounded-xl border border-slate-200 bg-slate-50/70 px-3.5 py-2.5 text-sm text-slate-900 outline-none focus:border-[#0066FF] dark:border-white/10 dark:bg-white/5 dark:text-white"
                >
                  <option value="">-- Cari & Pilih Nama Karyawan --</option>
                  {eligibleEmployees.map((k) => (
                    <option key={k.nip} value={k.nip}>
                      {k.nama} (NIK {k.nik} · {k.jabatan})
                    </option>
                  ))}
                  {INITIAL_KARYAWAN.map((k) => (
                    <option key={`demo-${k.nip}`} value={k.nip}>
                      [Demo] {k.nama} ({k.jabatan})
                    </option>
                  ))}
                </select>
              </div>
              <div>
                <label
                  htmlFor="signup-user"
                  className="mb-1.5 block text-[11px] font-bold uppercase tracking-wider text-slate-500 dark:text-slate-400"
                >
                  Username Baru
                </label>
                <input
                  id="signup-user"
                  type="text"
                  value={signupUser}
                  onChange={(e) => setSignupUser(e.target.value)}
                  placeholder="Contoh: fajar.nugroho"
                  className="w-full rounded-xl border border-slate-200 bg-slate-50/70 px-3.5 py-2.5 text-sm text-slate-900 outline-none focus:border-[#0066FF] dark:border-white/10 dark:bg-white/5 dark:text-white"
                />
              </div>
              <div>
                <label
                  htmlFor="signup-pass"
                  className="mb-1.5 block text-[11px] font-bold uppercase tracking-wider text-slate-500 dark:text-slate-400"
                >
                  Buat Password Baru
                </label>
                <div className="relative">
                  <input
                    id="signup-pass"
                    type={showSignupPass ? "text" : "password"}
                    value={signupPass}
                    onChange={(e) => setSignupPass(e.target.value)}
                    placeholder="Minimal 6 karakter"
                    className="w-full rounded-xl border border-slate-200 bg-slate-50/70 px-3.5 py-2.5 pr-11 text-sm text-slate-900 outline-none focus:border-[#0066FF] dark:border-white/10 dark:bg-white/5 dark:text-white"
                  />
                  <button
                    type="button"
                    aria-label={showSignupPass ? "Sembunyikan password" : "Lihat password"}
                    onClick={() => setShowSignupPass((p) => !p)}
                    className="absolute right-3 top-1/2 -translate-y-1/2 text-slate-400 hover:text-slate-600"
                  >
                    {showSignupPass ? <Eye className="h-4 w-4" /> : <EyeOff className="h-4 w-4" />}
                  </button>
                </div>
              </div>
              <button
                type="submit"
                className="w-full rounded-xl bg-[#0066FF] py-3 text-sm font-semibold text-white shadow-sm transition hover:bg-blue-700"
              >
                Sign Up
              </button>
            </form>
          )}

          {/* Quick Role Preview for Owner Demo */}
          <div className="mt-6 border-t border-slate-100 pt-5 dark:border-white/10">
            <p className="mb-2.5 text-center text-[11px] font-bold uppercase tracking-wider text-slate-400">
              Preview Cepat Akun Demo (1-Klik)
            </p>
            <div className="space-y-2">
              <button
                type="button"
                onClick={() => router.push("/staff?role=superadmin")}
                className="flex w-full items-center justify-between rounded-xl border border-[#0066FF]/30 bg-blue-50/60 p-3 text-left transition hover:border-[#0066FF] hover:bg-blue-50 dark:border-blue-500/30 dark:bg-blue-500/10"
              >
                <div>
                  <span className="flex items-center gap-1.5 text-xs font-bold text-[#0066FF] dark:text-sky-400">
                    <ShieldCheck className="h-3.5 w-3.5" />
                    Super Admin (Owner)
                  </span>
                  <span className="mt-0.5 block text-[11px] text-slate-500 dark:text-slate-400">
                    Akses penuh: Edit Gaji, Cashbon, Lock Payroll &amp; All HRD
                  </span>
                </div>
                <ArrowRight className="h-4 w-4 text-[#0066FF]" />
              </button>

              <div className="grid grid-cols-2 gap-2">
                <button
                  type="button"
                  onClick={() => router.push("/staff?role=admin")}
                  className="flex flex-col items-start rounded-xl border border-slate-200/80 bg-slate-50/80 p-3 text-left transition hover:border-slate-400 hover:bg-slate-100 dark:border-white/10 dark:bg-white/5"
                >
                  <span className="flex items-center gap-1.5 text-xs font-bold text-slate-800 dark:text-slate-100">
                    <Building2 className="h-3.5 w-3.5 text-slate-600" />
                    Admin / HRD
                  </span>
                  <span className="mt-0.5 text-[11px] text-slate-500">Absensi, Wajah, Cuti</span>
                </button>
                <button
                  type="button"
                  onClick={() => router.push("/karyawan")}
                  className="flex flex-col items-start rounded-xl border border-slate-200/80 bg-slate-50/80 p-3 text-left transition hover:border-emerald-400 hover:bg-emerald-50/60 dark:border-white/10 dark:bg-white/5"
                >
                  <span className="flex items-center gap-1.5 text-xs font-bold text-slate-800 dark:text-slate-100">
                    <UserCheck className="h-3.5 w-3.5 text-emerald-600" />
                    Karyawan
                  </span>
                  <span className="mt-0.5 text-[11px] text-slate-500">Home, GPS, Slip Gaji</span>
                </button>
              </div>
            </div>
          </div>
        </div>

        <p className="mt-5 text-center text-[11px] text-slate-400">
          Gravitti Tech HRIS · Purwarupa Migrasi PHP &rarr; Next.js (Vercel Preview)
        </p>
      </main>

      {/* Lupa Password / Kirim OTP Dialog (lupa.php) */}
      <dialog
        ref={forgotDialogRef}
        className="w-full max-w-sm rounded-2xl border border-slate-200 bg-white p-6 text-slate-900 shadow-2xl backdrop:bg-slate-950/40 dark:border-white/10 dark:bg-[#131822] dark:text-white"
      >
        <div className="flex items-start justify-between gap-2">
          <div>
            <h2 className="text-base font-bold">Lupa Password (lupa.php)</h2>
            <p className="mt-1 text-xs text-slate-500">
              Masukkan Username & Email terdaftar untuk mengirim kode OTP reset password.
            </p>
          </div>
          <button
            type="button"
            onClick={() => forgotDialogRef.current?.close()}
            className="rounded-lg p-1 text-slate-400 hover:bg-slate-100 dark:hover:bg-white/5"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        <form
          onSubmit={(e) => {
            e.preventDefault();
            if (!forgotUser.trim() || !forgotEmail.trim()) return;
            setForgotStatus(`Kode OTP reset password telah dikirim ke ${forgotEmail} (Simulasi Preview).`);
          }}
          className="mt-4 space-y-3 text-xs"
        >
          <label className="block font-bold text-slate-600 dark:text-slate-300">
            USERNAME
            <input
              required
              value={forgotUser}
              onChange={(e) => setForgotUser(e.target.value)}
              placeholder="Contoh: budi"
              className="mt-1 w-full rounded-xl border border-slate-200 px-3 py-2 dark:border-white/10 dark:bg-white/5"
            />
          </label>
          <label className="block font-bold text-slate-600 dark:text-slate-300">
            EMAIL TERDAFTAR
            <div className="relative mt-1">
              <Mail className="pointer-events-none absolute left-3 top-1/2 h-3.5 w-3.5 -translate-y-1/2 text-slate-400" />
              <input
                type="email"
                required
                value={forgotEmail}
                onChange={(e) => setForgotEmail(e.target.value)}
                placeholder="budi.santoso@grav-tech.demo"
                className="w-full rounded-xl border border-slate-200 py-2 pl-9 pr-3 dark:border-white/10 dark:bg-white/5"
              />
            </div>
          </label>
          {forgotStatus && (
            <p className="rounded-xl bg-emerald-50 p-2.5 font-semibold text-emerald-700">{forgotStatus}</p>
          )}
          <div className="flex justify-end gap-2 pt-2">
            <button
              type="button"
              onClick={() => forgotDialogRef.current?.close()}
              className="rounded-xl border border-slate-200 px-3.5 py-2 font-bold text-slate-600"
            >
              Kembali ke Login
            </button>
            <button
              type="submit"
              className="rounded-xl bg-[#0066FF] px-4 py-2 font-bold text-white"
            >
              Kirim Kode OTP
            </button>
          </div>
        </form>
      </dialog>
    </div>
  );
}
