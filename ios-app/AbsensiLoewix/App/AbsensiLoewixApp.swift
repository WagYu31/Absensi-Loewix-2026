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
    @State private var sheetProgress: CGFloat = 0.0
    @State private var splashRunID = UUID()

    private var themeMode: AppThemeMode {
        AppThemeMode(rawValue: themeModeRaw) ?? .light
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                // Layer 1: Obsidian-Emerald Money Splash (stays behind while white app sheet rises up)
                if showSplashOverlay {
                    MoneySplashView(sheetProgress: sheetProgress)
                        .id(splashRunID)
                        .ignoresSafeArea()
                        .zIndex(1)
                }

                // Layer 2: Real Destination View — preserves 100% native safe areas while rising as a rounded white sheet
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
                                    .transition(.opacity)
                            }
                        } else {
                            LoginView()
                                .transition(.opacity)
                        }
                    }
                    .mask(
                        RoundedRectangle(cornerRadius: topRadius, style: .continuous)
                            .ignoresSafeArea()
                    )
                    .shadow(
                        color: Color.black.opacity(isAnimatingSheet && sheetProgress > 0.02 ? 0.36 : 0),
                        radius: 26,
                        y: -8
                    )
                    .offset(y: yOffset)
                    .allowsHitTesting(!showSplashOverlay)
                    .zIndex(2)
                }

                // Layer 3: Global offline / unstable network mascot warning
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
            .animation(.easeInOut(duration: 0.30), value: authStore.isAuthenticated)
            .animation(.easeInOut(duration: 0.25), value: networkMonitor.showOfflineMascot)
            .environmentObject(authStore)
            .environmentObject(networkMonitor)
            .environmentObject(checkoutReminder)
            .tint(DS.cerulean)
            // Dark status bar while obsidian splash is covering the top; restore user theme as sheet arrives
            .preferredColorScheme(showSplashOverlay && sheetProgress < 0.72 ? .dark : themeMode.colorScheme)
            .task(id: splashRunID) {
                await runSplashSequence()
            }
            .onReceive(NotificationCenter.default.publisher(for: .replayLoewixSplash)) { _ in
                sheetProgress = 0.0
                showSplashOverlay = true
                splashRunID = UUID()
            }
        }
    }

    @MainActor
    private func runSplashSequence() async {
        sheetProgress = 0.0
        showSplashOverlay = true

        // Let the 3-beat Money Emblem slam + fan-open + gold shimmer + surge play cleanly (~1.90s)
        try? await Task.sleep(nanoseconds: 1_900_000_000)

        while authStore.isCheckingSession {
            try? await Task.sleep(nanoseconds: 60_000_000)
        }

        // Beat 4: Signature Rising White Sheet Curtain Transition (logo lifts smoothly upward while app rises from bottom)
        withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.68)) {
            sheetProgress = 1.0
        }

        try? await Task.sleep(nanoseconds: 720_000_000)
        showSplashOverlay = false
    }
}

// MARK: - Luxury Obsidian-Emerald Money Splash Screen

private struct MoneySplashView: View {
    let sheetProgress: CGFloat

    @State private var glowIntensity: Double = 0.0
    @State private var emblemEntered = false
    @State private var billsFanned = false
    @State private var sparksExpanded = false
    @State private var sparksOpacity: Double = 0.0
    @State private var brandVisible = false
    @State private var taglineVisible = false
    @State private var shimmerPhase: CGFloat = -0.6
    @State private var surgePulse = false

