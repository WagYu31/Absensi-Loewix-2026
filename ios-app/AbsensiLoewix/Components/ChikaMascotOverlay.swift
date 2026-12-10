import SwiftUI

enum ChikaMascotMode: Equatable {
    case offline
    case checkoutReminder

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

/// 120Hz Articulated 2D Skeletal Puppet of Chika Retno Sari:
/// True joint-based hip/knee/ankle/shoulder/elbow/bag-pendulum kinematics (zero choppy frame swaps!).
/// Struts smoothly from right -> center in Syahrini diva catwalk style, stops & delivers speech,
/// then turns 180° and struts smoothly back off to the right edge when dismissed.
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

    private let walkInDuration: TimeInterval = 1.85
    private let turnDuration: TimeInterval = 0.30
    private let walkOutDuration: TimeInterval = 1.55

    var body: some View {
        GeometryReader { geo in
            let screenW = geo.size.width

            ZStack {
                Color(hex: 0x0A1533, opacity: backdropVisible ? 0.48 : 0.0)
                    .ignoresSafeArea()
                    .onTapGesture {
                        startWalkOutAndDismiss()
                    }

                VStack(spacing: 0) {
                    Spacer(minLength: 20)

                    // Speech Bubble Card
                    speechBubbleCard
                        .padding(.horizontal, 22)
                        .scaleEffect(bubbleVisible ? 1.0 : 0.84, anchor: .bottom)
                        .offset(y: bubbleVisible ? 0 : 18)
                        .opacity(bubbleVisible ? 1.0 : 0.0)

                    SpeechTailTriangle()
                        .fill(DS.surface)
                        .frame(width: 22, height: 12)
                        .shadow(color: Color.black.opacity(0.08), radius: 4, y: 2)
                        .offset(x: 16, y: -1)
                        .opacity(bubbleVisible ? 1.0 : 0.0)

                    // Smooth 120Hz Skeletal Character Stage
                    TimelineView(.animation) { context in
                        let elapsed = max(0, context.date.timeIntervalSince(stageStartDate))
                        skeletalStage(elapsed: elapsed, screenWidth: screenW)
                    }
                    .padding(.top, 2)

                    Spacer(minLength: 14)
                }
            }
        }
        .onAppear {
            startWalkInSequence()
        }
    }

    // MARK: - Sequence Control

    private func startWalkInSequence() {
        stage = .walkingIn
        stageStartDate = Date()
        backdropVisible = false
        bubbleVisible = false
        textVisible = false

        withAnimation(.easeOut(duration: 0.35)) {
            backdropVisible = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + walkInDuration) {
            guard stage == .walkingIn else { return }
            Haptics.light()
            stage = .presenting
            stageStartDate = Date()

            withAnimation(.spring(response: 0.46, dampingFraction: 0.78)) {
                bubbleVisible = true
            }
            withAnimation(.easeOut(duration: 0.36).delay(0.12)) {
                textVisible = true
            }
        }
    }

