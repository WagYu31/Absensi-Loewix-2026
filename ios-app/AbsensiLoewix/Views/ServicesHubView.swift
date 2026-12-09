import SwiftUI

struct ServicesHubView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    serviceCard(
                        title: "Slip Gaji",
                        subtitle: "Rincian pendapatan, tunjangan, denda & take home pay per bulan",
                        icon: "doc.text.fill",
                        gradient: [Color(red: 0.02, green: 0.45, blue: 0.30), Color(red: 0.02, green: 0.27, blue: 0.19)]
                    ) {
                        PayslipView()
                    }

                    serviceCard(
                        title: "Cuti & Izin",
                        subtitle: "Cek sisa jatah cuti tahunan, riwayat & ajukan cuti baru",
                        icon: "calendar.badge.plus",
                        gradient: [Color(red: 0.14, green: 0.39, blue: 0.92), Color(red: 0.11, green: 0.25, blue: 0.69)]
                    ) {
                        LeaveView()
                    }

                    serviceCard(
                        title: "Cashbon Karyawan",
                        subtitle: "Cek plafon pinjaman tanpa bunga, cicilan & ajukan cashbon",
                        icon: "banknote.fill",
                        gradient: [Color(red: 0.85, green: 0.36, blue: 0.05), Color(red: 0.65, green: 0.22, blue: 0.04)]
                    ) {
                        CashbonView()
                    }

                    serviceCard(
                        title: "Pengumuman",
                        subtitle: "Informasi resmi, jadwal acara & update terbaru perusahaan",
                        icon: "megaphone.fill",
                        gradient: [Color(red: 0.42, green: 0.20, blue: 0.85), Color(red: 0.28, green: 0.12, blue: 0.62)]
                    ) {
                        AnnouncementsView()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Layanan")
        }
    }

    private func serviceCard<Destination: View>(
        title: String,
        subtitle: String,
        icon: String,
        gradient: [Color],
        @ViewBuilder destination: () -> Destination
    ) -> some View {
        NavigationLink(destination: destination) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(LinearGradient(colors: gradient, startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 54, height: 54)
                    Image(systemName: icon)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
