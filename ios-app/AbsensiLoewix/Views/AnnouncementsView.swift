import SwiftUI

struct AnnouncementsView: View {
    @EnvironmentObject private var authStore: AuthStore

    @State private var items: [AnnouncementItem] = []
    @State private var selectedFilter = "semua"
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var selectedItem: AnnouncementItem?

    private let filters: [(id: String, label: String)] = [
        ("semua", "Semua"),
        ("penting", "Penting"),
        ("acara", "Acara"),
        ("info", "Informasi")
    ]

    private var filteredItems: [AnnouncementItem] {
        if selectedFilter == "semua" { return items }
        return items.filter { $0.jenis.lowercased() == selectedFilter }
    }

    var body: some View {
        ZStack {
            AtmosphericBackground(tint: DS.violet)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    // Category Filter Chips
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(filters, id: \.id) { f in
                                let active = selectedFilter == f.id
                                Button {
                                    Haptics.light()
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                                        selectedFilter = f.id
                                    }
                                } label: {
                                    Text(f.label)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(active ? .white : .secondary)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .background(
                                            active ? AnyShapeStyle(DS.cobaltButtonGradient) : AnyShapeStyle(DS.surface),
                                            in: Capsule()
                                        )
                                        .overlay(
                                            Capsule().strokeBorder(active ? Color.clear : DS.hairline, lineWidth: 0.8)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                    }

                    VStack(spacing: 13) {
                        if !filteredItems.isEmpty {
                            LazyVStack(spacing: 13) {
                                ForEach(filteredItems) { item in
                                    Button {
                                        Haptics.light()
                                        selectedItem = item
                                    } label: {
                                        AnnouncementFeedCard(item: item)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        } else if isLoading {
                            ProgressView("Memuat pengumuman...")
                                .padding(.top, 72)
                        } else if let errorMessage {
                            Text(errorMessage)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .padding(.top, 48)
                        } else {
                            VStack(spacing: 12) {
                                IconSquircle(systemName: "megaphone", tint: DS.violet, size: 52)
                                Text("Belum Ada Pengumuman")
                                    .font(.headline)
                                Text("Belum ada informasi pada kategori ini.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 44)
                            .bentoCard()
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
        }
        .navigationTitle("Pengumuman")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            Haptics.light()
            await loadAnnouncements()
        }
        .task {
            if items.isEmpty {
                await loadAnnouncements()
            }
        }
        .sheet(item: $selectedItem) { item in
            AnnouncementDetailSheet(item: item)
        }
    }

    private func loadAnnouncements() async {
        guard let token = authStore.token else { return }
        isLoading = items.isEmpty
        errorMessage = nil
        do {
            items = try await APIClient.shared.fetchAnnouncements(token: token)
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}

struct AnnouncementCategoryPill: View {
    let jenis: String
    let label: String

    private var colors: (fg: Color, bg: Color) {
        switch jenis.lowercased() {
        case "penting":
            return (DS.coral, DS.coral.opacity(0.14))
        case "acara":
            return (DS.violet, DS.violet.opacity(0.14))
        default:
            return (DS.cobalt, DS.cobalt.opacity(0.14))
        }
    }

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(colors.fg)
                .frame(width: 6, height: 6)
            Text(label)
                .font(.system(size: 11, weight: .bold, design: .rounded))
        }
        .foregroundStyle(colors.fg)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(colors.bg, in: Capsule())
        .fixedSize(horizontal: true, vertical: false)
    }
}

struct AnnouncementFeedCard: View {
    let item: AnnouncementItem

    var body: some View {
        HStack(alignment: .top, spacing: 13) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 8) {
                    AnnouncementCategoryPill(jenis: item.jenis, label: item.jenisLabel)
                    Text(item.createdAtLabel)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Text(item.judul)
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                if !item.snippet.isEmpty {
                    Text(item.snippet)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .lineSpacing(2)
                        .multilineTextAlignment(.leading)
                }

                HStack(spacing: 4) {
                    Text("Baca selengkapnya")
                    Image(systemName: "arrow.right")
                        .font(.system(size: 10, weight: .bold))
                }
                .font(.caption.weight(.bold))
                .foregroundStyle(DS.cobalt)
                .padding(.top, 2)
            }

            Spacer(minLength: 0)

            if let imgStr = item.gambarURL, let url = URL(string: imgStr), !imgStr.isEmpty {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    default:
                        DS.surfaceMuted
                    }
                }
                .frame(width: 82, height: 82)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(DS.hairline, lineWidth: 0.7))
            }
        }
        .bentoCard(padding: 16, radius: 22)
    }
}

struct AnnouncementDetailSheet: View {
    let item: AnnouncementItem
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AtmosphericBackground(tint: DS.violet)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(spacing: 9) {
                            AnnouncementCategoryPill(jenis: item.jenis, label: item.jenisLabel)
                            Text(item.createdAtLabel)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                        }

                        Text(item.judul)
                            .font(.system(.title2, design: .rounded).weight(.heavy))
                            .tracking(-0.3)

                        if let imgStr = item.gambarURL, let url = URL(string: imgStr), !imgStr.isEmpty {
                            AsyncImage(url: url) { phase in
                                switch phase {
                                case .success(let image):
                                    image
                                        .resizable()
                                        .scaledToFit()
                                        .frame(maxWidth: .infinity)
                                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                                        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(DS.hairline, lineWidth: 0.8))
                                case .failure:
                                    EmptyView()
                                default:
                                    ProgressView()
                                        .frame(maxWidth: .infinity, minHeight: 160)
                                }
                            }
                        }

                        Text(item.isiPlain)
                            .font(.body)
                            .lineSpacing(6)
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                            .bentoCard(padding: 18, radius: 22)

                        if !item.links.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("TAUTAN TERKAIT")
                                    .font(.system(size: 10.5, weight: .bold))
                                    .tracking(0.9)
                                    .foregroundStyle(.secondary)

                                ForEach(item.links) { link in
                                    if let url = URL(string: link.url) {
                                        Link(destination: url) {
                                            HStack(spacing: 12) {
                                                IconSquircle(
                                                    systemName: iconForKind(link.kind),
                                                    tint: tintForKind(link.kind),
                                                    size: 42,
                                                    filled: true
                                                )

                                                VStack(alignment: .leading, spacing: 2) {
                                                    Text(link.title)
                                                        .font(.subheadline.weight(.bold))
                                                        .foregroundStyle(.primary)
                                                    Text(link.subtitle)
                                                        .font(.caption2)
                                                        .foregroundStyle(.secondary)
                                                        .lineLimit(1)
                                                }
                                                Spacer()
                                                Image(systemName: "arrow.up.right")
                                                    .font(.caption.weight(.bold))
                                                    .foregroundStyle(.secondary)
                                            }
                                            .bentoCard(padding: 13, radius: 18)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(18)
                }
            }
            .navigationTitle("Pengumuman")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Selesai") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private func iconForKind(_ kind: String) -> String {
        switch kind {
        case "gplay": return "play.fill"
        case "apple": return "apple.logo"
        case "whatsapp": return "message.fill"
        case "form": return "doc.text.fill"
        default: return "safari.fill"
        }
    }

    private func tintForKind(_ kind: String) -> Color {
        switch kind {
        case "gplay": return DS.emerald
        case "apple": return DS.cobalt
        case "whatsapp": return DS.emerald
        default: return DS.cobalt
        }
    }
}
