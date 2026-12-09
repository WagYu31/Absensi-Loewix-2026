import SwiftUI

struct AnnouncementsView: View {
    @EnvironmentObject private var authStore: AuthStore

    @State private var items: [AnnouncementItem] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var selectedItem: AnnouncementItem?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if !items.isEmpty {
                    LazyVStack(spacing: 14) {
                        ForEach(items) { item in
                            Button {
                                selectedItem = item
                            } label: {
                                AnnouncementFeedCard(item: item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } else if isLoading {
                    ProgressView("Memuat pengumuman...")
                        .padding(.top, 64)
                } else if let errorMessage {
                    Text(errorMessage)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.top, 48)
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "megaphone")
                            .font(.system(size: 40))
                            .foregroundStyle(.secondary)
                        Text("Belum Ada Pengumuman")
                            .font(.headline)
                    }
                    .padding(.top, 64)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Pengumuman")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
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
            return (.red, Color.red.opacity(0.14))
        case "acara":
            return (.purple, Color.purple.opacity(0.14))
        default:
            return (.blue, Color.blue.opacity(0.14))
        }
    }

    var body: some View {
        Text(label)
            .font(.caption2.weight(.bold))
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
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    AnnouncementCategoryPill(jenis: item.jenis, label: item.jenisLabel)
                    Text(item.createdAtLabel)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Text(item.judul)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                if !item.snippet.isEmpty {
                    Text(item.snippet)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                HStack(spacing: 4) {
                    Text("Baca selengkapnya")
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.accentColor)
                .padding(.top, 2)
            }

            Spacer(minLength: 0)

            if let imgStr = item.gambarURL, let url = URL(string: imgStr), !imgStr.isEmpty {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    default:
                        Color(.tertiarySystemFill)
                    }
                }
                .frame(width: 78, height: 78)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct AnnouncementDetailSheet: View {
    let item: AnnouncementItem
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 8) {
                        AnnouncementCategoryPill(jenis: item.jenis, label: item.jenisLabel)
                        Text(item.createdAtLabel)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Text(item.judul)
                        .font(.title3.weight(.bold))

                    if let imgStr = item.gambarURL, let url = URL(string: imgStr), !imgStr.isEmpty {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let image):
                                image
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxWidth: .infinity)
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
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
                        .lineSpacing(5)
                        .foregroundStyle(.primary)
                        .textSelection(.enabled)

                    if !item.links.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Tautan Terkait")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)

                            ForEach(item.links) { link in
                                if let url = URL(string: link.url) {
                                    Link(destination: url) {
                                        HStack(spacing: 12) {
                                            Image(systemName: iconForKind(link.kind))
                                                .font(.title3)
                                                .foregroundStyle(.white)
                                                .frame(width: 40, height: 40)
                                                .background(tintForKind(link.kind), in: RoundedRectangle(cornerRadius: 11, style: .continuous))

                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(link.title)
                                                    .font(.subheadline.weight(.semibold))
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
                                        .padding(12)
                                        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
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
        case "gplay": return .green
        case "apple": return .primary
        case "whatsapp": return .green
        default: return .blue
        }
    }
}
