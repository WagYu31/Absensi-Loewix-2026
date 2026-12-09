import SwiftUI

struct VerifBadge: View {
    let status: String
    var compact: Bool = false

    private var config: (label: String, icon: String, fg: Color, bg: Color) {
        switch status {
        case "Yes":
            return (compact ? "Valid" : "Terverifikasi", "checkmark.circle.fill", .green, Color.green.opacity(0.14))
        case "No":
            return ("Ditolak", "xmark.circle.fill", .red, Color.red.opacity(0.14))
        default:
            return ("Pending", "clock.fill", .orange, Color.orange.opacity(0.16))
        }
    }

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: config.icon)
                .font(.system(size: 10, weight: .semibold))
            Text(config.label)
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(config.fg)
        .padding(.horizontal, compact ? 7 : 8)
        .padding(.vertical, 4)
        .background(config.bg, in: Capsule())
        .fixedSize(horizontal: true, vertical: false)
    }
}

struct WorkflowStatusBadge: View {
    let status: String

    private var style: (label: String, icon: String, fg: Color, bg: Color) {
        switch status.lowercased() {
        case "disetujui":
            return ("Disetujui", "checkmark.circle.fill", .green, Color.green.opacity(0.15))
        case "lunas":
            return ("Lunas", "checkmark.seal.fill", .blue, Color.blue.opacity(0.15))
        case "ditolak":
            return ("Ditolak", "xmark.circle.fill", .red, Color.red.opacity(0.15))
        case "dibatalkan":
            return ("Dibatalkan", "minus.circle.fill", .gray, Color.gray.opacity(0.16))
        default:
            return (status.isEmpty ? "Pending" : status, "clock.fill", .orange, Color.orange.opacity(0.16))
        }
    }

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: style.icon)
                .font(.system(size: 10, weight: .semibold))
            Text(style.label)
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(style.fg)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(style.bg, in: Capsule())
        .fixedSize(horizontal: true, vertical: false)
    }
}

struct EmployeeAvatar: View {
    let photoURL: String
    let initials: String
    var size: CGFloat = 52

    var body: some View {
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
        .overlay(Circle().stroke(Color.white.opacity(0.5), lineWidth: 2))
    }

    private var initialsFallback: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.145, green: 0.388, blue: 0.922), Color(red: 0.114, green: 0.306, blue: 0.847)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Text(initials)
                .font(.system(size: size * 0.36, weight: .bold, design: .rounded))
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
