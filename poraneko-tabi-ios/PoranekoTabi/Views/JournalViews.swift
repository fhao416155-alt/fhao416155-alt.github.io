import SwiftUI

struct JournalArchiveView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager

    var body: some View {
        ZStack {
        AppCanvas()
        ScrollView {
            VStack(spacing: 12) {
                ScreenHeader(title: L10n.archiveTitle, showsBack: true)
                if store.entries.isEmpty {
                    Text(L10n.homeEmptyTitle)
                        .foregroundStyle(theme.palette.textSecondary)
                        .padding(.top, 40)
                }
                ForEach(store.entries) { entry in
                    NavigationLink(value: HomeRoute.entry(entry.id)) {
                        HStack(spacing: 12) {
                            EntryPhoto(entry: entry)
                                .frame(width: 74, height: 74)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(entry.placeLine)
                                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                                    .foregroundStyle(theme.palette.textPrimary)
                                Text(EXIFDate.dayString(entry.captureDate))
                                    .font(.system(size: 12, design: .rounded))
                                    .foregroundStyle(theme.palette.textSecondary)
                                StarRow(rating: entry.rating, tint: theme.palette.accentGold)
                            }
                            Spacer()
                        }
                        .padding(10)
                        .themedCard(radius: 16)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
        }
        }
        .navigationBarHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
    }
}

struct EntryDetailView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.dismiss) private var dismiss
    var entryID: UUID
    @State private var showEditor = false
    @State private var confirmDelete = false

    private var entry: JournalEntry? { store.entry(id: entryID) }
    private var frames: [PolaroidFrame] { FrameCatalog.load() }

    /// Paper colour of each frame's caption area, sampled from the frame art.
    static func framePaperColor(_ id: String) -> Color {
        switch id {
        case "frame_sakura_washi": return Color(hex: "#FFF6F5")
        case "frame_ticket_kraft": return Color(hex: "#EDD5AA")
        case "frame_cat_ears": return Color(hex: "#FFFDF8")
        default: return Color(hex: "#FFF4E1")
        }
    }

    var body: some View {
        ZStack {
        AppCanvas()
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScreenHeader(title: entry?.placeLine ?? L10n.archiveTitle)
                if let entry {
                    let frame = frames.first { $0.id == entry.frameID } ?? frames.first
                    if let frame {
                        FramedPhoto(
                            frame: frame,
                            photoAspectRatio: 4.0 / 3.0,
                            paperColor: Self.framePaperColor(frame.id)
                        ) {
                            EntryPhoto(entry: entry)
                        }
                    } else {
                        EntryPhoto(entry: entry)
                            .frame(height: 280)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    detailRows(entry)
                    HStack {
                        Button(L10n.detailEdit) { showEditor = true }
                            .buttonStyle(.borderedProminent)
                            .tint(theme.palette.primaryButtonBottom)
                            .accessibilityIdentifier("entry.edit")
                        Button(L10n.detailDelete, role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .padding(18)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("entry.detail")
        }
        .navigationBarHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .sheet(isPresented: $showEditor) {
            if let entry {
                EntryEditorView(draft: ImportDraft(entry: entry, image: store.image(for: entry, composited: false)), mode: .edit)
            }
        }
        .confirmationDialog(L10n.detailDeleteConfirm, isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(L10n.commonDelete, role: .destructive) {
                store.deleteEntry(id: entryID)
                dismiss()
            }
            Button(L10n.commonCancel, role: .cancel) {}
        }
    }

    @ViewBuilder
    private func detailRows(_ entry: JournalEntry) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            labeled(L10n.editorDate, EXIFDate.dayString(entry.captureDate))
            labeled(L10n.editorWeather, L10n.weather(entry.weather))
            if !entry.companions.isEmpty {
                labeled(L10n.editorCompanions, entry.companions.joined(separator: "、"))
            }
            if !entry.foodNotes.isEmpty {
                labeled(L10n.editorFood, entry.foodNotes)
            }
            if !entry.spotNotes.isEmpty {
                labeled(L10n.editorNotes, entry.spotNotes)
            }
            if let cost = entry.costJPY {
                labeled(L10n.editorCost, "¥\(cost)")
            }
            StarRow(rating: entry.rating, tint: theme.palette.accentGold, size: 16)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .themedCard()
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(theme.palette.textSecondary)
            Text(value)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(theme.palette.textPrimary)
        }
    }
}

struct WishlistView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @State private var showAdd = false
    @State private var prefectureCode = "JP-01"
    @State private var spot = ""
    @State private var note = ""

    var body: some View {
        ZStack {
        AppCanvas()
        ScrollView {
            VStack(spacing: 12) {
                ScreenHeader(title: L10n.wishlistTitle, trailing: L10n.wishlistAdd) {
                    showAdd = true
                }
                if store.wishlist.isEmpty {
                    Text(L10n.wishlistEmpty)
                        .foregroundStyle(theme.palette.textSecondary)
                        .padding(.top, 24)
                }
                ForEach(store.wishlist) { item in
                    wishlistRow(item)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
        }
        }
        .navigationBarHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .sheet(isPresented: $showAdd) {
            NavigationStack {
                Form {
                    Picker(L10n.editorPrefecture, selection: $prefectureCode) {
                        ForEach(PrefectureCatalog.all) { prefecture in
                            Text(prefecture.localizedName).tag(prefecture.code)
                        }
                    }
                    TextField(L10n.editorSpot, text: $spot)
                    TextField(L10n.editorNotes, text: $note)
                }
                .navigationTitle(L10n.wishlistAdd)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(L10n.commonCancel) { showAdd = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(L10n.commonAdd) {
                            store.addWishlist(
                                WishlistItem(
                                    id: UUID(),
                                    prefectureCode: prefectureCode,
                                    spotName: spot,
                                    note: note,
                                    createdAt: Date(),
                                    isVisited: false,
                                    completedAt: nil,
                                    completedEntryID: nil,
                                    isDemo: false
                                )
                            )
                            spot = ""
                            note = ""
                            showAdd = false
                        }
                    }
                }
            }
        }
    }

    private func wishlistRow(_ item: WishlistItem) -> some View {
        let name = PrefectureCatalog.prefecture(code: item.prefectureCode)?.localizedName ?? item.prefectureCode
        return HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(item.spotName.isEmpty ? name : "\(name)\(AppLanguage.placeSeparator)\(item.spotName)")
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textPrimary)
                Text(item.isVisited ? L10n.wishlistDone : L10n.wishlistPending)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(item.isVisited ? theme.palette.accentGreen : theme.palette.textSecondary)
            }
            Spacer()
            if item.isVisited {
                StickerGlyph(name: StickerCatalog.goldStamp)
                    .frame(width: 36, height: 36)
            }
            Button {
                store.deleteWishlist(id: item.id)
            } label: {
                Image(systemName: "trash")
                    .foregroundStyle(theme.palette.textSecondary)
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .themedCard(radius: 16)
    }
}
