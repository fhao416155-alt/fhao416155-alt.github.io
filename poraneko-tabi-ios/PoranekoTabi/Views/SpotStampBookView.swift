import SwiftUI

private struct SpotEntryBox: Identifiable {
    let id: UUID
}

enum SpotCategoryFilter: String, CaseIterable, Identifiable {
    case all
    case classic
    case local
    case checked

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return L10n.spotsFilterAll
        case .classic: return L10n.spotsFilterClassic
        case .local: return L10n.spotsFilterLocal
        case .checked: return L10n.spotsFilterChecked
        }
    }
}

// MARK: - Nationwide 47-Prefecture Spot Stamp Book

struct SpotStampBookView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    @EnvironmentObject private var subscription: SubscriptionManager
    @Environment(\.dismiss) private var dismiss

    @State private var searchText = ""
    @State private var selectedRegion: SpotRegionGroup? = nil
    @State private var selectedSeason: SpotSeason? = nil
    @State private var categoryFilter: SpotCategoryFilter = .all
    @State private var activeCheckInSpot: TravelSpot?
    @State private var viewingDetailSpot: TravelSpot?
    @State private var viewingEntryBox: SpotEntryBox?
    @State private var showItineraryPlanner = false
    @State private var showReportCard = false

    private var totalCount: Int { SpotCatalog.all.count }
    private var checkedCount: Int { store.totalCheckedInSpotsCount }
    private var progressRatio: Double {
        totalCount > 0 ? Double(checkedCount) / Double(totalCount) : 0
    }

    private var filteredPrefectureSections: [(prefecture: Prefecture, spots: [TravelSpot])] {
        let candidatePrefectures: [Prefecture]
        if let selectedRegion {
            candidatePrefectures = SpotCatalog.prefectures(in: selectedRegion)
        } else {
            candidatePrefectures = PrefectureCatalog.all
        }

        return candidatePrefectures.compactMap { pref in
            let spots = SpotCatalog.spots(forPrefecture: pref.code).filter { spot in
                switch categoryFilter {
                case .all: break
                case .classic: if spot.category != .classic { return false }
                case .local: if spot.category != .local { return false }
                case .checked: if !store.isSpotCheckedIn(spot.id) { return false }
                }
                if !spot.matchesSeason(selectedSeason) { return false }
                return spot.matchesQuery(searchText)
            }
            return spots.isEmpty ? nil : (pref, spots)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppCanvas()
                VStack(spacing: 0) {
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 14) {
                            summaryHeroCard
                            topShortcutGrid
                            searchBar
                            regionPills
                            seasonPills
                            categoryPills

                            if filteredPrefectureSections.isEmpty {
                                emptyStateCard
                            } else {
                                LazyVStack(alignment: .leading, spacing: 16) {
                                    ForEach(filteredPrefectureSections, id: \.prefecture.code) { section in
                                        prefectureGroupView(section.prefecture, spots: section.spots)
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.top, 8)
                        .padding(.bottom, 32)
                    }
                }
            }
            .navigationTitle(L10n.spotsBookTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.spotsDone) { dismiss() }
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.palette.textTitle)
                }
            }
            .sheet(item: $viewingDetailSpot) { spot in
                SpotDetailSheet(
                    spot: spot,
                    onOpenCheckIn: { target in
                        activeCheckInSpot = target
                    },
                    onOpenLinkedEntry: { id in
                        viewingEntryBox = SpotEntryBox(id: id)
                    }
                )
                .environmentObject(store)
                .environmentObject(theme)
                .environmentObject(language)
            }
            .sheet(isPresented: $showItineraryPlanner) {
                ItineraryPlannerView()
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
            .sheet(item: $activeCheckInSpot) { spot in
                SpotCheckInSheet(spot: spot) { entryID in
                    activeCheckInSpot = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        viewingEntryBox = SpotEntryBox(id: entryID)
                    }
                }
                .environmentObject(store)
                .environmentObject(theme)
                .environmentObject(language)
            }
            .sheet(item: $viewingEntryBox) { box in
                NavigationStack {
                    EntryDetailView(entryID: box.id)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button(L10n.spotsDone) { viewingEntryBox = nil }
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                            }
                        }
                }
                .environmentObject(store)
                .environmentObject(theme)
                .environmentObject(language)
            }
        }
    }

    private var summaryHeroCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(theme.palette.cardBg.opacity(0.92))
                        .frame(width: 54, height: 54)
                        .overlay(
                            Circle().stroke(theme.palette.heroBannerBorder, lineWidth: 1.4)
                        )
                    StickerGlyph(name: StickerCatalog.pinkStamp)
                        .frame(width: 36, height: 36)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.spotsProgressSummary(checkedCount, totalCount))
                        .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(theme.palette.heroBannerTitle)
                        .lineLimit(1)
                        .minimumScaleFactor(0.76)
                    Text(L10n.spotsBookSubtitle)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(theme.palette.heroBannerSub)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }

                Spacer(minLength: 0)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(theme.palette.cardBg.opacity(0.65))
                        .frame(height: 8)
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(checkedCount > 0 ? 14 : 0, geo.size.width * progressRatio), height: 8)
                }
            }
            .frame(height: 8)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [theme.palette.heroBannerTop, theme.palette.heroBannerBottom],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(theme.palette.heroBannerBorder, lineWidth: 1.4)
                )
        )
    }

    private var topShortcutGrid: some View {
        HStack(spacing: 10) {
            Button {
                showItineraryPlanner = true
            } label: {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color(hex: "#DFF5EC"))
                            .frame(width: 40, height: 40)
                        Text("🗓️")
                            .font(.system(size: 20))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.spotsShortcutPlanTitle)
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .foregroundStyle(theme.palette.textTitle)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                        Text(L10n.spotsShortcutPlanSub)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(theme.palette.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(theme.palette.cardBorder.opacity(0.9), lineWidth: 1.1)
                        )
                )
            }
            .buttonStyle(.plain)

            Button {
                showReportCard = true
            } label: {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color(hex: "#FFF0D6"))
                            .frame(width: 40, height: 40)
                        Text("🏆")
                            .font(.system(size: 20))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.reportGeneratePill)
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .foregroundStyle(theme.palette.textTitle)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                        Text(L10n.spotsShortcutReportSub)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(theme.palette.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(theme.palette.cardBorder.opacity(0.9), lineWidth: 1.1)
                        )
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var seasonPills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                seasonPillButton(title: L10n.spotsSeasonAll, active: selectedSeason == nil, tint: theme.palette.primaryButtonBottom) {
                    selectedSeason = nil
                }
                ForEach(SpotSeason.allCases) { season in
                    seasonPillButton(title: season.pillTitle, active: selectedSeason == season, tint: season.tintColor) {
                        selectedSeason = (selectedSeason == season) ? nil : season
                    }
                }
            }
            .padding(.vertical, 1)
        }
    }

    private func seasonPillButton(title: String, active: Bool, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(active ? .white : theme.palette.textPrimary)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(
                    Capsule().fill(
                        active
                            ? tint
                            : (theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBgSecondary)
                    )
                )
                .overlay(
                    Capsule().stroke(
                        active ? Color.clear : theme.palette.cardBorder.opacity(0.75),
                        lineWidth: 1
                    )
                )
        }
        .buttonStyle(.plain)
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(theme.palette.textSecondary)
            TextField(L10n.spotsSearchPlaceholder, text: $searchText)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(theme.palette.textPrimary)
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(theme.palette.textSecondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .themedCard(radius: 14)
    }

    private var regionPills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                pillButton(title: L10n.spotsRegionAll, active: selectedRegion == nil) {
                    selectedRegion = nil
                }
                ForEach(SpotRegionGroup.allCases) { group in
                    pillButton(title: group.localizedTitle, active: selectedRegion == group) {
                        selectedRegion = group
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    private var categoryPills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(SpotCategoryFilter.allCases) { filter in
                    let active = categoryFilter == filter
                    Button {
                        categoryFilter = filter
                    } label: {
                        Text(filter.title)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(active ? .white : theme.palette.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                Capsule().fill(
                                    active
                                        ? theme.palette.primaryButtonBottom
                                        : (theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBgSecondary)
                                )
                            )
                            .overlay(
                                Capsule().stroke(
                                    active ? Color.clear : theme.palette.cardBorder.opacity(0.8),
                                    lineWidth: 1
                                )
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func pillButton(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                .foregroundStyle(active ? .white : theme.palette.textTitle)
                .padding(.horizontal, 13)
                .padding(.vertical, 7)
                .background(
                    Capsule().fill(
                        active
                            ? LinearGradient(
                                colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            : LinearGradient(
                                colors: [
                                    theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg,
                                    theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                    )
                )
                .overlay(
                    Capsule().stroke(
                        active ? Color.clear : theme.palette.cardBorder,
                        lineWidth: 1.1
                    )
                )
        }
        .buttonStyle(.plain)
    }

    private func prefectureGroupView(_ prefecture: Prefecture, spots: [TravelSpot]) -> some View {
        let totalInPref = SpotCatalog.spots(forPrefecture: prefecture.code).count
        let doneInPref = store.checkedInCount(forPrefecture: prefecture.code)

        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Text(prefecture.localizedName)
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textTitle)
                Text(prefecture.region == .okinawa ? L10n.region(.okinawa) : SpotRegionGroup.group(for: prefecture.region).localizedTitle)
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2.5)
                    .background(Capsule().fill(theme.palette.cardBgSecondary))
                Spacer()
                Text(L10n.spotsPrefectureProgress(doneInPref, totalInPref))
                    .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(doneInPref > 0 ? .white : theme.palette.textSecondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3.5)
                    .background(
                        Capsule().fill(
                            doneInPref > 0 ? theme.palette.primaryButtonBottom : theme.palette.cardBgSecondary
                        )
                    )
            }
            .padding(.horizontal, 2)

            VStack(spacing: 9) {
                ForEach(spots) { spot in
                    SpotCardRow(
                        spot: spot,
                        onOpenDetail: { viewingDetailSpot = spot },
                        onOpenCheckIn: { activeCheckInSpot = spot },
                        onOpenLinkedEntry: { id in viewingEntryBox = SpotEntryBox(id: id) }
                    )
                }
            }
        }
    }

    private var emptyStateCard: some View {
        VStack(spacing: 8) {
            StickerGlyph(name: StickerCatalog.pinkStamp)
                .frame(width: 44, height: 44)
                .opacity(0.65)
            Text(L10n.spotsEmptyMatches)
                .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                .foregroundStyle(theme.palette.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
        .themedCard(radius: 18)
    }
}

// MARK: - Embedded Prefecture Spots Section (for JapanMapScreen -> PrefectureDetailSheet)

struct PrefectureSpotsSection: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    var prefectureCode: String

    @State private var filter: SpotCategoryFilter = .all
    @State private var activeCheckInSpot: TravelSpot?
    @State private var viewingDetailSpot: TravelSpot?
    @State private var viewingEntryBox: SpotEntryBox?

    private var allSpots: [TravelSpot] {
        SpotCatalog.spots(forPrefecture: prefectureCode)
    }

    private var doneCount: Int {
        store.checkedInCount(forPrefecture: prefectureCode)
    }

    private var filteredSpots: [TravelSpot] {
        switch filter {
        case .all: return allSpots
        case .classic: return allSpots.filter { $0.category == .classic }
        case .local: return allSpots.filter { $0.category == .local }
        case .checked: return allSpots.filter { store.isSpotCheckedIn($0.id) }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                HStack(spacing: 6) {
                    StickerGlyph(name: StickerCatalog.pinkStamp)
                        .frame(width: 22, height: 22)
                    Text(L10n.spotsPrefectureSectionTitle)
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundStyle(theme.palette.textTitle)
                }
                Spacer()
                Text(L10n.spotsPrefectureProgress(doneCount, allSpots.count))
                    .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(theme.palette.primaryButtonBottom))
            }

            GeometryReader { geo in
                let ratio = allSpots.isEmpty ? 0 : Double(doneCount) / Double(allSpots.count)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(theme.palette.cardBgSecondary)
                        .frame(height: 7)
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(doneCount > 0 ? 12 : 0, geo.size.width * ratio), height: 7)
                }
            }
            .frame(height: 7)

            HStack(spacing: 8) {
                ForEach([SpotCategoryFilter.all, .classic, .local], id: \.self) { item in
                    let active = filter == item
                    Button {
                        filter = item
                    } label: {
                        Text(item.title)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(active ? .white : theme.palette.textPrimary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5.5)
                            .background(
                                Capsule().fill(active ? theme.palette.primaryButtonBottom : theme.palette.cardBgSecondary)
                            )
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 0)
            }

            VStack(spacing: 9) {
                ForEach(filteredSpots) { spot in
                    SpotCardRow(
                        spot: spot,
                        onOpenDetail: { viewingDetailSpot = spot },
                        onOpenCheckIn: { activeCheckInSpot = spot },
                        onOpenLinkedEntry: { id in viewingEntryBox = SpotEntryBox(id: id) }
                    )
                }
            }
        }
        .sheet(item: $viewingDetailSpot) { spot in
            SpotDetailSheet(
                spot: spot,
                onOpenCheckIn: { target in
                    activeCheckInSpot = target
                },
                onOpenLinkedEntry: { id in
                    viewingEntryBox = SpotEntryBox(id: id)
                }
            )
            .environmentObject(store)
            .environmentObject(theme)
            .environmentObject(language)
        }
        .sheet(item: $activeCheckInSpot) { spot in
            SpotCheckInSheet(spot: spot) { entryID in
                activeCheckInSpot = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    viewingEntryBox = SpotEntryBox(id: entryID)
                }
            }
            .environmentObject(store)
            .environmentObject(theme)
            .environmentObject(language)
        }
        .sheet(item: $viewingEntryBox) { box in
            NavigationStack {
                EntryDetailView(entryID: box.id)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button(L10n.spotsDone) { viewingEntryBox = nil }
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                        }
                    }
            }
            .environmentObject(store)
            .environmentObject(theme)
            .environmentObject(language)
        }
    }
}

