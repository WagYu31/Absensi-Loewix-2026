import SwiftUI
import UIKit

extension Notification.Name {
    static let replayLoewixSplash = Notification.Name("LoewixReplaySplash")
}

@main
struct AbsensiLoewixApp: App {
    @StateObject private var authStore = AuthStore()
    @StateObject private var networkMonitor = NetworkMonitor()
    @StateObject private var checkoutReminder = CheckoutReminderManager()
    @AppStorage(AppThemeMode.storageKey) private var themeModeRaw: String = AppThemeMode.light.rawValue

    @State private var showSplashOverlay = true
    @State private var showMoneyShower = false
    @State private var moneyShowerStartDate = Date()
    @State private var sheetProgress: CGFloat = 0.0
    @State private var splashRunID = UUID()

    private var themeMode: AppThemeMode {
        AppThemeMode(rawValue: themeModeRaw) ?? .light
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                // Layer 1: Pure bright white Loewix hero splash (zero extra icon, 100% brand authority)
                if showSplashOverlay {
                    LoewixBrightSplashView(sheetProgress: sheetProgress)
                        .id(splashRunID)
                        .ignoresSafeArea()
                        .zIndex(1)
                }

                // Layer 2: Live destination app rising smoothly from bottom as a crisp rounded white sheet
                if !authStore.isCheckingSession {
                    let screenH = UIScreen.main.bounds.height
                    let isAnimatingSheet = showSplashOverlay
                    let remaining = max(0, 1.0 - sheetProgress)
                    let topRadius: CGFloat = (isAnimatingSheet && remaining > 0.01) ? 34 : 0
                    let yOffset: CGFloat = isAnimatingSheet ? (screenH + 30) * remaining : 0

                    ZStack {
                        DS.canvas.ignoresSafeArea()

                        if authStore.isAuthenticated {
                            if authStore.isBiometricLocked {
                                BiometricLockView()
                                    .transition(.opacity)
                            } else {
                                MainTabView()
                                    .transition(
                                        .asymmetric(
                                            insertion: .move(edge: .bottom).combined(with: .opacity),
                                            removal: .opacity
                                        )
                                    )
                            }
                        } else {
                            LoginView()
                                .transition(
                                    .asymmetric(
                                        insertion: .opacity,
                                        removal: .scale(scale: 0.96).combined(with: .opacity)
                                    )
                                )
                        }
                    }
                    .mask(
                        RoundedRectangle(cornerRadius: topRadius, style: .continuous)
                            .ignoresSafeArea()
                    )
                    .overlay {
                        if isAnimatingSheet && remaining > 0.01 && sheetProgress > 0.02 {
                            RoundedRectangle(cornerRadius: topRadius, style: .continuous)
                                .strokeBorder(Color(hex: 0xD6E3F0).opacity(0.95), lineWidth: 1)
                                .ignoresSafeArea()
                                .allowsHitTesting(false)
                        }
                    }
                    .shadow(
                        color: Color(hex: 0x0B1B33).opacity(isAnimatingSheet && sheetProgress > 0.02 ? 0.14 : 0),
                        radius: 26,
                        y: -8
                    )
                    .offset(y: yOffset)
                    .allowsHitTesting(!showSplashOverlay)
                    .zIndex(2)
                }

                // Layer 3: 3D-fluttering crisp banknote cascade bridging the splash-to-app transition
                if showMoneyShower {
                    BanknoteShowerOverlay(startDate: moneyShowerStartDate)
                        .id(splashRunID)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                        .zIndex(4)
                }

                // Layer 4: Global offline / unstable network mascot warning
                if !showSplashOverlay && networkMonitor.showOfflineMascot {
                    ChikaMascotOverlay(
                        mode: .offline,
                        shouldExitOnPrimary: networkMonitor.isConnected,
                        onPrimaryAction: {
                            _ = networkMonitor.recheckConnection()
                        },
                        onDismiss: {
                            networkMonitor.dismissOfflineMascot()
                        }
                    )
                    .transition(.opacity)
                    .zIndex(50)
                }
            }
            .animation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.48), value: authStore.isAuthenticated)
            .animation(.easeInOut(duration: 0.25), value: networkMonitor.showOfflineMascot)
            .environmentObject(authStore)
            .environmentObject(networkMonitor)
            .environmentObject(checkoutReminder)
            .tint(DS.cerulean)
            .preferredColorScheme(showSplashOverlay ? .light : themeMode.colorScheme)
            .task(id: splashRunID) {
                await runSplashSequence()
            }
            .onReceive(NotificationCenter.default.publisher(for: .replayLoewixSplash)) { _ in
                sheetProgress = 0.0
                showMoneyShower = false
                showSplashOverlay = true
                splashRunID = UUID()
            }
        }
    }

    @MainActor
    private func runSplashSequence() async {
        sheetProgress = 0.0
        showMoneyShower = false
        showSplashOverlay = true

        // 1. Let the clean bright-white Loewix logo calligraphic reveal + sheen shine cleanly (~0.72s)
        try? await Task.sleep(nanoseconds: 720_000_000)
        guard !Task.isCancelled else { return }

        // 2. Trigger crisp 3D-fluttering banknote cascade sweeping down across the Loewix splash
        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.60)
        moneyShowerStartDate = Date()
        showMoneyShower = true

        // Let the first wave of banknotes flutter visibly across the splash before lifting the app sheet (~0.54s)
        try? await Task.sleep(nanoseconds: 540_000_000)
        guard !Task.isCancelled else { return }

        while authStore.isCheckingSession {
            try? await Task.sleep(nanoseconds: 50_000_000)
            guard !Task.isCancelled else { return }
        }

        // 3. Glide the live app sheet smoothly up from the bottom right through the banknote cascade
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.55)
        withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.66)) {
            sheetProgress = 1.0
        }

        try? await Task.sleep(nanoseconds: 680_000_000)
        guard !Task.isCancelled else { return }
        // App is immediately interactive while the last foreground banknotes drift cleanly off the bottom
        showSplashOverlay = false

        // 4. Unmount banknote shower cleanly once all bills have exited viewport (~1.10s later)
        try? await Task.sleep(nanoseconds: 1_100_000_000)
        guard !Task.isCancelled else { return }
        showMoneyShower = false
    }
}

