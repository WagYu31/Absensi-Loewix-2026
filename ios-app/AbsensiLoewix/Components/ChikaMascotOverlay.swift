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

// MARK: - EaseInOut Math (Never Linear)

private enum MotionCurve {
    /// C1 smoothstep easeInOut: zero velocity at endpoints, smooth acceleration/deceleration.
    static func easeInOut(_ x: Double) -> Double {
        let t = min(1.0, max(0.0, x))
        return t * t * (3.0 - 2.0 * t)
    }

    /// Cubic easeInOut for expressive character travel & turn timing.
    static func easeInOutCubic(_ x: Double) -> Double {
        let t = min(1.0, max(0.0, x))
        return t < 0.5
            ? 4.0 * t * t * t
            : 1.0 - pow(-2.0 * t + 2.0, 3.0) / 2.0
    }

    /// EaseInOut interpolation between two scalar values (never linear).
    static func blend(_ a: Double, _ b: Double, t: Double) -> Double {
        let e = easeInOut(t)
        return a + (b - a) * e
    }
}

// MARK: - 4-Pose Walk Cycle (Contact -> Down -> Passing -> Up)

private struct HalfStepKeyframe {
    let leadHipDeg: Double
    let leadKneeDeg: Double
    let leadLiftPx: Double      // In native 600px vertical coordinates (negative = lifted)
    let trailHipDeg: Double
    let trailKneeDeg: Double
    let trailLiftPx: Double
    let bodyBobPx: Double       // Positive = Down recoil, Negative = Up peak
    let hipCounterDeg: Double   // +4° at contact, -4° at next contact (exact ±4° counter-rotation)
    let armSwingDeg: Double
}

private struct WalkCycleSample {
    let frontHipDeg: Double
    let frontKneeDeg: Double
    let frontLiftPx: Double
    let backHipDeg: Double
    let backKneeDeg: Double
    let backLiftPx: Double
    let bodyBobPx: Double
    let hipCounterDeg: Double      // ±4°
    let shoulderCounterDeg: Double // ∓4° (exact opposite phase to hips!)
    let armSwingDeg: Double

