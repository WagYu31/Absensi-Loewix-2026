import SwiftUI
import UIKit

// MARK: - App Theme Mode (Default: Terang / Light Mode)

enum AppThemeMode: String, CaseIterable, Identifiable {
    case light
    case dark
    case system

    static let storageKey = "loewix_app_theme_mode"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .light: return "Terang"
        case .dark: return "Gelap"
        case .system: return "Ikuti iPhone"
        }
    }

    var shortLabel: String {
        switch self {
        case .light: return "Terang"
        case .dark: return "Gelap"
        case .system: return "Otomatis"
        }
    }

    var iconName: String {
        switch self {
        case .light: return "sun.max.fill"
        case .dark: return "moon.stars.fill"
        case .system: return "circle.lefthalf.filled"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .light: return .light
        case .dark: return .dark
        case .system: return nil
        }
    }
}

// MARK: - Adaptive Color Helpers

extension Color {
    static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }

    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

// MARK: - Flagship Design Tokens (Apple HIG + HarmonyOS NEXT)

enum DS {
    // Canvas & Surfaces
    static let canvas = Color.adaptive(
        light: UIColor(red: 0.925, green: 0.937, blue: 0.965, alpha: 1.0), // #ECEFF6 Crisp Porcelain
        dark: UIColor(red: 0.035, green: 0.043, blue: 0.063, alpha: 1.0)   // #090B10 Deep Obsidian
    )

    static let surface = Color.adaptive(
        light: UIColor(red: 1.000, green: 1.000, blue: 1.000, alpha: 1.0), // Pure White
        dark: UIColor(red: 0.075, green: 0.090, blue: 0.129, alpha: 1.0)   // #131721 Elevated Slate
    )

    static let surfaceMuted = Color.adaptive(
        light: UIColor(red: 0.949, green: 0.961, blue: 0.984, alpha: 1.0), // #F2F5FB Soft Inset
        dark: UIColor(red: 0.106, green: 0.129, blue: 0.180, alpha: 1.0)   // #1B212E Recessed Graphite
    )