    private func startWalkOutAndDismiss(completion: (() -> Void)? = nil) {
        guard stage != .walkingOut else { return }
        Haptics.light()

        withAnimation(.easeIn(duration: 0.18)) {
            bubbleVisible = false
            textVisible = false
        }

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

    // MARK: - Continuous 120Hz Kinematic Driver

    private func skeletalStage(elapsed t: TimeInterval, screenWidth: CGFloat) -> some View {
        let offscreenRightX = screenWidth * 0.72
        let stridePixels: CGFloat = 58.0 // 1 full leg half-cycle per 58pt traveled -> zero foot sliding!

        let posX: CGFloat
        let facingScaleX: CGFloat // +1 = facing left (entering), -1 = facing right (exiting)
        let walkBlend: Double     // 1 = full catwalk stride, 0 = poised diva stance
        let walkPhase: Double     // continuous radians driving legs, arms & bag
        let presentBlend: Double  // 0 -> 1 smoothly raising expressive hand / phone
        let pivotBounceY: CGFloat
        let showSparkles: Bool
        let showMoodBadge: Bool
        let nameTagOpacity: Double

        switch stage {
        case .walkingIn:
            let p = min(1.0, t / walkInDuration)
            // Silky cubic ease-out deceleration into center
            let ease = 1.0 - pow(1.0 - p, 2.3)
            let traveled = offscreenRightX * CGFloat(ease)
            posX = offscreenRightX - traveled
            facingScaleX = 1.0
            // Smoothly taper stride amplitude to 0 over the last 22% so her feet land naturally!
            walkBlend = p < 0.78 ? 1.0 : max(0.0, 1.0 - (p - 0.78) / 0.22)
            walkPhase = Double(traveled / stridePixels) * .pi
            presentBlend = p > 0.85 ? (p - 0.85) / 0.15 : 0.0
            pivotBounceY = 0
            showSparkles = true
            showMoodBadge = false
            nameTagOpacity = min(1.0, p * 2.2)

        case .presenting:
            posX = 0
            facingScaleX = 1.0
            walkBlend = 0.0
            walkPhase = 0.0
            presentBlend = min(1.0, t / 0.32)
            pivotBounceY = 0
            showSparkles = false
            showMoodBadge = true
            nameTagOpacity = 1.0

        case .walkingOut:
            if t < turnDuration {
                // Smooth 180° diva heel pivot from facing left (+1) -> facing right (-1)
                let tp = min(1.0, t / turnDuration)
                let smooth = tp * tp * (3.0 - 2.0 * tp)
                posX = 0
                // Smoothly pass through 0.08 width at midpoint so it looks like a crisp 3D turn!
                let rawScale = 1.0 - 2.0 * smooth
                facingScaleX = CGFloat(abs(rawScale) < 0.06 ? (rawScale >= 0 ? 0.06 : -0.06) : rawScale)
                walkBlend = max(0.0, (tp - 0.55) / 0.45) * 0.5
                walkPhase = tp * 1.2
                presentBlend = max(0.0, 1.0 - tp * 3.0)
                pivotBounceY = -CGFloat(sin(tp * .pi)) * 7.0
                showSparkles = true
                showMoodBadge = false
                nameTagOpacity = 1.0
            } else {
                let wt = t - turnDuration
                let p = min(1.0, wt / walkOutDuration)
                // Smooth ease-in-out catwalk strut back out to the right edge
                let ease = p * p * (3.0 - 2.0 * p)
                let traveled = offscreenRightX * CGFloat(ease)
                posX = traveled
                facingScaleX = -1.0
                walkBlend = min(1.0, 0.5 + p * 3.5)
                walkPhase = 1.2 + Double(traveled / stridePixels) * .pi
                presentBlend = 0.0
                pivotBounceY = 0
                showSparkles = true
                showMoodBadge = false
                nameTagOpacity = max(0.0, 1.0 - p * 1.4)
            }
        }

        // Playful cheeky wink in Reminder mode (and occasional cute wink in Offline presenting mode)
        let isWinking: Bool = {
            if stage == .presenting && mode == .checkoutReminder && presentBlend > 0.6 {
                return true
            }
            if stage == .presenting {
                let cycle = t.truncatingRemainder(dividingBy: 3.4)
                return cycle > 2.8 && cycle < 3.15
            }
            return false
        }()

        let floatY = sin(t * 2.8) * 4.5

        return ZStack(alignment: .bottom) {
            // Soft planted floor shadow tracking smoothly beneath her heels
            Ellipse()
                .fill(Color.black.opacity(0.30))
                .frame(width: 98, height: 14)
                .blur(radius: 3)
                .offset(x: posX, y: -22)

            // Trailing golden sparkles when strutting
            if showSparkles {
                let trailDir: CGFloat = facingScaleX >= 0 ? 1 : -1
                ZStack {
                    Image(systemName: "sparkle")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Color(hex: 0xFDE68A))
                        .scaleEffect(0.75 + 0.30 * abs(sin(t * 6.5)))
                        .offset(x: posX + trailDir * 64, y: -180 + sin(t * 5.5) * 9)

                    Image(systemName: "sparkle")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color(hex: 0xFEF3C7))
                        .scaleEffect(0.70 + 0.30 * abs(cos(t * 7.2)))
                        .offset(x: posX + trailDir * 88, y: -130 + cos(t * 5.0) * 9)

                    Image(systemName: "sparkles")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color(hex: 0xFBBF24))
                        .opacity(0.7 + 0.3 * sin(t * 8.0))
                        .offset(x: posX + trailDir * 72, y: -86 + sin(t * 6.8) * 7)
                }
            }

