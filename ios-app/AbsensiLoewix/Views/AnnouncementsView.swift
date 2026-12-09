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
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                Picker("Kategori", selection: $selectedFilter) {
                    ForEach(filters, id: \.id) { f in
                        Text(f.label).tag(f.id)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: selectedFilter) { _ in Haptics.light() }

                if !filteredItems.isEmpty {
                    LazyVStack(spacing: 12) {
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
                    ProgressView().controlSize(.large).padding(.top, 96)
                } else if let errorMessage {
                    Text(errorMessage).font(.subheadline).foregroundStyle(.secondary).padding(.top, 48)
                } else {
                    Text("Belum ada pengumuman pada kategori ini.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.top, 56)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .background(DS.canvas.ignoresSafeArea())
        .navigationTitle("Pengumuman")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            Haptics.light()
            await loadAnnouncements()
        }
        .task {
            if items.isEmpty { await loadAnnouncements() }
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

struct AnnouncementCategoryTag: View {
    let jenis: String
    let label: String

    private var color: Color {
        switch jenis.lowercased() {
        case "penting": return DS.danger
        case "acara": return DS.warning
        default: return DS.accent
        }
    }

    var body: some View {
        Text(label.uppercased())
            .font(.system(size: 10.5, weight: .bold))
            .tracking(0.6)
            .foregroundStyle(color)
    }
}

struct AnnouncementFeedCard: View {
    let item: AnnouncementItem

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    AnnouncementCategoryTag(jenis: item.jenis, label: item.jenisLabel)
                    Text("·")
                        .foregroundStyle(.tertiary)
                    Text(item.createdAtLabel)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Text(item.judul)
                    .font(.subheadline.weight(.semibold))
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
                .frame(width: 68, height: 68)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .cleanCard(padding: 15)
    }
}

struct AnnouncementDetailSheet: View {
    let item: AnnouncementItem
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            AnnouncementCategoryTag(jenis: item.jenis, label: item.jenisLabel)
                            Text("·").foregroundStyle(.tertiary)
                            Text(item.createdAtLabel)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Text(item.judul)
                            .font(.title3.weight(.bold))
                    }

                    if let imgStr = item.gambarURL, let url = URL(string: imgStr), !imgStr.isEmpty {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let image):
                                image
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxWidth: .infinity)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            case .failure:
                                EmptyView()
                            default:
                                ProgressView().frame(maxWidth: .infinity, minHeight: 140)
                            }
                        }
                    }

                    Text(item.isiPlain)
                        .font(.body)
                        .lineSpacing(5)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cleanCard(padding: 16)

                    if !item.links.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            CleanSectionHeader(title: "Tautan")
                            VStack(spacing: 0) {
                                ForEach(Array(item.links.enumerated()), id: \.element.id) { idx, link in
                                    if let url = URL(string: link.url) {
                                        Link(destination: url) {
                                            HStack(spacing: 12) {
                                                Image(systemName: "arrow.up.right.square")
                                                    .font(.body)
                                                    .foregroundStyle(DS.accent)
                                                VStack(alignment: .leading, spacing: 2) {
                                                    Text(link.title)
                                                        .font(.subheadline.weight(.medium))
                                                        .foregroundStyle(.primary)
                                                    Text(link.subtitle)
                                                        .font(.caption2)
                                                        .foregroundStyle(.secondary)
                                                        .lineLimit(1)
                                                }
                                                Spacer()
                                                Image(systemName: "chevron.right")
                                                    .font(.caption2.weight(.semibold))
                                                    .foregroundStyle(.tertiary)
                                            }
                                            .padding(.horizontal, 15)
                                            .padding(.vertical, 12)
                                        }
                                        if idx < item.links.count - 1 {
                                            Divider().overlay(DS.hairline).padding(.leading, 44)
                                        }
                                    }
                                }
                            }
                            .cleanCard(padding: 0)
                        }
                    }
                }
                .padding(16)
            }
            .background(DS.canvas.ignoresSafeArea())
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
}
