import SwiftUI

struct VerifBadge: View {
    let status: String

    private var config: (label: String, icon: String, fg: Color, bg: Color) {
        switch status {
        case "Yes":
            return ("Terverifikasi", "checkmark.circle.fill", .green, Color.green.opacity(0.14))
        case "No":
            return ("Ditolak", "xmark.circle.fill", .red, Color.red.opacity(0.14))
        default:
            return ("Pending", "clock.fill", .orange, Color.orange.opacity(0.16))
        }
    }

    var body: some View {
        Label(config.label, systemImage: config.icon)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(config.fg)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(config.bg, in: Capsule())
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
