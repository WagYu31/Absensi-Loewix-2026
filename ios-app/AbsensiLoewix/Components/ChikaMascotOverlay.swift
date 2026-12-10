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

private enum ChikaStage: Equatable {
    case walkingIn
    case presenting
    case walkingOut
}

/// Animated Chika Retno Sari mascot with 3-frame diva catwalk walk cycle:
/// Struts in from the right edge -> pivots into center pose with speech bubble ->
/// turns around and struts gracefully back out to the right when dismissed.
struct ChikaMascotOverlay: View {
    let mode: ChikaMascotMode
    var shouldExitOnPrimary: Bool = true
    var onPrimaryAction: () -> Void
    var onDismiss: () -> Void

    @State private var stage: ChikaStage = .walkingIn
    @State private var stageStartDate = Date()
    @State private var backdropVisible = false
    @State private var bubbleVisible = false
    @State private var textVisible = false

    private let walkFrames = ["ChikaWalk1", "ChikaWalk2", "ChikaWalk3", "ChikaWalk2"]
    private let walkInDuration: TimeInterval = 1.55
    private let turnDuration: TimeInterval = 0.24
    private let walkOutDuration: TimeInterval = 1.35

    var body: some View {
        GeometryReader { geo in
            let screenW = geo.size.width

            ZStack {
                // Translucent dim veil so underlying screen remains clearly recognizable
                Color(hex: 0x0A1533, opacity: backdropVisible ? 0.50 : 0.0)
                    .ignoresSafeArea()
                    .onTapGesture {
                        startWalkOutAndDismiss()
                    }

                VStack(spacing: 0) {
                    Spacer(minLength: 24)

                    // Speech Bubble (appears once Chika arrives in center, closes before she turns around)
                    speechBubbleCard
                        .padding(.horizontal, 22)
                        .scaleEffect(bubbleVisible ? 1.0 : 0.84, anchor: .bottom)
                        .offset(y: bubbleVisible ? 0 : 18)
                        .opacity(bubbleVisible ? 1.0 : 0.0)

                    SpeechTailTriangle()
                        .fill(DS.surface)
                        .frame(width: 22, height: 12)
                        .shadow(color: Color.black.opacity(0.08), radius: 4, y: 2)
                        .offset(x: 18, y: -1)
                        .opacity(bubbleVisible ? 1.0 : 0.0)

                    // Continuous 120Hz Catwalk Character Stage
                    TimelineView(.animation) { context in
                        let elapsed = max(0, context.date.timeIntervalSince(stageStartDate))
                        catwalkCharacterView(elapsed: elapsed, screenWidth: screenW)
                    }
                    .padding(.top, 2)

                    Spacer(minLength: 16)
                }
            }
        }
        .onAppear {
            startWalkInSequence()
        }
    }

    // MARK: - 3-Act Syahrini Catwalk Choreography

    private func startWalkInSequence() {
        stage = .walkingIn
        stageStartDate = Date()
        backdropVisible = false
        bubbleVisible = false
        textVisible = false

        withAnimation(.easeOut(duration: 0.35)) {
            backdropVisible = true
        }

        // Switch from catwalk stride into center diva pose as she reaches center
        DispatchQueue.main.asyncAfter(deadline: .now() + walkInDuration) {
            guard stage == .walkingIn else { return }
            Haptics.light()
            stage = .presenting
            stageStartDate = Date()

            withAnimation(.spring(response: 0.48, dampingFraction: 0.78)) {
                bubbleVisible = true
            }
            withAnimation(.easeOut(duration: 0.36).delay(0.14)) {
                textVisible = true
            }
        }
    }

