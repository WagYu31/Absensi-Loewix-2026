import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "Gravitti Tech — Absensi & HRIS Web Portal (Next.js Vercel Preview)",
  description:
    "Purwarupa migrasi web ssll.id-giti.com ke Next.js untuk Vercel: Login 3D, Panel Staff/HRD (Kinerja, Absensi, Verifikasi Wajah, Cuti, Denda 2027, Penggajian) & Portal Karyawan.",
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="id" suppressHydrationWarning>
      <body className="min-h-screen bg-[#F4F6F9] text-slate-900 antialiased selection:bg-[#0066FF]/15 selection:text-[#0066FF] dark:bg-[#0B0E14] dark:text-slate-100">
        {children}
      </body>
    </html>
  );
}