    var body: some View {
        ZStack {
            // Pure obsidian-emerald luxury dark background
            LinearGradient(
                colors: [
                    Color(hex: 0x050908),
                    Color(hex: 0x07130F),
                    Color(hex: 0x050A09)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            // Soft atmospheric emerald-gold studio backlight (zero hard boxes, zero ring strokes)
            RadialGradient(
                colors: [
                    Color(hex: 0x10B981, opacity: (surgePulse ? 0.56 : 0.38) * glowIntensity),
                    Color(hex: 0x34D399, opacity: (surgePulse ? 0.24 : 0.14) * glowIntensity),
                    Color(hex: 0xF59E0B, opacity: (surgePulse ? 0.12 : 0.05) * glowIntensity),
                    Color.clear
                ],
                center: .center,
                startRadius: 8,
                endRadius: surgePulse ? 235 : 190
            )
            .offset(y: -26 - sheetProgress * 145)
            .allowsHitTesting(false)

            // Center Hero Stack — mathematically centered, glides smoothly upward as white app sheet rises
            VStack(spacing: 18) {
                // Hero Sculpted Money Emblem + Crisp Money Spark Burst (Zero Lightning!)
                ZStack {
                    MoneyEnergyBurstView(expanded: sparksExpanded, opacity: sparksOpacity)

                    LoewixDollarFanEmblem(
                        isFanned: billsFanned,
                        shimmerPhase: shimmerPhase,
                        isSurging: surgePulse
                    )
                    .scaleEffect(surgePulse ? 1.18 : (emblemEntered ? 1.0 : 1.55))
                    .opacity(emblemEntered ? 1.0 : 0.0)
                    .blur(radius: emblemEntered ? 0 : 8)
                }
                .frame(width: 220, height: 112)

                // Wordmark + Glowing Emerald-Gold Pill Badge (matching FITX [24/7] balance)
                HStack(alignment: .center, spacing: 9) {
                    LoewixWordmark(height: 36)
                        .environment(\.colorScheme, .dark)

                    Text("PAYROLL")
                        .font(.system(size: 10.5, weight: .black, design: .rounded))
                        .tracking(0.9)
                        .foregroundStyle(Color(hex: 0x04130D))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .background(
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [Color(hex: 0x6EE7B7), Color(hex: 0x10B981)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        )
                        .shadow(color: Color(hex: 0x10B981, opacity: 0.55), radius: 8, y: 2)
                }
                .offset(y: brandVisible ? 0 : 14)
                .opacity(brandVisible ? 1.0 : 0.0)

                // Ultra-spaced luxury uppercase micro-tagline
                Text("PRESENSI  ·  KINERJA  ·  GAJI")
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(2.8)
                    .foregroundStyle(Color(hex: 0xA7F3D0, opacity: 0.78))
                    .offset(y: taglineVisible ? 0 : 10)
                    .opacity(taglineVisible ? 1.0 : 0.0)
            }
            .scaleEffect(1.0 - sheetProgress * 0.14)
            .offset(y: -12 - sheetProgress * 165)
            .opacity(Double(max(0, 1.0 - sheetProgress * 0.75)))

            // Subtle bottom brand signature
            VStack {
                Spacer()
                Text("GRAVITTI TECHNOLOGY")
                    .font(.system(size: 9.5, weight: .semibold))
                    .tracking(3.4)
                    .foregroundStyle(Color.white.opacity(0.32))
                    .opacity(taglineVisible ? Double(max(0, 1.0 - sheetProgress * 2.5)) : 0.0)
                    .padding(.bottom, 34)
            }
        }
        .onAppear {
            startMoneyChoreography()
        }
    }

    private func startMoneyChoreography() {
        // Beat 1 (0.05s): Impact Slam of the Dollar Emblem + soft studio glow bloom
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            withAnimation(.easeOut(duration: 0.50)) {
                glowIntensity = 1.0
            }
            withAnimation(.spring(response: 0.44, dampingFraction: 0.72)) {
                emblemEntered = true
            }
        }

        // Beat 1b (0.28s): Stacked dollar bills fan open + crisp gold-mint money sparks pop outward
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 0.75)
            withAnimation(.spring(response: 0.46, dampingFraction: 0.68)) {
                billsFanned = true
            }
            withAnimation(.easeOut(duration: 0.16)) {
                sparksOpacity = 1.0
            }
            withAnimation(.timingCurve(0.16, 1.0, 0.3, 1.0, duration: 0.65)) {
                sparksExpanded = true
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.66) {
            withAnimation(.easeOut(duration: 0.30)) {
                sparksOpacity = 0.0
            }
        }

        // Beat 2 (0.44s): Loewix wordmark + PAYROLL pill & micro-tagline slide smoothly in
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.44) {
            withAnimation(.spring(response: 0.48, dampingFraction: 0.80)) {
                brandVisible = true
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.62) {
            withAnimation(.easeOut(duration: 0.38)) {
                taglineVisible = true
            }
        }

        // Beat 2b (0.78s): Metallic gold-white sheen glides across the hero dollar bill
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.78) {
            withAnimation(.timingCurve(0.25, 0.0, 0.22, 1.0, duration: 0.62)) {
                shimmerPhase = 1.55
            }
        }

        // Beat 3 (1.38s): Hero Surge Climax (emblem flares brightly right before the white sheet rises!)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.38) {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.7)
            withAnimation(.spring(response: 0.30, dampingFraction: 0.60)) {
                surgePulse = true
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.66) {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                surgePulse = false
            }
        }
    }
}

