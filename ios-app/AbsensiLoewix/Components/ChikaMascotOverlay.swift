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

/// 120Hz Live2D-Style Articulated Rig of Chika Retno Sari using 100% original illustrated artwork
/// (Gambar 1 for Checkout Reminder, Gambar 2 for Offline Alert) + GPU Metal knee-bend mesh shader.
/// Enters strutting smoothly right -> center in Syahrini catwalk style, settles right into her iconic
/// full-body illustration with lively Live2D idle motion, then pivots 180° and struts back off right.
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

    private let walkInDuration: TimeInterval = 1.90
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
                    Spacer(minLength: 18)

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
                        .offset(x: 14, y: -1)
                        .opacity(bubbleVisible ? 1.0 : 0.0)

                    // Smooth 120Hz Live2D Character Stage
                    TimelineView(.animation) { context in
                        let elapsed = max(0, context.date.timeIntervalSince(stageStartDate))
                        live2DStage(elapsed: elapsed, screenWidth: screenW)
                    }
                    .padding(.top, 2)

                    Spacer(minLength: 12)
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

    // MARK: - Continuous 120Hz Stage Driver

    private func live2DStage(elapsed t: TimeInterval, screenWidth: CGFloat) -> some View {
        let offscreenRightX = screenWidth * 0.72
        let stridePixels: CGFloat = 62.0 // Foot-locked stride wavelength

        let posX: CGFloat
        let facingScaleX: CGFloat // +1 = facing left (entering & presenting), -1 = facing right (exiting)
        let walkBlend: Double     // 1 = full catwalk stride, 0 = poised original Gambar 1/2 idle
        let walkPhase: Double     // continuous radians driving legs, knee bend, arms & Gucci bag
        let pivotBounceY: CGFloat
        let showSparkles: Bool
        let showMoodBadge: Bool
        let nameTagOpacity: Double

        switch stage {
        case .walkingIn:
            let p = min(1.0, t / walkInDuration)
            let ease = 1.0 - pow(1.0 - p, 2.3)
            let traveled = offscreenRightX * CGFloat(ease)
            posX = offscreenRightX - traveled
            facingScaleX = 1.0
            // Smoothly taper stride to 0 over the final 24% so she glides right into her iconic pose
            walkBlend = p < 0.76 ? 1.0 : max(0.0, 1.0 - (p - 0.76) / 0.24)
            walkPhase = Double(traveled / stridePixels) * .pi
            pivotBounceY = 0
            showSparkles = true
            showMoodBadge = false
            nameTagOpacity = min(1.0, p * 2.2)

        case .presenting:
            posX = 0
            facingScaleX = 1.0
            walkBlend = 0.0
            walkPhase = 0.0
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
                let rawScale = 1.0 - 2.0 * smooth
                facingScaleX = CGFloat(abs(rawScale) < 0.06 ? (rawScale >= 0 ? 0.06 : -0.06) : rawScale)
                walkBlend = max(0.0, (tp - 0.50) / 0.50) * 0.55
                walkPhase = tp * 1.15
                pivotBounceY = -CGFloat(sin(tp * .pi)) * 7.0
                showSparkles = true
                showMoodBadge = false
                nameTagOpacity = 1.0
            } else {
                let wt = t - turnDuration
                let p = min(1.0, wt / walkOutDuration)
                let ease = p * p * (3.0 - 2.0 * p)
                let traveled = offscreenRightX * CGFloat(ease)
                posX = traveled
                facingScaleX = -1.0
                walkBlend = min(1.0, 0.55 + p * 3.2)
                walkPhase = 1.15 + Double(traveled / stridePixels) * .pi
                pivotBounceY = 0
                showSparkles = true
                showMoodBadge = false
                nameTagOpacity = max(0.0, 1.0 - p * 1.4)
            }
        }

        let floatY = sin(t * 2.8) * 4.5
        let runwayTwistDeg = sin(walkPhase) * 6.5 * walkBlend

        return ZStack(alignment: .bottom) {
            // Soft planted floor shadow tracking smoothly beneath her heels
            Ellipse()
                .fill(Color.black.opacity(0.30))
                .frame(width: 96, height: 14)
                .blur(radius: 3)
                .offset(x: posX, y: -22)

            // Trailing golden sparkles while strutting
            if showSparkles {
                let trailDir: CGFloat = facingScaleX >= 0 ? 1 : -1
                ZStack {
                    Image(systemName: "sparkle")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Color(hex: 0xFDE68A))
                        .scaleEffect(0.75 + 0.30 * abs(sin(t * 6.5)))
                        .offset(x: posX + trailDir * 66, y: -190 + sin(t * 5.5) * 9)

                    Image(systemName: "sparkle")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color(hex: 0xFEF3C7))
                        .scaleEffect(0.70 + 0.30 * abs(cos(t * 7.2)))
                        .offset(x: posX + trailDir * 88, y: -135 + cos(t * 5.0) * 9)

                    Image(systemName: "sparkles")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color(hex: 0xFBBF24))
                        .opacity(0.7 + 0.3 * sin(t * 8.0))
                        .offset(x: posX + trailDir * 72, y: -88 + sin(t * 6.8) * 7)
                }
            }

            // Contextual Wi-Fi / Alarm badge floating beside her when presenting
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
                    .offset(x: -78, y: -214 + floatY)
                    .rotationEffect(.degrees(sin(t * 3.0) * 7))

                    Image(systemName: "sparkle")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color(hex: 0xFDE68A))
                        .scaleEffect(0.85 + 0.25 * sin(t * 3.6))
                        .offset(x: 78, y: -192 - floatY * 0.8)
                }
                .transition(.opacity)
            }

            // 120Hz Live2D Articulated Rig of Original Gambar 1 & Gambar 2
            ChikaLive2DPuppet(
                mode: mode,
                walkPhase: walkPhase,
                walkBlend: walkBlend,
                idleTime: t,
                displayHeight: 274
            )
            .rotation3DEffect(.degrees(runwayTwistDeg), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
            .scaleEffect(x: facingScaleX, y: 1.0, anchor: .center)
            .offset(x: posX, y: pivotBounceY - 22)
            .shadow(color: Color.black.opacity(0.24), radius: 12, y: 7)

            // Luxury Gold-Trimmed Name Tag following cleanly beneath her
            chikaNameTag
                .offset(x: posX, y: 4)
                .opacity(nameTagOpacity)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 312)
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

