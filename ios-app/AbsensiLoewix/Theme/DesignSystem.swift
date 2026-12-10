import SwiftUI
import UIKit

enum AppThemeMode: String, CaseIterable, Identifiable {
    case light
    case dark
    case system

    static let storageKey = "loewix_app_theme_mode"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: return "Terang"
        case .dark: return "Gelap"
        case .system: return "Otomatis"
        }
    }

    var icon: String {
        switch self {
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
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

/// Loewix Bright White Design System — Pure crisp white canvas with vivid Azure, Mint Emerald, Sunny Amber & Coral accents.
enum DS {
    // MARK: Surfaces (Pure Crisp White & Airy Snow)
    static let canvas = adaptive(light: 0xF7FAFF, dark: 0x0C121D)
    static let canvasPure = adaptive(light: 0xFFFFFF, dark: 0x0C121D)
    static let surface = adaptive(light: 0xFFFFFF, dark: 0x151E2D)
    static let surfaceMuted = adaptive(light: 0xF1F6FD, dark: 0x1E293B)
    static let border = adaptive(light: 0xE3ECF8, dark: 0x263449)

    // MARK: Ink Hierarchy (Crisp Clean Navy-Slate)
    static let ink = adaptive(light: 0x0B1B33, dark: 0xF8FAFC)
    static let inkSecondary = adaptive(light: 0x51647E, dark: 0x9FB0C8)
    static let inkTertiary = adaptive(light: 0x8C9CB3, dark: 0x64748B)

    // MARK: Bright Brand Azure (Loewix Signature Sky Blue)
    static let cerulean = adaptive(light: 0x1882F5, dark: 0x4EA7FF)
    static let ceruleanBright = Color(hex: 0x35A7FF)
    static let ceruleanDeep = Color(hex: 0x0E67D8)
    static let ceruleanTint = adaptive(light: 0xEBF5FF, dark: 0x142A45)
    static let accent = cerulean

    // MARK: Bright Luminous Mint-Emerald (Payroll & Finance)
    static let emerald = adaptive(light: 0x0FB87E, dark: 0x34D399)
    static let emeraldCardTop = Color(hex: 0x26E2A3)
    static let emeraldCardBottom = Color(hex: 0x09B382)
    static let emeraldTint = adaptive(light: 0xE8FBF4, dark: 0x0F2D24)
    static let champagne = Color(hex: 0xE6FFF5)

    // MARK: Bright Semantic Accents
    static let indigo = adaptive(light: 0x4F6BFF, dark: 0x818CF8)
    static let indigoTint = adaptive(light: 0xEEF2FF, dark: 0x1D2240)
    static let positive = emerald
    static let warning = adaptive(light: 0xF59E0B, dark: 0xFBBF24)
    static let warningTint = adaptive(light: 0xFFFBEB, dark: 0x2F2411)
    static let danger = adaptive(light: 0xF43F5E, dark: 0xFB7185)
    static let dangerTint = adaptive(light: 0xFFF1F2, dark: 0x311820)

    // MARK: Radii & Spacing
    static let radiusXL: CGFloat = 22
    static let radiusCard: CGFloat = 18
    static let radiusControl: CGFloat = 14
    static let radiusPill: CGFloat = 10
    static let pagePadding: CGFloat = 18

    static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255.0,
                green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                blue: CGFloat(hex & 0xFF) / 255.0,
                alpha: 1.0
            )
        })
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: opacity
        )
    }
}

// MARK: - Haptics

enum Haptics {
    static func light() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func medium() { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func warning() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
    static func error() { UINotificationFeedbackGenerator().notificationOccurred(.error) }
}

// MARK: - Brand Wordmark, Mascot & Optical Rings

struct LoewixWordmark: View {
    var height: CGFloat = 24

    var body: some View {
        Image("LoewixWordmark")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(height: height)
            .accessibilityLabel("Loewix")
    }
}

/// Crisp geometric concentric optical rings inspired by Loewix smart camera optics.
struct OpticalRingsPattern: View {
    var color: Color = .white
    var lineOpacity: Double = 0.14
    var centerOffset: UnitPoint = UnitPoint(x: 0.90, y: 0.16)