// MARK: - Bespoke Vector Sculpted Dollar Bill Fan Emblem

private struct LoewixDollarFanEmblem: View {
    let isFanned: Bool
    let shimmerPhase: CGFloat
    let isSurging: Bool

    var body: some View {
        ZStack {
            // Back-left fanned crisp emerald banknote
            StylizedDollarBillCard(isFront: false, shimmerPhase: -1)
                .rotationEffect(.degrees(isFanned ? -16 : 0), anchor: .bottom)
                .offset(x: isFanned ? -18 : 0, y: isFanned ? 4 : 0)
                .opacity(isFanned ? 0.85 : 0.0)

            // Back-right fanned crisp emerald banknote
            StylizedDollarBillCard(isFront: false, shimmerPhase: -1)
                .rotationEffect(.degrees(isFanned ? 16 : 0), anchor: .bottom)
                .offset(x: isFanned ? 18 : 0, y: isFanned ? 4 : 0)
                .opacity(isFanned ? 0.85 : 0.0)

            // Front Hero Emerald-Gold Dollar Bill with sculpted gold $ medallion & live specular gleam
            StylizedDollarBillCard(isFront: true, shimmerPhase: shimmerPhase)
                .shadow(
                    color: Color(hex: 0x10B981, opacity: isSurging ? 0.75 : 0.42),
                    radius: isSurging ? 22 : 14,
                    y: 6
                )
        }
    }
}

private struct StylizedDollarBillCard: View {
    let isFront: Bool
    let shimmerPhase: CGFloat

    var body: some View {
        let width: CGFloat = isFront ? 92 : 84
        let height: CGFloat = isFront ? 56 : 50

        ZStack {
            // Vivid emerald-mint bill surface
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: isFront
                            ? [Color(hex: 0x34D399), Color(hex: 0x10B981), Color(hex: 0x047857)]
                            : [Color(hex: 0x10B981), Color(hex: 0x065F46)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Engraved inner banknote hairline frame
            RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color(hex: 0xFEF3C7, opacity: 0.65), Color(hex: 0xA7F3D0, opacity: 0.28)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
                .padding(5.5)

            if isFront {
                // Corner mini $ marks
                VStack {
                    HStack {
                        Text("$")
                            .font(.system(size: 8.5, weight: .black, design: .rounded))
                            .foregroundStyle(Color(hex: 0xECFDF5, opacity: 0.75))
                        Spacer()
                        Text("$")
                            .font(.system(size: 8.5, weight: .black, design: .rounded))
                            .foregroundStyle(Color(hex: 0xECFDF5, opacity: 0.75))
                    }
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.top, 8)

                // Sculpted brushed-gold center medallion with crisp $ emblem
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: 0xFFFBEB), Color(hex: 0xFCD34D), Color(hex: 0xD97706)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 31, height: 31)
                        .shadow(color: Color.black.opacity(0.24), radius: 4, y: 2)

                    Circle()
                        .strokeBorder(Color.white.opacity(0.75), lineWidth: 0.9)
                        .frame(width: 26, height: 26)

                    Text("$")
                        .font(.system(size: 18, weight: .black, design: .rounded))
                        .foregroundStyle(Color(hex: 0x064E3B))
                }

                // Specular diagonal metallic sheen clipped strictly to the banknote card
                GeometryReader { geo in
                    let beamW = geo.size.width * 0.44
                    let travel = geo.size.width + beamW * 2
                    LinearGradient(
                        colors: [
                            Color.clear,
                            Color(hex: 0xFEF3C7, opacity: 0.35),
                            Color.white.opacity(0.88),
                            Color(hex: 0xFEF3C7, opacity: 0.35),
                            Color.clear
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: beamW, height: geo.size.height * 1.8)
                    .rotationEffect(.degrees(22))
                    .offset(x: -beamW + shimmerPhase * travel, y: -geo.size.height * 0.4)
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .allowsHitTesting(false)
            }
        }
        .frame(width: width, height: height)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(isFront ? 0.55 : 0.25), Color(hex: 0x064E3B, opacity: 0.5)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
        )
    }
}