    /// Canonical 4-pose Richard Williams walk cycle:
    ///   0.00 = Contact  (lead heel strikes, trail pushes off, peak ±4° hip/shoulder counter-rotation)
    ///   0.25 = Down     (weight recoil trough, planted knee flexes, back knee curls up)
    ///   0.50 = Passing  (planted leg vertical under pelvis, swing leg passes high, hips/shoulders neutral)
    ///   0.75 = Up       (push-off peak, swing leg reaches forward for next contact)
    ///   1.00 = Next Contact (swapped lead <-> trail, mirrored counter-rotation)
    /// Every transition uses cubic easeInOut splines (never linear!).
    /// Body bob completes 1 full Down->Up cycle per step = 2× full-stride frequency!
    static func evaluate(strideCycle: Double) -> WalkCycleSample {
        // Wrap full 2-step stride cycle into [0, 1)
        let wrapped = strideCycle - floor(strideCycle)
        let isSecondStep = wrapped >= 0.5
        let stepProgress = isSecondStep ? (wrapped - 0.5) * 2.0 : wrapped * 2.0 // [0, 1) for 1 step

        // 4 canonical poses + wrap target (next contact)
        let contact = HalfStepKeyframe(
            leadHipDeg: 15.5, leadKneeDeg: -3.0, leadLiftPx: 0.0,
            trailHipDeg: -15.5, trailKneeDeg: -9.5, trailLiftPx: 0.0,
            bodyBobPx: 1.5, hipCounterDeg: 4.0, armSwingDeg: -8.0
        )
        let down = HalfStepKeyframe(
            leadHipDeg: 6.0, leadKneeDeg: -12.0, leadLiftPx: 0.0,
            trailHipDeg: -10.0, trailKneeDeg: -24.0, trailLiftPx: -6.5,
            bodyBobPx: 11.5, hipCounterDeg: 2.3, armSwingDeg: -4.5
        )
        let passing = HalfStepKeyframe(
            leadHipDeg: -2.0, leadKneeDeg: -2.5, leadLiftPx: 0.0,
            trailHipDeg: 3.0, trailKneeDeg: -26.5, trailLiftPx: -12.5,
            bodyBobPx: -3.0, hipCounterDeg: 0.0, armSwingDeg: 0.0
        )
        let up = HalfStepKeyframe(
            leadHipDeg: -11.5, leadKneeDeg: -4.5, leadLiftPx: 0.0,
            trailHipDeg: 13.0, trailKneeDeg: -8.0, trailLiftPx: -5.5,
            bodyBobPx: -11.5, hipCounterDeg: -2.6, armSwingDeg: 5.5
        )
        let nextContact = HalfStepKeyframe(
            leadHipDeg: -15.5, leadKneeDeg: -9.5, leadLiftPx: 0.0,
            trailHipDeg: 15.5, trailKneeDeg: -3.0, trailLiftPx: 0.0,
            bodyBobPx: 1.5, hipCounterDeg: -4.0, armSwingDeg: 8.0
        )

        let (k0, k1, localT): (HalfStepKeyframe, HalfStepKeyframe, Double)
        if stepProgress < 0.25 {
            k0 = contact; k1 = down; localT = stepProgress / 0.25
        } else if stepProgress < 0.50 {
            k0 = down; k1 = passing; localT = (stepProgress - 0.25) / 0.25
        } else if stepProgress < 0.75 {
            k0 = passing; k1 = up; localT = (stepProgress - 0.50) / 0.25
        } else {
            k0 = up; k1 = nextContact; localT = (stepProgress - 0.75) / 0.25
        }

        let leadHip = MotionCurve.blend(k0.leadHipDeg, k1.leadHipDeg, t: localT)
        let leadKnee = MotionCurve.blend(k0.leadKneeDeg, k1.leadKneeDeg, t: localT)
        let leadLift = MotionCurve.blend(k0.leadLiftPx, k1.leadLiftPx, t: localT)
        let trailHip = MotionCurve.blend(k0.trailHipDeg, k1.trailHipDeg, t: localT)
        let trailKnee = MotionCurve.blend(k0.trailKneeDeg, k1.trailKneeDeg, t: localT)
        let trailLift = MotionCurve.blend(k0.trailLiftPx, k1.trailLiftPx, t: localT)
        let bob = MotionCurve.blend(k0.bodyBobPx, k1.bodyBobPx, t: localT)
        let hipRot = MotionCurve.blend(k0.hipCounterDeg, k1.hipCounterDeg, t: localT)
        let arm = MotionCurve.blend(k0.armSwingDeg, k1.armSwingDeg, t: localT)

        if !isSecondStep {
            return WalkCycleSample(
                frontHipDeg: leadHip,
                frontKneeDeg: leadKnee,
                frontLiftPx: leadLift,
                backHipDeg: trailHip,
                backKneeDeg: trailKnee,
                backLiftPx: trailLift,
                bodyBobPx: bob,
                hipCounterDeg: hipRot,
                shoulderCounterDeg: -hipRot,
                armSwingDeg: arm
            )
        } else {
            return WalkCycleSample(
                frontHipDeg: trailHip,
                frontKneeDeg: trailKnee,
                frontLiftPx: trailLift,
                backHipDeg: leadHip,
                backKneeDeg: leadKnee,
                backLiftPx: leadLift,
                bodyBobPx: bob,
                hipCounterDeg: -hipRot,
                shoulderCounterDeg: hipRot,
                armSwingDeg: -arm
            )
        }
    }
}

// MARK: - Real Damped Spring Follow-Through & Randomized Blink Engine

private struct DampedSpring1D {
    var value: Double = 0
    var velocity: Double = 0
    let stiffness: Double
    let damping: Double

    mutating func step(target: Double, impulse: Double = 0, dt: Double) {
        velocity += impulse
        // Sub-step at <= 240Hz for rock-solid numerical stability
        let steps = max(1, Int(ceil(dt / (1.0 / 240.0))))
        let h = dt / Double(steps)
        for _ in 0..<steps {
            let accel = stiffness * (target - value) - damping * velocity
            velocity += accel * h
            value += velocity * h
        }
    }

    mutating func reset() {
        value = 0
        velocity = 0
    }
}

/// Frame-driven secondary physics & randomized blink engine stepped cleanly by TimelineView(.animation).
/// No @Published mutations occur during SwiftUI body evaluation.
private final class ChikaSecondaryEngine {
    // Luxury Gucci handbag: heavier pendulum with juicy overshoot on braking & pivot
    var bagAngle = DampedSpring1D(stiffness: 115, damping: 8.2)
    // Flowing hijab drape: soft cloth drag & follow-through
    var hijabAngle = DampedSpring1D(stiffness: 155, damping: 11.0)
    var hijabOffsetX = DampedSpring1D(stiffness: 165, damping: 12.0)
    // Designer sunglasses perched on hijab crown: crisp light micro-bounce
    var glassesOffsetY = DampedSpring1D(stiffness: 235, damping: 12.8)
    var glassesAngle = DampedSpring1D(stiffness: 215, damping: 12.5)

