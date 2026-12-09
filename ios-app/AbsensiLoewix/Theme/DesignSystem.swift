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

/// Loewix Signature Design Tokens — Cerulean brand blue, Emerald finance card, Warm Sand canvas.
enum DS {
    // MARK: Surfaces
    static let canvas = adaptive(light: 0xF6F5F1, dark: 0x0D1117)
    static let surface = adaptive(light: 0xFFFFFF, dark: 0x161C24)
    static let surfaceMuted = adaptive(light: 0xEFECE4, dark: 0x1F2733)
    static let border = adaptive(light: 0xE5E0D6, dark: 0x293342)

    // MARK: Ink Hierarchy
    static let ink = adaptive(light: 0x0E1B2A, dark: 0xF3F6FA)
    static let inkSecondary = adaptive(light: 0x556475, dark: 0x9AA8BA)
    static let inkTertiary = adaptive(light: 0x8A96A5, dark: 0x627082)

    // MARK: Loewix Brand Cerulean (derived directly from the Loewix wordmark)
    static let cerulean = adaptive(light: 0x1D74CC, dark: 0x56A6F2)
    static let ceruleanDeep = Color(hex: 0x114E8E)
    static let ceruleanTint = adaptive(light: 0xEBF4FD, dark: 0x15283C)
    static let accent = cerulean

    // MARK: Finance Emerald & Champagne Gold
    static let emerald = adaptive(light: 0x0C5D49, dark: 0x2DC496)
    static let emeraldCardTop = Color(hex: 0x0D5947)
    static let emeraldCardBottom = Color(hex: 0x062D24)
    static let emeraldTint = adaptive(light: 0xE7F4EF, dark: 0x112B24)
    static let champagne = Color(hex: 0xD9C08F)

    // MARK: Semantic Accents
    static let positive = emerald
    static let warning = adaptive(light: 0xC67A0D, dark: 0xF2B44B)
    static let warningTint = adaptive(light: 0xFDF4E4, dark: 0x2E2414)
    static let danger = adaptive(light: 0xC83B35, dark: 0xF06A63)
    static let dangerTint = adaptive(light: 0xFCECEB, dark: 0x2F191A)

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

// MARK: - Brand Wordmark & Signature Optical Lens Pattern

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

/// Crisp geometric concentric optical rings inspired by Loewix smart camera optics (zero blurred glow blobs).
struct OpticalRingsPattern: View {
    var color: Color = .white
    var lineOpacity: Double = 0.11
    var centerOffset: UnitPoint = UnitPoint(x: 0.92, y: 0.15)

    var body: some View {
        GeometryReader { geo in
            let cx = geo.size.width * centerOffset.x
            let cy = geo.size.height * centerOffset.y
            ZStack {
                ForEach([76.0, 124.0, 176.0, 232.0], id: \.self) { diameter in
                    Circle()
                        .stroke(
                            color.opacity(lineOpacity),
                            style: StrokeStyle(lineWidth: diameter == 124 ? 1.1 : 0.75)
                        )
                        .frame(width: diameter, height: diameter)
                        .position(x: cx, y: cy)
                }
                // Subtle optical reticle ticks
                Path { path in
                    path.move(to: CGPoint(x: cx - 10, y: cy))
                    path.addLine(to: CGPoint(x: cx + 10, y: cy))
                    path.move(to: CGPoint(x: cx, y: cy - 10))
                    path.addLine(to: CGPoint(x: cx, y: cy + 10))
                }
                .stroke(color.opacity(lineOpacity * 1.4), lineWidth: 0.8)
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Card Surface Modifier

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
                        color: scheme == .light ? Color(hex: 0x0E1B2A, opacity: 0.045) : .clear,
                        radius: 10, x: 0, y: 4
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(DS.border, lineWidth: 0.75)
            )
    }
}

extension View {
    func loewixCard(padding: CGFloat = 16, radius: CGFloat = DS.radiusCard, background: Color = DS.surface) -> some View {
        modifier(LoewixCardModifier(padding: padding, radius: radius, background: background))
    }

    /// Backwards-compatible alias
    func hairlineCard(padding: CGFloat = 16, radius: CGFloat = DS.radiusCard) -> some View {
        modifier(LoewixCardModifier(padding: padding, radius: radius, background: DS.surface))
    }
}

// MARK: - Signature Primary Button Style

enum LoewixButtonTone {
    case cerulean
    case emerald
    case ink
}

struct LoewixPrimaryButtonStyle: ButtonStyle {
    var tone: LoewixButtonTone = .cerulean
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let bg: Color = {
            if !isEnabled { return DS.surfaceMuted }
            switch tone {
            case .cerulean: return DS.cerulean
            case .emerald: return DS.emerald
            case .ink: return DS.ink
            }
        }()

        let fg: Color = {
            if !isEnabled { return DS.inkTertiary }
            switch tone {
            case .cerulean, .emerald: return .white
            case .ink: return DS.surface
            }
        }()

        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(fg)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                RoundedRectangle(cornerRadius: DS.radiusControl, style: .continuous)
                    .fill(bg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusControl, style: .continuous)
                    .strokeBorder(Color.white.opacity(isEnabled ? 0.16 : 0), lineWidth: 0.8)
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .opacity(configuration.isPressed ? 0.9 : 1.0)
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
            Circle()
                .fill(dotColor)
                .frame(width: 6, height: 6)

            Text(title.uppercased())
                .font(.system(size: 11.5, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(DS.inkSecondary)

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
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(DS.inkTertiary)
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
    var lineWidth: CGFloat = 9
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
        let activeColor = (hasMasuk && hasPulang) ? DS.emerald : DS.cerulean
        VStack(spacing: 8) {
            GeometryReader { geo in
                let w = geo.size.width
                let fillW = max(0, w * fillFraction)
                ZStack(alignment: .leading) {
                    // Track
                    Capsule()
                        .fill(DS.surfaceMuted)
                        .frame(height: 6)

                    // Active fill
                    if fillW > 0 {
                        Capsule()
                            .fill(activeColor)
                            .frame(width: fillW, height: 6)
                            .animation(.easeOut(duration: 0.35), value: fillFraction)
                    }

                    // Start Pin (Masuk)
                    Circle()
                        .fill(hasMasuk ? activeColor : DS.surface)
                        .frame(width: 12, height: 12)
                        .overlay(
                            Circle()
                                .strokeBorder(hasMasuk ? DS.surface : DS.border, lineWidth: 2)
                        )
                        .offset(x: 0)

                    // End Pin (Pulang)
                    Circle()
                        .fill(hasPulang ? DS.emerald : DS.surface)
                        .frame(width: 12, height: 12)
                        .overlay(
                            Circle()
                                .strokeBorder(hasPulang ? DS.surface : DS.border, lineWidth: 2)
                        )
                        .offset(x: max(0, w - 12))
                }
            }
            .frame(height: 12)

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
                .strokeBorder(DS.border, lineWidth: 0.75)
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
                .strokeBorder(accentColor.opacity(0.22), lineWidth: 0.75)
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
                    .fill(tint.opacity(0.10))
                    .frame(width: 56, height: 56)
                Image(systemName: icon)
                    .font(.system(size: 24, weight: .medium))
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
