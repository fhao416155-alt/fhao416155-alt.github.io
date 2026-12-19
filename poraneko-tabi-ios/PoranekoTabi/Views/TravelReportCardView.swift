import SwiftUI
import UIKit

enum ReportCardStyle: String, CaseIterable, Identifiable {
    case sakuraJournal
    case sunnySky
    case currentTheme

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sakuraJournal: return L10n.reportStyleSakura
        case .sunnySky: return L10n.reportStyleSky
        case .currentTheme: return L10n.reportStyleTheme
        }
    }

    var emoji: String {
        switch self {
        case .sakuraJournal: return "🌸"
        case .sunnySky: return "☀️"
        case .currentTheme: return "🎨"
        }
    }
}

private struct ReportCardColors {
    let bgTop: Color
    let bgBottom: Color
    let dotColor: Color
    let cardBg: Color
    let cardBorder: Color
    let titleInk: Color
    let secondaryInk: Color
    let accentStart: Color
    let accentEnd: Color
    let badgeBg: Color
    let badgeInk: Color
    let trackBg: Color
    let tapeColor: Color
    let isDark: Bool

    static func resolve(style: ReportCardStyle, palette: ThemePalette) -> ReportCardColors {
        switch style {
        case .sakuraJournal:
            return ReportCardColors(
                bgTop: Color(hex: "#FFF9F7"),
                bgBottom: Color(hex: "#FFEBF2"),
                dotColor: Color(hex: "#F2B6CA").opacity(0.35),
                cardBg: Color.white.opacity(0.92),
                cardBorder: Color(hex: "#F4C4D5"),
                titleInk: Color(hex: "#58283B"),
                secondaryInk: Color(hex: "#8F5D71"),
                accentStart: Color(hex: "#FF7AA8"),
                accentEnd: Color(hex: "#F24C85"),
                badgeBg: Color(hex: "#FFE3EE"),
                badgeInk: Color(hex: "#B83264"),
                trackBg: Color(hex: "#F8DCE6"),
                tapeColor: Color(hex: "#FFB8D0").opacity(0.82),
                isDark: false
            )
        case .sunnySky:
            return ReportCardColors(
                bgTop: Color(hex: "#F4FBFF"),
                bgBottom: Color(hex: "#E3F3FF"),
                dotColor: Color(hex: "#8CC8F0").opacity(0.35),
                cardBg: Color.white.opacity(0.93),
                cardBorder: Color(hex: "#B2DAF5"),
                titleInk: Color(hex: "#1B3D5C"),
                secondaryInk: Color(hex: "#547696"),
                accentStart: Color(hex: "#4EB5FF"),
                accentEnd: Color(hex: "#2684D9"),
                badgeBg: Color(hex: "#DCF0FF"),
                badgeInk: Color(hex: "#1B64A8"),
                trackBg: Color(hex: "#D5EBFB"),
                tapeColor: Color(hex: "#9CD6FF").opacity(0.82),
                isDark: false
            )
        case .currentTheme:
            return ReportCardColors(
                bgTop: palette.bgTop,
                bgBottom: palette.bgBottom,
                dotColor: palette.decorDot.opacity(0.3),
                cardBg: palette.cardBg.opacity(palette.isDark ? 0.9 : 0.94),
                cardBorder: palette.cardBorder,
                titleInk: palette.textTitle,
                secondaryInk: palette.textSecondary,
                accentStart: palette.primaryButtonTop,
                accentEnd: palette.primaryButtonBottom,
                badgeBg: palette.heroBannerTop.opacity(palette.isDark ? 0.85 : 0.95),
                badgeInk: palette.heroBannerTitle,
                trackBg: palette.cardBorder.opacity(0.45),
                tapeColor: palette.accentPink.opacity(0.65),
                isDark: palette.isDark
            )
        }
    }
}

private struct TravelCatRank {
    let emoji: String
    let title: String
    let subtitle: String