    var body: some View {
        GeometryReader { geo in
            let cx = geo.size.width * centerOffset.x
            let cy = geo.size.height * centerOffset.y
            ZStack {
                ForEach([76.0, 126.0, 180.0, 236.0], id: \.self) { diameter in
                    Circle()
                        .stroke(
                            color.opacity(lineOpacity),
                            style: StrokeStyle(lineWidth: diameter == 126 ? 1.2 : 0.8)
                        )
                        .frame(width: diameter, height: diameter)
                        .position(x: cx, y: cy)
                }
                Path { path in
                    path.move(to: CGPoint(x: cx - 10, y: cy))
                    path.addLine(to: CGPoint(x: cx + 10, y: cy))
                    path.move(to: CGPoint(x: cx, y: cy - 10))
                    path.addLine(to: CGPoint(x: cx, y: cy + 10))
                }
                .stroke(color.opacity(lineOpacity * 1.4), lineWidth: 0.85)
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Bright Luminous Fintech Virtual Card Primitives

/// Bright, vibrant mint-emerald & aqua studio-lit virtual card background (zero radar rings).
struct BrightFintechCardSurface: View {
    var body: some View {
        ZStack {
            // Vivid bright luminous emerald -> electric mint -> radiant turquoise base
            LinearGradient(
                colors: [
                    Color(hex: 0x08B281),
                    Color(hex: 0x16D296),
                    Color(hex: 0x2CE6AE)
                ],
                startPoint: .bottomLeading,
                endPoint: .topTrailing
            )

            // Signature top-right luminous studio glow (matching modern fintech metal/glass cards)
            RadialGradient(
                colors: [
                    Color(hex: 0xA8FFE6, opacity: 0.65),
                    Color(hex: 0x5EF3C8, opacity: 0.25),
                    Color.clear
                ],
                center: UnitPoint(x: 0.94, y: 0.12),
                startRadius: 8,
                endRadius: 210
            )

            // Fresh bright aqua-sky sheen sweeping the bottom-right corner
            RadialGradient(
                colors: [
                    Color(hex: 0x35D8FA, opacity: 0.42),
                    Color(hex: 0x26C9EB, opacity: 0.12),
                    Color.clear
                ],
                center: UnitPoint(x: 0.88, y: 0.95),
                startRadius: 10,
                endRadius: 200
            )

            // Delicate top-left satin glass specular highlight
            RadialGradient(
                colors: [
                    Color.white.opacity(0.18),
                    Color.clear
                ],
                center: UnitPoint(x: 0.10, y: 0.06),
                startRadius: 4,
                endRadius: 150
            )
        }
        .allowsHitTesting(false)
    }
}

/// Realistic brushed metallic silver EMV smart-chip badge for virtual fintech payroll cards.
struct EMVSmartChipView: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(hex: 0xFFFFFF),
                            Color(hex: 0xD8E2EE),
                            Color(hex: 0xF3F7FB),
                            Color(hex: 0xBDC9D8)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Precision etched EMV contact pad geometry
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let lineColor = Color(hex: 0x64748B, opacity: 0.50)

                Path { p in
                    // Horizontal split grooves left & right
                    p.move(to: CGPoint(x: 0, y: h * 0.34))
                    p.addLine(to: CGPoint(x: w * 0.34, y: h * 0.34))
                    p.move(to: CGPoint(x: 0, y: h * 0.66))
                    p.addLine(to: CGPoint(x: w * 0.34, y: h * 0.66))

                    p.move(to: CGPoint(x: w * 0.66, y: h * 0.34))
                    p.addLine(to: CGPoint(x: w, y: h * 0.34))
                    p.move(to: CGPoint(x: w * 0.66, y: h * 0.66))
                    p.addLine(to: CGPoint(x: w, y: h * 0.66))

                    // Vertical top & bottom connector traces
                    p.move(to: CGPoint(x: w * 0.50, y: 0))
                    p.addLine(to: CGPoint(x: w * 0.50, y: h * 0.22))
                    p.move(to: CGPoint(x: w * 0.50, y: h * 0.78))
                    p.addLine(to: CGPoint(x: w * 0.50, y: h))
                }
                .stroke(lineColor, lineWidth: 0.9)

                // Center rounded contact island
                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                    .stroke(lineColor, lineWidth: 0.9)
                    .frame(width: w * 0.34, height: h * 0.56)
                    .position(x: w * 0.50, y: h * 0.50)
            }
        }
        .frame(width: 42, height: 30)
        .clipShape(RoundedRectangle(cornerRadius: 6.5, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                .strokeBorder(Color.white.opacity(0.85), lineWidth: 0.85)
        )
        .shadow(color: Color.black.opacity(0.14), radius: 3, y: 1.5)
    }
}

/// Iridescent pearl-white geometric Loewix emblem for top-left of fintech virtual cards.
struct FintechBrandGlyph: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.95),
                            Color(hex: 0xD4FBF0, opacity: 0.88),
                            Color(hex: 0xB8F0FF, opacity: 0.92)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 28, height: 24)
                .shadow(color: Color.black.opacity(0.10), radius: 3, y: 1)

            Text("L")
                .font(.system(size: 14.5, weight: .black, design: .rounded))
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color(hex: 0x059669), Color(hex: 0x0EA5E9)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
    }
}