// MARK: - Pure Bright White Loewix Hero Splash (Zero Extra Icons, Editorial Calligraphic Reveal)

private struct LoewixBrightSplashView: View {
    let sheetProgress: CGFloat

    @State private var wipeProgress: CGFloat = 0.0
    @State private var logoSettled = false
    @State private var sheenProgress: CGFloat = -0.5
    @State private var barExpanded = false
    @State private var subtitleRevealed = false

    var body: some View {
        ZStack {
            // Pure bright daylight white studio backdrop
            LinearGradient(
                colors: [
                    Color.white,
                    Color(hex: 0xF7FAFF)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            // Whisper-soft daylight ambient glow strictly behind the wordmark
            RadialGradient(
                colors: [
                    Color(hex: 0x1882F5).opacity(logoSettled ? 0.055 : 0.0),
                    Color(hex: 0x0FB87E).opacity(logoSettled ? 0.045 : 0.0),
                    Color.clear
                ],
                center: .center,
                startRadius: 12,
                endRadius: 210
            )
            .offset(y: -18 - sheetProgress * 120)
            .allowsHitTesting(false)

            // Gentle cool-pearl daylight tint during sheet-rise so the pure-white rounded app sheet pops crisply
            Color(hex: 0xE6EFF8)
                .opacity(Double(sheetProgress) * 0.65)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            // Center Authentic Loewix Wordmark Lockup (NO dollar badge, NO rings)
            VStack(spacing: 14) {
                Image("LoewixWordmark")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(height: 54)
                    .overlay {
                        // Crisp satin specular highlight sweeping strictly across the Loewix letterforms
                        GeometryReader { geo in
                            let beamW = geo.size.width * 0.34
                            let travel = geo.size.width + beamW * 2.2
                            LinearGradient(
                                colors: [
                                    Color.clear,
                                    Color.white.opacity(0.75),
                                    Color.clear
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                            .frame(width: beamW, height: geo.size.height * 1.8)
                            .rotationEffect(.degrees(18))
                            .offset(x: -beamW * 1.1 + sheenProgress * travel, y: -geo.size.height * 0.4)
                        }
                        .mask {
                            Image("LoewixWordmark")
                                .resizable()
                                .scaledToFit()
                        }
                        .allowsHitTesting(false)
                    }
                    // Smooth left-to-right calligraphic silk mask sweep matching the cursive "L" stroke
                    .mask {
                        GeometryReader { geo in
                            HStack(spacing: 0) {
                                Rectangle()
                                    .frame(width: max(0, geo.size.width * wipeProgress))
                                LinearGradient(
                                    colors: [.black, .clear],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                                .frame(width: wipeProgress >= 0.99 ? 0 : 28)
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .scaleEffect(logoSettled ? 1.0 : 0.94)
                    .offset(y: logoSettled ? 0 : 8)

                // Hair-thin Loewix Azure-to-Emerald precision signature bar
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0x1882F5), Color(hex: 0x0FB87E)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: 46, height: 2.5)
                    .scaleEffect(x: barExpanded ? 1.0 : 0.01, y: 1.0, anchor: .center)
                    .opacity(barExpanded ? 1.0 : 0.0)

                // Editorial wide-tracked caption
                Text("ATTENDANCE  ·  PAYROLL")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(3.6)
                    .foregroundStyle(Color(hex: 0x64748B))
                    .offset(y: subtitleRevealed ? 0 : 8)
                    .opacity(subtitleRevealed ? 1.0 : 0.0)
            }
            // Lifts cleanly upward while the pure-white rounded app sheet rises from below
            .scaleEffect(1.0 - sheetProgress * 0.10)
            .offset(y: -12 - sheetProgress * 125)
            .opacity(Double(max(0, 1.0 - sheetProgress * 0.95)))
        }
        .onAppear {
            startLogoChoreography()
        }
    }

    private func startLogoChoreography() {
        // Beat 1 (0.04s): Smooth left-to-right calligraphic silk reveal of Loewix
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
            withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.56)) {
                wipeProgress = 1.08
                logoSettled = true
            }
        }

        // Beat 2 (0.36s): Sleek gradient rule draws out from center + subtitle settles cleanly
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.36) {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) {
                barExpanded = true
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.46) {
            withAnimation(.easeOut(duration: 0.34)) {
                subtitleRevealed = true
            }
        }

        // Beat 3 (0.42s): Single crisp satin sheen sweeps smoothly across the Loewix wordmark
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) {
            withAnimation(.timingCurve(0.25, 0.0, 0.22, 1.0, duration: 0.52)) {
                sheenProgress = 1.45
            }
        }
    }
}

// MARK: - 120fps 3D-Fluttering Architectural Banknote Cascade Transition

private struct BanknoteSpec: Identifiable {
    enum DepthLayer {
        case background
        case midground
        case foreground
    }

