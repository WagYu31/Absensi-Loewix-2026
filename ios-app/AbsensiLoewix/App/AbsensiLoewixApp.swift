import SwiftUI

@main
struct AbsensiLoewixApp: App {
    @StateObject private var authStore = AuthStore()
    @AppStorage(AppThemeMode.storageKey) private var themeModeRaw: String = AppThemeMode.light.rawValue
    @State private var splashMinElapsed = false

    private var themeMode: AppThemeMode {
        AppThemeMode(rawValue: themeModeRaw) ?? .light
    }

    private var isShowingSplash: Bool {
        authStore.isCheckingSession || !splashMinElapsed
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                if isShowingSplash {
                    SplashLoadingView()
                        .transition(.asymmetric(
                            insertion: .opacity,
                            removal: .opacity.combined(with: .scale(scale: 1.04))
                        ))
                        .zIndex(2)
                } else if authStore.isAuthenticated {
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
            .animation(.easeInOut(duration: 0.42), value: isShowingSplash)
            .environmentObject(authStore)
            .tint(DS.cerulean)
            // Force dark scheme during Splash so status bar time/battery stay crisp white on navy
            .preferredColorScheme(isShowingSplash ? .dark : themeMode.colorScheme)
            .task {
                try? await Task.sleep(nanoseconds: 2_150_000_000)
                splashMinElapsed = true
            }
        }
    }
}

/// Choreographed Royal-Sapphire Splash Screen with animated shooting light arc,
/// optical star glint, diagonal logo shimmer, and breathing aperture rings.
private struct SplashLoadingView: View {
    @State private var logoVisible = false
    @State private var arcProgress: CGFloat = 0
    @State private var starBloom = false
    @State private var starPulse = false
    @State private var shimmerPhase: CGFloat = -1.35
    @State private var taglineVisible = false
    @State private var ringScale: CGFloat = 0.84
    @State private var ringOpacity: Double = 0.0

    var body: some View {
        ZStack {
            // Deep velvety sapphire-navy background
            LinearGradient(
                colors: [
                    Color(hex: 0x050B28),
                    Color(hex: 0x0E1D5C),
                    Color(hex: 0x1A3894)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            // Subtle ambient radial lift behind the center emblem
            RadialGradient(
                colors: [
                    Color(hex: 0x3B82F6, opacity: 0.22),
                    Color(hex: 0x1D4ED8, opacity: 0.06),
                    Color.clear
                ],
                center: .center,
                startRadius: 12,
                endRadius: 230
            )
            .scaleEffect(logoVisible ? 1.0 : 0.7)
            .opacity(logoVisible ? 1.0 : 0.0)
            .ignoresSafeArea()

            // Gentle expanding Loewix optical aperture rings
            ZStack {
                ForEach([190.0, 275.0, 365.0], id: \.self) { size in
                    Circle()
                        .stroke(
                            Color.white.opacity(size == 190 ? 0.11 : (size == 275 ? 0.065 : 0.035)),
                            lineWidth: size == 190 ? 1.0 : 0.75
                        )
                        .frame(width: size, height: size)
                }
            }
            .scaleEffect(ringScale)
            .opacity(ringOpacity)
            .allowsHitTesting(false)

            // Centerpiece choreographed wordmark + sweeping light arc
            VStack(spacing: 18) {
                ZStack(alignment: .top) {
                    AnimatedShootingArc(
                        progress: arcProgress,
                        starBloom: starBloom,
                        starPulse: starPulse
                    )
                    .frame(width: 248, height: 74)
                    .offset(y: -26)

                    // Loewix wordmark with diagonal glass shimmer sweep
                    LoewixWordmark(height: 52)
                        .environment(\.colorScheme, .dark)
                        .overlay {
                            GeometryReader { geo in
                                LinearGradient(
                                    colors: [
                                        .clear,
                                        Color.white.opacity(0.62),
                                        .clear
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                                .frame(width: geo.size.width * 0.42)
                                .rotationEffect(.degrees(18))
                                .offset(x: shimmerPhase * geo.size.width)
                            }
                            .mask(
                                LoewixWordmark(height: 52)
                                    .environment(\.colorScheme, .dark)
                            )
                        }
                        .padding(.top, 16)
                        .scaleEffect(logoVisible ? 1.0 : 0.88)
                        .offset(y: logoVisible ? 0 : 14)
                        .opacity(logoVisible ? 1.0 : 0.0)
                }

                Text("Presensi cepat, kerja lebih terukur")
                    .font(.system(size: 14, weight: .medium))
                    .tracking(taglineVisible ? 0.5 : 0.1)
                    .foregroundStyle(Color.white.opacity(0.80))
                    .offset(y: taglineVisible ? 0 : 8)
                    .opacity(taglineVisible ? 1.0 : 0.0)
            }

            // Quiet bottom brand signature
            VStack {
                Spacer()
                Text("GRAVITTI TECHNOLOGY")
                    .font(.system(size: 10.5, weight: .semibold))
                    .tracking(3.2)
                    .foregroundStyle(Color.white.opacity(0.42))
                    .opacity(taglineVisible ? 1.0 : 0.0)
                    .padding(.bottom, 34)
            }
        }
        .onAppear {
            runChoreography()
        }
    }

    private func runChoreography() {
        // Beat 1: Wordmark & subtle optical rings enter smoothly
        withAnimation(.spring(response: 0.65, dampingFraction: 0.82)) {
            logoVisible = true
        }
        withAnimation(.easeOut(duration: 1.45)) {
            ringScale = 1.06
            ringOpacity = 1.0
        }

        // Beat 2: Light arc physically draws across the top of the wordmark
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
            withAnimation(.timingCurve(0.22, 0.88, 0.36, 1.0, duration: 0.82)) {
                arcProgress = 1.0
            }
        }

        // Beat 3: Diagonal specular shimmer sweeps across the Loewix logo
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.72) {
            withAnimation(.easeInOut(duration: 0.75)) {
                shimmerPhase = 1.45
            }
        }

        // Beat 4: Star flare blooms right as arc arrives, plus tagline glide-in
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.92) {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.62)) {
                starBloom = true
            }
            withAnimation(.easeOut(duration: 0.55)) {
                taglineVisible = true
            }
        }

