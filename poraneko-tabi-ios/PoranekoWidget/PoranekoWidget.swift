import SwiftUI
import UIKit
import WidgetKit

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
        let themeID = defaults.string(forKey: ThemeStorage.id) ?? document.defaultThemeId
        let baseID = defaults.string(forKey: ThemeStorage.baseID)
        let palette = ThemeLibrary.palette(id: themeID, document: document, baseID: baseID)
        let snapshot = SnapshotStore.readFromAppGroup() ?? .empty
        let directory = AppGroup.storeDirectory()
        var photo: UIImage?
        if themeID == ThemeFile.customPhotoID {
            let relative = defaults.string(forKey: ThemeStorage.backgroundPath) ?? ""
            if !relative.isEmpty {
                photo = UIImage(contentsOfFile: directory.appendingPathComponent(relative).path)
            }
        }
        if photo == nil, snapshot.hasPhoto {
            photo = UIImage(contentsOfFile: SnapshotStore.widgetPhotoURL(directory: directory).path)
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
        .description(AppLanguage.pick(zh: "今天的回忆", en: "Today's memories", ja: "きょうの思い出"))
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct PoranekoWidgetBundle: WidgetBundle {
    var body: some Widget {
        PoranekoWidget()
    }
}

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