    enum Palette {
        case mintEmerald
        case softSage
        case crispJade
    }

    let id: Int
    let xFraction: CGFloat        // Horizontal spawn lane across screen width (0.06...0.94)
    let delay: Double             // Staggered release time (seconds)
    let fallDuration: Double      // Total top-to-bottom glide duration (seconds)
    let swayAmplitude: CGFloat    // Horizontal aerodynamic air-drift amplitude (pt)
    let swayFreq: Double          // Sinusoidal flutter frequency (rad/s)
    let swayPhase: Double         // Initial flutter phase
    let zBaseAngle: Double        // Initial in-plane banking angle (deg)
    let zFlutterAmp: Double       // Banking oscillation amplitude (deg)
    let xTumbleSpeed: Double      // 3D pitch tumble speed (deg/s)
    let yTumbleSpeed: Double      // 3D yaw flip speed (deg/s)
    let tumblePhase: Double       // Initial 3D tumble phase (deg)
    let scale: CGFloat
    let layer: DepthLayer
    let palette: Palette
}

private struct BanknoteShowerOverlay: View {
    let startDate: Date

    /// Hand-curated 20-bill cascade balanced across full viewport width & 3 optical depth-of-field layers
    private static let bills: [BanknoteSpec] = [
        // Background soft-DOF bills (gentle atmospheric depth, slower)
        .init(id: 0,  xFraction: 0.14, delay: 0.00, fallDuration: 1.78, swayAmplitude: 24, swayFreq: 2.8, swayPhase: 0.4, zBaseAngle: -16, zFlutterAmp: 14, xTumbleSpeed: 105, yTumbleSpeed: 80,  tumblePhase: 15,  scale: 0.72, layer: .background, palette: .softSage),
        .init(id: 1,  xFraction: 0.46, delay: 0.08, fallDuration: 1.84, swayAmplitude: 28, swayFreq: 2.5, swayPhase: 1.9, zBaseAngle: 12,  zFlutterAmp: 12, xTumbleSpeed: -95, yTumbleSpeed: 72,  tumblePhase: 50,  scale: 0.70, layer: .background, palette: .mintEmerald),
        .init(id: 2,  xFraction: 0.78, delay: 0.04, fallDuration: 1.76, swayAmplitude: 22, swayFreq: 3.1, swayPhase: 3.3, zBaseAngle: -10, zFlutterAmp: 15, xTumbleSpeed: 112, yTumbleSpeed: -88, tumblePhase: 110, scale: 0.74, layer: .background, palette: .softSage),
        .init(id: 3,  xFraction: 0.30, delay: 0.24, fallDuration: 1.74, swayAmplitude: 26, swayFreq: 2.7, swayPhase: 4.5, zBaseAngle: 18,  zFlutterAmp: 13, xTumbleSpeed: 98,  yTumbleSpeed: 75,  tumblePhase: 200, scale: 0.68, layer: .background, palette: .crispJade),
        .init(id: 4,  xFraction: 0.64, delay: 0.28, fallDuration: 1.80, swayAmplitude: 24, swayFreq: 2.9, swayPhase: 0.9, zBaseAngle: -14, zFlutterAmp: 11, xTumbleSpeed: -104,yTumbleSpeed: 84,  tumblePhase: 280, scale: 0.72, layer: .background, palette: .softSage),
        .init(id: 5,  xFraction: 0.90, delay: 0.16, fallDuration: 1.75, swayAmplitude: 20, swayFreq: 3.0, swayPhase: 2.4, zBaseAngle: 14,  zFlutterAmp: 14, xTumbleSpeed: 110, yTumbleSpeed: -76, tumblePhase: 330, scale: 0.70, layer: .background, palette: .mintEmerald),

        // Midground crisp sharp bills (primary visual rhythm across the whole screen)
        .init(id: 6,  xFraction: 0.10, delay: 0.06, fallDuration: 1.48, swayAmplitude: 32, swayFreq: 3.5, swayPhase: 0.8, zBaseAngle: -20, zFlutterAmp: 18, xTumbleSpeed: 148, yTumbleSpeed: 112, tumblePhase: 20,  scale: 0.94, layer: .midground, palette: .mintEmerald),
        .init(id: 7,  xFraction: 0.28, delay: 0.02, fallDuration: 1.44, swayAmplitude: 36, swayFreq: 3.2, swayPhase: 2.1, zBaseAngle: 15,  zFlutterAmp: 16, xTumbleSpeed: -135,yTumbleSpeed: 104, tumblePhase: 85,  scale: 1.00, layer: .midground, palette: .crispJade),
        .init(id: 8,  xFraction: 0.50, delay: 0.00, fallDuration: 1.40, swayAmplitude: 34, swayFreq: 3.7, swayPhase: 3.8, zBaseAngle: -12, zFlutterAmp: 20, xTumbleSpeed: 160, yTumbleSpeed: -120,tumblePhase: 140, scale: 1.04, layer: .midground, palette: .mintEmerald),
        .init(id: 9,  xFraction: 0.72, delay: 0.05, fallDuration: 1.46, swayAmplitude: 30, swayFreq: 3.4, swayPhase: 5.1, zBaseAngle: 22,  zFlutterAmp: 17, xTumbleSpeed: -145,yTumbleSpeed: 118, tumblePhase: 215, scale: 0.96, layer: .midground, palette: .softSage),
        .init(id: 10, xFraction: 0.88, delay: 0.10, fallDuration: 1.50, swayAmplitude: 28, swayFreq: 3.6, swayPhase: 1.3, zBaseAngle: -18, zFlutterAmp: 15, xTumbleSpeed: 140, yTumbleSpeed: -96, tumblePhase: 290, scale: 0.92, layer: .midground, palette: .crispJade),
        .init(id: 11, xFraction: 0.20, delay: 0.22, fallDuration: 1.46, swayAmplitude: 34, swayFreq: 3.3, swayPhase: 4.2, zBaseAngle: 14,  zFlutterAmp: 18, xTumbleSpeed: 152, yTumbleSpeed: 115, tumblePhase: 45,  scale: 0.98, layer: .midground, palette: .softSage),
        .init(id: 12, xFraction: 0.40, delay: 0.18, fallDuration: 1.42, swayAmplitude: 38, swayFreq: 3.8, swayPhase: 0.5, zBaseAngle: -22, zFlutterAmp: 19, xTumbleSpeed: -158,yTumbleSpeed: -110,tumblePhase: 170, scale: 1.02, layer: .midground, palette: .mintEmerald),
        .init(id: 13, xFraction: 0.60, delay: 0.24, fallDuration: 1.48, swayAmplitude: 32, swayFreq: 3.5, swayPhase: 2.9, zBaseAngle: 19,  zFlutterAmp: 16, xTumbleSpeed: 142, yTumbleSpeed: 122, tumblePhase: 255, scale: 0.96, layer: .midground, palette: .crispJade),
        .init(id: 14, xFraction: 0.80, delay: 0.28, fallDuration: 1.44, swayAmplitude: 30, swayFreq: 3.1, swayPhase: 5.5, zBaseAngle: -15, zFlutterAmp: 17, xTumbleSpeed: -138,yTumbleSpeed: 98,  tumblePhase: 315, scale: 0.95, layer: .midground, palette: .mintEmerald),

        // Foreground hero close-to-camera bills (sweep swiftly across the freshly revealed app sheet!)
        .init(id: 15, xFraction: 0.18, delay: 0.14, fallDuration: 1.24, swayAmplitude: 42, swayFreq: 3.9, swayPhase: 1.1, zBaseAngle: -24, zFlutterAmp: 22, xTumbleSpeed: 185, yTumbleSpeed: 138, tumblePhase: 30,  scale: 1.24, layer: .foreground, palette: .mintEmerald),
        .init(id: 16, xFraction: 0.48, delay: 0.26, fallDuration: 1.22, swayAmplitude: 46, swayFreq: 3.6, swayPhase: 3.2, zBaseAngle: 18,  zFlutterAmp: 20, xTumbleSpeed: -176,yTumbleSpeed: 144, tumblePhase: 120, scale: 1.28, layer: .foreground, palette: .crispJade),
        .init(id: 17, xFraction: 0.76, delay: 0.20, fallDuration: 1.26, swayAmplitude: 40, swayFreq: 4.1, swayPhase: 4.8, zBaseAngle: -19, zFlutterAmp: 21, xTumbleSpeed: 192, yTumbleSpeed: -132,tumblePhase: 210, scale: 1.22, layer: .foreground, palette: .mintEmerald),
        .init(id: 18, xFraction: 0.34, delay: 0.42, fallDuration: 1.24, swayAmplitude: 38, swayFreq: 3.8, swayPhase: 0.3, zBaseAngle: 22,  zFlutterAmp: 18, xTumbleSpeed: 170, yTumbleSpeed: 126, tumblePhase: 290, scale: 1.20, layer: .foreground, palette: .softSage),
        .init(id: 19, xFraction: 0.66, delay: 0.46, fallDuration: 1.26, swayAmplitude: 40, swayFreq: 3.7, swayPhase: 2.6, zBaseAngle: -16, zFlutterAmp: 20, xTumbleSpeed: -182,yTumbleSpeed: -128,tumblePhase: 65,  scale: 1.26, layer: .foreground, palette: .mintEmerald),
    ]