        // Gentle continuous breath on the star flare
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.25) {
            withAnimation(.easeInOut(duration: 0.75).repeatForever(autoreverses: true)) {
                starPulse = true
            }
        }
    }
}

private struct AnimatedShootingArc: View, Animatable {
    var progress: CGFloat
    let starBloom: Bool
    let starPulse: Bool

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let start = CGPoint(x: w * 0.10, y: h * 0.86)
            let end = CGPoint(x: w * 0.90, y: h * 0.56)
            let ctrl = CGPoint(x: w * 0.50, y: h * 0.02)
            let tip = quadPoint(t: progress, p0: start, p1: ctrl, p2: end)

            let arcGradient = LinearGradient(
                colors: [
                    Color(hex: 0x38BDF8, opacity: 0.0),
                    Color(hex: 0x38BDF8, opacity: 0.55),
                    Color(hex: 0x93C5FD, opacity: 0.95),
                    Color.white
                ],
                startPoint: .leading,
                endPoint: .trailing
            )

            ZStack {
                // Soft luminous atmospheric aura along drawn arc
                QuadArcShape(start: start, control: ctrl, end: end)
                    .trim(from: 0, to: progress)
                    .stroke(
                        arcGradient,
                        style: StrokeStyle(lineWidth: 9, lineCap: .round)
                    )
                    .blur(radius: 6)

                // Razor-sharp bright filament core
                QuadArcShape(start: start, control: ctrl, end: end)
                    .trim(from: 0, to: progress)
                    .stroke(
                        arcGradient,
                        style: StrokeStyle(lineWidth: 2.3, lineCap: .round)
                    )

                // Moving glowing comet bead while drawing
                if progress > 0.02 && !starBloom {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 6, height: 6)
                        .shadow(color: Color(hex: 0x7DD3FC), radius: 7)
                        .position(tip)
                }

                // 4-point optical star sparkle blooming at arc tip
                FourPointStarShape()
                    .fill(Color.white)
                    .frame(width: 24, height: 24)
                    .shadow(color: Color(hex: 0x93C5FD), radius: 8)
                    .shadow(color: Color.white.opacity(0.9), radius: 3)
                    .scaleEffect(starBloom ? (starPulse ? 1.12 : 0.92) : 0.01)
                    .rotationEffect(.degrees(starBloom ? (starPulse ? 12 : 0) : -28))
                    .opacity(starBloom ? 1.0 : 0.0)
                    .position(end)
            }
        }
        .allowsHitTesting(false)
    }

    private func quadPoint(t: CGFloat, p0: CGPoint, p1: CGPoint, p2: CGPoint) -> CGPoint {
        let u = 1 - t
        let x = u * u * p0.x + 2 * u * t * p1.x + t * t * p2.x
        let y = u * u * p0.y + 2 * u * t * p1.y + t * t * p2.y
        return CGPoint(x: x, y: y)
    }
}

private struct QuadArcShape: Shape {
    let start: CGPoint
    let control: CGPoint
    let end: CGPoint

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: start)
        path.addQuadCurve(to: end, control: control)
        return path
    }
}

private struct FourPointStarShape: Shape {
    func path(in rect: CGRect) -> Path {
        let cx = rect.midX
        let cy = rect.midY
        let rOuter = min(rect.width, rect.height) * 0.5
        let rInner = rOuter * 0.16

        var path = Path()
        path.move(to: CGPoint(x: cx, y: cy - rOuter))
        path.addQuadCurve(to: CGPoint(x: cx + rOuter, y: cy), control: CGPoint(x: cx + rInner, y: cy - rInner))
        path.addQuadCurve(to: CGPoint(x: cx, y: cy + rOuter), control: CGPoint(x: cx + rInner, y: cy + rInner))
        path.addQuadCurve(to: CGPoint(x: cx - rOuter, y: cy), control: CGPoint(x: cx - rInner, y: cy + rInner))
        path.addQuadCurve(to: CGPoint(x: cx, y: cy - rOuter), control: CGPoint(x: cx - rInner, y: cy - rInner))
        path.closeSubpath()
        return path
    }
}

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
                    Text("Aplikasi Terkunci")
                        .font(.system(size: 21, weight: .bold))
                        .foregroundStyle(DS.ink)
                    Text("Gunakan Face ID untuk membuka Absensi Loewix.")
                        .font(.system(size: 14))
                        .foregroundStyle(DS.inkSecondary)
                        .multilineTextAlignment(.center)
                }

                if unlockFailed {
                    InlineNotice(text: "Autentikasi dibatalkan. Ketuk tombol di bawah untuk mencoba lagi.", tone: .warning)
                }

                Button {
                    Haptics.light()
                    Task {
                        let ok = await authStore.unlockWithBiometrics()
                        unlockFailed = !ok
                    }
                } label: {
                    Label("Buka dengan Face ID", systemImage: "faceid")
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