// MARK: - Crisp Golden Diamond & Mini-Bill Energy Burst (Replaces Lightning Bolts)

private struct MoneyEnergyBurstView: View {
    let expanded: Bool
    let opacity: Double

    private struct SparkSpec {
        let angleDeg: Double
        let distance: CGFloat
        let size: CGFloat
        let isGold: Bool
        let isBill: Bool
    }

    private let specs: [SparkSpec] = [
        SparkSpec(angleDeg: -155, distance: 78, size: 11, isGold: true,  isBill: false),
        SparkSpec(angleDeg: -125, distance: 66, size: 14, isGold: false, isBill: true),
        SparkSpec(angleDeg: -55,  distance: 68, size: 14, isGold: false, isBill: true),
        SparkSpec(angleDeg: -22,  distance: 82, size: 12, isGold: true,  isBill: false),
        SparkSpec(angleDeg: 20,   distance: 76, size: 10, isGold: true,  isBill: false),
        SparkSpec(angleDeg: 158,  distance: 74, size: 10, isGold: true,  isBill: false),
        SparkSpec(angleDeg: -90,  distance: 64, size: 13, isGold: true,  isBill: false),
        SparkSpec(angleDeg: 90,   distance: 58, size: 9,  isGold: false, isBill: false)
    ]

    var body: some View {
        ZStack {
            ForEach(0..<specs.count, id: \.self) { i in
                let s = specs[i]
                let rad = s.angleDeg * .pi / 180.0
                let dist = expanded ? s.distance : 12
                let dx = CGFloat(cos(rad)) * dist
                let dy = CGFloat(sin(rad)) * dist

                Group {
                    if s.isBill {
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: 0x6EE7B7), Color(hex: 0x10B981)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: s.size, height: s.size * 0.62)
                            .overlay(
                                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                    .strokeBorder(Color(hex: 0xFEF3C7, opacity: 0.7), lineWidth: 0.6)
                            )
                            .rotationEffect(.degrees(expanded ? s.angleDeg * 0.35 : 0))
                    } else {
                        FourPointGlintShape()
                            .fill(s.isGold ? Color(hex: 0xFDE68A) : Color(hex: 0x6EE7B7))
                            .frame(width: s.size, height: s.size)
                            .shadow(color: (s.isGold ? Color(hex: 0xF59E0B) : Color(hex: 0x10B981)).opacity(0.8), radius: 4)
                    }
                }
                .scaleEffect(expanded ? 1.0 : 0.2)
                .offset(x: dx, y: dy)
                .opacity(opacity)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct FourPointGlintShape: Shape {
    func path(in rect: CGRect) -> Path {
        let cx = rect.midX
        let cy = rect.midY
        let rx = rect.width * 0.5
        let ry = rect.height * 0.5
        let inner = min(rx, ry) * 0.24

        var p = Path()
        p.move(to: CGPoint(x: cx, y: cy - ry))
        p.addQuadCurve(to: CGPoint(x: cx + rx, y: cy), control: CGPoint(x: cx + inner, y: cy - inner))
        p.addQuadCurve(to: CGPoint(x: cx, y: cy + ry), control: CGPoint(x: cx + inner, y: cy + inner))
        p.addQuadCurve(to: CGPoint(x: cx - rx, y: cy), control: CGPoint(x: cx - inner, y: cy + inner))
        p.addQuadCurve(to: CGPoint(x: cx, y: cy - ry), control: CGPoint(x: cx - inner, y: cy - inner))
        p.closeSubpath()
        return p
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