    var body: some View {
        TimelineView(.animation) { timeline in
            let elapsed = max(0, timeline.date.timeIntervalSince(startDate))

            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height

                ZStack {
                    ForEach(Self.bills) { bill in
                        let localT = elapsed - bill.delay
                        let progress = localT / bill.fallDuration

                        if progress > -0.02 && progress < 1.08 {
                            let clamped = max(0.0, min(1.0, progress))
                            // Gentle air-resistance gravity curve (brisk entry from top edge, graceful terminal glide)
                            let fallCurve = 0.44 * clamped + 0.56 * (clamped * clamped)
                            let yPos = -42 + (h + 150) * CGFloat(fallCurve)
                            let xSway = sin(localT * bill.swayFreq + bill.swayPhase) * bill.swayAmplitude
                            let xPos = w * bill.xFraction + xSway

                            // Aerodynamic banking + 3D paper tumble angles
                            let zAngle = bill.zBaseAngle + cos(localT * bill.swayFreq + bill.swayPhase) * bill.zFlutterAmp
                            let xAngle = bill.tumblePhase + localT * bill.xTumbleSpeed
                            let yAngle = (bill.tumblePhase * 0.7) + localT * bill.yTumbleSpeed

                            // Dynamic specular paper lighting as the bill turns toward/away from overhead light
                            let lightCatch = abs(cos(xAngle * .pi / 180.0))

                            // Soft entry & exit fade at screen edges
                            let edgeFadeIn = min(1.0, max(0.0, progress / 0.08))
                            let edgeFadeOut = min(1.0, max(0.0, (1.06 - progress) / 0.14))
                            let layerOpacity: Double = {
                                switch bill.layer {
                                case .background: return 0.56
                                case .midground:  return 0.96
                                case .foreground: return 0.98
                                }
                            }()
                            let blurRadius: CGFloat = {
                                switch bill.layer {
                                case .background: return 1.8
                                case .midground:  return 0.0
                                case .foreground: return 0.45
                                }
                            }()

                            CrispBanknoteView(palette: bill.palette, lightCatch: lightCatch)
                                .scaleEffect(bill.scale)
                                .rotation3DEffect(.degrees(xAngle), axis: (x: 1, y: 0.18, z: 0), perspective: 0.55)
                                .rotation3DEffect(.degrees(yAngle), axis: (x: 0.12, y: 1, z: 0), perspective: 0.55)
                                .rotationEffect(.degrees(zAngle))
                                .blur(radius: blurRadius)
                                .opacity(edgeFadeIn * edgeFadeOut * layerOpacity)
                                .position(x: xPos, y: yPos)
                        }
                    }
                }
            }
        }
    }
}