            // Contextual Wi-Fi / Alarm badge when presenting in center
            if showMoodBadge {
                ZStack {
                    ZStack {
                        Circle()
                            .fill(mode.badgeColor)
                            .frame(width: 38, height: 38)
                            .shadow(color: mode.badgeColor.opacity(0.45), radius: 8, y: 3)
                        Image(systemName: mode == .offline ? "wifi.slash" : "alarm.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    .offset(x: -82, y: -212 + floatY)
                    .rotationEffect(.degrees(sin(t * 3.0) * 7))

                    Image(systemName: "sparkle")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color(hex: 0xFDE68A))
                        .scaleEffect(0.85 + 0.25 * sin(t * 3.6))
                        .offset(x: 78, y: -190 - floatY * 0.8)
                }
                .transition(.opacity)
            }

            // 120Hz Articulated 2D Skeletal Rig of Chika Retno Sari
            ChikaSkeletalPuppet(
                mode: mode,
                walkPhase: walkPhase,
                walkBlend: walkBlend,
                presentBlend: presentBlend,
                idleTime: t,
                isWinking: isWinking
            )
            .scaleEffect(x: facingScaleX, y: 1.0, anchor: .center)
            .offset(x: posX, y: pivotBounceY - 22)
            .shadow(color: Color.black.opacity(0.22), radius: 12, y: 7)

            // Chic Luxury Gold-Trimmed Name Tag following cleanly beneath her
            chikaNameTag
                .offset(x: posX, y: 4)
                .opacity(nameTagOpacity)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 306)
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

// MARK: - Articulated 2D Skeletal Rig (120Hz Continuous Joint Kinematics)

private struct ChikaSkeletalPuppet: View {
    let mode: ChikaMascotMode
    let walkPhase: Double
    let walkBlend: Double
    let presentBlend: Double
    let idleTime: TimeInterval
    let isWinking: Bool

    // Sampled exact cartoon palette matching ChikaHead & ChikaGucciBag
    private let inkColor = Color(hex: 0x241D18)
    private let skinColor = Color(hex: 0xF0A877)
    private let creamColor = Color(hex: 0xFAF1E1)
    private let creamShadow = Color(hex: 0xE5D0B2)
    private let oliveColor = Color(hex: 0x998038)
    private let oliveDark = Color(hex: 0x7A6427)
    private let pantsFront = Color(hex: 0x2A2827)
    private let pantsBack = Color(hex: 0x1D1B1A)
    private let goldColor = Color(hex: 0xE7BE4D)