/// Iconic overlapping dual-circle card network emblem (bright coral-red + sunny amber).
struct DualCircleCardMark: View {
    var size: CGFloat = 24

    var body: some View {
        HStack(spacing: -size * 0.36) {
            Circle()
                .fill(Color(hex: 0xFF3B30))
                .frame(width: size, height: size)
            Circle()
                .fill(Color(hex: 0xFFAC00, opacity: 0.90))
                .frame(width: size, height: size)
        }
        .shadow(color: Color.black.opacity(0.14), radius: 3, y: 1.5)
    }
}

// MARK: - Crisp Floating White Card Modifier

struct LoewixCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    var padding: CGFloat = 16
    var radius: CGFloat = DS.radiusCard
    var background: Color = DS.surface

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(background)
                    .shadow(
                        color: scheme == .light ? Color(hex: 0x1864C8, opacity: 0.065) : .clear,
                        radius: 14, x: 0, y: 5
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(DS.border, lineWidth: 0.8)
            )
    }
}

extension View {
    func loewixCard(padding: CGFloat = 16, radius: CGFloat = DS.radiusCard, background: Color = DS.surface) -> some View {
        modifier(LoewixCardModifier(padding: padding, radius: radius, background: background))
    }

    func hairlineCard(padding: CGFloat = 16, radius: CGFloat = DS.radiusCard) -> some View {
        modifier(LoewixCardModifier(padding: padding, radius: radius, background: DS.surface))
    }
}

// MARK: - Bright Tactile Primary Button Style

enum LoewixButtonTone {
    case cerulean
    case emerald
    case ink
}