// MARK: - 120Hz Live2D Real-Artwork 2-Bone Rig (Zero Metal Toolchain Dependency)

private struct ChikaRigSpec {
    let nativeWidth: CGFloat
    let nativeHeight: CGFloat
    let backThighAsset: String
    let backCalfAsset: String
    let frontThighAsset: String
    let frontCalfAsset: String
    let leftArmAsset: String
    let torsoAsset: String
    let headAsset: String
    let bagAsset: String

    let torsoPivot: CGPoint
    let headPivot: CGPoint
    let leftArmPivot: CGPoint
    let bagPivot: CGPoint
    let frontHipPivot: CGPoint
    let backHipPivot: CGPoint
    let frontKneePivot: CGPoint
    let backKneePivot: CGPoint

    let hipAmp: Double
    let frontHipBias: Double
    let backHipBias: Double

    static let reminder = ChikaRigSpec(
        nativeWidth: 270,
        nativeHeight: 600,
        backThighAsset: "ChikaRBackThigh",
        backCalfAsset: "ChikaRBackCalf",
        frontThighAsset: "ChikaRFrontThigh",
        frontCalfAsset: "ChikaRFrontCalf",
        leftArmAsset: "ChikaRLeftArm",
        torsoAsset: "ChikaRTorso",
        headAsset: "ChikaRHead",
        bagAsset: "ChikaRBag",
        torsoPivot: CGPoint(x: 126, y: 336),
        headPivot: CGPoint(x: 136, y: 152),
        leftArmPivot: CGPoint(x: 74, y: 206),
        bagPivot: CGPoint(x: 200, y: 248),
        frontHipPivot: CGPoint(x: 136, y: 344),
        backHipPivot: CGPoint(x: 104, y: 346),
        frontKneePivot: CGPoint(x: 128, y: 444),
        backKneePivot: CGPoint(x: 144, y: 448),
        hipAmp: 13.5,
        frontHipBias: 2.5,
        backHipBias: -3.5
    )

    static let offline = ChikaRigSpec(
        nativeWidth: 273,
        nativeHeight: 600,
        backThighAsset: "ChikaOBackThigh",
        backCalfAsset: "ChikaOBackCalf",
        frontThighAsset: "ChikaOFrontThigh",
        frontCalfAsset: "ChikaOFrontCalf",
        leftArmAsset: "ChikaOLeftArm",
        torsoAsset: "ChikaOTorso",
        headAsset: "ChikaOHead",
        bagAsset: "ChikaOBag",
        torsoPivot: CGPoint(x: 114, y: 344),
        headPivot: CGPoint(x: 126, y: 154),
        leftArmPivot: CGPoint(x: 58, y: 202),
        bagPivot: CGPoint(x: 208, y: 268),
        frontHipPivot: CGPoint(x: 84, y: 354),
        backHipPivot: CGPoint(x: 138, y: 356),
        frontKneePivot: CGPoint(x: 92, y: 460),
        backKneePivot: CGPoint(x: 172, y: 464),
        hipAmp: 13.5,
        frontHipBias: 0.0,
        backHipBias: 0.0
    )

    func anchor(_ pt: CGPoint) -> UnitPoint {
        UnitPoint(x: pt.x / nativeWidth, y: pt.y / nativeHeight)
    }
}

private struct ChikaLive2DPuppet: View {
    let mode: ChikaMascotMode
    let walkPhase: Double
    let walkBlend: Double
    let idleTime: TimeInterval
    let displayHeight: CGFloat

