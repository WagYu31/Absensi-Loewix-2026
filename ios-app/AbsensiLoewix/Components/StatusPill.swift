import SwiftUI

struct VerifBadge: View {
    let status: String

    private var normalized: String { status.lowercased() }

    private var label: String {
        switch normalized {
        case "diterima", "yes", "valid", "approved": return "Terverifikasi"
        case "pending": return "Menunggu"
        case "ditolak", "no", "rejected": return "Ditolak"
        default: return status.isEmpty ? "-" : status.capitalized
        }
    }

    private var dotColor: Color {
        switch normalized {
        case "diterima", "yes", "valid", "approved": return DS.emerald
        case "pending": return DS.warning
        case "ditolak", "no", "rejected": return DS.danger
        default: return DS.inkTertiary
        }
    }

    private var tintBg: Color {
        switch normalized {
        case "diterima", "yes", "valid", "approved": return DS.emeraldTint
        case "pending": return DS.warningTint
        case "ditolak", "no", "rejected": return DS.dangerTint
        default: return DS.surfaceMuted
        }
    }

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(dotColor)
                .frame(width: 6, height: 6)
            Text(label)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(dotColor)
                .lineLimit(1)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(Capsule().fill(tintBg))
    }
}

struct WorkflowStatusBadge: View {
    let status: String

    private var normalized: String { status.lowercased() }

    private var label: String {
        switch normalized {
        case "diterima", "approved", "disetujui", "selesai", "lunas": return "Disetujui"
        case "pending", "menunggu": return "Menunggu"
        case "ditolak", "rejected": return "Ditolak"
        default: return status.isEmpty ? "-" : status.capitalized
        }
    }

    private var fg: Color {
        switch normalized {
        case "diterima", "approved", "disetujui", "selesai", "lunas": return DS.emerald
        case "pending", "menunggu": return DS.warning
        case "ditolak", "rejected": return DS.danger
        default: return DS.inkSecondary
        }
    }

    private var bg: Color {
        switch normalized {
        case "diterima", "approved", "disetujui", "selesai", "lunas": return DS.emeraldTint
        case "pending", "menunggu": return DS.warningTint
        case "ditolak", "rejected": return DS.dangerTint
        default: return DS.surfaceMuted
        }
    }

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(fg)
                .frame(width: 6, height: 6)
            Text(label)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(fg)
                .lineLimit(1)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(Capsule().fill(bg))
    }
}

struct EmployeeAvatar: View {
    let photoURL: String
    let initials: String
    var size: CGFloat = 46
    var liveRingColor: Color? = nil

    var body: some View {
        ZStack {
            Group {
                if !photoURL.isEmpty, let url = URL(string: photoURL) {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable()
                                .scaledToFill()
                                .frame(width: size, height: size, alignment: .top)
                                .clipped()
                        default:
                            fallback
                        }
                    }
                } else {
                    fallback
                }
            }
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay(
                Circle().strokeBorder(
                    liveRingColor ?? DS.border,
                    lineWidth: liveRingColor != nil ? 2.2 : 1.0
                )
            )
        }
    }

    private var fallback: some View {
        ZStack {
            DS.ceruleanTint
            Text(initials)
                .font(.system(size: size * 0.36, weight: .bold))
                .foregroundStyle(DS.cerulean)
        }
    }
}