struct LoewixPrimaryButtonStyle: ButtonStyle {
    var tone: LoewixButtonTone = .cerulean
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        let gradient: LinearGradient = {
            if !isEnabled {
                return LinearGradient(
                    colors: [DS.ceruleanTint, DS.ceruleanTint],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
            switch tone {
            case .cerulean:
                return LinearGradient(
                    colors: [Color(hex: 0x2FA0FF), Color(hex: 0x1277EB)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            case .emerald:
                return LinearGradient(
                    colors: [Color(hex: 0x16C17F), Color(hex: 0x079361)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            case .ink:
                return LinearGradient(
                    colors: [DS.ink, DS.ink],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }()

        let fg: Color = {
            if !isEnabled { return DS.cerulean.opacity(0.6) }
            switch tone {
            case .cerulean, .emerald: return .white
            case .ink: return DS.surface
            }
        }()

        let shadowColor: Color = {
            guard isEnabled && scheme == .light else { return .clear }
            switch tone {
            case .cerulean: return Color(hex: 0x1882F5, opacity: 0.28)
            case .emerald: return Color(hex: 0x0FA968, opacity: 0.26)
            case .ink: return Color(hex: 0x0B1B33, opacity: 0.16)
            }
        }()

        configuration.label
            .font(.system(size: 16, weight: .bold))
            .foregroundStyle(fg)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                RoundedRectangle(cornerRadius: DS.radiusControl, style: .continuous)
                    .fill(gradient)
            )
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusControl, style: .continuous)
                    .strokeBorder(Color.white.opacity(isEnabled ? 0.22 : 0), lineWidth: 0.9)
            )
            .shadow(color: shadowColor, radius: 10, x: 0, y: 5)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: - Section Header

struct LoewixSectionHeader: View {
    let title: String
    var dotColor: Color = DS.cerulean
    var trailingText: String? = nil
    var trailingAction: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .center, spacing: 7) {
            Capsule()
                .fill(dotColor)
                .frame(width: 4, height: 14)

            Text(title)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(DS.ink)

            Spacer()

            if let trailingText {
                if let trailingAction {
                    Button(action: trailingAction) {
                        HStack(spacing: 3) {
                            Text(trailingText)
                                .font(.system(size: 13, weight: .semibold))
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10.5, weight: .bold))
                        }
                        .foregroundStyle(DS.cerulean)
                    }
                    .buttonStyle(.plain)
                } else {
                    Text(trailingText)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(DS.inkSecondary)
                }
            }
        }
        .padding(.horizontal, 2)
    }
}

// MARK: - Circular Progress Ring Gauge

struct LoewixProgressRing: View {
    let progress: Double
    let color: Color
    var lineWidth: CGFloat = 9.5
    var size: CGFloat = 86
    var trackColor: Color = DS.surfaceMuted

    var body: some View {
        let clamped = min(max(progress, 0), 1)
        ZStack {
            Circle()
                .stroke(trackColor, lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: clamped)
                .stroke(
                    color,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.55, dampingFraction: 0.85), value: clamped)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Workday Shift Timeline Bar

struct ShiftTimelineBar: View {
    let schedule: String
    let hasMasuk: Bool
    let hasPulang: Bool
    let masukJam: String?
    let pulangJam: String?

    private var endpoints: (startLabel: String, endLabel: String, startMin: Int, endMin: Int) {
        let normalized = schedule.replacingOccurrences(of: ".", with: ":")
        let parts = normalized.components(separatedBy: "-")
            .map { $0.trimmingCharacters(in: .whitespaces) }
        if parts.count >= 2,
           let s = Self.parseMinutes(parts[0]),
           let e = Self.parseMinutes(parts[1]),
           e > s {
            return (parts[0], parts[1], s, e)
        }
        return ("09:00", "18:00", 9 * 60, 18 * 60)
    }

    private var fillFraction: Double {
        if hasMasuk && hasPulang { return 1.0 }
        guard hasMasuk else { return 0.0 }
        let cal = Calendar.current
        let now = Date()
        let curMin = cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now)
        let span = max(Double(endpoints.endMin - endpoints.startMin), 60)
        let raw = Double(curMin - endpoints.startMin) / span
        return min(max(raw, 0.14), 0.94)
    }

    private static func parseMinutes(_ hhmm: String) -> Int? {
        let comps = hhmm.split(separator: ":")
        guard comps.count >= 2, let h = Int(comps[0]), let m = Int(comps[1]) else { return nil }
        return h * 60 + m
    }

    var body: some View {
        let barGradient = (hasMasuk && hasPulang)
            ? LinearGradient(colors: [Color(hex: 0x16C17F), Color(hex: 0x079361)], startPoint: .leading, endPoint: .trailing)
            : LinearGradient(colors: [Color(hex: 0x35A7FF), Color(hex: 0x1882F5)], startPoint: .leading, endPoint: .trailing)
        let activeColor = (hasMasuk && hasPulang) ? DS.emerald : DS.cerulean

        VStack(spacing: 8) {
            GeometryReader { geo in
                let w = geo.size.width
                let fillW = max(0, w * fillFraction)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(DS.surfaceMuted)
                        .frame(height: 7)

                    if fillW > 0 {
                        Capsule()
                            .fill(barGradient)
                            .frame(width: fillW, height: 7)
                            .animation(.easeOut(duration: 0.35), value: fillFraction)
                    }

                    Circle()
                        .fill(hasMasuk ? activeColor : DS.surface)
                        .frame(width: 13, height: 13)
                        .overlay(
                            Circle()
                                .strokeBorder(hasMasuk ? DS.surface : DS.border, lineWidth: 2.2)
                        )
                        .offset(x: 0)

                    Circle()
                        .fill(hasPulang ? DS.emerald : DS.surface)
                        .frame(width: 13, height: 13)
                        .overlay(
                            Circle()
                                .strokeBorder(hasPulang ? DS.surface : DS.border, lineWidth: 2.2)
                        )
                        .offset(x: max(0, w - 13))
                }
            }
            .frame(height: 13)

            HStack {
                Text(masukJam.map { "Masuk \(FormatHelper.shortTime($0))" } ?? "Jadwal \(endpoints.startLabel)")
                    .font(.system(size: 11.5, weight: hasMasuk ? .semibold : .regular))
                    .foregroundStyle(hasMasuk ? DS.ink : DS.inkTertiary)
                    .monospacedDigit()
                Spacer()
                Text(pulangJam.map { "Pulang \(FormatHelper.shortTime($0))" } ?? "Target \(endpoints.endLabel)")
                    .font(.system(size: 11.5, weight: hasPulang ? .semibold : .regular))
                    .foregroundStyle(hasPulang ? DS.ink : DS.inkTertiary)
                    .monospacedDigit()
            }
        }
    }
}

// MARK: - Face-Preserving Thumbnail

struct FaceThumbnail: View {
    let urlString: String?
    var size: CGFloat = 46
    var cornerRadius: CGFloat = 12
    var fallbackIcon: String = "person.crop.square"

    var body: some View {
        Group {
            if let raw = urlString, !raw.isEmpty, let url = URL(string: raw) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let img):
                        img.resizable()
                            .scaledToFill()
                            .frame(width: size, height: size, alignment: .top)
                            .clipped()
                    case .failure:
                        placeholder
                    default:
                        ZStack {
                            DS.surfaceMuted
                            ProgressView().controlSize(.mini)
                        }
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(DS.border, lineWidth: 0.8)
        )
    }

    private var placeholder: some View {
        ZStack {
            DS.surfaceMuted
            Image(systemName: fallbackIcon)
                .font(.system(size: size * 0.36, weight: .medium))
                .foregroundStyle(DS.inkTertiary)
        }
    }
}

// MARK: - Clean Inline Notice & Empty State

struct InlineNotice: View {
    enum Tone { case info, success, warning, error }
    let text: String
    var tone: Tone = .info

