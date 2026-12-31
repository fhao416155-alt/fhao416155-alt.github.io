import SwiftUI
import UIKit
import WidgetKit

// MARK: - 1. Existing Travel Progress & Summary Widget (Preserved)

struct MemoryEntry: TimelineEntry {
    var date: Date
    var snapshot: WidgetSnapshot
    var palette: ThemePalette
    var photo: UIImage?
    var isCustomPhoto: Bool
    var blurRadius: Double
    var overlayOpacity: Double
}

struct MemoryProvider: TimelineProvider {
    func placeholder(in context: Context) -> MemoryEntry {
        makeEntry(date: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping (MemoryEntry) -> Void) {
        completion(makeEntry(date: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<MemoryEntry>) -> Void) {
        let entry = makeEntry(date: Date())
        let next = Calendar.current.date(byAdding: .hour, value: 6, to: Date()) ?? Date().addingTimeInterval(6 * 60 * 60)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func makeEntry(date: Date) -> MemoryEntry {
        let document = ThemeFile.load()
        let defaults = ThemeStorage.defaults
        let storedThemeID = defaults.string(forKey: ThemeStorage.id) ?? document.defaultThemeId
        // Retired skins fall back to the default skin, same as in the app.
        let kept: Set<String> = [ThemeFile.defaultThemeID, "anime_girl", "anime_boy", "watercolor_washi", ThemeFile.customPhotoID]
        let themeID = kept.contains(storedThemeID) ? storedThemeID : ThemeFile.defaultThemeID
        let baseID = defaults.string(forKey: ThemeStorage.baseID)
        let palette = ThemeLibrary.palette(id: themeID, document: document, baseID: baseID)
        let snapshot = SnapshotStore.readFromAppGroup() ?? .empty
        let directory = AppGroup.storeDirectory()
        var photo: UIImage?
        if themeID == ThemeFile.customPhotoID {
            let relative = defaults.string(forKey: ThemeStorage.backgroundPath) ?? ""
            if !relative.isEmpty {
                photo = WidgetMemoryStore.loadDownsampledThumbnail(relativePath: relative, directory: directory, maxPixelSize: 480)
            }
        }
        if photo == nil, snapshot.hasPhoto {
            photo = WidgetMemoryStore.loadDownsampledThumbnail(
                relativePath: AppGroup.widgetPhotoFilename,
                directory: directory,
                maxPixelSize: 480
            )
        }
        let blur = defaults.object(forKey: ThemeStorage.blur) as? Double ?? ThemeStorage.defaultBlur
        let veil = defaults.object(forKey: ThemeStorage.veil) as? Double ?? ThemeStorage.defaultVeil
        return MemoryEntry(
            date: date,
            snapshot: snapshot,
            palette: palette,
            photo: photo,
            isCustomPhoto: themeID == ThemeFile.customPhotoID,
            blurRadius: blur,
            overlayOpacity: veil
        )
    }
}

struct PoranekoWidget: Widget {
    let kind = "PoranekoMemory"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: MemoryProvider()) { entry in
            MemoryWidgetView(entry: entry)
        }
        .configurationDisplayName(AppLanguage.pick(zh: "喵拍旅账", en: "Poraneko Tabi", ja: "ぽらねこ旅"))
        .description(AppLanguage.pick(zh: "今天的回忆与47县足迹进度", en: "Today's memory & 47-prefecture progress", ja: "きょうの思い出と47都道府県マップ"))
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - 2. Travel Polaroid Memory Widget ("On This Day" / Daily Random Carousel)

struct PolaroidMemoryEntry: TimelineEntry {
    var date: Date
    var selection: WidgetMemorySelection
    var palette: ThemePalette
    var photo: UIImage?
}

struct PolaroidMemoryProvider: TimelineProvider {
    func placeholder(in context: Context) -> PolaroidMemoryEntry {
        makeEntry(date: Date(), family: context.family)
    }

    func getSnapshot(in context: Context, completion: @escaping (PolaroidMemoryEntry) -> Void) {
        completion(makeEntry(date: Date(), family: context.family))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PolaroidMemoryEntry>) -> Void) {
        let now = Date()
        let cal = Calendar.current
        let currentEntry = makeEntry(date: now, family: context.family)

        // Schedule next refresh right after midnight so the daily memory rotates cleanly on a new day
        let startOfToday = cal.startOfDay(for: now)
        let tomorrow = cal.date(byAdding: .day, value: 1, to: startOfToday) ?? now.addingTimeInterval(12 * 3600)
        let nextMidnight = cal.date(byAdding: .minute, value: 2, to: tomorrow) ?? tomorrow
        let twelveHours = now.addingTimeInterval(12 * 3600)
        let refreshDate = min(nextMidnight, twelveHours)

        completion(Timeline(entries: [currentEntry], policy: .after(refreshDate)))
    }

    private func makeEntry(date: Date, family: WidgetFamily) -> PolaroidMemoryEntry {
        let document = ThemeFile.load()
        let defaults = ThemeStorage.defaults
        let themeID = defaults.string(forKey: ThemeStorage.id) ?? document.defaultThemeId
        let baseID = defaults.string(forKey: ThemeStorage.baseID)
        let palette = ThemeLibrary.palette(id: themeID, document: document, baseID: baseID)

        let directory = AppGroup.storeDirectory()
        let index = WidgetMemoryStore.readIndex(directory: directory) ?? .empty
        let selection = WidgetMemoryStore.selectMemory(from: index, for: date)

        let maxPixel: CGFloat = family == .systemLarge ? 600 : 420
        let photo: UIImage? = selection.item.flatMap {
            WidgetMemoryStore.loadDownsampledThumbnail(
                relativePath: $0.thumbnailFilename,
                directory: directory,
                maxPixelSize: maxPixel
            )
        }

        return PolaroidMemoryEntry(
            date: date,
            selection: selection,
            palette: palette,
            photo: photo
        )
    }
}

struct PoranekoPolaroidMemoryWidget: Widget {
    let kind = "PoranekoPolaroidMemory"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PolaroidMemoryProvider()) { entry in
            PolaroidMemoryWidgetView(entry: entry)
        }
        .configurationDisplayName(
            AppLanguage.pick(
                zh: "旅行回忆拍立得",
                en: "Travel Polaroid Memory",
                ja: "旅の思い出ポラロイド"
            )
        )
        .description(
            AppLanguage.pick(
                zh: "每日轮播那年今日与随机日本旅行拍立得，轻点直达手帐详情",
                en: "Daily On This Day & random Japan Polaroid memories. Tap to open entry.",
                ja: "あの日の思い出やランダムな旅ポラロイドを毎日お届け。タップで手帳へ"
            )
        )
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct PoranekoWidgetBundle: WidgetBundle {
    var body: some Widget {
        PoranekoPolaroidMemoryWidget()
        PoranekoWidget()
    }
}

// MARK: - Polaroid Memory Widget Views (Small / Medium / Large)

struct PolaroidMemoryWidgetView: View {
    var entry: PolaroidMemoryEntry
    @Environment(\.widgetFamily) private var family

    private var deepLink: URL {
        WidgetMemoryStore.deepLinkURL(for: entry.selection.item)
    }

    var body: some View {
        Group {
            if let item = entry.selection.item, let image = entry.photo {
                switch family {
                case .systemLarge:
                    largeLayout(item: item, image: image)
                case .systemMedium:
                    mediumLayout(item: item, image: image)
                default:
                    smallLayout(item: item, image: image)
                }
            } else {
                emptyStateLayout
            }
        }
        .widgetURL(deepLink)
    }

    // MARK: Small (Full-bleed Polaroid card + translucent top badge & bottom gradient caption)

    private func smallLayout(item: WidgetMemoryItem, image: UIImage) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Compact top badge
            Text(entry.selection.kind.compactBadgeText)
                .font(.system(size: 10, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 8)
                .padding(.vertical, 3.5)
                .background(
                    Capsule()
                        .fill(
                            entry.selection.kind.isOnThisDay
                                ? Color(red: 0.94, green: 0.44, blue: 0.56).opacity(0.88)
                                : Color.black.opacity(0.48)
                        )
                )

            Spacer(minLength: 0)

            // Bottom crisp location + date
            VStack(alignment: .leading, spacing: 1.5) {
                Text(item.displayLocation)
                    .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                    .shadow(color: .black.opacity(0.45), radius: 2, y: 1)

                Text(item.formattedDate)
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.9))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .modifier(PolaroidPhotoFullBleedBackground(photo: image))
    }

    // MARK: Medium (Left tilted Polaroid frame + Right journal paper info column)

    private func mediumLayout(item: WidgetMemoryItem, image: UIImage) -> some View {
        HStack(spacing: 13) {
            // Left: Tilted Polaroid with white frame & tiny washi tape
            ZStack(alignment: .top) {
                VStack(spacing: 4) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 106, height: 102)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .clipped()

                    Text(item.formattedDate)
                        .font(.system(size: 8.5, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(red: 0.38, green: 0.28, blue: 0.32))
                        .lineLimit(1)
                }
                .padding(.top, 6)
                .padding(.horizontal, 6)
                .padding(.bottom, 8)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.white)
                        .shadow(color: Color.black.opacity(0.14), radius: 5, y: 2.5)
                )

                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(entry.palette.accentPink.opacity(0.75))
                    .frame(width: 30, height: 8)
                    .offset(y: -4)
            }
            .rotationEffect(.degrees(-2.4))
            .padding(.leading, 2)

