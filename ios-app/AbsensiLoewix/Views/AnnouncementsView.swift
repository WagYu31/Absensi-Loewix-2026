import SwiftUI

struct AnnouncementsView: View {
    @EnvironmentObject private var authStore: AuthStore

    @State private var items: [AnnouncementItem] = []
    @State private var selectedFilter = "all"
    @State private var selectedItem: AnnouncementItem?
    @State private var isLoading = false
    @State private var errorMessage: String?

    private var filtered: [AnnouncementItem] {
        switch selectedFilter {
        case "urgent": return items.filter { $0.jenis.lowercased() == "urgent" }
        case "info": return items.filter { $0.jenis.lowercased() != "urgent" }
        default: return items
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                filterRow

                if let errorMessage {
                    InlineNotice(text: errorMessage, tone: .error)
                }

                if isLoading && items.isEmpty {
                    ForEach(0..<3, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: DS.radiusCard).fill(DS.surfaceMuted).frame(height: 118)
                    }
                    .redacted(reason: .placeholder)
                } else if filtered.isEmpty {
                    EmptyStateView(
                        icon: "megaphone",
                        title: "Belum Ada Pengumuman",
                        message: "Semua pengumuman terbaru dari perusahaan akan muncul di sini."
                    )
                } else {
                    VStack(spacing: 12) {
                        ForEach(filtered) { item in
                            Button {
                                Haptics.light()
                                selectedItem = item
                            } label: {
                                announcementCard(item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, DS.pagePadding)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .background(DS.canvas.ignoresSafeArea())
        .navigationTitle("Pengumuman")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await loadAnnouncements() }
        .task { await loadAnnouncements() }
        .sheet(item: $selectedItem) { item in
            AnnouncementDetailSheet(item: item)
        }
    }

    private var filterRow: some View {
        HStack(spacing: 8) {
            filterPill(id: "all", title: "Semua")
            filterPill(id: "urgent", title: "Penting")
            filterPill(id: "info", title: "Informasi")
            Spacer()
        }
    }

    private func filterPill(id: String, title: String) -> some View {
        let active = selectedFilter == id
        return Button {
            Haptics.light()
            selectedFilter = id
        } label: {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(active ? .white : DS.inkSecondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Capsule().fill(active ? DS.cerulean : DS.surface))
                .overlay(Capsule().strokeBorder(active ? Color.clear : DS.border, lineWidth: 0.75))
        }
        .buttonStyle(.plain)
    }

    private func announcementCard(_ item: AnnouncementItem) -> some View {
        let isUrgent = item.jenis.lowercased() == "urgent"
        let accent = isUrgent ? DS.danger : DS.cerulean
        let tintBg = isUrgent ? DS.dangerTint : DS.ceruleanTint

        return HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(accent)
                .frame(width: 3.5)
                .padding(.vertical, 2)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 7) {
                    Text(item.jenisLabel.uppercased())
                        .font(.system(size: 10, weight: .heavy))
                        .tracking(0.6)
                        .foregroundStyle(accent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(tintBg))
                    Text(item.createdAtLabel)
                        .font(.system(size: 11.5))
                        .foregroundStyle(DS.inkTertiary)
                }

                Text(item.judul)
                    .font(.system(size: 15.5, weight: .bold))
                    .foregroundStyle(DS.ink)
                    .multilineTextAlignment(.leading)

                if !item.snippet.isEmpty {
                    Text(item.snippet)
                        .font(.system(size: 13))
                        .foregroundStyle(DS.inkSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }

            Spacer(minLength: 4)

            if let img = item.gambarURL, !img.isEmpty {
                FaceThumbnail(urlString: img, size: 64, cornerRadius: 12, fallbackIcon: "megaphone")
            }
        }
        .loewixCard(padding: 14)
    }

    private func loadAnnouncements() async {
        guard let token = authStore.token else { return }
        isLoading = true
        defer { isLoading = false }
        errorMessage = nil
        do {
            items = try await APIClient.shared.fetchAnnouncements(token: token)
        } catch {
            authStore.handleUnauthorizedIfNeeded(error)
            errorMessage = error.localizedDescription
        }
    }
}

private struct AnnouncementDetailSheet: View {
    let item: AnnouncementItem
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let isUrgent = item.jenis.lowercased() == "urgent"
        let accent = isUrgent ? DS.danger : DS.cerulean

        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 8) {
                        Text(item.jenisLabel.uppercased())
                            .font(.system(size: 10.5, weight: .heavy))
                            .tracking(0.8)
                            .foregroundStyle(accent)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(isUrgent ? DS.dangerTint : DS.ceruleanTint))

                        Text(item.createdAtLabel)
                            .font(.system(size: 12.5))
                            .foregroundStyle(DS.inkSecondary)
                    }

                    Text(item.judul)
                        .font(.system(size: 21, weight: .bold))
                        .foregroundStyle(DS.ink)

                    if let raw = item.gambarURL, !raw.isEmpty, let url = URL(string: raw) {
                        AsyncImage(url: url) { phase in
                            if case .success(let img) = phase {
                                img.resizable()
                                    .scaledToFit()
                                    .frame(maxWidth: .infinity)
                                    .clipShape(RoundedRectangle(cornerRadius: DS.radiusCard, style: .continuous))
                            }
                        }
                    }

                    Text(item.isiPlain)
                        .font(.system(size: 15))
                        .foregroundStyle(DS.ink)
                        .lineSpacing(5)

                    if !item.links.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            LoewixSectionHeader(title: "Tautan Terkait", dotColor: DS.cerulean)
                            ForEach(item.links) { link in
                                if let url = URL(string: link.url) {
                                    Link(destination: url) {
                                        HStack(spacing: 12) {
                                            Image(systemName: "arrow.up.right.square.fill")
                                                .font(.system(size: 18))
                                                .foregroundStyle(DS.cerulean)
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(link.title)
                                                    .font(.system(size: 14, weight: .semibold))
                                                    .foregroundStyle(DS.ink)
                                                if !link.subtitle.isEmpty {
                                                    Text(link.subtitle)
                                                        .font(.system(size: 12))
                                                        .foregroundStyle(DS.inkSecondary)
                                                        .lineLimit(1)
                                                }
                                            }
                                            Spacer()
                                            Image(systemName: "chevron.right")
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundStyle(DS.inkTertiary)
                                        }
                                        .loewixCard(padding: 13)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(DS.pagePadding)
            }
            .background(DS.canvas.ignoresSafeArea())
            .navigationTitle("Detail Pengumuman")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tutup") { dismiss() }
                }
            }
        }
    }
}
