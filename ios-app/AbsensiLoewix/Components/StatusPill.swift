import SwiftUI

// MARK: - Subtle Status Indicator (No bulky neon pills)

struct VerifBadge: View {
    let status: String
    var compact: Bool = false

    private var meta: (label: String, color: Color) {
        switch status {
        case "Yes":
            return (compact ? "Terverifikasi" : "Terverifikasi", DS.positive)
        case "No":
            return ("Ditolak", DS.danger)
        default:
            return ("Pending", DS.warning)
        }
    }

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(meta.color)
                .frame(width: 6, height: 6)
            Text(meta.label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(meta.color)
                .lineLimit(1)
        }
        .fixedSize(horizontal: true, vertical: false)
    }
}

struct WorkflowStatusBadge: View {
    let status: String

    private var meta: (label: String, color: Color) {
        switch status.lowercased() {
        case "disetujui":
            return ("Disetujui", DS.positive)
        case "lunas":
            return ("Lunas", DS.accent)
        case "ditolak":
            return ("Ditolak", DS.danger)
        case "dibatalkan":
            return ("Dibatalkan", .secondary)
        default:
            return (status.isEmpty ? "Pending" : status, DS.warning)
        }
    }

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(meta.color)
                .frame(width: 6, height: 6)
            Text(meta.label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(meta.color)
                .lineLimit(1)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(meta.color.opacity(0.10), in: Capsule())
        .fixedSize(horizontal: true, vertical: false)
    }
}

struct EmployeeAvatar: View {
    let photoURL: String
    let initials: String
    var size: CGFloat = 44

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
        .overlay(Circle().strokeBorder(DS.hairline, lineWidth: 0.7))
    }

    private var initialsFallback: some View {
        ZStack {
            DS.surfaceMuted
            Text(initials)
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundStyle(.secondary)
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