    private var lastUpdateDate: Date?
    private var prevPosX: Double = 0
    private var prevVelX: Double = 0
    private var prevBodyY: Double = 0
    private var prevVelY: Double = 0
    private var prevFacing: Double = 1

    // Randomized natural blink every 3.0 - 5.0 seconds
    private var nextBlinkAt: TimeInterval = Double.random(in: 3.0...5.0)
    private var blinkStartAt: TimeInterval? = nil
    private var totalClock: TimeInterval = 0
    private let blinkDuration: TimeInterval = 0.15

    func reset(initialPosX: Double) {
        bagAngle.reset()
        hijabAngle.reset()
        hijabOffsetX.reset()
        glassesOffsetY.reset()
        glassesAngle.reset()
        lastUpdateDate = nil
        prevPosX = initialPosX
        prevVelX = 0
        prevBodyY = 0
        prevVelY = 0
        prevFacing = 1
        totalClock = 0
        blinkStartAt = nil
        nextBlinkAt = Double.random(in: 3.0...5.0)
    }

    struct SecondaryOutput {
        let bagAngleDeg: Double
        let hijabAngleDeg: Double
        let hijabShiftPx: Double
        let glassesBobPx: Double
        let glassesAngleDeg: Double
        let blinkAmount: Double // 0 = eyes open, 1 = eyes closed (easeInOut curve)
    }

    func update(
        now: Date,
        posX: Double,
        facingSign: Double,
        bodyY: Double,
        shoulderRotDeg: Double,
        headRotDeg: Double,
        walkBlend: Double,
        breathPhase: Double,
        allowBlink: Bool
    ) -> SecondaryOutput {
        let dt: Double
        if let last = lastUpdateDate {
            dt = min(1.0 / 24.0, max(0.0, now.timeIntervalSince(last)))
        } else {
            dt = 0
        }
        lastUpdateDate = now

        if dt > 0.0001 {
            totalClock += dt

            // Kinematics in character-local facing space (so follow-through trails properly whether walking left or right!)
            let velX = (posX - prevPosX) / dt
            let accelX = max(-2400, min(2400, (velX - prevVelX) / dt))
            let velY = (bodyY - prevBodyY) / dt
            let accelY = max(-2400, min(2400, (velY - prevVelY) / dt))

            // Local forward velocity (+ when moving in the direction the character faces)
            let localDir = facingSign >= 0 ? -1.0 : 1.0 // facing +1 means moving left (-x)
            let localVel = velX * localDir
            let localAccel = accelX * localDir

            // Pivot turn rotational whip impulse
            let facingDelta = facingSign - prevFacing
            let pivotWhip = abs(facingDelta) > 0.01 ? (facingDelta * -140.0) : 0.0

            prevPosX = posX
            prevVelX = velX
            prevBodyY = bodyY
            prevVelY = velY
            prevFacing = facingSign

            // 1. Gucci Handbag pendulum spring (Newton's 1st law: -a lags behind accel & overshoots forward on brake!)
            let bagTarget = max(-18.0, min(18.0,
                -localVel * 0.030
                - localAccel * 0.012
                + shoulderRotDeg * 1.45
                + sin(breathPhase - 0.55) * 1.2 * (1.0 - walkBlend)
            ))
            bagAngle.step(target: bagTarget, impulse: pivotWhip * 0.85, dt: dt)

            // 2. Hijab drape cloth spring: gentle drag behind walking direction & inertial settle on stop
            let hijabAngleTarget = max(-7.5, min(7.5,
                -localVel * 0.014
                - localAccel * 0.005
                - headRotDeg * 0.42
                + shoulderRotDeg * 0.6
            ))
            let hijabShiftTarget = max(-6.5, min(6.5,
                localVel * 0.018 + localAccel * 0.004 // positive local +x is trailing behind facing-left direction!
            ))
            hijabAngle.step(target: hijabAngleTarget, impulse: pivotWhip * 0.35, dt: dt)
            hijabOffsetX.step(target: hijabShiftTarget, dt: dt)

            // 3. Sunglasses spring perched on crown: vertical bounce from 2× body bob & inertial tilt settle
            let glassesBobTarget = max(-6.5, min(6.5,
                -velY * 0.045 - accelY * 0.0038
            ))
            let glassesAngleTarget = max(-5.5, min(5.5,
                -headRotDeg * 0.45 + localAccel * 0.004
            ))
            glassesOffsetY.step(target: glassesBobTarget, dt: dt)
            glassesAngle.step(target: glassesAngleTarget, impulse: pivotWhip * 0.25, dt: dt)

            // 4. Randomized natural blink every 3.0 - 5.0 seconds during idle (and subtle occasional blink)
            if allowBlink {
                if blinkStartAt == nil && totalClock >= nextBlinkAt {
                    blinkStartAt = totalClock
                }
                if let start = blinkStartAt, (totalClock - start) >= blinkDuration {
                    blinkStartAt = nil
                    nextBlinkAt = totalClock + Double.random(in: 3.0...5.0)
                }
            } else {
                blinkStartAt = nil
                if nextBlinkAt < totalClock + 0.8 {
                    nextBlinkAt = totalClock + Double.random(in: 1.4...3.2)
                }
            }
        }

        let blinkAmount: Double = {
            guard let start = blinkStartAt else { return 0.0 }
            let elapsed = totalClock - start
            guard elapsed >= 0 && elapsed < blinkDuration else { return 0.0 }
            // EaseInOut close (0..0.055s), brief closed hold (0.055..0.090s), EaseInOut open (0.090..0.15s)
            if elapsed < 0.055 {
                return MotionCurve.easeInOut(elapsed / 0.055)
            } else if elapsed < 0.090 {
                return 1.0
            } else {
                return 1.0 - MotionCurve.easeInOut((elapsed - 0.090) / 0.060)
            }
        }()

        return SecondaryOutput(
            bagAngleDeg: max(-22.0, min(22.0, bagAngle.value)),
            hijabAngleDeg: max(-9.0, min(9.0, hijabAngle.value)),
            hijabShiftPx: max(-8.0, min(8.0, hijabOffsetX.value)),
            glassesBobPx: max(-7.5, min(7.5, glassesOffsetY.value)),
            glassesAngleDeg: max(-7.0, min(7.0, glassesAngle.value)),
            blinkAmount: blinkAmount
        )
    }
}

