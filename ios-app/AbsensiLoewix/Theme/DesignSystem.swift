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
        case .light: return "sun.max"
        case .dark: return "moon"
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

// MARK: - Color Helpers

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

// MARK: - Restrained Apple / Swiss Product Design System
// Zero glow orbs, zero rainbow squircles, zero gradient bloat.

enum DS {
    // Neutral Apple Stone / OLED Surfaces
    static let canvas = Color.adaptive(
        light: UIColor(red: 0.961, green: 0.961, blue: 0.969, alpha: 1.0), // #F5F5F7 Apple Stone
        dark: UIColor(red: 0.000, green: 0.000, blue: 0.000, alpha: 1.0)   // #000000 Pure OLED
    )

    static let surface = Color.adaptive(
        light: UIColor(red: 1.000, green: 1.000, blue: 1.000, alpha: 1.0), // #FFFFFF
        dark: UIColor(red: 0.098, green: 0.098, blue: 0.106, alpha: 1.0)   // #19191B
    )

    static let surfaceMuted = Color.adaptive(
        light: UIColor(red: 0.945, green: 0.945, blue: 0.953, alpha: 1.0), // #F1F1F3
        dark: UIColor(red: 0.145, green: 0.145, blue: 0.157, alpha: 1.0)   // #252528
    )

    // Primary Ink CTA (Matte Black in Light, Crisp White in Dark — Revolut / Apple Store style)
    static let ink = Color.adaptive(
        light: UIColor(red: 0.067, green: 0.067, blue: 0.075, alpha: 1.0), // #111113
        dark: UIColor(red: 1.000, green: 1.000, blue: 1.000, alpha: 1.0)
    )

    static let inkInverse = Color.adaptive(
        light: UIColor(red: 1.000, green: 1.000, blue: 1.000, alpha: 1.0),
        dark: UIColor(red: 0.067, green: 0.067, blue: 0.075, alpha: 1.0)
    )

    // Hairlines
    static let hairline = Color.adaptive(
        light: UIColor(white: 0.0, alpha: 0.075),
        dark: UIColor(white: 1.0, alpha: 0.10)
    )

    static let hairlineStrong = Color.adaptive(
        light: UIColor(white: 0.0, alpha: 0.14),
        dark: UIColor(white: 1.0, alpha: 0.18)
    )

    // Single Calibrated Brand Accent + Functional Semantics ONLY
    static let accent = Color.adaptive(
        light: UIColor(red: 0.000, green: 0.443, blue: 0.890, alpha: 1.0), // #0071E3 Apple Blue
        dark: UIColor(red: 0.161, green: 0.592, blue: 1.000, alpha: 1.0)
    )

    static let positive = Color.adaptive(
        light: UIColor(red: 0.086, green: 0.553, blue: 0.298, alpha: 1.0), // #168D4C
        dark: UIColor(red: 0.188, green: 0.820, blue: 0.345, alpha: 1.0)
    )

    static let warning = Color.adaptive(
        light: UIColor(red: 0.784, green: 0.435, blue: 0.016, alpha: 1.0), // #C86F04
        dark: UIColor(red: 1.000, green: 0.624, blue: 0.039, alpha: 1.0)
    )

    static let danger = Color.adaptive(
        light: UIColor(red: 0.835, green: 0.169, blue: 0.149, alpha: 1.0), // #D52B26
        dark: UIColor(red: 1.000, green: 0.271, blue: 0.227, alpha: 1.0)
    )

    // Matte Titanium Dark Surface (used ONLY for the single Payroll card)
    static let titaniumCard = Color.adaptive(
        light: UIColor(red: 0.086, green: 0.090, blue: 0.102, alpha: 1.0), // #16171A Matte Titanium
        dark: UIColor(red: 0.118, green: 0.122, blue: 0.137, alpha: 1.0)   // #1E1F23
    )

    // Consistent Radii
    static let radiusCard: CGFloat = 18
    static let radiusControl: CGFloat = 13
    static let radiusSmall: CGFloat = 10
}

// MARK: - Haptics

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

// MARK: - Clean Surface Modifier (No heavy shadows, no glow)

struct CleanCardModifier: ViewModifier {
    var padding: CGFloat = 16
    var radius: CGFloat = DS.radiusCard

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(DS.surface, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(DS.hairline, lineWidth: 0.6)
            )
    }
}

extension View {
    func cleanCard(padding: CGFloat = 16, radius: CGFloat = DS.radiusCard) -> some View {
        modifier(CleanCardModifier(padding: padding, radius: radius))
    }
}

// MARK: - Tactile Monochrome Primary Button (Apple / Revolut / Wise)

struct SolidPrimaryButtonStyle: ButtonStyle {
    var disabled: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(disabled ? Color.secondary : DS.inkInverse)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                RoundedRectangle(cornerRadius: DS.radiusControl, style: .continuous)
                    .fill(disabled ? DS.surfaceMuted : DS.ink)
            )
            .opacity(configuration.isPressed && !disabled ? 0.86 : 1.0)
            .scaleEffect(configuration.isPressed && !disabled ? 0.99 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct SecondaryOutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(
                RoundedRectangle(cornerRadius: DS.radiusControl, style: .continuous)
                    .fill(DS.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusControl, style: .continuous)
                    .strokeBorder(DS.hairlineStrong, lineWidth: 0.8)
            )
            .opacity(configuration.isPressed ? 0.78 : 1.0)
    }
}

// MARK: - Section Heading (Apple HIG Clean)

struct CleanSectionHeader: View {
    let title: String
    var trailing: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .tracking(0.5)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 4)
    }
}

// MARK: - Face-Centered Square Thumbnail

struct FaceThumbnail: View {
    let urlString: String?
    var size: CGFloat = 46
    var cornerRadius: CGFloat = 10
    var fallbackIcon: String = "clock"
    var onTap: ((URL) -> Void)? = nil

    var body: some View {
        if let urlString, let url = URL(string: urlString), !urlString.isEmpty {
            Button {
                Haptics.light()
                onTap?(url)
            } label: {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                            .frame(width: size, height: size, alignment: .top)
                            .clipped()
                    default:
                        DS.surfaceMuted
                            .overlay(Image(systemName: "person.fill").font(.caption).foregroundStyle(.tertiary))
                    }
                }
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(DS.hairline, lineWidth: 0.6)
                )
            }
            .buttonStyle(.plain)
            .disabled(onTap == nil)
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(DS.surfaceMuted)
                Image(systemName: fallbackIcon)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
            .frame(width: size, height: size)
        }
    }
}
