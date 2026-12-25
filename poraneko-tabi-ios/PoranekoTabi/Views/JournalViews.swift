import SwiftUI

struct JournalArchiveView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage

    @State private var searchText: String = ""
    @State private var viewMode: ArchiveViewMode = .grid
    @State private var activeFilter: ArchiveFilter = .all
    @State private var isSelectingForCollage: Bool = false
    @State private var selectedEntryIDs: [UUID] = []
    @Environment(\.dismiss) private var dismiss
    @State private var collageLaunchIDs: CollageLaunchBox?
    @State private var showReportCard = false

    enum ArchiveViewMode: String, CaseIterable {
        case grid, list
    }

    enum ArchiveFilter: Hashable, Identifiable {
        case all
        case month(year: Int, month: Int)
        case prefecture(code: String)

        var id: String {
            switch self {
            case .all: return "all"
            case .month(let y, let m): return "m-\(y)-\(m)"
            case .prefecture(let c): return "p-\(c)"
            }
        }
    }

    private struct YearMonth: Hashable, Identifiable {
        let year: Int
        let month: Int
        var id: String { "\(year)-\(month)" }
    }

    private struct MonthSection: Identifiable {
        let year: Int
        let month: Int
        let entries: [JournalEntry]
        var id: String { "\(year)-\(month)" }
    }

    private struct CollageLaunchBox: Identifiable {
        let id = UUID()
        let entryIDs: [UUID]
    }

    private let gridColumns = [
        GridItem(.flexible(), spacing: 6),
        GridItem(.flexible(), spacing: 6),
        GridItem(.flexible(), spacing: 6)
    ]

    private var sortedEntries: [JournalEntry] {
        store.entries.sorted { $0.captureDate > $1.captureDate }
    }

    private var availableMonths: [YearMonth] {
        let cal = Calendar.current
        var seen = Set<String>()
        var result: [YearMonth] = []
        for entry in sortedEntries {
            let comps = cal.dateComponents([.year, .month], from: entry.captureDate)
            let y = comps.year ?? 2026
            let m = comps.month ?? 1
            let key = "\(y)-\(m)"
            if !seen.contains(key) {
                seen.insert(key)
                result.append(YearMonth(year: y, month: m))
            }
        }
        return result
    }

    private var availablePrefectures: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for entry in sortedEntries {
            if let code = entry.prefectureCode, !code.isEmpty, !seen.contains(code) {
                seen.insert(code)
                result.append(code)
            }
        }
        return result
    }

    private var filteredEntries: [JournalEntry] {
        let cal = Calendar.current
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return sortedEntries.filter { entry in
            switch activeFilter {
            case .all:
                break
            case .month(let y, let m):
                let c = cal.dateComponents([.year, .month], from: entry.captureDate)
                if c.year != y || c.month != m { return false }
            case .prefecture(let code):
                if entry.prefectureCode != code { return false }
            }

            if query.isEmpty { return true }
            let prefName = entry.prefectureCode.flatMap { PrefectureCatalog.prefecture(code: $0)?.localizedName } ?? ""
            let haystack = [
                entry.placeLine,
                entry.spotName,
                entry.city,
                prefName,
                entry.spotNotes,
                entry.foodNotes
            ].joined(separator: " ").lowercased()
            return haystack.contains(query)
        }
    }

    private var groupedSections: [MonthSection] {
        let cal = Calendar.current
        var dict: [String: (year: Int, month: Int, entries: [JournalEntry])] = [:]
        var order: [String] = []

        for entry in filteredEntries {
            let comps = cal.dateComponents([.year, .month], from: entry.captureDate)
            let y = comps.year ?? 2026
            let m = comps.month ?? 1
            let key = "\(y)-\(m)"
            if dict[key] == nil {
                order.append(key)
                dict[key] = (y, m, [entry])
            } else {
                dict[key]?.entries.append(entry)
            }
        }
        return order.compactMap { key in
            guard let item = dict[key] else { return nil }
            return MonthSection(year: item.year, month: item.month, entries: item.entries)
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            AppCanvas()

            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(theme.palette.textTitle)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg))
                    }
                    .buttonStyle(.plain)

                    Text(L10n.archiveTitle)
                        .font(.system(size: 20, weight: .heavy, design: .rounded))
                        .foregroundStyle(theme.palette.textTitle)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    Spacer(minLength: 4)

                    if !isSelectingForCollage {
                        Button {
                            showReportCard = true
                        } label: {
                            HStack(spacing: 4) {
                                Text("🏆")
                                    .font(.system(size: 11.5))
                                Text(L10n.reportEntryShort)
                                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(theme.palette.textTitle)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6.5)
                            .background(
                                Capsule()
                                    .fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg)
                                    .overlay(
                                        Capsule().stroke(theme.palette.cardBorder, lineWidth: 1.1)
                                    )
                            )
                            .fixedSize(horizontal: true, vertical: false)
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            if isSelectingForCollage {
                                isSelectingForCollage = false
                                selectedEntryIDs.removeAll()
                            } else {
                                isSelectingForCollage = true
                            }
                        }
                    } label: {
                        Text(isSelectingForCollage ? L10n.archiveCancelSelect : L10n.archiveMakeCollage)
                            .font(.system(size: 12, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6.5)
                            .background(
                                Capsule().fill(
                                    LinearGradient(
                                        colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                            )
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 8)

                // Search bar + Grid/List toggle
                HStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(theme.palette.textSecondary)
                        TextField(L10n.archiveSearchPlaceholder, text: $searchText)
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(theme.palette.textPrimary)
                        if !searchText.isEmpty {
                            Button {
                                searchText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 13))
                                    .foregroundStyle(theme.palette.textSecondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8.5)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .stroke(theme.palette.cardBorder, lineWidth: 1.1)
                    )

                    HStack(spacing: 2) {
                        modeButton(.grid, symbol: "square.grid.3x3.fill")
                        modeButton(.list, symbol: "list.bullet")
                    }
                    .padding(3)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(theme.palette.cardBorder, lineWidth: 1.1)
                    )
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 8)

                // Horizontal quick filter pills (All + Months + Visited Prefectures)
                if !store.entries.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            filterChip(title: L10n.archiveFilterAll, symbol: nil, filter: .all)

                            ForEach(availableMonths) { ym in
                                filterChip(
                                    title: monthPillTitle(year: ym.year, month: ym.month),
                                    symbol: "calendar",
                                    filter: .month(year: ym.year, month: ym.month)
                                )
                            }

                            ForEach(availablePrefectures, id: \.self) { code in
                                let name = PrefectureCatalog.prefecture(code: code)?.shortName ?? code
                                filterChip(
                                    title: name,
                                    symbol: "mappin.and.ellipse",
                                    filter: .prefecture(code: code)
                                )
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 2)
                    }
                    .padding(.bottom, 8)
                }

                if isSelectingForCollage {
                    Text(L10n.archiveSelectHint)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.palette.primaryButtonBottom)
                        .padding(.bottom, 6)
                }

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        if store.entries.isEmpty {
                            Text(L10n.homeEmptyTitle)
                                .foregroundStyle(theme.palette.textSecondary)
                                .frame(maxWidth: .infinity)
                                .padding(.top, 50)
                        } else if groupedSections.isEmpty {
                            Text(L10n.archiveNoMatches)
                                .foregroundStyle(theme.palette.textSecondary)
                                .frame(maxWidth: .infinity)
                                .padding(.top, 50)
                        } else {
                            ForEach(groupedSections) { section in
                                VStack(alignment: .leading, spacing: 10) {
                                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                                        Text(monthHeaderTitle(year: section.year, month: section.month))
                                            .font(.system(size: 17, weight: .heavy, design: .rounded))
                                            .foregroundStyle(theme.palette.textTitle)
                                        Text(L10n.archiveMonthCount(section.entries.count))
                                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                            .foregroundStyle(theme.palette.textSecondary)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(
                                                Capsule().fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg)
                                            )
                                        Spacer()
                                    }

                                    if viewMode == .grid {
                                        LazyVGrid(columns: gridColumns, spacing: 6) {
                                            ForEach(section.entries) { entry in
                                                gridCell(for: entry)
                                            }
                                        }
                                    } else {
                                        VStack(spacing: 10) {
                                            ForEach(section.entries) { entry in
                                                listRow(for: entry)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 4)
                    .padding(.bottom, isSelectingForCollage ? 150 : 112)
                }
            }

            // Floating multi-select collage launch bar
            if isSelectingForCollage {
                HStack(spacing: 12) {
                    Button {
                        let targetIDs = selectedEntryIDs.isEmpty
                            ? Array(filteredEntries.prefix(9).map(\.id))
                            : selectedEntryIDs
                        collageLaunchIDs = CollageLaunchBox(entryIDs: targetIDs)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles.rectangle.stack.fill")
                                .font(.system(size: 14, weight: .bold))
                            Text(
                                selectedEntryIDs.isEmpty
                                    ? L10n.archiveGoCollageFiltered
                                    : L10n.archiveGoCollageCount(selectedEntryIDs.count)
                            )
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(
                            Capsule().fill(
                                LinearGradient(
                                    colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                        )
                        .shadow(color: theme.palette.primaryButtonBottom.opacity(0.35), radius: 8, y: 4)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 98)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .navigationBarHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .sheet(item: $collageLaunchIDs) { box in
            TravelCollageStudioView(initialEntryIDs: box.entryIDs)
                .environmentObject(store)
                .environmentObject(theme)
                .environmentObject(language)
        }
        .sheet(isPresented: $showReportCard) {
            TravelReportCardView()
                .environmentObject(store)
                .environmentObject(theme)
                .environmentObject(language)
        }
    }

    // MARK: - Subviews

    private func modeButton(_ mode: ArchiveViewMode, symbol: String) -> some View {
        let active = viewMode == mode
        return Button {
            withAnimation(.easeInOut(duration: 0.15)) {
                viewMode = mode
            }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(active ? .white : theme.palette.textSecondary)
                .frame(width: 30, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(active ? theme.palette.primaryButtonBottom : Color.clear)
                )
        }
        .buttonStyle(.plain)
    }

    private func filterChip(title: String, symbol: String?, filter: ArchiveFilter) -> some View {
        let active = activeFilter == filter
        return Button {
            withAnimation(.easeInOut(duration: 0.15)) {
                activeFilter = filter
            }
        } label: {
            HStack(spacing: 4) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 10.5, weight: .bold))
                }
                Text(title)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .lineLimit(1)
            }
            .foregroundStyle(active ? .white : theme.palette.textTitle)
            .padding(.horizontal, 11)
            .padding(.vertical, 6.5)
            .background(
                Capsule().fill(
                    active
                        ? theme.palette.primaryButtonBottom
                        : (theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg)
                )
            )
            .overlay(
                Capsule().stroke(active ? Color.clear : theme.palette.cardBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func gridCell(for entry: JournalEntry) -> some View {
        let orderIndex = selectedEntryIDs.firstIndex(of: entry.id)
        let cardContent = ZStack(alignment: .bottomLeading) {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay(
                    EntryPhoto(entry: entry)
                        .scaledToFill()
                )
                .clipped()

            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.55)],
                startPoint: .center,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 1) {
                if !entry.placeLine.isEmpty {
                    Text(entry.placeLine)
                        .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                Text(shortDayString(entry.captureDate))
                    .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.88))
                    .lineLimit(1)
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 5)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(orderIndex != nil ? theme.palette.primaryButtonBottom : Color.white.opacity(0.35), lineWidth: orderIndex != nil ? 2.5 : 0.8)
        )
        .overlay(alignment: .topTrailing) {
            if isSelectingForCollage {
                if let idx = orderIndex {
                    Text("\(idx + 1)")
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(theme.palette.primaryButtonBottom))
                        .padding(5)
                } else {
                    Circle()
                        .fill(Color.black.opacity(0.28))
                        .overlay(Circle().stroke(Color.white, lineWidth: 1.5))
                        .frame(width: 22, height: 22)
                        .padding(5)
                }
            }
        }

        if isSelectingForCollage {
            Button {
                toggleSelection(entry.id)
            } label: {
                cardContent
            }
            .buttonStyle(.plain)
        } else {
            NavigationLink(value: HomeRoute.entry(entry.id)) {
                cardContent
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private func listRow(for entry: JournalEntry) -> some View {
        let orderIndex = selectedEntryIDs.firstIndex(of: entry.id)
        let rowBody = HStack(spacing: 12) {
            if isSelectingForCollage {
                if let idx = orderIndex {
                    Text("\(idx + 1)")
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(theme.palette.primaryButtonBottom))
                } else {
                    Circle()
                        .stroke(theme.palette.textSecondary, lineWidth: 1.5)
                        .frame(width: 24, height: 24)
                }
            }

            EntryPhoto(entry: entry)
                .scaledToFill()
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(entry.placeLine.isEmpty ? EXIFDate.dayString(entry.captureDate) : entry.placeLine)
                    .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textPrimary)
                    .lineLimit(1)
                Text(EXIFDate.dayString(entry.captureDate))
                    .font(.system(size: 12, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
                StarRow(rating: entry.rating, tint: theme.palette.accentGold)
            }
            Spacer()
        }
        .padding(10)
        .themedCard(radius: 16)

        if isSelectingForCollage {
            Button {
                toggleSelection(entry.id)
            } label: {
                rowBody
            }
            .buttonStyle(.plain)
        } else {
            NavigationLink(value: HomeRoute.entry(entry.id)) {
                rowBody
            }
            .buttonStyle(.plain)
        }
    }

    private func toggleSelection(_ id: UUID) {
        if let idx = selectedEntryIDs.firstIndex(of: id) {
            selectedEntryIDs.remove(at: idx)
        } else if selectedEntryIDs.count < 9 {
            selectedEntryIDs.append(id)
        }
    }

    private func monthHeaderTitle(year: Int, month: Int) -> String {
        if language.effective == .en {
            var comps = DateComponents()
            comps.year = year
            comps.month = month
            comps.day = 1
            if let date = Calendar.current.date(from: comps) {
                let f = DateFormatter()
                f.locale = Locale(identifier: "en_US")
                f.dateFormat = "MMM yyyy"
                return f.string(from: date)
            }
            return "\(year)-\(month)"
        }
        return "\(year)年 \(month)月"
    }

    private func monthPillTitle(year: Int, month: Int) -> String {
        if language.effective == .en {
            return String(format: "%d/%02d", year, month)
        }
        return "\(year)年\(month)月"
    }

    private func shortDayString(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MM/dd"
        return f.string(from: date)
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
                        // Use the frame's own (near-square) photo window, like the home card,
                        // and fit the whole photo inside it so the top is never cut off.
                        // Paper behind fills the margins when the photo is not square.
                        FramedPhoto(
                            frame: frame,
                            paperColor: Self.framePaperColor(frame.id)
                        ) {
                            ZStack {
                                Self.framePaperColor(frame.id)
                                EntryPhoto(entry: entry, showsWholeImage: true)
                            }
                        }
                    } else {
                        EntryPhoto(entry: entry, showsWholeImage: true)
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
    @EnvironmentObject private var language: AppLanguage
    @State private var showAdd = false
    @State private var showPlanner = false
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
                Button {
                    showPlanner = true
                } label: {
                    HStack(spacing: 11) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color(hex: "#DFF5EC"))
                                .frame(width: 40, height: 40)
                            Text("🗓️")
                                .font(.system(size: 20))
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.planWishlistBannerTitle)
                                .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                                .foregroundStyle(theme.palette.textTitle)
                                .lineLimit(1)
                                .minimumScaleFactor(0.82)
                            Text(L10n.planWishlistBannerSub)
                                .font(.system(size: 11.5, weight: .medium, design: .rounded))
                                .foregroundStyle(theme.palette.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(theme.palette.primaryButtonBottom)
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, 10)
                    .themedCard(radius: 16)
                }
                .buttonStyle(.plain)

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
        .sheet(isPresented: $showPlanner) {
            ItineraryPlannerView()
                .environmentObject(store)
                .environmentObject(theme)
                .environmentObject(language)
        }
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