    static func evaluate(visitedPrefectures: Int, entryCount: Int) -> TravelCatRank {
        if visitedPrefectures == 0 && entryCount == 0 {
            return TravelCatRank(emoji: "🐾", title: L10n.reportRank0Title, subtitle: L10n.reportRank0Sub)
        }
        switch visitedPrefectures {
        case 0...3:
            return TravelCatRank(emoji: "🌸", title: L10n.reportRank1Title, subtitle: L10n.reportRank1Sub)
        case 4...10:
            return TravelCatRank(emoji: "🚃", title: L10n.reportRank2Title, subtitle: L10n.reportRank2Sub)
        case 11...25:
            return TravelCatRank(emoji: "⛩️", title: L10n.reportRank3Title, subtitle: L10n.reportRank3Sub)
        case 26...46:
            return TravelCatRank(emoji: "🗻", title: L10n.reportRank4Title, subtitle: L10n.reportRank4Sub)
        default:
            return TravelCatRank(emoji: "👑", title: L10n.reportRank5Title, subtitle: L10n.reportRank5Sub)
        }
    }
}

private struct RegionProgressItem: Identifiable {
    let group: SpotRegionGroup
    let visited: Int
    let total: Int
    var id: String { group.id }
    var ratio: Double { total > 0 ? Double(visited) / Double(total) : 0 }
}

private struct ReportPhotoItem: Identifiable {
    let id: UUID
    let image: UIImage
    let caption: String
    let dateText: String
}

private struct TravelReportSummary {
    let visitedPrefectureCount: Int
    let regionItems: [RegionProgressItem]
    let polaroidCount: Int
    let ticketCount: Int
    let checkedSpotCount: Int
    let wishlistCount: Int
    let favoriteSeason: SpotSeason
    let topPrefectures: [(prefecture: Prefecture, count: Int)]
    let rank: TravelCatRank
    let featuredPhotos: [ReportPhotoItem]
    let generatedDateText: String

    @MainActor
    static func build(from store: LocalStore) -> TravelReportSummary {
        let visitedCodes = store.visitedPrefectureCodes
        let regions: [RegionProgressItem] = SpotRegionGroup.allCases.map { group in
            let prefs = SpotCatalog.prefectures(in: group)
            let hit = prefs.filter { visitedCodes.contains($0.code) }.count
            return RegionProgressItem(group: group, visited: hit, total: prefs.count)
        }

        let cal = Calendar.current
        var seasonCounts: [SpotSeason: Int] = [.spring: 0, .summer: 0, .autumn: 0, .winter: 0]
        for entry in store.entries {
            let month = cal.component(.month, from: entry.captureDate)
            let season: SpotSeason
            switch month {
            case 3, 4, 5: season = .spring
            case 6, 7, 8: season = .summer
            case 9, 10, 11: season = .autumn
            default: season = .winter
            }
            seasonCounts[season, default: 0] += 1
        }
        let favoriteSeason: SpotSeason
        if store.entries.isEmpty {
            favoriteSeason = .current
        } else {
            favoriteSeason = seasonCounts.max { lhs, rhs in
                if lhs.value != rhs.value { return lhs.value < rhs.value }
                return lhs.key.rawValue > rhs.key.rawValue
            }?.key ?? .current
        }

        var prefCounts: [String: Int] = [:]
        for entry in store.entries {
            if let code = entry.prefectureCode, !code.isEmpty {
                prefCounts[code, default: 0] += 1
            }
        }
        let topPrefectures: [(prefecture: Prefecture, count: Int)] = prefCounts
            .sorted { lhs, rhs in
                if lhs.value != rhs.value { return lhs.value > rhs.value }
                return lhs.key < rhs.key
            }
            .prefix(3)
            .compactMap { code, count in
                guard let pref = PrefectureCatalog.prefecture(code: code) else { return nil }
                return (pref, count)
            }

        let prioritized = store.entries.sorted { lhs, rhs in
            if lhs.isFavorite != rhs.isFavorite { return lhs.isFavorite && !rhs.isFavorite }
            return lhs.captureDate > rhs.captureDate
        }
        let dayFormatter = DateFormatter()
        dayFormatter.dateFormat = "yy.MM.dd"
        var photos: [ReportPhotoItem] = []
        for entry in prioritized {
            if let img = store.image(for: entry, composited: true) {
                let shortCap: String
                if let code = entry.prefectureCode, let pref = PrefectureCatalog.prefecture(code: code) {
                    shortCap = pref.shortName
                } else if !entry.spotName.isEmpty {
                    shortCap = entry.spotName
                } else {
                    shortCap = entry.city
                }
                photos.append(
                    ReportPhotoItem(
                        id: entry.id,
                        image: img,
                        caption: shortCap,
                        dateText: dayFormatter.string(from: entry.captureDate)
                    )
                )
                if photos.count == 4 { break }
            }
        }

        let genFormatter = DateFormatter()
        genFormatter.dateFormat = "yyyy.MM.dd"

        return TravelReportSummary(
            visitedPrefectureCount: visitedCodes.count,
            regionItems: regions,
            polaroidCount: store.entries.count,
            ticketCount: store.tickets.count,
            checkedSpotCount: store.totalCheckedInSpotsCount,
            wishlistCount: store.wishlist.count,
            favoriteSeason: favoriteSeason,
            topPrefectures: topPrefectures,
            rank: TravelCatRank.evaluate(visitedPrefectures: visitedCodes.count, entryCount: store.entries.count),
            featuredPhotos: photos,
            generatedDateText: genFormatter.string(from: Date())
        )
    }
}