// MARK: - Spot Card Row

struct SpotCardRow: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    var spot: TravelSpot
    var onOpenDetail: () -> Void
    var onOpenCheckIn: () -> Void
    var onOpenLinkedEntry: (UUID) -> Void

    private var checkIn: SpotCheckIn? { store.checkIn(for: spot.id) }
    private var linkedEntry: JournalEntry? {
        checkIn?.entryID.flatMap { store.entry(id: $0) }
    }
    private var inWishlist: Bool { store.isSpotInWishlist(spot) }

    private var badgeColors: (bg: Color, fg: Color) {
        switch spot.category {
        case .classic:
            return (theme.palette.accentPink.opacity(0.22), theme.palette.primaryButtonBottom)
        case .local:
            return (Color(hex: "#3DA8A4").opacity(0.18), Color(hex: "#1E7F7B"))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 11) {
                stampThumbnail
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .center, spacing: 6) {
                        Text(spot.localizedName)
                            .font(.system(size: 15, weight: .heavy, design: .rounded))
                            .foregroundStyle(theme.palette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                        Spacer(minLength: 4)
                        Text(spot.category == .classic ? L10n.spotsBadgeClassic : L10n.spotsBadgeLocal)
                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                            .foregroundStyle(badgeColors.fg)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(badgeColors.bg))
                    }

                    HStack(spacing: 5) {
                        if let leadSeason = spot.seasons.first {
                            Text(leadSeason.pillTitle)
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(leadSeason.tintColor)
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(leadSeason.softBackground))
                        }
                        if spot.isCurrentlyInBestSeason {
                            Text("✨ \(L10n.spotDetailInSeasonNow)")
                                .font(.system(size: 10, weight: .heavy, design: .rounded))
                                .foregroundStyle(Color(hex: "#9A5400"))
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(Color(hex: "#FFE78A")))
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(theme.palette.textSecondary.opacity(0.65))
                    }

                    Text(spot.localizedTip)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(theme.palette.textSecondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .overlay(alignment: .topTrailing) {
                if let checkIn {
                    VermilionCatHankoStamp(date: checkIn.checkedAt, size: 56)
                        .padding(.trailing, spot.category == .classic ? 48 : 64)
                        .offset(y: 4)
                        .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                onOpenDetail()
            }

            HStack(spacing: 8) {
                Button {
                    store.toggleSpotWishlist(spot)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: inWishlist ? "heart.fill" : "heart")
                            .font(.system(size: 11.5, weight: .bold))
                        Text(inWishlist ? L10n.spotsBtnInWishlist : L10n.spotsBtnAddWishlist)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .lineLimit(1)
                    }
                    .foregroundStyle(inWishlist ? theme.palette.primaryButtonBottom : theme.palette.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7.5)
                    .background(
                        Capsule().fill(
                            inWishlist
                                ? theme.palette.accentPink.opacity(0.2)
                                : theme.palette.cardBgSecondary
                        )
                    )
                    .overlay(
                        Capsule().stroke(
                            inWishlist ? theme.palette.primaryButtonBottom.opacity(0.45) : theme.palette.cardBorder.opacity(0.6),
                            lineWidth: 1
                        )
                    )
                }
                .buttonStyle(.plain)

                Button(action: onOpenCheckIn) {
                    HStack(spacing: 5) {
                        Image(systemName: checkIn != nil ? "photo.on.rectangle.angled" : "camera.fill")
                            .font(.system(size: 11.5, weight: .bold))
                        Text(checkIn != nil ? L10n.spotsBtnCheckedManage : L10n.spotsBtnCheckIn)
                            .font(.system(size: 12, weight: .heavy, design: .rounded))
                            .lineLimit(1)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7.5)
                    .background(
                        Capsule().fill(
                            LinearGradient(
                                colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .themedCard(radius: 17)
    }

    @ViewBuilder
    private var stampThumbnail: some View {
        let userPhoto: UIImage? = linkedEntry.flatMap { SpotPhotoLoader.userThumbnail(for: $0, store: store, maxPixelSize: 360) }
        let scenicPhoto: UIImage? = SpotPhotoLoader.scenicPhoto(for: spot.id)

        if let linkedEntry, let userPhoto {
            Button {
                onOpenLinkedEntry(linkedEntry.id)
            } label: {
                ZStack(alignment: .bottomTrailing) {
                    Image(uiImage: userPhoto)
                        .interpolation(.high)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 62, height: 62)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color.white.opacity(0.95), lineWidth: 2)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(theme.palette.primaryButtonBottom.opacity(0.85), lineWidth: 1.4)
                        )
                        .shadow(color: .black.opacity(0.11), radius: 4, y: 2)

                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 19, height: 19)
                            .overlay(Circle().stroke(Color.white, lineWidth: 1.5))
                        Image(systemName: "camera.fill")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    .offset(x: 3, y: 3)
                }
            }
            .buttonStyle(.plain)
        } else if let scenicPhoto {
            Button(action: onOpenCheckIn) {
                Image(uiImage: scenicPhoto)
                    .interpolation(.high)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 62, height: 62)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.white.opacity(0.95), lineWidth: 2)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(theme.palette.cardBorder.opacity(0.6), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.09), radius: 4, y: 2)
            }
            .buttonStyle(.plain)
        } else {
            Button(action: onOpenCheckIn) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [theme.palette.cardBgSecondary, theme.palette.cardBg],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 62, height: 62)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(theme.palette.cardBorder.opacity(0.8), lineWidth: 1.2)
                        )
                    Image(systemName: "pawprint.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(theme.palette.textSecondary.opacity(0.4))
                }
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Check-in Action Sheet