    private func startWalkOutAndDismiss(completion: (() -> Void)? = nil) {
        guard stage != .walkingOut else { return }
        Haptics.light()

        // Step 1: Close speech bubble cleanly
        withAnimation(.easeIn(duration: 0.18)) {
            bubbleVisible = false
            textVisible = false
        }

        // Step 2: Turn around to face right & strut gracefully back off the right edge!
        stage = .walkingOut
        stageStartDate = Date()

        let totalExit = turnDuration + walkOutDuration
        DispatchQueue.main.asyncAfter(deadline: .now() + totalExit - 0.25) {
            withAnimation(.easeOut(duration: 0.25)) {
                backdropVisible = false
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + totalExit) {
            if let completion {
                completion()
            } else {
                onDismiss()
            }
        }
    }

    private func catwalkCharacterView(elapsed t: TimeInterval, screenWidth: CGFloat) -> some View {
        let offscreenRightX = screenWidth * 0.76
        let stepInterval: TimeInterval = 0.155

        let spriteName: String
        let posX: CGFloat
        let facingMultiplier: CGFloat // +1 = facing left (natural walk frames), -1 = mirrored facing right
        let bounceY: CGFloat
        let catwalkRoll: Double
        let hipTwistY: Double
        let scaleX: CGFloat
        let scaleY: CGFloat
        let showSparkleTrail: Bool
        let showMoodBadge: Bool
        let nameTagOpacity: Double

        switch stage {
        case .walkingIn:
            let p = min(1.0, t / walkInDuration)
            // Smooth diva deceleration into center
            let ease = 1.0 - pow(1.0 - p, 2.2)
            posX = offscreenRightX * CGFloat(1.0 - ease)
            facingMultiplier = 1.0

            let stepIndex = Int(floor(t / stepInterval)) % walkFrames.count
            spriteName = walkFrames[stepIndex]

            let stepPhase = (t / stepInterval) * .pi
            // Dramatic Syahrini high-heel strut bounce, hip sway & runway shoulder twist
            let strideFade = min(1.0, (1.0 - p) * 5.0)
            bounceY = -abs(sin(stepPhase)) * 13.0 * strideFade
            catwalkRoll = sin(stepPhase) * 6.8 * strideFade
            hipTwistY = sin(stepPhase) * 15.0 * strideFade
            let plantSquash = max(0, cos(stepPhase * 2)) * 0.032 * strideFade
            scaleX = 1.0 + plantSquash
            scaleY = 1.0 - plantSquash
            showSparkleTrail = true
            showMoodBadge = false
            nameTagOpacity = min(1.0, p * 2.2)

        case .presenting:
            posX = 0
            facingMultiplier = 1.0
            spriteName = mode.imageName

            // Subtle stop-pivot settle into center pose + living diva idle sway
            let settle = max(0.0, 1.0 - t / 0.35)
            bounceY = -sin(settle * .pi) * 6.0
            catwalkRoll = sin(t * 2.1) * 2.5 - settle * 4.0
            hipTwistY = sin(t * 1.35) * 6.0 - settle * 24.0
            scaleY = 1.0 + 0.016 * sin(t * 2.6)
            scaleX = 1.0 - 0.010 * sin(t * 2.6)
            showSparkleTrail = false
            showMoodBadge = true
            nameTagOpacity = 1.0

        case .walkingOut:
            if t < turnDuration {
                // Quick sassy diva 180° spin-around on heels before walking right!
                let tp = min(1.0, t / turnDuration)
                posX = 0
                spriteName = tp < 0.45 ? mode.imageName : walkFrames[0]
                facingMultiplier = tp < 0.45 ? 1.0 : -1.0
                bounceY = -sin(tp * .pi) * 11.0
                catwalkRoll = sin(tp * .pi) * 7.5
                hipTwistY = tp < 0.45 ? Double(tp / 0.45) * 85.0 : Double(1.0 - (tp - 0.45) / 0.55) * -85.0
                scaleX = 1.0
                scaleY = 1.0
                showSparkleTrail = true
                showMoodBadge = false
                nameTagOpacity = 1.0
            } else {
                // Strutting back out to the right edge ("Balik Cantik"!)
                let wt = t - turnDuration
                let p = min(1.0, wt / walkOutDuration)
                // Smooth ease-in acceleration off screen right
                let ease = p * p * (3.0 - 2.0 * p)
                posX = offscreenRightX * CGFloat(ease)
                facingMultiplier = -1.0

                let stepIndex = Int(floor(wt / stepInterval)) % walkFrames.count
                spriteName = walkFrames[stepIndex]

                let stepPhase = (wt / stepInterval) * .pi
                bounceY = -abs(sin(stepPhase)) * 13.5
                catwalkRoll = -sin(stepPhase) * 7.2
                hipTwistY = -sin(stepPhase) * 15.0
                let plantSquash = max(0, cos(stepPhase * 2)) * 0.032
                scaleX = 1.0 + plantSquash
                scaleY = 1.0 - plantSquash
                showSparkleTrail = true
                showMoodBadge = false
                nameTagOpacity = max(0.0, 1.0 - p * 1.4)
            }
        }

        let floatAccentY = sin(t * 2.8) * 5.0

        return ZStack(alignment: .bottom) {
            // Soft ground shadow moving right beneath her heels
            Ellipse()
                .fill(Color.black.opacity(0.32))
                .frame(width: 112, height: 14)
                .blur(radius: 3)
                .offset(x: posX, y: -20)

            // Trailing diva golden sparkles fluttering behind her while strutting
            if showSparkleTrail {
                let trailDir: CGFloat = facingMultiplier // trailing behind her back (+right when walking left, -left when walking right)
                ZStack {
                    Image(systemName: "sparkle")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Color(hex: 0xFDE68A))
                        .scaleEffect(0.75 + 0.35 * abs(sin(t * 7.0)))
                        .offset(x: posX + trailDir * 68, y: -185 + sin(t * 6.0) * 10)

                    Image(systemName: "sparkle")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color(hex: 0xFEF3C7))
                        .scaleEffect(0.7 + 0.35 * abs(cos(t * 8.0)))
                        .offset(x: posX + trailDir * 94, y: -135 + cos(t * 5.5) * 10)

                    Image(systemName: "sparkles")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color(hex: 0xFBBF24))
                        .opacity(0.7 + 0.3 * sin(t * 9.0))
                        .offset(x: posX + trailDir * 78, y: -88 + sin(t * 7.5) * 8)
                }
            }

            // Contextual Wi-Fi / Alarm badge & delicate sparkles when she pauses in center
            if showMoodBadge {
                ZStack {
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
                .transition(.opacity)
            }

            // Animated Chika Character Sprite (moving legs + diva sway + mirror flip on walk-out)
            Image(spriteName)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(height: 274)
                .scaleEffect(x: facingMultiplier * scaleX, y: scaleY, anchor: .bottom)
                .rotationEffect(.degrees(catwalkRoll), anchor: .bottom)
                .rotation3DEffect(.degrees(hipTwistY), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
                .offset(x: posX, y: bounceY - 22)
                .shadow(color: Color.black.opacity(0.24), radius: 14, y: 8)

            // Chic Luxury Gold-Trimmed Name Tag following cleanly beneath her
            chikaNameTag
                .offset(x: posX, y: 4)
                .opacity(nameTagOpacity)
        }
        .frame(maxWidth: .infinity)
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
                    startWalkOutAndDismiss()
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
                    if shouldExitOnPrimary {
                        startWalkOutAndDismiss(completion: onPrimaryAction)
                    } else {
                        onPrimaryAction()
                    }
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
                    startWalkOutAndDismiss()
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