// MARK: - Main Chika Mascot Overlay

/// 120Hz Live2D Articulated Rig of Chika Retno Sari (100% original Gambar 1 & Gambar 2 artwork):
/// - 4-pose walk cycle (Contact, Down, Passing, Up) with easeInOut splines (never linear)
/// - Foot-locked translation speed matching exact planted-leg geometry (zero foot sliding)
/// - 2× stride-frequency vertical body bob & ±4° shoulder/hip counter-rotation
/// - Real damped spring follow-through on Gucci handbag, hijab drape, and designer sunglasses
/// - Natural idle: easeInOut breathing, random blink every 3–5s, subtle head sway
/// - Always faces walking direction (right->center facing left; 180° heel-pivot; center->right facing right)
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
    @State private var engine = ChikaSecondaryEngine()

    private let displayHeight: CGFloat = 274
    private let walkInDuration: TimeInterval = 2.05
    private let turnDuration: TimeInterval = 0.34
    private let walkOutDuration: TimeInterval = 1.65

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

                    // Smooth 120Hz Live2D Stage
                    TimelineView(.animation) { context in
                        let elapsed = max(0, context.date.timeIntervalSince(stageStartDate))
                        live2DStage(now: context.date, elapsed: elapsed, screenWidth: screenW)
                    }
                    .padding(.top, 2)

                    Spacer(minLength: 12)
                }
            }
            .onAppear {
                engine.reset(initialPosX: Double(screenW * 0.72))
                startWalkInSequence()
            }
        }
    }

    // MARK: - Sequence Control (Only Spring & EaseInOut Curves)

    private func startWalkInSequence() {
        stage = .walkingIn
        stageStartDate = Date()
        backdropVisible = false
        bubbleVisible = false
        textVisible = false

        withAnimation(.easeInOut(duration: 0.38)) {
            backdropVisible = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + walkInDuration) {
            guard stage == .walkingIn else { return }
            Haptics.light()
            stage = .presenting
            stageStartDate = Date()

            withAnimation(.spring(response: 0.48, dampingFraction: 0.76)) {
                bubbleVisible = true
            }
            withAnimation(.easeInOut(duration: 0.36).delay(0.10)) {
                textVisible = true
            }
        }
    }

    private func startWalkOutAndDismiss(completion: (() -> Void)? = nil) {
        guard stage != .walkingOut else { return }
        Haptics.light()

        withAnimation(.easeInOut(duration: 0.20)) {
            bubbleVisible = false
            textVisible = false
        }

        stage = .walkingOut
        stageStartDate = Date()

        let totalExit = turnDuration + walkOutDuration
        DispatchQueue.main.asyncAfter(deadline: .now() + totalExit - 0.28) {
            withAnimation(.easeInOut(duration: 0.28)) {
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

    // MARK: - 120Hz Foot-Locked Stage Driver

    private func live2DStage(now: Date, elapsed t: TimeInterval, screenWidth: CGFloat) -> some View {
        let offscreenRightX = screenWidth * 0.72
        let scale = displayHeight / 600.0

        // Exact geometric foot-locked full-stride distance (2 steps = 2 * 2 * legLen * sin(15.5°)):
        // Guarantees zero foot sliding at every instant of easeInOut acceleration & braking!
        let legLengthPt = (576.0 - 348.0) * scale
        let stepDistancePt = 2.0 * legLengthPt * CGFloat(sin(15.5 * .pi / 180.0))
        let fullStrideDistancePt = 2.0 * stepDistancePt

        let posX: CGFloat
        let facingScaleX: CGFloat // +1 = facing LEFT (walking in & presenting), -1 = facing RIGHT (walking out)
        let walkBlend: Double     // 1 = full 4-pose walk cycle, 0 = poised idle (breathing + blink + sway)
        let strideCycle: Double   // exact ground-traveled stride count (1.0 = 1 full Left+Right stride)
        let pivotBounceY: CGFloat
        let showSparkles: Bool
        let showMoodBadge: Bool
        let nameTagOpacity: Double

        switch stage {
        case .walkingIn:
            let p = min(1.0, t / walkInDuration)
            // Pure cubic easeInOut travel from right edge -> center (never linear!)
            let ease = MotionCurve.easeInOutCubic(p)
            let traveled = offscreenRightX * CGFloat(ease)
            posX = offscreenRightX - traveled
            facingScaleX = 1.0 // Facing LEFT (exact walking direction!)
            // Smooth easeInOut taper into poised stop over final 20% of deceleration
            walkBlend = p < 0.80 ? 1.0 : (1.0 - MotionCurve.easeInOut((p - 0.80) / 0.20))
            strideCycle = Double(traveled / fullStrideDistancePt)
            pivotBounceY = 0
            showSparkles = true
            showMoodBadge = false
            nameTagOpacity = MotionCurve.easeInOut(min(1.0, p * 2.1))

        case .presenting:
            posX = 0
            facingScaleX = 1.0
            walkBlend = 0.0
            strideCycle = 0.0
            pivotBounceY = 0
            showSparkles = false
            showMoodBadge = true
            nameTagOpacity = 1.0

        case .walkingOut:
            if t < turnDuration {
                // Smooth easeInOut 180° heel-pivot in place BEFORE walking right -> always faces walking direction!
                let tp = min(1.0, t / turnDuration)
                let smooth = MotionCurve.easeInOutCubic(tp)
                posX = 0
                let rawScale = 1.0 - 2.0 * smooth
                facingScaleX = CGFloat(abs(rawScale) < 0.06 ? (rawScale >= 0 ? 0.06 : -0.06) : rawScale)
                walkBlend = MotionCurve.easeInOut(max(0.0, (tp - 0.55) / 0.45)) * 0.45
                strideCycle = 0.05 * MotionCurve.easeInOut(tp)
                pivotBounceY = -CGFloat(sin(MotionCurve.easeInOut(tp) * .pi)) * 6.5
                showSparkles = true
                showMoodBadge = false
                nameTagOpacity = 1.0
            } else {
                let wt = t - turnDuration
                let p = min(1.0, wt / walkOutDuration)
                let ease = MotionCurve.easeInOutCubic(p)
                let traveled = offscreenRightX * CGFloat(ease)
                posX = traveled
                facingScaleX = -1.0 // Facing RIGHT (exact walking direction!)
                walkBlend = 0.45 + 0.55 * MotionCurve.easeInOut(min(1.0, p * 3.5))
                strideCycle = 0.05 + Double(traveled / fullStrideDistancePt)
                pivotBounceY = 0
                showSparkles = true
                showMoodBadge = false
                nameTagOpacity = 1.0 - MotionCurve.easeInOut(min(1.0, p * 1.45))
            }
        }

        // Evaluate 4-pose walk cycle (Contact, Down, Passing, Up)
        let walkSample = WalkCycleSample.evaluate(strideCycle: strideCycle)

        // Idle: smooth easeInOut breathing (~3.6s cycle) + subtle multi-harmonic head sway
        let idleBlend = 1.0 - walkBlend
        let breathRaw = (t.truncatingRemainder(dividingBy: 3.6)) / 3.6
        let breathWave = breathRaw < 0.5
            ? MotionCurve.easeInOut(breathRaw * 2.0)
            : (1.0 - MotionCurve.easeInOut((breathRaw - 0.5) * 2.0)) // smooth 0 -> 1 -> 0 easeInOut breath!
        let breathPhase = t * (2.0 * .pi / 3.6)

        let idleHeadSwayDeg = (sin(t * 1.35) * 2.1 + sin(t * 0.78 + 1.1) * 0.9) * idleBlend
        let idleHeadShiftPx = sin(t * 1.35 - 0.35) * 1.8 * idleBlend

        let bodyBobPt = CGFloat(walkSample.bodyBobPx * walkBlend) * scale
        let breathLiftPt = CGFloat(-breathWave * 3.2 * idleBlend) * scale
        let totalBodyY = bodyBobPt + breathLiftPt + pivotBounceY

        let hipCounterDeg = walkSample.hipCounterDeg * walkBlend
        let shoulderCounterDeg = walkSample.shoulderCounterDeg * walkBlend
        let headRotDeg = (-shoulderCounterDeg * 0.55) + idleHeadSwayDeg

        // Step real damped spring simulation for bag, hijab drape, sunglasses + random 3–5s blink!
        let secondary = engine.update(
            now: now,
            posX: Double(posX),
            facingSign: Double(facingScaleX),
            bodyY: Double(totalBodyY),
            shoulderRotDeg: shoulderCounterDeg,
            headRotDeg: headRotDeg,
            walkBlend: walkBlend,
            breathPhase: breathPhase,
            allowBlink: stage == .presenting
        )

        let floatY = sin(t * 2.6) * 4.2

        return ZStack(alignment: .bottom) {
            // Soft floor shadow compressing subtly on Down pose & expanding on Up pose
            let shadowScale = 1.0 + (walkSample.bodyBobPx * walkBlend) * 0.008
            Ellipse()
                .fill(Color.black.opacity(0.28))
                .frame(width: 96 * shadowScale, height: 13.5 * shadowScale)
                .blur(radius: 3)
                .offset(x: posX, y: -22)

            // Trailing golden sparkles while strutting
            if showSparkles {
                let trailDir: CGFloat = facingScaleX >= 0 ? 1 : -1
                ZStack {
                    Image(systemName: "sparkle")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Color(hex: 0xFDE68A))
                        .scaleEffect(0.75 + 0.30 * abs(sin(t * 6.0)))
                        .offset(x: posX + trailDir * 66, y: -190 + sin(t * 5.2) * 8)

                    Image(systemName: "sparkle")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color(hex: 0xFEF3C7))
                        .scaleEffect(0.70 + 0.30 * abs(cos(t * 6.8)))
                        .offset(x: posX + trailDir * 88, y: -135 + cos(t * 4.8) * 8)

                    Image(systemName: "sparkles")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color(hex: 0xFBBF24))
                        .opacity(0.7 + 0.3 * sin(t * 7.5))
                        .offset(x: posX + trailDir * 72, y: -88 + sin(t * 6.4) * 6)
                }
            }

            // Contextual Wi-Fi / Alarm badge when presenting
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
                    .rotationEffect(.degrees(sin(t * 2.8) * 6.5))

                    Image(systemName: "sparkle")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color(hex: 0xFDE68A))
                        .scaleEffect(0.85 + 0.25 * sin(t * 3.4))
                        .offset(x: 78, y: -192 - floatY * 0.8)
                }
                .transition(.opacity)
            }

            // 120Hz Live2D Articulated Puppet of Original Gambar 1 & Gambar 2
            ChikaLive2DPuppet(
                mode: mode,
                walkSample: walkSample,
                walkBlend: walkBlend,
                breathWave: breathWave,
                hipCounterDeg: hipCounterDeg,
                shoulderCounterDeg: shoulderCounterDeg,
                headRotDeg: headRotDeg,
                idleHeadShiftPx: idleHeadShiftPx,
                secondary: secondary,
                displayHeight: displayHeight
            )
            .scaleEffect(x: facingScaleX, y: 1.0, anchor: .center)
            .offset(x: posX, y: pivotBounceY - 22)
            .shadow(color: Color.black.opacity(0.24), radius: 12, y: 7)

            // Luxury Gold-Trimmed Name Tag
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

