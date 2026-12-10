import SwiftUI

struct ServicesHubView: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    featuredPair

                    VStack(alignment: .leading, spacing: 10) {
                        LoewixSectionHeader(title: "Pengajuan & Keuangan", dotColor: DS.emerald)
                        VStack(spacing: 0) {
                            serviceRow(
                                icon: "calendar.badge.plus",
                                tint: DS.warning,
                                bg: DS.warningTint,
                                title: "Cuti & Izin",
                                subtitle: "Pantau kuota tahunan dan ajukan izin"
                            ) {
                                LeaveView()
                            }
                            rowDivider
                            serviceRow(
                                icon: "banknote.fill",
                                tint: DS.emerald,
                                bg: DS.emeraldTint,
                                title: "Cashbon",
                                subtitle: "Pengajuan pinjaman karyawan & cicilan"
                            ) {
                                CashbonView()
                            }
                        }
                        .loewixCard(padding: 0)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        LoewixSectionHeader(title: "Jadwal & Informasi", dotColor: DS.cerulean)
                        VStack(spacing: 0) {
                            serviceRow(
                                icon: "calendar",
                                tint: DS.cerulean,
                                bg: DS.ceruleanTint,
                                title: "Kalender Kerja",
                                subtitle: "Hari libur nasional, acara kantor & ulang tahun"
                            ) {
                                CalendarWorkView()
                            }
                            rowDivider
                            serviceRow(
                                icon: "megaphone.fill",
                                tint: DS.danger,
                                bg: DS.dangerTint,
                                title: "Pengumuman",
                                subtitle: "Info penting dan pembaruan internal perusahaan"
                            ) {
                                AnnouncementsView()
                            }
                        }
                        .loewixCard(padding: 0)
                    }
                }
                .padding(.horizontal, DS.pagePadding)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .background(DS.canvas.ignoresSafeArea())
            .navigationTitle("Layanan")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private var featuredPair: some View {
        HStack(spacing: 12) {
            NavigationLink {
                PayslipView()
            } label: {
                featuredCard(
                    eyebrow: "KEUANGAN",
                    title: "Slip Gaji",
                    subtitle: "Rincian & potongan",
                    icon: "doc.text.fill",
                    topColor: Color(hex: 0x15BD7B),
                    bottomColor: Color(hex: 0x07895C),
                    shadowTint: Color(hex: 0x0FA968)
                )
            }
            .buttonStyle(.plain)

            NavigationLink {
                PerformanceView()
            } label: {
                featuredCard(
                    eyebrow: "EVALUASI",
                    title: "Kinerja Saya",
                    subtitle: "Skor & peringkat tim",
                    icon: "chart.bar.xaxis",
                    topColor: Color(hex: 0x2FA0FF),
                    bottomColor: Color(hex: 0x1271E5),
                    shadowTint: Color(hex: 0x1882F5)
                )
            }
            .buttonStyle(.plain)
        }
    }

    private func featuredCard(
        eyebrow: String,
        title: String,
        subtitle: String,
        icon: String,
        topColor: Color,
        bottomColor: Color,
        shadowTint: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Color.white.opacity(0.20)))
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Color.white.opacity(0.85))
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(eyebrow)
                    .font(.system(size: 9.5, weight: .heavy))
                    .tracking(1)
                    .foregroundStyle(Color.white.opacity(0.85))
                Text(title)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(Color.white.opacity(0.82))
                    .lineLimit(1)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ZStack {
                LinearGradient(colors: [topColor, bottomColor], startPoint: .topLeading, endPoint: .bottomTrailing)
                OpticalRingsPattern(color: .white, lineOpacity: 0.16, centerOffset: UnitPoint(x: 0.92, y: 0.15))
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: DS.radiusCard, style: .continuous))
        .shadow(
            color: colorScheme == .light ? shadowTint.opacity(0.22) : .clear,
            radius: 12, x: 0, y: 6
        )
    }

    private var rowDivider: some View {
        Divider().overlay(DS.border).padding(.leading, 68)
    }

    private func serviceRow<Dest: View>(
        icon: String,
        tint: Color,
        bg: Color,
        title: String,
        subtitle: String,
        @ViewBuilder destination: () -> Dest
    ) -> some View {
        NavigationLink(destination: destination) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(bg)
                        .frame(width: 42, height: 42)
                    Image(systemName: icon)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(tint)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(DS.ink)
                    Text(subtitle)
                        .font(.system(size: 12.5))
                        .foregroundStyle(DS.inkSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(DS.inkTertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