    var body: some View {
        let spec: ChikaRigSpec = mode == .checkoutReminder ? .reminder : .offline
        let scale = displayHeight / spec.nativeHeight
        let displayWidth = spec.nativeWidth * scale

        // Catwalk double-frequency bounce & Syahrini hip sway (scaled cleanly to display points)
        let bodyY = (-CGFloat(abs(sin(walkPhase))) * 11.0 * CGFloat(walkBlend)
                     + CGFloat(sin(idleTime * 2.6)) * 2.4 * CGFloat(1.0 - walkBlend)) * scale
        let torsoRot = sin(walkPhase) * 3.5 * walkBlend
            + sin(idleTime * 2.0) * 1.4 * (1.0 - walkBlend)
        let torsoScaleY = 1.0 + sin(idleTime * 2.6) * 0.011 * (1.0 - walkBlend)
        let headRot = -torsoRot * 0.45
            + sin(walkPhase - 0.5) * 3.0 * walkBlend
            + sin(idleTime * 2.1 - 0.4) * 2.4 * (1.0 - walkBlend)

        // 180° alternating real-illustrated 2-bone leg stride (Hip -> Thigh -> Knee -> Calf & Heel)
        let fSin = sin(walkPhase)
        let bSin = sin(walkPhase + .pi)

        let frontHipDeg = (fSin * spec.hipAmp + spec.frontHipBias) * walkBlend
        let frontLiftY = -CGFloat(max(0.0, fSin)) * 10.0 * CGFloat(walkBlend) * scale
        let frontKneeDeg = -max(0.0, sin(walkPhase - 0.65)) * 18.0 * walkBlend

        let backHipDeg = (bSin * spec.hipAmp + spec.backHipBias) * walkBlend
        let backLiftY = -CGFloat(max(0.0, bSin)) * 10.0 * CGFloat(walkBlend) * scale
        let backKneeDeg = -max(0.0, sin(walkPhase + .pi - 0.65)) * 18.0 * walkBlend

        // Expressive leading arm (pointing finger / holding iPhone) & lagged luxury Gucci bag pendulum
        let armRot = sin(walkPhase + .pi) * 8.0 * walkBlend
            + sin(idleTime * 4.0) * 3.4 * (1.0 - walkBlend)
        let bagRot = sin(walkPhase - 0.85) * 13.5 * walkBlend
            + sin(idleTime * 2.2 - 0.6) * 4.2 * (1.0 - walkBlend)

        return ZStack {
            // 1. Back Leg (2-Bone: Upper Thigh + Articulated Lower Calf & Heel)
            ZStack {
                layerImage(spec.backThighAsset, width: displayWidth, height: displayHeight)
                layerImage(spec.backCalfAsset, width: displayWidth, height: displayHeight)
                    .rotationEffect(.degrees(backKneeDeg), anchor: spec.anchor(spec.backKneePivot))
            }
            .rotationEffect(.degrees(backHipDeg), anchor: spec.anchor(spec.backHipPivot))
            .offset(y: bodyY * 0.45 + backLiftY)

            // 2. Front Leg (2-Bone: Upper Thigh + Articulated Lower Calf & Heel)
            ZStack {
                layerImage(spec.frontThighAsset, width: displayWidth, height: displayHeight)
                layerImage(spec.frontCalfAsset, width: displayWidth, height: displayHeight)
                    .rotationEffect(.degrees(frontKneeDeg), anchor: spec.anchor(spec.frontKneePivot))
            }
            .rotationEffect(.degrees(frontHipDeg), anchor: spec.anchor(spec.frontHipPivot))
            .offset(y: bodyY * 0.45 + frontLiftY)

            // 3. Leading Arm (Pointing Finger / iPhone Hand behind vest shoulder)
            layerImage(spec.leftArmAsset, width: displayWidth, height: displayHeight)
                .rotationEffect(.degrees(armRot + torsoRot * 0.6), anchor: spec.anchor(spec.leftArmPivot))
                .offset(y: bodyY)

            // 4. Torso (Olive Vest + Cream Blouse + Pointing Arm / Hand on Hip)
            layerImage(spec.torsoAsset, width: displayWidth, height: displayHeight)
                .scaleEffect(x: 1.0, y: torsoScaleY, anchor: spec.anchor(spec.torsoPivot))
                .rotationEffect(.degrees(torsoRot), anchor: spec.anchor(spec.torsoPivot))
                .offset(y: bodyY)

            // 5. Real Illustrated Head (Black Hijab + Sunglasses + Face / Wink)
            layerImage(spec.headAsset, width: displayWidth, height: displayHeight)
                .rotationEffect(.degrees(headRot + torsoRot * 0.4), anchor: spec.anchor(spec.headPivot))
                .offset(y: bodyY * 1.02)

            // 6. Luxury Monogram Gucci Handbag on Delayed Pendulum Hinge
            layerImage(spec.bagAsset, width: displayWidth, height: displayHeight)
                .rotationEffect(.degrees(bagRot + torsoRot * 0.5), anchor: spec.anchor(spec.bagPivot))
                .offset(y: bodyY)
        }
        .frame(width: displayWidth, height: displayHeight)
    }

    private func layerImage(_ name: String, width: CGFloat, height: CGFloat) -> some View {
        Image(name)
            .resizable()
            .interpolation(.high)
            .frame(width: width, height: height)
    }
}

private struct SpeechTailTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}