    var body: some View {
        // Double-frequency vertical runway bob (highest at mid-stride, lowest at heel-plant)
        let walkBobY = -CGFloat(abs(sin(walkPhase))) * 7.5 * CGFloat(walkBlend)
        let idleBreatheY = CGFloat(sin(idleTime * 2.6)) * 1.8 * CGFloat(1.0 - walkBlend)
        let bodyY = walkBobY + idleBreatheY

        // Signature Syahrini catwalk hip sway & shoulder roll
        let torsoRoll = sin(walkPhase) * 5.8 * walkBlend + sin(idleTime * 2.0) * 2.2 * (1.0 - walkBlend)
        let headCounterTilt = -torsoRoll * 0.42 + sin(walkPhase - 0.65) * 4.0 * walkBlend + (presentBlend * -3.5)

        // 2-Bone Leg Kinematics (180° opposite phase; CW(+) = forward-left, CCW(-) = natural human knee bend!)
        let frontHip = sin(walkPhase) * 26.0 * walkBlend + (8.0 * (1.0 - walkBlend))
        let frontKnee = -max(0.0, sin(walkPhase - 0.85)) * 42.0 * walkBlend + (-4.0 * (1.0 - walkBlend))
        let frontAnkle = -frontHip * 0.45 - frontKnee * 0.55

        let backPhase = walkPhase + .pi
        let backHip = sin(backPhase) * 26.0 * walkBlend + (-6.0 * (1.0 - walkBlend))
        let backKnee = -max(0.0, sin(backPhase - 0.85)) * 42.0 * walkBlend + (-10.0 * (1.0 - walkBlend))
        let backAnkle = -backHip * 0.45 - backKnee * 0.55

        // Back Arm (leading arm on left side -> raises finger or smartphone when presenting!)
        let walkBackShoulder = sin(backPhase) * 22.0 * walkBlend
        let walkBackElbow = 16.0 + max(0.0, sin(backPhase)) * 22.0 * walkBlend
        let presentBackShoulder = mode == .offline ? 52.0 : 46.0
        let presentBackElbow = mode == .offline ? 78.0 + sin(idleTime * 6.0) * 7.0 : 72.0 + sin(idleTime * 2.5) * 3.0
        let backShoulder = walkBackShoulder * (1.0 - presentBlend) + presentBackShoulder * presentBlend
        let backElbow = walkBackElbow * (1.0 - presentBlend) + presentBackElbow * presentBlend

        // Front Arm (right side carrying the luxury Gucci handbag with natural pendulum inertia!)
        let frontShoulder = sin(walkPhase) * 18.0 * walkBlend + (-14.0 * (1.0 - walkBlend))
        let frontElbow = 16.0 + max(0.0, sin(walkPhase)) * 18.0 * walkBlend + (22.0 * (1.0 - walkBlend))
        let bagPendulum = -(frontShoulder + frontElbow) * 0.85
            + sin(walkPhase - 0.95) * 14.0 * walkBlend
            + sin(idleTime * 2.1 - 0.5) * 4.5 * (1.0 - walkBlend)

        return ZStack {
            // 1. Back Arm (behind torso)
            backArmRig(
                shoulderDeg: backShoulder,
                elbowDeg: backElbow,
                showPhone: mode == .checkoutReminder && presentBlend > 0.35,
                showPointingFinger: mode == .offline && presentBlend > 0.35,
                propOpacity: presentBlend
            )
            .offset(x: -21, y: -15 + bodyY)

            // 2. Back Leg (darker shaded trouser for 3D depth)
            legRig(
                hipDeg: backHip,
                kneeDeg: backKnee,
                ankleDeg: backAnkle,
                pantsColor: pantsBack
            )
            .offset(x: -7, y: 38 + bodyY * 0.45)

            // 3. Front Leg
            legRig(
                hipDeg: frontHip,
                kneeDeg: frontKnee,
                ankleDeg: frontAnkle,
                pantsColor: pantsFront
            )
            .offset(x: 9, y: 38 + bodyY * 0.45)

            // 4. Tailored Olive Vest & Cream Blouse Torso
            chikaTorso
                .rotationEffect(.degrees(torsoRoll), anchor: .bottom)
                .offset(x: 0, y: 8 + bodyY)

            // 5. Real Cartoon Head (Black Hijab + Face + Designer Sunglasses)
            Image(isWinking ? "ChikaHeadWink" : "ChikaHead")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(height: 100)
                .rotationEffect(.degrees(headCounterTilt), anchor: .bottom)
                .offset(x: -1, y: -65 + bodyY)

            // 6. Front Arm + Hinged Swinging Luxury Gucci Handbag
            frontArmWithGucciBagRig(
                shoulderDeg: frontShoulder,
                elbowDeg: frontElbow,
                bagSwingDeg: bagPendulum
            )
            .offset(x: 20, y: -14 + bodyY)
        }
        .frame(width: 210, height: 276)
    }

