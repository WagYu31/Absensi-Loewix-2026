import SwiftUI

enum ChikaMascotMode: Equatable {
    case offline
    case checkoutReminder

    var imageName: String {
        switch self {
        case .offline: return "ChikaMascotOffline"
        case .checkoutReminder: return "ChikaMascotReminder"
        }
    }

    var roleTag: String {
        switch self {
        case .offline: return "PERINGATAN JARINGAN"
        case .checkoutReminder: return "PENGINGAT PRESENSI"
        }
    }

    var headline: String {
        switch self {
        case .offline:
            return "Eits, Sinyalnya Lagi Ngambek Nih!"
        case .checkoutReminder:
            return "Hayo, Jangan Kabur Dulu Bestie!"
        }
    }

    var message: String {
        switch self {
        case .offline:
            return "Internet kamu lagi putus atau kurang stabil nih. Cek Wi-Fi atau paket data dulu ya biar presensi kamu aman dan nggak gagal kebaca."
        case .checkoutReminder:
            return "Udah waktunya pulang nih, tapi kamu belum Absen Pulang lho. Yuk absen dulu sebelum cabut biar kehadiran hari ini lengkap dan dompet tetap aman~"
        }
    }

    var primaryButtonTitle: String {
        switch self {
        case .offline: return "Coba Hubungkan Lagi"
        case .checkoutReminder: return "Absen Pulang Sekarang"
        }
    }

    var primaryIcon: String {
        switch self {
        case .offline: return "wifi.exclamationmark"
        case .checkoutReminder: return "camera.viewfinder"
        }
    }

    var secondaryButtonTitle: String {
        switch self {
        case .offline: return "Tutup"
        case .checkoutReminder: return "Ingatkan Nanti"
        }
    }

    var badgeColor: Color {
        switch self {
        case .offline: return DS.danger
        case .checkoutReminder: return DS.cerulean
        }
    }

    var badgeBg: Color {
        switch self {
        case .offline: return DS.dangerTint
        case .checkoutReminder: return DS.ceruleanTint
        }
    }
}

/// Smooth 120Hz animated Chika Retno Sari mascot overlay (catwalk entrance, organic idle motion,
/// metallic gold name tag, and kinetic speech bubble).
struct ChikaMascotOverlay: View {
    let mode: ChikaMascotMode
    var onPrimaryAction: () -> Void
    var onDismiss: () -> Void

    @State private var appeared = false
    @State private var bubbleVisible = false
    @State private var textVisible = false
    @State private var startDate = Date()

    var body: some View {
        ZStack {
            // Translucent dim veil so the active page stays subtly visible behind
            Color(hex: 0x0A1533, opacity: appeared ? 0.50 : 0.0)
                .ignoresSafeArea()
                .onTapGesture {
                    dismissSmoothly()
                }

            VStack(spacing: 0) {
                Spacer(minLength: 24)

                // Speech Bubble Card floating cleanly above Chika
                speechBubbleCard
                    .padding(.horizontal, 22)
                    .scaleEffect(bubbleVisible ? 1.0 : 0.86, anchor: .bottom)
                    .offset(y: bubbleVisible ? 0 : 18)
                    .opacity(bubbleVisible ? 1.0 : 0.0)

                // Pointed speech tail pointing cleanly down toward Chika
                SpeechTailTriangle()
                    .fill(DS.surface)
                    .frame(width: 22, height: 12)
                    .shadow(color: Color.black.opacity(0.08), radius: 4, y: 2)
                    .offset(x: 18, y: -1)
                    .opacity(bubbleVisible ? 1.0 : 0.0)

                // Smooth 120Hz Animated Chika Retno Sari Character + Gold Name Tag
                TimelineView(.animation) { context in
                    let t = max(0, context.date.timeIntervalSince(startDate))
                    animatedCharacterStage(elapsed: t)
                }
                .offset(x: appeared ? 0 : 180)
                .opacity(appeared ? 1.0 : 0.0)
                .padding(.top, 2)

                Spacer(minLength: 16)
            }
        }
        .onAppear {
            startDate = Date()
            withAnimation(.spring(response: 0.62, dampingFraction: 0.78)) {
                appeared = true
            }
            withAnimation(.spring(response: 0.52, dampingFraction: 0.80).delay(0.16)) {
                bubbleVisible = true
            }
            withAnimation(.easeOut(duration: 0.40).delay(0.28)) {
                textVisible = true
            }
        }
    }

    // MARK: - Animated Character + Name Tag Stage