/// Bespoke minimalist engraved luxury banknote (Cotton-paper rim + Mint-Emerald print + Gold security strip).
private struct CrispBanknoteView: View {
    let palette: BanknoteSpec.Palette
    let lightCatch: Double

    private var paperGradient: [Color] {
        switch palette {
        case .mintEmerald:
            return [Color(hex: 0xCFFAE6), Color(hex: 0x99EEC7), Color(hex: 0x67DFA9)]
        case .softSage:
            return [Color(hex: 0xE4FDF2), Color(hex: 0xB8F5DA), Color(hex: 0x87E5BC)]
        case .crispJade:
            return [Color(hex: 0xC4F7E2), Color(hex: 0x7FE7BC), Color(hex: 0x4AD49C)]
        }
    }

    private var inkColor: Color {
        switch palette {
        case .mintEmerald: return Color(hex: 0x047857)
        case .softSage:    return Color(hex: 0x0F766E)
        case .crispJade:   return Color(hex: 0x065F46)
        }
    }

    var body: some View {
        ZStack {
            // Authentic off-white cotton currency paper base with delicate edge margin
            RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                .fill(Color(hex: 0xF5FDF9))

            // Printed mint-emerald banknote face inset inside the cotton paper rim
            RoundedRectangle(cornerRadius: 3.0, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: paperGradient,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .padding(2.2)

            // Dynamic overhead paper sheen reacting to 3D paper tilt
            RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.45 * lightCatch),
                            Color.clear,
                            Color(hex: 0x064E3B).opacity(0.15 * (1.0 - lightCatch))
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Crisp outer hairline paper edge
            RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                .strokeBorder(inkColor.opacity(0.28), lineWidth: 0.75)

            // Authentic engraved inner security frame
            RoundedRectangle(cornerRadius: 2.2, style: .continuous)
                .strokeBorder(inkColor.opacity(0.58), lineWidth: 0.9)
                .padding(4.2)

            // Subtle iridescent metallic champagne-gold vertical security thread (off-center right)
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [
                            Color(hex: 0xFDE68A).opacity(0.86),
                            Color(hex: 0xD97706).opacity(0.55),
                            Color(hex: 0xFEF3C7).opacity(0.90)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 2.6, height: 23)
                .offset(x: 13.5)

            // Fine horizontal guilloché engraving bands flanking the center medallion
            HStack(spacing: 21) {
                VStack(spacing: 2.2) {
                    Capsule().fill(inkColor.opacity(0.40)).frame(width: 10, height: 0.9)
                    Capsule().fill(inkColor.opacity(0.26)).frame(width: 7.5, height: 0.9)
                }
                VStack(spacing: 2.2) {
                    Capsule().fill(inkColor.opacity(0.40)).frame(width: 10, height: 0.9)
                    Capsule().fill(inkColor.opacity(0.26)).frame(width: 7.5, height: 0.9)
                }
            }

            // Classic central banknote oval medallion (symmetric engraved geometry — looks flawless from any 3D angle)
            ZStack {
                Ellipse()
                    .fill(Color.white.opacity(0.52))
                    .frame(width: 17, height: 21)

                Ellipse()
                    .strokeBorder(inkColor.opacity(0.65), lineWidth: 1.0)
                    .frame(width: 17, height: 21)

                Ellipse()
                    .strokeBorder(inkColor.opacity(0.30), lineWidth: 0.7)
                    .frame(width: 12.5, height: 16.5)

                // Minimalist crisp diamond treasury seal at center
                Rectangle()
                    .fill(inkColor.opacity(0.72))
                    .frame(width: 5.4, height: 5.4)
                    .rotationEffect(.degrees(45))
            }

            // Symmetric geometric corner treasury pips (never mirror awkwardly during 3D flips)
            VStack {
                HStack {
                    Circle().fill(inkColor.opacity(0.62)).frame(width: 2.8, height: 2.8)
                    Spacer()
                    Circle().fill(inkColor.opacity(0.62)).frame(width: 2.8, height: 2.8)
                }
                Spacer()
                HStack {
                    Circle().fill(inkColor.opacity(0.62)).frame(width: 2.8, height: 2.8)
                    Spacer()
                    Circle().fill(inkColor.opacity(0.62)).frame(width: 2.8, height: 2.8)
                }
            }
            .padding(.horizontal, 7.2)
            .padding(.vertical, 6.2)
        }
        .frame(width: 68, height: 32)
        .shadow(color: Color(hex: 0x0B1B33).opacity(0.11), radius: 5, y: 3)
    }
}