struct TravelReportCardView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    @Environment(\.dismiss) private var dismiss

    @State private var selectedStyle: ReportCardStyle = .sakuraJournal
    @State private var isExporting = false
    @State private var toastMessage: String?
    @State private var shareImage: ReportShareImageBox?

    private let canvasWidth: CGFloat = 420
    private let canvasHeight: CGFloat = 560

    private var summary: TravelReportSummary {
        TravelReportSummary.build(from: store)
    }

    private var cardColors: ReportCardColors {
        ReportCardColors.resolve(style: selectedStyle, palette: theme.palette)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppCanvas()

                VStack(spacing: 0) {
                    styleSelectorBar
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 10)

                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 14) {
                            previewPosterFrame
                                .padding(.horizontal, 16)
                                .padding(.top, 2)

                            if let toastMessage {
                                HStack(spacing: 6) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 14, weight: .bold))
                                    Text(toastMessage)
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                }
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(Capsule().fill(Color(hex: "#2E9E76")))
                                .transition(.opacity.combined(with: .scale(scale: 0.95)))
                            }
                        }
                        .padding(.bottom, 20)
                    }

                    bottomActionBar
                }
            }
            .navigationTitle(L10n.reportNavTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.reportDone) { dismiss() }
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.palette.textTitle)
                }
            }
            .sheet(item: $shareImage) { box in
                ReportActivityShareSheet(image: box.image)
            }
        }
    }

    // MARK: - Style Selector

    private var styleSelectorBar: some View {
        HStack(spacing: 8) {
            ForEach(ReportCardStyle.allCases) { style in
                let isSelected = selectedStyle == style
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        selectedStyle = style
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(style.emoji)
                            .font(.system(size: 13))
                        Text(style.title)
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(isSelected ? .white : theme.palette.textTitle)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .padding(.horizontal, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(
                                isSelected
                                    ? LinearGradient(
                                        colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                    : LinearGradient(
                                        colors: [theme.palette.cardBg, theme.palette.cardBg],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .stroke(
                                isSelected ? Color.clear : theme.palette.cardBorder,
                                lineWidth: 1.1
                            )
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Fitted 3:4 Live Preview

    private var previewPosterFrame: some View {
        GeometryReader { geo in
            let scale = geo.size.width / canvasWidth
            TravelReportPosterCanvas(
                summary: summary,
                colors: cardColors,
                canvasWidth: canvasWidth,
                canvasHeight: canvasHeight
            )
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: geo.size.width, height: geo.size.width * (canvasHeight / canvasWidth), alignment: .topLeading)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(cardColors.cardBorder.opacity(0.9), lineWidth: 1.4)
            )
            .shadow(color: Color.black.opacity(theme.palette.isDark ? 0.35 : 0.14), radius: 14, y: 6)
        }
        .aspectRatio(canvasWidth / canvasHeight, contentMode: .fit)
    }

    // MARK: - Fixed Bottom Dual Action Bar

    private var bottomActionBar: some View {
        HStack(spacing: 10) {
            Button {
                saveToPhotos()
            } label: {
                HStack(spacing: 6) {
                    if isExporting {
                        ProgressView()
                            .tint(.white)
                            .scaleEffect(0.85)
                    } else {
                        Image(systemName: "square.and.arrow.down.fill")
                            .font(.system(size: 15, weight: .bold))
                    }
                    Text(L10n.reportSaveButton)
                        .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .shadow(color: theme.palette.primaryButtonShadow.opacity(0.28), radius: 6, y: 3)
                )
            }
            .buttonStyle(.plain)
            .disabled(isExporting)

            Button {
                shareReportImage()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 15, weight: .bold))
                    Text(L10n.reportShareButton)
                        .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                }
                .foregroundStyle(theme.palette.textTitle)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(theme.palette.cardBorder, lineWidth: 1.3)
                )
            }
            .buttonStyle(.plain)
            .disabled(isExporting)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 14)
        .background(
            theme.palette.bgBottom.opacity(0.94)
                .overlay(
                    Rectangle()
                        .fill(theme.palette.cardBorder.opacity(0.55))
                        .frame(height: 0.8),
                    alignment: .top
                )
                .ignoresSafeArea(edges: .bottom)
        )
    }

    // MARK: - 3x High-Res ImageRenderer Export

    @MainActor
    private func renderPosterUIImage() -> UIImage? {
        let canvas = TravelReportPosterCanvas(
            summary: summary,
            colors: cardColors,
            canvasWidth: canvasWidth,
            canvasHeight: canvasHeight
        )
        let renderer = ImageRenderer(content: canvas)
        renderer.scale = 3.0
        renderer.proposedSize = ProposedViewSize(width: canvasWidth, height: canvasHeight)
        return renderer.uiImage
    }

    private func saveToPhotos() {
        guard !isExporting else { return }
        isExporting = true
        let rendered = renderPosterUIImage()
        Task {
            let ok: Bool
            if let rendered {
                ok = await PhotoLibrarySaver.save(rendered)
            } else {
                ok = false
            }
            await MainActor.run {
                isExporting = false
                withAnimation(.easeInOut(duration: 0.2)) {
                    toastMessage = ok ? L10n.reportSavedToast : L10n.reportSaveFailed
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        toastMessage = nil
                    }
                }
            }
        }
    }

    private func shareReportImage() {
        guard !isExporting else { return }
        if let rendered = renderPosterUIImage() {
            shareImage = ReportShareImageBox(image: rendered)
        }
    }
}