            // Right: Clean journal info column
            VStack(alignment: .leading, spacing: 5) {
                badgePill

                Text(item.displayLocation)
                    .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(entry.palette.textTitle)
                    .lineLimit(2)
                    .minimumScaleFactor(0.82)

                if !item.note.isEmpty {
                    Text(item.note)
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .foregroundStyle(entry.palette.textSecondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                HStack(spacing: 4) {
                    Image(systemName: "mappin.circle.fill")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(entry.palette.primaryButtonBottom)
                    Text(footprintFooterText)
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundStyle(entry.palette.textSecondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .modifier(PolaroidWidgetBackground(palette: entry.palette, isFullBleed: false))
    }

    // MARK: Large (Top badge row + Large taped Polaroid frame + Bottom journal summary card)

    private func largeLayout(item: WidgetMemoryItem, image: UIImage) -> some View {
        VStack(spacing: 10) {
            // Top bar: Memory badge + 47-prefecture pill
            HStack(spacing: 6) {
                badgePill
                Spacer(minLength: 4)
                Text("\(entry.selection.visitedPrefectureCount)/47")
                    .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(entry.palette.heroBannerTitle)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(Capsule().fill(entry.palette.heroBannerTop))
            }

            // Centerpiece: Large Polaroid with pastel washi tape
            ZStack(alignment: .top) {
                VStack(spacing: 5) {
                    GeometryReader { geo in
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped()
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                    HStack {
                        Text(item.displayLocation)
                            .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                            .foregroundStyle(Color(red: 0.30, green: 0.21, blue: 0.25))
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Text(item.formattedDate)
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(Color(red: 0.52, green: 0.42, blue: 0.46))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 2)
                }
                .padding(.top, 8)
                .padding(.horizontal, 8)
                .padding(.bottom, 10)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.white)
                        .shadow(color: Color.black.opacity(0.13), radius: 6, y: 3)
                )

                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(entry.palette.accentPink.opacity(0.76))
                    .frame(width: 46, height: 10)
                    .offset(y: -5)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Bottom journal caption strip
            VStack(alignment: .leading, spacing: 4) {
                if !item.note.isEmpty {
                    Text(item.note)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(entry.palette.textPrimary)
                        .lineLimit(2)
                } else {
                    Text(
                        AppLanguage.pick(
                            zh: "这一天的日本风景，小猫都帮你好好收藏着。",
                            en: "Poraneko kept this Japan memory safe for you.",
                            ja: "この日の日本の景色、ぽらねこが大切にしまってるよ。"
                        )
                    )
                    .font(.system(size: 11.5, weight: .medium, design: .rounded))
                    .foregroundStyle(entry.palette.textSecondary)
                    .lineLimit(2)
                }

                HStack {
                    Text(footprintFooterText)
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundStyle(entry.palette.textSecondary)
                    Spacer()
                    Text(
                        AppLanguage.pick(
                            zh: "轻点查看详情 ›",
                            en: "Tap to view ›",
                            ja: "タップで見る ›"
                        )
                    )
                    .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(entry.palette.primaryButtonBottom)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(entry.palette.cardBg.opacity(0.92))
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .stroke(entry.palette.cardBorder, lineWidth: 1)
                    )
            )
        }
        .padding(14)
        .modifier(PolaroidWidgetBackground(palette: entry.palette, isFullBleed: false))
    }

    // MARK: Empty State (Warm starter card when user has 0 photos)

    private var emptyStateLayout: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(entry.selection.kind.compactBadgeText)
                    .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(entry.palette.heroBannerTitle)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(Capsule().fill(entry.palette.heroBannerTop))
                Spacer()
                Text("🐱")
                    .font(.system(size: family == .systemSmall ? 18 : 22))
            }

            Spacer(minLength: 0)

            Text(
                AppLanguage.pick(
                    zh: "拍下第一张日本旅行拍立得吧",
                    en: "Snap your first Japan Polaroid",
                    ja: "最初の日本旅ポラロイドを撮ろう"
                )
            )
            .font(.system(size: family == .systemSmall ? 14 : 16, weight: .heavy, design: .rounded))
            .foregroundStyle(entry.palette.textTitle)
            .lineLimit(3)
            .minimumScaleFactor(0.82)

            Text(
                AppLanguage.pick(
                    zh: "每天在这里为你轮播那年今日与旅途回忆",
                    en: "Daily On This Day & travel memories appear here",
                    ja: "毎日あの日の思い出がここに届くよ"
                )
            )
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .foregroundStyle(entry.palette.textSecondary)
            .lineLimit(2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(14)
        .modifier(PolaroidWidgetBackground(palette: entry.palette, isFullBleed: false))
    }

    // MARK: Helpers

    private var badgePill: some View {
        Text(entry.selection.kind.badgeText)
            .font(.system(size: 10.5, weight: .heavy, design: .rounded))
            .foregroundStyle(entry.selection.kind.isOnThisDay ? .white : entry.palette.heroBannerTitle)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 8.5)
            .padding(.vertical, 3.5)
            .background(
                Capsule().fill(
                    entry.selection.kind.isOnThisDay
                        ? LinearGradient(
                            colors: [entry.palette.primaryButtonTop, entry.palette.primaryButtonBottom],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        : LinearGradient(
                            colors: [entry.palette.heroBannerTop, entry.palette.heroBannerBottom],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                )
            )
    }

    private var footprintFooterText: String {
        let count = entry.selection.visitedPrefectureCount
        return AppLanguage.pick(
            zh: "已点亮 \(count)/47 县",
            en: "\(count)/47 Prefectures",
            ja: "\(count)/47 都道府県"
        )
    }
}

private struct PolaroidPhotoFullBleedBackground: ViewModifier {
    var photo: UIImage

    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.containerBackground(for: .widget) {
                photoBackdrop
            }
        } else {
            content
                .padding(12)
                .background(photoBackdrop)
        }
    }

    private var photoBackdrop: some View {
        ZStack {
            GeometryReader { geo in
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
            }
            VStack(spacing: 0) {
                LinearGradient(
                    colors: [Color.black.opacity(0.38), Color.clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 46)
                Spacer(minLength: 0)
                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.72)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 70)
            }
        }
    }
}

private struct PolaroidWidgetBackground: ViewModifier {
    var palette: ThemePalette
    var isFullBleed: Bool

    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.containerBackground(for: .widget) {
                if isFullBleed {
                    Color.black
                } else {
                    paperBackground
                }
            }
        } else {
            content.background(isFullBleed ? AnyView(Color.black) : AnyView(paperBackground))
        }
    }

    private var paperBackground: some View {
        LinearGradient(
            colors: [palette.bgTop, palette.bgBottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .overlay {
            if let pattern = palette.pattern {
                ThemePatternView(pattern: pattern, fallback: palette.decorDot)
            }
        }
    }
}

// MARK: - Existing Summary Widget View (Preserved)

struct MemoryWidgetView: View {
    var entry: MemoryEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        content
            .modifier(WidgetChrome(entry: entry))
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .systemMedium:
            medium
        default:
            small
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(entry.snapshot.progressText)
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .foregroundStyle(entry.palette.heroBannerTitle)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(entry.palette.heroBannerTop))
                Spacer()
                widgetAvatar
            }
            Spacer(minLength: 0)
            Text(entry.snapshot.location)
                .font(.system(size: 16, weight: .heavy, design: .rounded))
                .foregroundStyle(entry.palette.textTitle)
                .lineLimit(2)
            if !entry.snapshot.dateText.isEmpty {
                Text(entry.snapshot.dateText)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(entry.palette.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var medium: some View {
        HStack(spacing: 10) {
            photo
                .frame(width: 120, height: 120)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(entry.palette.cardBorder, lineWidth: 2)
                )
            VStack(alignment: .leading, spacing: 6) {
                Text(entry.snapshot.progressText)
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .foregroundStyle(entry.palette.heroBannerTitle)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(entry.palette.heroBannerTop))
                Text(entry.snapshot.location)
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundStyle(entry.palette.textTitle)
                    .lineLimit(2)
                Text(entry.snapshot.subtitle)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(entry.palette.textSecondary)
                    .lineLimit(2)
                if !entry.snapshot.dateText.isEmpty {
                    Text(entry.snapshot.dateText)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(entry.palette.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var widgetAvatar: some View {
        let name = entry.palette.avatarAsset ?? "cat_avatar"
        if UIImage(named: name) != nil {
            Image(name)
                .resizable()
                .scaledToFill()
                .frame(width: 28, height: 28)
                .clipShape(Circle())
        }
    }

    @ViewBuilder
    private var photo: some View {
        if let image = entry.photo, !entry.isCustomPhoto {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else if let mascot = entry.palette.mascotAsset, UIImage(named: mascot) != nil {
            Image(mascot)
                .resizable()
                .scaledToFit()
                .padding(8)
                .background(entry.palette.cardBg.opacity(0.88))
        } else if UIImage(named: "stamp_paw_gold") != nil {
            Image("stamp_paw_gold")
                .resizable()
                .scaledToFit()
                .padding(16)
                .background(entry.palette.cardBgSecondary)
        } else {
            entry.palette.cardBgSecondary
        }
    }
}

private struct WidgetChrome: ViewModifier {
    var entry: MemoryEntry

    func body(content: Content) -> some View {
        let padded = content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(12)
        if #available(iOS 17.0, *) {
            padded.containerBackground(for: .widget) {
                background
            }
        } else {
            padded.background(background)
        }
    }

    @ViewBuilder
    private var background: some View {
        if entry.isCustomPhoto, let image = entry.photo {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .blur(radius: entry.blurRadius)
                .overlay(entry.palette.frostVeil.opacity(entry.overlayOpacity))
        } else if let name = entry.palette.backgroundAsset, UIImage(named: name) != nil {
            Image(name)
                .resizable()
                .scaledToFill()
                .overlay(entry.palette.isDark ? Color.black.opacity(0.28) : Color.white.opacity(0.22))
        } else {
            LinearGradient(
                colors: [entry.palette.bgTop, entry.palette.bgBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            .overlay {
                if let pattern = entry.palette.pattern {
                    ThemePatternView(pattern: pattern, fallback: entry.palette.decorDot)
                }
            }
        }
    }
}
