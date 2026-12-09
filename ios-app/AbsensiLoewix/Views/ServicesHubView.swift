import SwiftUI

struct ServicesHubView: View {
    private let columns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                AtmosphericBackground(tint: DS.violet)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("Akses cepat layanan kepegawaian dan informasi perusahaan dalam satu tempat.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.top, 2)

                        // 2x2 Sculptural Bento Grid
                        LazyVGrid(columns: columns, spacing: 14) {
                            bentoTile(
                                title: "Slip Gaji",
                                subtitle: "Rincian penghasilan & potongan bulanan",
                                icon: "doc.text.fill",
                                accent: DS.emerald
                            ) {
                                PayslipView()
                            }

                            bentoTile(
                                title: "Cuti & Izin",
                                subtitle: "Kuota tahunan & pengajuan cuti",
                                icon: "calendar.badge.plus",
                                accent: DS.cobalt
                            ) {
                                LeaveView()
                            }

                            bentoTile(
                                title: "Cashbon",
                                subtitle: "Pinjaman 0% bunga & cicilan gaji",
                                icon: "banknote.fill",
                                accent: DS.amber
                            ) {
                                CashbonView()
                            }

                            bentoTile(
                                title: "Pengumuman",
                                subtitle: "Berita resmi & acara perusahaan",
                                icon: "megaphone.fill",
                                accent: DS.violet
                            ) {
                                AnnouncementsView()
                            }

                            bentoTile(
                                title: "Kalender Kerja",
                                subtitle: "Hari libur, acara kantor & ulang tahun tim",
                                icon: "calendar",
                                accent: DS.coral
                            ) {
                                CalendarWorkView()
                            }

                            bentoTile(
                                title: "Kinerja Saya",
                                subtitle: "Skor kinerja, grafik jam kerja & peringkat",
                                icon: "chart.line.uptrend.xyaxis",
                                accent: DS.sky
                            ) {
                                PerformanceView()
                            }
                        }

                        // Secondary Executive Info Card
                        HStack(spacing: 14) {
                            IconSquircle(systemName: "checkmark.seal.fill", tint: DS.emerald, size: 44)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Sinkron Real-Time dengan HRIS")
                                    .font(.subheadline.weight(.bold))
                                Text("Semua pengajuan cuti, cashbon, dan rincian slip gaji langsung terhubung dengan portal Gravitti Tech.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineSpacing(2)
                            }
                            Spacer(minLength: 0)
                        }
                        .bentoCard(padding: 16, radius: 20)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("Layanan")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private func bentoTile<Destination: View>(
        title: String,
        subtitle: String,
        icon: String,
        accent: Color,
        @ViewBuilder destination: () -> Destination
    ) -> some View {
        NavigationLink(destination: destination) {
            ZStack(alignment: .topTrailing) {
                Circle()
                    .fill(accent.opacity(0.16))
                    .frame(width: 96, height: 96)
                    .blur(radius: 26)
                    .offset(x: 24, y: -24)

                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        IconSquircle(systemName: icon, tint: accent, size: 46, filled: true)
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.tertiary)
                    }

                    Spacer(minLength: 4)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .foregroundStyle(.primary)
                        Text(subtitle)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, minHeight: 158, alignment: .leading)
            }
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(DS.surface)
            )
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(DS.hairline, lineWidth: 0.9)
            )
            .shadow(color: Color.black.opacity(0.08), radius: 14, y: 7)
        }
        .buttonStyle(.plain)
    }
}
