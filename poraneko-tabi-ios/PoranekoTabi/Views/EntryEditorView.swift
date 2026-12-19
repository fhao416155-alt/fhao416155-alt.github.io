import SwiftUI

struct EntryEditorView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.dismiss) private var dismiss

    enum Mode { case create, edit }

    @State private var draft: ImportDraft
    var mode: Mode
    var onSaved: () -> Void
    var onSavedEntry: ((JournalEntry) -> Void)?
    var onBack: () -> Void
    @State private var companionDraft = ""
    @State private var costText = ""
    @State private var showPrefectures = false

    init(
        draft: ImportDraft,
        mode: Mode,
        onSaved: @escaping () -> Void = {},
        onSavedEntry: ((JournalEntry) -> Void)? = nil,
        onBack: @escaping () -> Void = {}
    ) {
        _draft = State(initialValue: draft)
        self.mode = mode
        self.onSaved = onSaved
        self.onSavedEntry = onSavedEntry
        self.onBack = onBack
        _costText = State(initialValue: draft.costJPY.map(String.init) ?? "")
    }

    var body: some View {
        ZStack {
        AppCanvas()
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScreenHeader(title: L10n.editorTitle, backAction: mode == .create ? onBack : nil, trailing: L10n.editorSave) {
                    save()
                }
                if let image = draft.image {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(theme.palette.cardBgSecondary)
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: 220)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .padding(6)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 232)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(theme.palette.cardBorder, lineWidth: 1)
                    )
                }
                if draft.latitude == nil && draft.prefectureCode == nil {
                    Text(L10n.editorNoGPS)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(theme.palette.textSecondary)
                }
                field(L10n.editorPrefecture) {
                    Button(prefectureTitle) { showPrefectures = true }
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.palette.textPrimary)
                }
                field(L10n.editorCity) {
                    TextField(L10n.editorCity, text: $draft.city)
                }
                field(L10n.editorSpot) {
                    TextField(L10n.editorSpot, text: $draft.spotName)
                }
                field(L10n.editorDate) {
                    DatePicker("", selection: $draft.captureDate, displayedComponents: .date)
                        .labelsHidden()
                }
                field(L10n.editorWeather) {
                    HStack(spacing: 8) {
                        ForEach(WeatherSymbol.allCases) { symbol in
                            Button {
                                draft.weather = symbol
                            } label: {
                                WeatherGlyph(symbol: symbol, size: 32)
                                    .padding(4)
                                    .background(
                                        Circle().fill(draft.weather == symbol ? theme.palette.accentGold.opacity(0.35) : Color.clear)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(L10n.weather(symbol))
                        }
                    }
                }
                field(L10n.editorCompanions) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            TextField(L10n.editorCompanionPlaceholder, text: $companionDraft)
                            Button(L10n.commonAdd) {
                                let name = companionDraft.trimmingCharacters(in: .whitespaces)
                                guard !name.isEmpty else { return }
                                draft.companions.append(name)
                                companionDraft = ""
                            }
                        }
                        chipWrap(draft.companions) { name in
                            draft.companions.removeAll { $0 == name }
                        }
                    }
                }
                field(L10n.editorTags) {
                    chipWrap(MoodTag.allCases.map(\.rawValue), selected: Set(draft.moodTags)) { id in
                        if draft.moodTags.contains(id) {
                            draft.moodTags.removeAll { $0 == id }
                        } else {
                            draft.moodTags.append(id)
                        }
                    }
                }
                field(L10n.editorFood) {
                    TextField(L10n.editorFood, text: $draft.foodNotes)
                }
                field(L10n.editorNotes) {
                    TextField(L10n.editorNotes, text: $draft.spotNotes)
                }
                field(L10n.editorCost) {
                    TextField("0", text: $costText)
                        .keyboardType(.numberPad)
                }
                field(L10n.editorRating) {
                    StarRow(rating: draft.rating, tint: theme.palette.accentGold, size: 22) { value in
                        draft.rating = value
                    }
                }
                Toggle(L10n.editorFavorite, isOn: $draft.isFavorite)
                    .tint(theme.palette.accentGold)
                    .foregroundStyle(theme.palette.textPrimary)
            }
            .padding(.horizontal, mode == .edit ? 18 : 0)
            .padding(.top, mode == .edit ? 12 : 0)
            .padding(.bottom, 24)
        }
        .scrollContentBackground(.hidden)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("entry.editor")

        .sheet(isPresented: $showPrefectures) {
            NavigationStack {
                List(PrefectureCatalog.all) { prefecture in
                    Button(prefecture.localizedName) {
                        draft.prefectureCode = prefecture.code
                        showPrefectures = false
                    }
                    .foregroundStyle(theme.palette.textPrimary)
                }
                .navigationTitle(L10n.editorChoose)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(L10n.commonClose) { showPrefectures = false }
                    }
                }
            }
        }
    }

    private var prefectureTitle: String {
        if let code = draft.prefectureCode, let prefecture = PrefectureCatalog.prefecture(code: code) {
            return prefecture.localizedName
        }
        return L10n.editorChoose
    }

    private func field<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(theme.palette.textSecondary)
            content()
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundStyle(theme.palette.textPrimary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .themedCard(radius: 16)
    }

    private func chipWrap(_ items: [String], selected: Set<String>? = nil, tap: @escaping (String) -> Void) -> some View {
        FlexibleChips(items: items, selected: selected, tap: tap)
    }

    private func save() {
        draft.costJPY = Int(costText.filter(\.isNumber))
        let existing = draft.existingID.flatMap { store.entry(id: $0) }
        let entry = draft.makeEntry(fallback: existing)
        let original = draft.image
        let composited = original.map { StickerCompositor.composite(image: $0, stickers: draft.stickers) }
        do {
            if mode == .edit, existing != nil {
                try store.updateEntry(entry, original: original, composited: composited)
            } else if let original, let composited {
                try store.addEntry(entry, original: original, composited: composited)
            } else {
                try store.updateEntry(entry)
            }
            onSavedEntry?(entry)
            onSaved()
            if mode == .edit {
                dismiss()
            }
        } catch {
            onSaved()
        }
    }
}

private struct FlexibleChips: View {
    @EnvironmentObject private var theme: ThemeManager
    var items: [String]
    var selected: Set<String>?
    var tap: (String) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 6)], alignment: .leading, spacing: 6) {
            ForEach(items, id: \.self) { item in
                let on = selected?.contains(item) ?? true
                Button(L10n.mood(item)) { tap(item) }
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(on ? theme.palette.textPrimary : theme.palette.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(on ? theme.palette.accentGold.opacity(0.35) : theme.palette.cardBgSecondary))
                    .buttonStyle(.plain)
            }
        }
    }
}
