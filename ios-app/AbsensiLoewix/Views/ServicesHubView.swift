import SwiftUI

struct ServicesHubView: View {
    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    // Keuangan
                    VStack(alignment: .leading, spacing: 8) {
                        CleanSectionHeader(title: "Keuangan")
                        VStack(spacing: 0) {
                            serviceRow(
                                icon: "doc.text",
                                title: "Slip Gaji",
                                subtitle: "Rincian pendapatan, tunjangan & potongan bulanan"
                            ) {
                                PayslipView()
                            }
                            Divider().overlay(DS.hairline).padding(.leading, 56)
                            serviceRow(
                                icon: "banknote",
                                title: "Cashbon",
                                subtitle: "Plafon pinjaman 0% bunga & status cicilan"
                            ) {
                                CashbonView()
                            }
                        }
                        .cleanCard(padding: 0)
                    }

                    // Kehadiran & Kinerja
                    VStack(alignment: .leading, spacing: 8) {
                        CleanSectionHeader(title: "Kehadiran & Kinerja")
                        VStack(spacing: 0) {
                            serviceRow(
                                icon: "calendar.badge.plus",
                                title: "Cuti & Izin",
                                subtitle: "Kuota cuti tahunan, riwayat & pengajuan baru"
                            ) {
                                LeaveView()
                            }
                            Divider().overlay(DS.hairline).padding(.leading, 56)
                            serviceRow(
                                icon: "calendar",
                                title: "Kalender Kerja",
                                subtitle: "Hari libur nasional, acara kantor & ulang tahun"
                            ) {
                                CalendarWorkView()
                            }
                            Divider().overlay(DS.hairline).padding(.leading, 56)
                            serviceRow(
                                icon: "chart.bar",
                                title: "Kinerja Saya",
                                subtitle: "Skor kinerja, jam kerja, lembur & peringkat tim"
                            ) {
                                PerformanceView()
                            }
                        }
                        .cleanCard(padding: 0)
                    }

                    // Informasi
                    VStack(alignment: .leading, spacing: 8) {
                        CleanSectionHeader(title: "Informasi")
                        VStack(spacing: 0) {
                            serviceRow(
                                icon: "megaphone",
                                title: "Pengumuman",
                                subtitle: "Informasi resmi & pembaruan dari perusahaan"
                            ) {
                                AnnouncementsView()
                            }
                        }
                        .cleanCard(padding: 0)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .background(DS.canvas.ignoresSafeArea())
            .navigationTitle("Layanan")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private func serviceRow<Destination: View>(
        icon: String,
        title: String,
        subtitle: String,
        @ViewBuilder destination: () -> Destination
    ) -> some View {
        NavigationLink(destination: destination) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(.primary)
                    .frame(width: 28)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