// MARK: - 120Hz Live2D Real-Artwork Rig (Counter-Rotating Hips/Shoulders + Spring Accessories + Blink)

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
    let headBlinkAsset: String
    let hijabDrapeAsset: String
    let sunglassesAsset: String
    let bagAsset: String

    let pelvisPivot: CGPoint
    let waistPivot: CGPoint
    let headPivot: CGPoint
    let hijabPivot: CGPoint
    let sunglassesPivot: CGPoint
    let leftArmPivot: CGPoint
    let bagPivot: CGPoint
    let frontHipPivot: CGPoint
    let backHipPivot: CGPoint
    let frontKneePivot: CGPoint
    let backKneePivot: CGPoint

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
        headBlinkAsset: "ChikaRHeadBlink",
        hijabDrapeAsset: "ChikaRHijabDrape",
        sunglassesAsset: "ChikaRSunglasses",
        bagAsset: "ChikaRBag",
        pelvisPivot: CGPoint(x: 122, y: 344),
        waistPivot: CGPoint(x: 126, y: 326),
        headPivot: CGPoint(x: 136, y: 152),
        hijabPivot: CGPoint(x: 138, y: 158),
        sunglassesPivot: CGPoint(x: 136, y: 30),
        leftArmPivot: CGPoint(x: 74, y: 206),
        bagPivot: CGPoint(x: 200, y: 248),
        frontHipPivot: CGPoint(x: 136, y: 344),
        backHipPivot: CGPoint(x: 104, y: 346),
        frontKneePivot: CGPoint(x: 128, y: 444),
        backKneePivot: CGPoint(x: 144, y: 448),
        frontHipBias: 2.0,
        backHipBias: -3.0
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
        headBlinkAsset: "ChikaOHeadBlink",
        hijabDrapeAsset: "ChikaOHijabDrape",
        sunglassesAsset: "ChikaOSunglasses",
        bagAsset: "ChikaOBag",
        pelvisPivot: CGPoint(x: 112, y: 352),
        waistPivot: CGPoint(x: 114, y: 334),
        headPivot: CGPoint(x: 126, y: 154),
        hijabPivot: CGPoint(x: 128, y: 162),
        sunglassesPivot: CGPoint(x: 126, y: 30),
        leftArmPivot: CGPoint(x: 58, y: 202),
        bagPivot: CGPoint(x: 208, y: 268),
        frontHipPivot: CGPoint(x: 84, y: 354),
        backHipPivot: CGPoint(x: 138, y: 356),
        frontKneePivot: CGPoint(x: 92, y: 460),
        backKneePivot: CGPoint(x: 172, y: 464),
        frontHipBias: 0.0,
        backHipBias: 0.0
    )

    func anchor(_ pt: CGPoint) -> UnitPoint {
        UnitPoint(x: pt.x / nativeWidth, y: pt.y / nativeHeight)
    }
}