    private var accentColor: Color {
        switch tone {
        case .info: return DS.cerulean
        case .success: return DS.emerald
        case .warning: return DS.warning
        case .error: return DS.danger
        }
    }

    private var tintBg: Color {
        switch tone {
        case .info: return DS.ceruleanTint
        case .success: return DS.emeraldTint
        case .warning: return DS.warningTint
        case .error: return DS.dangerTint
        }
    }

    private var iconName: String {
        switch tone {
        case .info: return "info.circle.fill"
        case .success: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .error: return "xmark.octagon.fill"
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: iconName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(accentColor)
                .padding(.top, 1)
            Text(text)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(DS.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: DS.radiusControl, style: .continuous)
                .fill(tintBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusControl, style: .continuous)
                .strokeBorder(accentColor.opacity(0.24), lineWidth: 0.8)
        )
    }
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String
    var tint: Color = DS.cerulean

    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.11))
                    .frame(width: 58, height: 58)
                Image(systemName: icon)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(tint)
            }
            Text(title)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(DS.ink)
            Text(message)
                .font(.system(size: 13.5))
                .foregroundStyle(DS.inkSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 270)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
    }
}

// MARK: - Format Helpers

enum FormatHelper {
    static let monthsID = [
        "Januari", "Februari", "Maret", "April", "Mei", "Juni",
        "Juli", "Agustus", "September", "Oktober", "November", "Desember"
    ]

    static func monthName(_ month: Int) -> String {
        guard (1...12).contains(month) else { return "" }
        return monthsID[month - 1]
    }

    static func rupiah(_ value: Double) -> String {
        let nf = NumberFormatter()
        nf.numberStyle = .decimal
        nf.groupingSeparator = "."
        nf.maximumFractionDigits = 0
        let formatted = nf.string(from: NSNumber(value: abs(value).rounded())) ?? "0"
        return value < 0 ? "-Rp \(formatted)" : "Rp \(formatted)"
    }

    static func shortTime(_ jam: String) -> String {
        let parts = jam.split(separator: ":")
        if parts.count >= 2 { return "\(parts[0]):\(parts[1])" }
        return jam
    }

    static func greetingNow() -> String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 4..<11: return "Selamat Pagi"
        case 11..<15: return "Selamat Siang"
        case 15..<18: return "Selamat Sore"
        default: return "Selamat Malam"
        }
    }
}