    // MARK: - 2-Bone Leg Rig (Thigh -> Knee -> Calf -> High-Heel Shoe)

    private func legRig(hipDeg: Double, kneeDeg: Double, ankleDeg: Double, pantsColor: Color) -> some View {
        let thighLen: CGFloat = 46
        let calfLen: CGFloat = 45

        return ZStack(alignment: .top) {
            // Upper Thigh
            TaperedLimbShape(topWidth: 22, bottomWidth: 16)
                .fill(pantsColor)
                .overlay(TaperedLimbShape(topWidth: 22, bottomWidth: 16).stroke(inkColor, lineWidth: 2.0))
                .frame(width: 24, height: thighLen)

            // Lower Calf + Heel anchored directly at the knee joint!
            ZStack(alignment: .top) {
                // Tailored tapered pants leg
                TaperedLimbShape(topWidth: 16.5, bottomWidth: 12)
                    .fill(pantsColor)
                    .overlay(TaperedLimbShape(topWidth: 16.5, bottomWidth: 12).stroke(inkColor, lineWidth: 2.0))
                    .frame(width: 18, height: calfLen - 6)

                // Warm skin ankle peeking cleanly above the heel
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(skinColor)
                    .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(inkColor, lineWidth: 1.8))
                    .frame(width: 10, height: 11)
                    .offset(y: calfLen - 10)

                // Sleek Black Stiletto Heel Shoe pointing LEFT
                StilettoHeelShape()
                    .fill(Color(hex: 0x17171A))
                    .overlay(StilettoHeelShape().stroke(inkColor, lineWidth: 1.8))
                    .frame(width: 28, height: 15)
                    .rotationEffect(.degrees(ankleDeg), anchor: UnitPoint(x: 0.72, y: 0.25))
                    .offset(x: -7, y: calfLen - 3)
            }
            .rotationEffect(.degrees(kneeDeg), anchor: .top)
            .offset(y: thighLen - 4)
        }
        .rotationEffect(.degrees(hipDeg), anchor: .top)
    }

    // MARK: - Tailored Olive-Gold Vest & Cream Blouse Torso

    private var chikaTorso: some View {
        ZStack(alignment: .top) {
            // Cream blouse inner base
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [creamColor, creamShadow],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 48, height: 64)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(inkColor, lineWidth: 2.1)
                )

            // Center blouse placket seam
            Rectangle()
                .fill(inkColor.opacity(0.35))
                .frame(width: 1.4, height: 52)
                .offset(x: -2, y: 8)

            // Left Olive-Gold Vest Panel
            VestSideShape(isRight: false)
                .fill(
                    LinearGradient(
                        colors: [oliveColor, oliveDark],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(VestSideShape(isRight: false).stroke(inkColor, lineWidth: 2.0))
                .frame(width: 24, height: 68)
                .offset(x: -16, y: -1)

            // Right Olive-Gold Vest Panel
            VestSideShape(isRight: true)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0xAA9042), oliveColor],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(VestSideShape(isRight: true).stroke(inkColor, lineWidth: 2.0))
                .frame(width: 26, height: 68)
                .offset(x: 15, y: -1)

            // Subtle vest pocket welt & chic gold button
            RoundedRectangle(cornerRadius: 1.5)
                .fill(inkColor.opacity(0.45))
                .frame(width: 11, height: 2.2)
                .offset(x: 14, y: 47)