    private func animatedCharacterStage(elapsed t: TimeInterval) -> some View {
        // Catwalk entrance bounce during the first 0.65s, blending seamlessly into silky idle motion
        let walkEnv = max(0.0, 1.0 - t / 0.65)
        let walkBounce = -abs(sin(t * 10.5)) * 11.0 * walkEnv
        let walkTilt = sin(t * 10.5) * 4.5 * walkEnv

        // Smooth continuous 120Hz organic idle motion (breathing, sassy hip sway, slight 3D turn)
        let breatheY = 1.0 + 0.016 * sin(t * 2.5)
        let breatheX = 1.0 - 0.010 * sin(t * 2.5)
        let sassyTilt = sin(t * 1.9) * 2.4 + walkTilt
        let subtle3DTurn = sin(t * 1.25) * 5.0
        let floatAccentY = sin(t * 2.8) * 5.0

        return ZStack(alignment: .bottom) {
            // Soft planted floor shadow beneath her heels
            Ellipse()
                .fill(Color.black.opacity(0.32))
                .frame(width: 118, height: 15)
                .blur(radius: 3)
                .offset(y: -20)

            // Floating contextual mood badge & chic sparkles drifting softly beside her
            ZStack {
                // Mood indicator pill (Wi-Fi slash / Alarm clock)
                ZStack {
                    Circle()
                        .fill(mode.badgeColor)
                        .frame(width: 40, height: 40)
                        .shadow(color: mode.badgeColor.opacity(0.45), radius: 8, y: 3)
                    Image(systemName: mode == .offline ? "wifi.slash" : "alarm.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                }
                .offset(x: -78, y: -215 + floatAccentY)
                .rotationEffect(.degrees(sin(t * 3.2) * 8))

                // Delicate golden luxury sparkles around her handbag & sunglasses
                Image(systemName: "sparkle")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color(hex: 0xFDE68A))
                    .scaleEffect(0.85 + 0.25 * sin(t * 3.6))
                    .offset(x: 78, y: -195 - floatAccentY * 0.8)

                Image(systemName: "sparkle")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color(hex: 0xFEF3C7))
                    .scaleEffect(0.8 + 0.25 * cos(t * 4.1))
                    .offset(x: 84, y: -118 + floatAccentY * 0.6)
            }

            // Chika Retno Sari Cartoon Character (anchored at bottom so heels stay planted smoothly)
            Image(mode.imageName)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(height: 274)
                .scaleEffect(x: breatheX, y: breatheY, anchor: .bottom)
                .rotationEffect(.degrees(sassyTilt), anchor: .bottom)
                .rotation3DEffect(.degrees(subtle3DTurn), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
                .offset(y: walkBounce - 22)
                .shadow(color: Color.black.opacity(0.24), radius: 14, y: 8)

            // Chic Luxury Gold-Trimmed Name Tag: "Chika Retno Sari"
            chikaNameTag
                .offset(y: 4)
        }
        .frame(height: 300)
    }

    private var chikaNameTag: some View {
        let goldGradient = LinearGradient(
            colors: [Color(hex: 0xFEF3C7), Color(hex: 0xE5B94C), Color(hex: 0xC6921E)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )

        return HStack(spacing: 7) {
            Image(systemName: "sparkles")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Color(hex: 0xFDE68A))

            Text("Chika Retno Sari")
                .font(.system(size: 13.5, weight: .bold))
                .tracking(0.2)
                .foregroundStyle(.white)

            Text("HR")
                .font(.system(size: 9.5, weight: .heavy))
                .tracking(0.8)
                .foregroundStyle(Color(hex: 0x1F1607))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Capsule().fill(goldGradient))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x1B1D24), Color(hex: 0x0E1015)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            Capsule()
                .strokeBorder(goldGradient, lineWidth: 1.2)
        )
        .shadow(color: Color.black.opacity(0.35), radius: 10, y: 4)
    }

    // MARK: - Speech Bubble Card

    private var speechBubbleCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(mode.badgeColor)
                        .frame(width: 6.5, height: 6.5)
                    Text(mode.roleTag)
                        .font(.system(size: 10, weight: .heavy))
                        .tracking(0.9)
                        .foregroundStyle(mode.badgeColor)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(Capsule().fill(mode.badgeBg))

                Spacer()

                Button {
                    dismissSmoothly()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(DS.inkTertiary)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(DS.surfaceMuted))
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(mode.headline)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(DS.ink)
                    .offset(y: textVisible ? 0 : 12)
                    .blur(radius: textVisible ? 0 : 4)
                    .opacity(textVisible ? 1 : 0)

                Text(mode.message)
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundStyle(DS.inkSecondary)
                    .lineSpacing(3.5)
                    .fixedSize(horizontal: false, vertical: true)
                    .offset(y: textVisible ? 0 : 10)
                    .opacity(textVisible ? 1 : 0)
            }

            HStack(spacing: 10) {
                Button {
                    Haptics.medium()
                    onPrimaryAction()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: mode.primaryIcon)
                            .font(.system(size: 13, weight: .bold))
                        Text(mode.primaryButtonTitle)
                            .font(.system(size: 13.5, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: mode == .offline
                                        ? [Color(hex: 0xF43F5E), Color(hex: 0xDC2626)]
                                        : [Color(hex: 0x2FA0FF), Color(hex: 0x1277EB)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    )
                }
                .buttonStyle(.plain)

                Button {
                    dismissSmoothly()
                } label: {
                    Text(mode.secondaryButtonTitle)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(DS.inkSecondary)
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                        .background(Capsule().fill(DS.surfaceMuted))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 2)
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(DS.surface)
                .shadow(color: Color(hex: 0x0A1533, opacity: 0.22), radius: 22, y: 10)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(DS.border, lineWidth: 0.9)
        )
    }

    private func dismissSmoothly() {
        Haptics.light()
        withAnimation(.easeIn(duration: 0.20)) {
            appeared = false
            bubbleVisible = false
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            onDismiss()
        }
    }
}

private struct SpeechTailTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