struct SpotCheckInSheet: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    @EnvironmentObject private var subscription: SubscriptionManager
    @Environment(\.dismiss) private var dismiss

    var spot: TravelSpot
    var onViewLinkedEntry: (UUID) -> Void

    @State private var showCapture = false
    @State private var showExistingPicker = false

    private var checkIn: SpotCheckIn? { store.checkIn(for: spot.id) }
    private var linkedEntry: JournalEntry? {
        checkIn?.entryID.flatMap { store.entry(id: $0) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppCanvas()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        spotHeader

                        actionRow(
                            icon: "camera.shutter.button.fill",
                            title: L10n.spotsSheetShootOrPick,
                            subtitle: L10n.spotsSheetShootOrPickSub,
                            highlight: true
                        ) {
                            if subscription.requireCreateAccess() { showCapture = true }
                        }

                        actionRow(
                            icon: "photo.stack.fill",
                            title: L10n.spotsSheetPickExisting,
                            subtitle: L10n.spotsSheetPickExistingSub,
                            highlight: false
                        ) {
                            showExistingPicker = true
                        }

                        actionRow(
                            icon: "pawprint.circle.fill",
                            title: L10n.spotsSheetStampOnly,
                            subtitle: L10n.spotsSheetStampOnlySub,
                            highlight: false
                        ) {
                            store.checkInSpot(spot.id, entryID: nil)
                            dismiss()
                        }

                        if let linkedEntry {
                            Button {
                                onViewLinkedEntry(linkedEntry.id)
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "book.pages.fill")
                                        .font(.system(size: 15, weight: .bold))
                                    Text(L10n.spotsSheetViewEntry)
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 12, weight: .bold))
                                }
                                .foregroundStyle(theme.palette.textTitle)
                                .padding(14)
                                .themedCard(radius: 15)
                            }
                            .buttonStyle(.plain)
                        }

                        if checkIn != nil {
                            Button(role: .destructive) {
                                store.removeSpotCheckIn(spot.id)
                                dismiss()
                            } label: {
                                HStack {
                                    Spacer()
                                    Text(L10n.spotsSheetRemoveCheckIn)
                                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                        .foregroundStyle(.red.opacity(0.85))
                                    Spacer()
                                }
                                .padding(.vertical, 12)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle(L10n.spotsSheetTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.spotsDone) { dismiss() }
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.palette.textTitle)
                }
            }
            .fullScreenCover(isPresented: $showCapture) {
                CaptureFlowView(
                    presetPrefectureCode: spot.prefectureCode,
                    presetSpotName: spot.localizedName,
                    onSavedEntry: { saved in
                        store.checkInSpot(spot.id, entryID: saved.id)
                        dismiss()
                    }
                )
                .environmentObject(store)
                .environmentObject(theme)
                .environmentObject(language)
            }
            .sheet(isPresented: $showExistingPicker) {
                SpotExistingPhotoPickerSheet(prefectureCode: spot.prefectureCode) { entry in
                    store.checkInSpot(spot.id, entryID: entry.id)
                    showExistingPicker = false
                    dismiss()
                }
                .environmentObject(store)
                .environmentObject(theme)
                .environmentObject(language)
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var spotHeader: some View {
        HStack(spacing: 12) {
            StickerGlyph(name: spot.category == .classic ? StickerCatalog.pinkStamp : StickerCatalog.goldStamp)
                .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(spot.localizedName)
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textTitle)
                if let pref = spot.prefecture {
                    Text("\(pref.localizedName) · \(spot.localizedTip)")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(theme.palette.textSecondary)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .themedCard(radius: 18)
    }

    private func actionRow(
        icon: String,
        title: String,
        subtitle: String,
        highlight: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(
                            highlight
                                ? LinearGradient(
                                    colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                                : LinearGradient(
                                    colors: [theme.palette.cardBgSecondary, theme.palette.cardBgSecondary],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                        )
                        .frame(width: 42, height: 42)
                    Image(systemName: icon)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(highlight ? .white : theme.palette.textTitle)
                }

                VStack(alignment: .leading, spacing: 2.5) {
                    Text(title)
                        .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(theme.palette.textPrimary)
                    Text(subtitle)
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .foregroundStyle(theme.palette.textSecondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(theme.palette.textSecondary)
            }
            .padding(13)
            .themedCard(radius: 16)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Existing Journal Photo Picker

private struct SpotExistingPhotoPickerSheet: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.dismiss) private var dismiss

    var prefectureCode: String
    var onSelect: (JournalEntry) -> Void

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    private var prefectureEntries: [JournalEntry] {
        store.entries.filter { $0.prefectureCode == prefectureCode }
    }

    private var otherEntries: [JournalEntry] {
        store.entries.filter { $0.prefectureCode != prefectureCode }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppCanvas()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if store.entries.isEmpty {
                            Text(L10n.spotsPickerEmpty)
                                .font(.system(size: 13.5, weight: .medium, design: .rounded))
                                .foregroundStyle(theme.palette.textSecondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(16)
                                .themedCard(radius: 16)
                        } else {
                            if !prefectureEntries.isEmpty {
                                photoSection(title: L10n.spotsPickerThisPrefecture, items: prefectureEntries)
                            }
                            if !otherEntries.isEmpty {
                                photoSection(title: L10n.spotsPickerOtherPhotos, items: otherEntries)
                            }
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle(L10n.spotsPickerTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.spotsDone) { dismiss() }
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.palette.textTitle)
                }
            }
        }
    }

    private func photoSection(title: String, items: [JournalEntry]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 14, weight: .heavy, design: .rounded))
                .foregroundStyle(theme.palette.textTitle)
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(items) { entry in
                    Button {
                        onSelect(entry)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Color.clear
                                .aspectRatio(1, contentMode: .fit)
                                .overlay(EntryPhoto(entry: entry))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(theme.palette.cardBorder, lineWidth: 1)
                                )
                            Text(entry.placeLine.isEmpty ? EXIFDate.dayString(entry.captureDate) : entry.placeLine)
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                .foregroundStyle(theme.palette.textPrimary)
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
