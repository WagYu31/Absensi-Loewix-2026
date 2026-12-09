import SwiftUI

struct VerifBadge: View {
    let status: String
    var compact: Bool = false

    private var config: (label: String, icon: String, fg: Color, bg: Color) {
        switch status {
        case "Yes":
            return (compact ? "Valid" : "Terverifikasi", "checkmark.circle.fill", DS.emerald, DS.emerald.opacity(0.14))
        case "No":
            return ("Ditolak", "xmark.circle.fill", DS.coral, DS.coral.opacity(0.14))
        default:
            return ("Pending", "clock.fill", DS.amber, DS.amber.opacity(0.16))
        }
    }

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: config.icon)
                .font(.system(size: 10, weight: .bold))
            Text(config.label)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .lineLimit(1)
        }
        .foregroundStyle(config.fg)
        .padding(.horizontal, compact ? 8 : 10)
        .padding(.vertical, 4)
        .background(config.bg, in: Capsule())
        .overlay(Capsule().strokeBorder(config.fg.opacity(0.22), lineWidth: 0.6))
        .fixedSize(horizontal: true, vertical: false)
    }
}

struct WorkflowStatusBadge: View {
    let status: String

    private var style: (label: String, icon: String, fg: Color, bg: Color) {
        switch status.lowercased() {
        case "disetujui":
            return ("Disetujui", "checkmark.circle.fill", DS.emerald, DS.emerald.opacity(0.14))
        case "lunas":
            return ("Lunas", "checkmark.seal.fill", DS.cobalt, DS.cobalt.opacity(0.14))
        case "ditolak":
            return ("Ditolak", "xmark.circle.fill", DS.coral, DS.coral.opacity(0.14))
        case "dibatalkan":
            return ("Dibatalkan", "minus.circle.fill", .secondary, Color.gray.opacity(0.15))
        default:
            return (status.isEmpty ? "Pending" : status, "clock.fill", DS.amber, DS.amber.opacity(0.16))
        }
    }

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: style.icon)
                .font(.system(size: 10, weight: .bold))
            Text(style.label)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .lineLimit(1)
        }
        .foregroundStyle(style.fg)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(style.bg, in: Capsule())
        .overlay(Capsule().strokeBorder(style.fg.opacity(0.22), lineWidth: 0.6))
        .fixedSize(horizontal: true, vertical: false)
    }
}

struct EmployeeAvatar: View {
    let photoURL: String
    let initials: String
    var size: CGFloat = 52
    var showHalo: Bool = false

    var body: some View {
        ZStack {
            if showHalo {
                Circle()
                    .stroke(
                        LinearGradient(colors: [DS.cobalt, DS.sky, DS.emerald], startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 2.5
                    )
                    .frame(width: size + 7, height: size + 7)
            }

            Group {
                if let url = URL(string: photoURL), !photoURL.isEmpty {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                        default:
                            initialsFallback
                        }
                    }
                } else {
                    initialsFallback
                }
            }
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(Color.white.opacity(0.28), lineWidth: 1.5))
        }
    }

    private var initialsFallback: some View {
        ZStack {
            LinearGradient(
                colors: [DS.cobalt, DS.sapphire],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Text(initials)
                .font(.system(size: size * 0.35, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
        }
    }
}

enum RupiahFormatter {
    static func string(from value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = "."
        formatter.maximumFractionDigits = 0
        let rounded = Int64(value.rounded())
        let formatted = formatter.string(from: NSNumber(value: abs(rounded))) ?? "0"
        return rounded < 0 ? "Rp -\(formatted)" : "Rp \(formatted)"
    }
}