private struct ChikaLive2DPuppet: View {
    let mode: ChikaMascotMode
    let walkSample: WalkCycleSample
    let walkBlend: Double
    let breathWave: Double
    let hipCounterDeg: Double
    let shoulderCounterDeg: Double
    let headRotDeg: Double
    let idleHeadShiftPx: Double
    let secondary: ChikaSecondaryEngine.SecondaryOutput
    let displayHeight: CGFloat

    var body: some View {
        let spec: ChikaRigSpec = mode == .checkoutReminder ? .reminder : .offline
        let scale = displayHeight / spec.nativeHeight
        let displayWidth = spec.nativeWidth * scale
        let idleBlend = 1.0 - walkBlend

        // 2× stride-frequency vertical body bob during walk + gentle easeInOut breathing during idle
        let walkBobPt = CGFloat(walkSample.bodyBobPx * walkBlend) * scale
        let breathLiftPt = CGFloat(-breathWave * 3.0 * idleBlend) * scale
        let upperBodyY = walkBobPt + breathLiftPt

        // Subtle organic chest breathing expansion (1.0 -> 1.016 vertical, 1.0 -> 1.006 horizontal)
        let breathScaleY = 1.0 + breathWave * 0.016 * idleBlend
        let breathScaleX = 1.0 + breathWave * 0.006 * idleBlend

        // 4-pose 2-bone leg kinematics (blended smoothly to 0° rest pose on arrival)
        let frontHipDeg = (walkSample.frontHipDeg + spec.frontHipBias) * walkBlend
        let frontKneeDeg = walkSample.frontKneeDeg * walkBlend
        let frontLiftPt = CGFloat(walkSample.frontLiftPx * walkBlend) * scale

        let backHipDeg = (walkSample.backHipDeg + spec.backHipBias) * walkBlend
        let backKneeDeg = walkSample.backKneeDeg * walkBlend
        let backLiftPt = CGFloat(walkSample.backLiftPx * walkBlend) * scale

        // Arm swing synced with opposite leg during walk + gentle breath rise at idle
        let armDeg = (walkSample.armSwingDeg * walkBlend) + (-breathWave * 1.4 * idleBlend)

        return ZStack {
            // LOWER BODY ASSEMBLY: Hips counter-rotating ±4° against shoulders!
            ZStack {
                // 1. Back Leg (Upper Thigh + Articulated Calf & Heel)
                ZStack {
                    layerImage(spec.backThighAsset, width: displayWidth, height: displayHeight)
                    layerImage(spec.backCalfAsset, width: displayWidth, height: displayHeight)
                        .rotationEffect(.degrees(backKneeDeg), anchor: spec.anchor(spec.backKneePivot))
                }
                .rotationEffect(.degrees(backHipDeg), anchor: spec.anchor(spec.backHipPivot))
                .offset(y: backLiftPt)

                // 2. Front Leg (Upper Thigh + Articulated Calf & Heel)
                ZStack {
                    layerImage(spec.frontThighAsset, width: displayWidth, height: displayHeight)
                    layerImage(spec.frontCalfAsset, width: displayWidth, height: displayHeight)
                        .rotationEffect(.degrees(frontKneeDeg), anchor: spec.anchor(spec.frontKneePivot))
                }
                .rotationEffect(.degrees(frontHipDeg), anchor: spec.anchor(spec.frontHipPivot))
                .offset(y: frontLiftPt)
            }
            .rotationEffect(.degrees(hipCounterDeg), anchor: spec.anchor(spec.pelvisPivot))
            .rotation3DEffect(.degrees(hipCounterDeg * 1.4), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
            .offset(y: walkBobPt * 0.45)

            // UPPER BODY ASSEMBLY: Shoulders counter-rotating ∓4° against hips + breathing + spring follow-through!
            ZStack {
                // 3. Leading Arm (Pointing Finger / iPhone Hand)
                layerImage(spec.leftArmAsset, width: displayWidth, height: displayHeight)
                    .rotationEffect(.degrees(armDeg), anchor: spec.anchor(spec.leftArmPivot))

                // 4. Torso (Olive Vest + Cream Blouse + Pointing Hand / Hand on Hip)
                layerImage(spec.torsoAsset, width: displayWidth, height: displayHeight)
                    .scaleEffect(x: breathScaleX, y: breathScaleY, anchor: spec.anchor(spec.waistPivot))

                // 5. Head Assembly (Face + Random Blink + Spring Hijab Drape + Spring Sunglasses)
                ZStack {
                    // Open-eye base head
                    layerImage(spec.headAsset, width: displayWidth, height: displayHeight)

                    // Smooth easeInOut crossfade to real-artwork closed-eye blink (every 3–5s!)
                    if secondary.blinkAmount > 0.01 {
                        layerImage(spec.headBlinkAsset, width: displayWidth, height: displayHeight)
                            .opacity(secondary.blinkAmount)
                    }

                    // Lower Hijab Drape with spring cloth follow-through!
                    layerImage(spec.hijabDrapeAsset, width: displayWidth, height: displayHeight)
                        .rotationEffect(.degrees(secondary.hijabAngleDeg), anchor: spec.anchor(spec.hijabPivot))
                        .offset(x: CGFloat(secondary.hijabShiftPx) * scale)

                    // Designer Sunglasses perched on hijab crown with crisp spring bounce!
                    layerImage(spec.sunglassesAsset, width: displayWidth, height: displayHeight)
                        .rotationEffect(.degrees(secondary.glassesAngleDeg), anchor: spec.anchor(spec.sunglassesPivot))
                        .offset(y: CGFloat(secondary.glassesBobPx) * scale)
                }
                .rotationEffect(.degrees(headRotDeg), anchor: spec.anchor(spec.headPivot))
                .offset(x: CGFloat(idleHeadShiftPx) * scale, y: breathLiftPt * 0.4)

                // 6. Luxury Monogram Gucci Handbag driven by real damped pendulum spring!
                layerImage(spec.bagAsset, width: displayWidth, height: displayHeight)
                    .rotationEffect(.degrees(secondary.bagAngleDeg), anchor: spec.anchor(spec.bagPivot))
            }
            .rotationEffect(.degrees(shoulderCounterDeg), anchor: spec.anchor(spec.waistPivot))
            .rotation3DEffect(.degrees(shoulderCounterDeg * 1.4), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
            .offset(y: upperBodyY)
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