    static let hairline = Color.adaptive(
        light: UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 0.075),
        dark: UIColor(white: 1.0, alpha: 0.09)
    )

    static let hairlineStrong = Color.adaptive(
        light: UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 0.13),
        dark: UIColor(white: 1.0, alpha: 0.16)
    )

    // Calibrated Accent Palette
    static let cobalt = Color.adaptive(
        light: UIColor(red: 0.145, green: 0.388, blue: 0.945, alpha: 1.0), // #2563F1
        dark: UIColor(red: 0.310, green: 0.545, blue: 1.000, alpha: 1.0)   // #4F8BFF
    )

    static let sapphire = Color(hex: 0x1639A6)
    static let emerald = Color(hex: 0x10B981)
    static let mintGlow = Color(hex: 0x6EE7B7)
    static let amber = Color(hex: 0xF59E0B)
    static let coral = Color(hex: 0xF43F5E)
    static let violet = Color(hex: 0x7C5CFF)
    static let sky = Color(hex: 0x0EA5E9)

    // Signature Gradients
    static let walletEmeraldGradient = LinearGradient(
        colors: [
            Color(hex: 0x093B2D),
            Color(hex: 0x06261E),
            Color(hex: 0x041713)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let horologySapphireGradient = LinearGradient(
        colors: [
            Color(hex: 0x0F1C3F),
            Color(hex: 0x132E6E),
            Color(hex: 0x0B1530)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let titaniumAmberGradient = LinearGradient(
        colors: [
            Color(hex: 0x3D2109),
            Color(hex: 0x261408),
            Color(hex: 0x160C06)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let cobaltButtonGradient = LinearGradient(
        colors: [Color(hex: 0x3A7BFF), Color(hex: 0x1F56E8)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let indigoButtonGradient = LinearGradient(
        colors: [Color(hex: 0x6366F1), Color(hex: 0x4338CA)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let specularRim = LinearGradient(
        colors: [Color.white.opacity(0.24), Color.white.opacity(0.05), Color.white.opacity(0.10)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // Radii
    static let radiusHero: CGFloat = 28
    static let radiusCard: CGFloat = 24
    static let radiusInset: CGFloat = 16
    static let radiusControl: CGFloat = 14
}

// MARK: - Haptic Feedback

enum Haptics {
    static func light() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
    static func medium() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }
    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}

// MARK: - Atmospheric Canvas Background

struct AtmosphericBackground: View {
    var tint: Color = DS.cobalt
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            DS.canvas.ignoresSafeArea()

            RadialGradient(
                colors: [
                    tint.opacity(scheme == .dark ? 0.22 : 0.10),
                    tint.opacity(scheme == .dark ? 0.05 : 0.02),
                    Color.clear
                ],
                center: .init(x: 0.5, y: -0.08),
                startRadius: 20,
                endRadius: 420
            )
            .ignoresSafeArea()
        }
    }
}

// MARK: - Surface Card Modifiers

struct BentoCardModifier: ViewModifier {
    var padding: CGFloat = 18
    var radius: CGFloat = DS.radiusCard
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(DS.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(DS.hairline, lineWidth: 0.9)
            )
            .shadow(
                color: scheme == .dark ? Color.black.opacity(0.28) : Color(hex: 0x0F172A, alpha: 0.075),
                radius: scheme == .dark ? 16 : 16,
                x: 0,
                y: scheme == .dark ? 8 : 7
            )
    }
}

struct InsetCardModifier: ViewModifier {
    var padding: CGFloat = 13
    var radius: CGFloat = DS.radiusInset

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(DS.surfaceMuted)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(DS.hairline, lineWidth: 0.6)
            )
    }
}

extension View {
    func bentoCard(padding: CGFloat = 18, radius: CGFloat = DS.radiusCard) -> some View {
        modifier(BentoCardModifier(padding: padding, radius: radius))
    }

    func insetCard(padding: CGFloat = 13, radius: CGFloat = DS.radiusInset) -> some View {
        modifier(InsetCardModifier(padding: padding, radius: radius))
    }
}

// MARK: - Reusable Section Eyebrow & Progress Ring

struct SectionEyebrow: View {
    let title: String
    var trailing: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct ActivityRingView: View {
    let progress: Double
    let color: Color
    var lineWidth: CGFloat = 9
    var size: CGFloat = 82
    let centerTitle: String
    let centerSubtitle: String

    private var clamped: Double {
        min(max(progress, 0), 1)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(0.16), lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: clamped)
                .stroke(
                    AngularGradient(
                        colors: [color.opacity(0.75), color],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.75, dampingFraction: 0.82), value: clamped)

            VStack(spacing: 1) {
                Text(centerTitle)
                    .font(.system(size: size * 0.24, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(.primary)
                Text(centerSubtitle)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
    }
}

struct IconSquircle: View {
    let systemName: String
    let tint: Color
    var size: CGFloat = 40
    var filled: Bool = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                .fill(
                    filled
                    ? AnyShapeStyle(LinearGradient(colors: [tint, tint.opacity(0.75)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    : AnyShapeStyle(tint.opacity(0.14))
                )
            Image(systemName: systemName)
                .font(.system(size: size * 0.44, weight: .semibold))
                .foregroundStyle(filled ? .white : tint)
        }
        .frame(width: size, height: size)
    }
}

struct PrimaryActionButtonStyle: ButtonStyle {
    var gradient: LinearGradient = DS.cobaltButtonGradient
    var disabled: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded).weight(.bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(disabled ? AnyShapeStyle(Color.gray.opacity(0.32)) : AnyShapeStyle(gradient))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.white.opacity(disabled ? 0.05 : 0.22), lineWidth: 0.8)
            )
            .shadow(
                color: disabled ? .clear : DS.cobalt.opacity(configuration.isPressed ? 0.12 : 0.28),
                radius: configuration.isPressed ? 6 : 14,
                y: configuration.isPressed ? 2 : 7
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.78), value: configuration.isPressed)
    }
}