// MARK: - Biometric Lock View

private struct BiometricLockView: View {
    @EnvironmentObject private var authStore: AuthStore
    @State private var unlockFailed = false

    var body: some View {
        ZStack {
            DS.canvasPure.ignoresSafeArea()
            VStack(spacing: 22) {
                LoewixWordmark(height: 34)

                ZStack {
                    Circle()
                        .fill(DS.ceruleanTint)
                        .frame(width: 82, height: 82)
                    Image(systemName: "faceid")
                        .font(.system(size: 36, weight: .regular))
                        .foregroundStyle(DS.cerulean)
                }
                .padding(.top, 8)

                VStack(spacing: 6) {
                    Text("Akses Dilindungi")
                        .font(.system(size: 21, weight: .bold))
                        .foregroundStyle(DS.ink)
                    Text("Verifikasi identitas dengan Face ID untuk melanjutkan.")
                        .font(.system(size: 14))
                        .foregroundStyle(DS.inkSecondary)
                        .multilineTextAlignment(.center)
                }

                if unlockFailed {
                    InlineNotice(text: "Autentikasi dibatalkan. Ketuk tombol di bawah untuk mencoba kembali.", tone: .warning)
                }

                Button {
                    Haptics.light()
                    Task {
                        let ok = await authStore.unlockWithBiometrics()
                        unlockFailed = !ok
                    }
                } label: {
                    Label("Verifikasi dengan Face ID", systemImage: "faceid")
                }
                .buttonStyle(LoewixPrimaryButtonStyle(tone: .cerulean))
                .padding(.top, 6)
            }
            .padding(.horizontal, 32)
        }
        .task {
            let ok = await authStore.unlockWithBiometrics()
            unlockFailed = !ok
        }
    }
}