// MARK: - 3:4 Vertical Journal Poster Canvas (420 x 560 pt -> 1260 x 1680 px @3x)

private struct TravelReportPosterCanvas: View {
    let summary: TravelReportSummary
    let colors: ReportCardColors
    let canvasWidth: CGFloat
    let canvasHeight: CGFloat

    private let regionColumns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [colors.bgTop, colors.bgBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Canvas { context, size in
                let step: CGFloat = 18
                var y: CGFloat = 12
                while y < size.height {
                    var x: CGFloat = 12
                    while x < size.width {
                        let rect = CGRect(x: x, y: y, width: 2.2, height: 2.2)
                        context.fill(Path(ellipseIn: rect), with: .color(colors.dotColor))
                        x += step
                    }
                    y += step
                }
            }

            VStack(spacing: 9) {
                headerAndRankCard
                footprintAndRegionsCard
                fourStatsRow
                seasonAndTopCard
                polaroidWallSection
                Spacer(minLength: 0)
                footerWatermark
            }
            .padding(.horizontal, 16)
            .padding(.top, 15)
            .padding(.bottom, 12)
        }
        .frame(width: canvasWidth, height: canvasHeight)
        .clipped()
    }

    // 1. Header + Cat Rank Badge
    private var headerAndRankCard: some View {
        HStack(spacing: 11) {
            ZStack {
                Circle()
                    .fill(colors.badgeBg)
                    .frame(width: 48, height: 48)
                    .overlay(
                        Circle().stroke(colors.accentEnd.opacity(0.45), lineWidth: 1.5)
                    )
                if UIImage(named: "cat_avatar") != nil {
                    Image("cat_avatar")
                        .resizable()
                        .scaledToFill()
                        .frame(width: 42, height: 42)
                        .clipShape(Circle())
                } else {
                    Text(summary.rank.emoji)
                        .font(.system(size: 24))
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(L10n.reportCardTitle)
                        .font(.system(size: 16.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(colors.titleInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Spacer(minLength: 4)

                    Text(summary.generatedDateText)
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundStyle(colors.secondaryInk)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(colors.cardBg.opacity(0.85)))
                }

                HStack(spacing: 5) {
                    Text("\(summary.rank.emoji) \(summary.rank.title)")
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .foregroundStyle(colors.badgeInk)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(colors.badgeBg))
                        .fixedSize(horizontal: true, vertical: false)

                    Text(summary.rank.subtitle)
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(colors.secondaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(colors.cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(colors.cardBorder, lineWidth: 1.2)
                )
        )
    }

    // 2. 47 Prefectures + 8 Regions Mini Progress Bars
    private var footprintAndRegionsCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .center) {
                HStack(spacing: 5) {
                    Image(systemName: "map.fill")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(colors.accentEnd)
                    Text(L10n.reportPrefecturesProgress)
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .foregroundStyle(colors.titleInk)
                        .lineLimit(1)
                }

                Spacer()

                Text(L10n.reportPrefecturesFraction(summary.visitedPrefectureCount))
                    .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(
                        Capsule().fill(
                            LinearGradient(
                                colors: [colors.accentStart, colors.accentEnd],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                    )
            }

            GeometryReader { geo in
                let ratio = min(1.0, Double(summary.visitedPrefectureCount) / 47.0)
                ZStack(alignment: .leading) {
                    Capsule().fill(colors.trackBg)
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [colors.accentStart, colors.accentEnd],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(summary.visitedPrefectureCount > 0 ? 10 : 0, geo.size.width * ratio))
                }
            }
            .frame(height: 6)

            LazyVGrid(columns: regionColumns, spacing: 5) {
                ForEach(summary.regionItems) { item in
                    VStack(alignment: .leading, spacing: 2.5) {
                        HStack(spacing: 4) {
                            Text(item.group.localizedTitle)
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                .foregroundStyle(colors.titleInk)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Spacer(minLength: 2)
                            Text("\(item.visited)/\(item.total)")
                                .font(.system(size: 9, weight: .heavy, design: .rounded))
                                .foregroundStyle(item.visited > 0 ? colors.accentEnd : colors.secondaryInk)
                        }
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(colors.trackBg)
                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: [colors.accentStart, colors.accentEnd],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(width: max(item.visited > 0 ? 5 : 0, geo.size.width * item.ratio))
                            }
                        }
                        .frame(height: 4)
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(colors.cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(colors.cardBorder, lineWidth: 1.1)
                )
        )
    }

    // 3. 4-Stat Metric Cards
    private var fourStatsRow: some View {
        HStack(spacing: 7) {
            statMiniCard(value: summary.polaroidCount, label: L10n.reportStatPolaroids, icon: "camera.fill")
            statMiniCard(value: summary.ticketCount, label: L10n.reportStatTickets, icon: "ticket.fill")
            statMiniCard(value: summary.checkedSpotCount, label: L10n.reportStatSpots, icon: "seal.fill")
            statMiniCard(value: summary.wishlistCount, label: L10n.reportStatWishlist, icon: "heart.fill")
        }
    }

    private func statMiniCard(value: Int, label: String, icon: String) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(colors.accentEnd)
                Text("\(value)")
                    .font(.system(size: 16.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(colors.titleInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Text(label)
                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                .foregroundStyle(colors.secondaryInk)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(colors.cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(colors.cardBorder, lineWidth: 1.0)
                )
        )
    }

    // 4. Favorite Season + Top 3 Prefectures
    private var seasonAndTopCard: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.reportFavoriteSeason)
                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                    .foregroundStyle(colors.secondaryInk)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Text(summary.favoriteSeason.emoji)
                        .font(.system(size: 16))
                    Text(summary.favoriteSeason.localizedShortTitle)
                        .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(colors.titleInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .frame(width: 112, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(colors.cardBg)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(colors.cardBorder, lineWidth: 1.0)
                    )
            )

            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.reportTopPrefectures)
                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                    .foregroundStyle(colors.secondaryInk)
                    .lineLimit(1)

                if summary.topPrefectures.isEmpty {
                    Text("✨ \(L10n.reportTopEmpty)")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundStyle(colors.titleInk.opacity(0.85))
                        .lineLimit(1)
                } else {
                    HStack(spacing: 5) {
                        ForEach(Array(summary.topPrefectures.enumerated()), id: \.offset) { idx, item in
                            HStack(spacing: 2.5) {
                                Text("\(idx + 1).")
                                    .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                                    .foregroundStyle(colors.accentEnd)
                                Text(item.prefecture.shortName)
                                    .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                                    .foregroundStyle(colors.titleInk)
                                    .lineLimit(1)
                                Text(L10n.reportTimesUnit(item.count))
                                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                                    .foregroundStyle(colors.secondaryInk)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 3.5)
                            .background(Capsule().fill(colors.badgeBg.opacity(0.75)))
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(colors.cardBg)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(colors.cardBorder, lineWidth: 1.0)
                    )
            )
        }
    }

    // 5. Featured Polaroid Wall (up to 4 real photos, or warm starter card)
    private var polaroidWallSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(colors.accentEnd)
                Text(L10n.reportPhotoWallTitle)
                    .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(colors.titleInk)
                Spacer()
            }

            if summary.featuredPhotos.isEmpty {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(colors.badgeBg)
                            .frame(width: 58, height: 58)
                        if UIImage(named: "cat_avatar") != nil {
                            Image("cat_avatar")
                                .resizable()
                                .scaledToFill()
                                .frame(width: 48, height: 48)
                                .clipShape(Circle())
                        } else {
                            Text("🐱")
                                .font(.system(size: 30))
                        }
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text("✨ \(L10n.reportEmptyTitle)")
                            .font(.system(size: 13, weight: .heavy, design: .rounded))
                            .foregroundStyle(colors.titleInk)
                        Text(L10n.reportEmptySubtitle)
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(colors.secondaryInk)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(12)
                .frame(maxWidth: .infinity, minHeight: 106)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(colors.cardBg.opacity(0.9))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(colors.cardBorder, style: StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
                        )
                )
            } else {
                let angles: [Double] = [-2.4, 1.8, -1.6, 2.2]
                HStack(spacing: 8) {
                    ForEach(Array(summary.featuredPhotos.enumerated()), id: \.element.id) { idx, item in
                        polaroidTile(item: item, angle: angles[idx % angles.count])
                    }
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(colors.cardBg.opacity(0.86))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(colors.cardBorder, lineWidth: 1.0)
                )
        )
    }

    private func polaroidTile(item: ReportPhotoItem, angle: Double) -> some View {
        ZStack(alignment: .top) {
            VStack(spacing: 3.5) {
                Image(uiImage: item.image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 76, height: 74)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .clipped()

                Text(item.caption.isEmpty ? item.dateText : item.caption)
                    .font(.system(size: 8.5, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(hex: "#4B3540"))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: 74)
            }
            .padding(.top, 5)
            .padding(.horizontal, 5)
            .padding(.bottom, 7)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.white)
                    .shadow(color: Color.black.opacity(0.12), radius: 4, y: 2)
            )

            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(colors.tapeColor)
                .frame(width: 24, height: 7)
                .offset(y: -3.5)
        }
        .rotationEffect(.degrees(angle))
    }

    // 6. Footer Watermark
    private var footerWatermark: some View {
        HStack(spacing: 5) {
            Text("🐾")
                .font(.system(size: 10))
            Text(L10n.reportWatermark)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(colors.secondaryInk.opacity(0.85))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }
}

private struct ReportShareImageBox: Identifiable {
    let id = UUID()
    let image: UIImage
}

private struct ReportActivityShareSheet: UIViewControllerRepresentable {
    let image: UIImage

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [image], applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