            Circle()
                .fill(goldColor)
                .overlay(Circle().stroke(inkColor, lineWidth: 1.3))
                .frame(width: 6.5, height: 6.5)
                .offset(x: 5, y: 36)
        }
        .frame(width: 56, height: 70)
    }

    // MARK: - Back Arm Rig (Swinging during walk -> Expressive Finger / Smartphone on Stop)

    private func backArmRig(
        shoulderDeg: Double,
        elbowDeg: Double,
        showPhone: Bool,
        showPointingFinger: Bool,
        propOpacity: Double
    ) -> some View {
        let upperLen: CGFloat = 31
        let foreLen: CGFloat = 28

        return ZStack(alignment: .top) {
            // Upper cream sleeve
            TaperedLimbShape(topWidth: 15, bottomWidth: 13)
                .fill(creamColor)
                .overlay(TaperedLimbShape(topWidth: 15, bottomWidth: 13).stroke(inkColor, lineWidth: 2.0))
                .frame(width: 16, height: upperLen)

            // Forearm + Hand anchored at elbow
            ZStack(alignment: .top) {
                TaperedLimbShape(topWidth: 13, bottomWidth: 11)
                    .fill(creamColor)
                    .overlay(TaperedLimbShape(topWidth: 13, bottomWidth: 11).stroke(inkColor, lineWidth: 2.0))
                    .frame(width: 14, height: foreLen - 6)

                // Gold bangle bracelet
                RoundedRectangle(cornerRadius: 2)
                    .fill(goldColor)
                    .overlay(RoundedRectangle(cornerRadius: 2).stroke(inkColor, lineWidth: 1.2))
                    .frame(width: 12, height: 4)
                    .offset(y: foreLen - 8)

                // Cute cartoon hand (or holding sleek smartphone / pointing finger!)
                ZStack {
                    if showPhone {
                        // Sleek Cartoon iPhone held neatly in hand
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(Color(hex: 0x334155))
                            .frame(width: 19, height: 32)
                            .overlay(
                                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                    .fill(
                                        LinearGradient(
                                            colors: [Color(hex: 0xE0F2FE), Color(hex: 0xBAE6FD)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .padding(2.5)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .stroke(inkColor, lineWidth: 1.7)
                            )
                            .rotationEffect(.degrees(12))
                            .offset(x: -5, y: 12)
                            .opacity(propOpacity)
                    }

                    Circle()
                        .fill(skinColor)
                        .overlay(Circle().stroke(inkColor, lineWidth: 1.7))
                        .frame(width: 12, height: 12)
                        .offset(y: 4)

                    if showPointingFinger {
                        Capsule()
                            .fill(skinColor)
                            .overlay(Capsule().stroke(inkColor, lineWidth: 1.5))
                            .frame(width: 4.5, height: 13)
                            .rotationEffect(.degrees(16))
                            .offset(x: -3, y: 11)
                            .opacity(propOpacity)
                    }
                }
                .offset(y: foreLen - 5)
            }
            .rotationEffect(.degrees(elbowDeg), anchor: .top)
            .offset(y: upperLen - 4)
        }
        .rotationEffect(.degrees(shoulderDeg), anchor: .top)
    }

    // MARK: - Front Arm Rig + Real Hinged Swinging Gucci Handbag

    private func frontArmWithGucciBagRig(shoulderDeg: Double, elbowDeg: Double, bagSwingDeg: Double) -> some View {
        let upperLen: CGFloat = 31
        let foreLen: CGFloat = 29

        return ZStack(alignment: .top) {
            // Upper cream sleeve
            TaperedLimbShape(topWidth: 16, bottomWidth: 13.5)
                .fill(creamColor)
                .overlay(TaperedLimbShape(topWidth: 16, bottomWidth: 13.5).stroke(inkColor, lineWidth: 2.0))
                .frame(width: 17, height: upperLen)

            // Forearm + Wrist Watch + Hinged Gucci Bag
            ZStack(alignment: .top) {
                TaperedLimbShape(topWidth: 13.5, bottomWidth: 11)
                    .fill(creamColor)
                    .overlay(TaperedLimbShape(topWidth: 13.5, bottomWidth: 11).stroke(inkColor, lineWidth: 2.0))
                    .frame(width: 15, height: foreLen - 6)

                // Chic Gold Watch on wrist
                ZStack {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(goldColor)
                        .overlay(RoundedRectangle(cornerRadius: 2).stroke(inkColor, lineWidth: 1.2))
                        .frame(width: 12.5, height: 4.5)
                    Circle()
                        .fill(Color(hex: 0xFFFBEB))
                        .overlay(Circle().stroke(goldColor, lineWidth: 1.4))
                        .frame(width: 7, height: 7)
                }
                .offset(y: foreLen - 7)

                // Real High-Res Gucci Monogram Handbag (with hand grip) swinging smoothly on pendulum hinge!
                Image("ChikaGucciBag")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(height: 64)
                    .rotationEffect(.degrees(bagSwingDeg), anchor: UnitPoint(x: 0.42, y: 0.06))
                    .offset(x: 7, y: foreLen - 5)
            }
            .rotationEffect(.degrees(elbowDeg), anchor: .top)
            .offset(y: upperLen - 4)
        }
        .rotationEffect(.degrees(shoulderDeg), anchor: .top)
    }
}

// MARK: - Clean Articulated Cartoon Vector Limb Shapes

private struct TaperedLimbShape: Shape {
    let topWidth: CGFloat
    let bottomWidth: CGFloat

    func path(in rect: CGRect) -> Path {
        let cx = rect.midX
        let tr = topWidth * 0.5
        let br = bottomWidth * 0.5
        var p = Path()
        p.move(to: CGPoint(x: cx - tr, y: rect.minY + tr * 0.45))
        p.addQuadCurve(to: CGPoint(x: cx + tr, y: rect.minY + tr * 0.45), control: CGPoint(x: cx, y: rect.minY - tr * 0.35))
        p.addLine(to: CGPoint(x: cx + br, y: rect.maxY - br * 0.4))
        p.addQuadCurve(to: CGPoint(x: cx - br, y: rect.maxY - br * 0.4), control: CGPoint(x: cx, y: rect.maxY + br * 0.25))
        p.closeSubpath()
        return p
    }
}

private struct StilettoHeelShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        // Pointed toe on left, arch in middle, sleek stiletto heel on right
        p.move(to: CGPoint(x: rect.minX + 1, y: rect.maxY - 2))
        p.addQuadCurve(
            to: CGPoint(x: rect.minX + rect.width * 0.44, y: rect.minY + 3),
            control: CGPoint(x: rect.minX + rect.width * 0.14, y: rect.minY + 4)
        )
        p.addQuadCurve(
            to: CGPoint(x: rect.maxX - 6, y: rect.minY + 1),
            control: CGPoint(x: rect.minX + rect.width * 0.62, y: rect.minY + 9)
        )
        p.addLine(to: CGPoint(x: rect.maxX - 1, y: rect.minY + 4))
        // Stiletto heel stem
        p.addLine(to: CGPoint(x: rect.maxX - 2, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX - 6, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX - 7, y: rect.maxY - 6))
        // Under-arch curve to ball of foot
        p.addQuadCurve(
            to: CGPoint(x: rect.minX + rect.width * 0.40, y: rect.maxY),
            control: CGPoint(x: rect.minX + rect.width * 0.62, y: rect.maxY - 7)
        )
        p.addLine(to: CGPoint(x: rect.minX + 3, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

private struct VestSideShape: Shape {
    let isRight: Bool

    func path(in rect: CGRect) -> Path {
        var p = Path()
        if isRight {
            p.move(to: CGPoint(x: rect.minX + 5, y: rect.minY + 2))
            p.addLine(to: CGPoint(x: rect.maxX - 4, y: rect.minY + 4))
            p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY - 3), control: CGPoint(x: rect.maxX + 2, y: rect.midY))
            p.addLine(to: CGPoint(x: rect.minX + 2, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.minX, y: rect.midY + 4))
            p.closeSubpath()
        } else {
            p.move(to: CGPoint(x: rect.maxX - 5, y: rect.minY + 2))
            p.addLine(to: CGPoint(x: rect.minX + 4, y: rect.minY + 4))
            p.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - 3), control: CGPoint(x: rect.minX - 2, y: rect.midY))
            p.addLine(to: CGPoint(x: rect.maxX - 2, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY + 4))
            p.closeSubpath()
        }
        return p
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
