import Foundation
import ImageIO
import UIKit

struct WidgetMemoryItem: Codable, Equatable, Identifiable {
    var id: String
    var title: String
    var prefectureCode: String?
    var prefectureNameZH: String
    var prefectureNameJA: String
    var prefectureNameEN: String
    var createdAt: Date
    var note: String
    var thumbnailFilename: String

    var localizedPrefecture: String {
        AppLanguage.pick(zh: prefectureNameZH, en: prefectureNameEN, ja: prefectureNameJA)
    }

    var displayLocation: String {
        let pref = localizedPrefecture.trimmingCharacters(in: .whitespacesAndNewlines)
        let spot = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if pref.isEmpty { return spot.isEmpty ? AppLanguage.pick(zh: "日本旅途", en: "Japan Trip", ja: "日本の旅") : spot }
        if spot.isEmpty { return pref }
        return "\(pref)\(AppLanguage.placeSeparator)\(spot)"
    }

    var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy.MM.dd"
        return formatter.string(from: createdAt)
    }
}

struct WidgetMemoryIndex: Codable, Equatable {
    var updatedAt: Date
    var visitedPrefectureCount: Int
    var totalEntriesCount: Int
    var items: [WidgetMemoryItem]

    static let empty = WidgetMemoryIndex(
        updatedAt: Date(),
        visitedPrefectureCount: 0,
        totalEntriesCount: 0,
        items: []
    )
}

enum WidgetMemoryKind: Equatable {
    case onThisDay(yearsAgo: Int)
    case randomMemory
    case empty

    var badgeText: String {
        switch self {
        case .onThisDay(let years):
            return AppLanguage.pick(
                zh: "✨ 那年今日 · \(years)年前",
                en: "✨ On This Day · \(years)y ago",
                ja: "✨ あの日の思い出 · \(years)年前"
            )
        case .randomMemory:
            return AppLanguage.pick(
                zh: "🐾 今日随机回忆",
                en: "🐾 Daily Memory",
                ja: "🐾 きょうの思い出"
            )
        case .empty:
            return AppLanguage.pick(
                zh: "🐾 喵拍旅账",
                en: "🐾 Poraneko Tabi",
                ja: "🐾 ぽらねこ旅"
            )
        }
    }

    var compactBadgeText: String {
        switch self {
        case .onThisDay(let years):
            return AppLanguage.pick(
                zh: "✨ 那年今日·\(years)年前",
                en: "✨ \(years)y ago",
                ja: "✨ \(years)年前の今日"
            )
        case .randomMemory:
            return AppLanguage.pick(
                zh: "🐾 今日回忆",
                en: "🐾 Memory",
                ja: "🐾 旅の思い出"
            )
        case .empty:
            return AppLanguage.pick(
                zh: "🐾 喵拍旅账",
                en: "🐾 Poraneko",
                ja: "🐾 ぽらねこ旅"
            )
        }
    }

    var isOnThisDay: Bool {
        if case .onThisDay = self { return true }
        return false
    }
}

struct WidgetMemorySelection: Equatable {
    var item: WidgetMemoryItem?
    var kind: WidgetMemoryKind
    var visitedPrefectureCount: Int
    var totalEntriesCount: Int
}

enum WidgetMemoryStore {
    static let indexFilename = "widget-memories.json"
    static let thumbsFolderName = "widget_thumbs"

    static func thumbsDirectory(in directory: URL) -> URL {
        directory.appendingPathComponent(thumbsFolderName, isDirectory: true)
    }

    static func writeIndex(_ index: WidgetMemoryIndex, directory: URL) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(index)
        let url = directory.appendingPathComponent(indexFilename)
        try data.write(to: url, options: .atomic)
    }

    static func readIndex(directory: URL) -> WidgetMemoryIndex? {
        let url = directory.appendingPathComponent(indexFilename)
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(WidgetMemoryIndex.self, from: data)
    }

    static func readFromAppGroup() -> WidgetMemoryIndex? {
        readIndex(directory: AppGroup.storeDirectory())
    }

    /// Selects "On This Day" (same month & day from an earlier year) first,
    /// otherwise picks a deterministic daily random memory seeded by today's date.
    static func selectMemory(
        from index: WidgetMemoryIndex,
        for date: Date = Date(),
        calendar: Calendar = .current
    ) -> WidgetMemorySelection {
        guard !index.items.isEmpty else {
            return WidgetMemorySelection(
                item: nil,
                kind: .empty,
                visitedPrefectureCount: index.visitedPrefectureCount,
                totalEntriesCount: index.totalEntriesCount
            )
        }

        let today = calendar.dateComponents([.year, .month, .day], from: date)
        let todayYear = today.year ?? 2026
        let todayMonth = today.month ?? 1
        let todayDay = today.day ?? 1
        let daySeed = UInt64(todayYear * 10000 + todayMonth * 100 + todayDay)

        // 1. Check "On This Day" memories (same month & day, earlier year)
        let onThisDayMatches: [(item: WidgetMemoryItem, yearsAgo: Int)] = index.items
            .compactMap { item in
                let comps = calendar.dateComponents([.year, .month, .day], from: item.createdAt)
                guard comps.month == todayMonth,
                      comps.day == todayDay,
                      let itemYear = comps.year,
                      itemYear < todayYear else {
                    return nil
                }
                return (item, max(1, todayYear - itemYear))
            }
            .sorted { $0.item.id < $1.item.id }

        if !onThisDayMatches.isEmpty {
            let pickIdx = Int(stableHash(daySeed) % UInt64(onThisDayMatches.count))
            let chosen = onThisDayMatches[pickIdx]
            return WidgetMemorySelection(
                item: chosen.item,
                kind: .onThisDay(yearsAgo: chosen.yearsAgo),
                visitedPrefectureCount: index.visitedPrefectureCount,
                totalEntriesCount: index.totalEntriesCount
            )
        }

        // 2. Deterministic daily random memory (stable all day, changes tomorrow)
        let stableSorted = index.items.sorted { $0.id < $1.id }
        let pickIdx = Int(stableHash(daySeed) % UInt64(stableSorted.count))
        return WidgetMemorySelection(
            item: stableSorted[pickIdx],
            kind: .randomMemory,
            visitedPrefectureCount: index.visitedPrefectureCount,
            totalEntriesCount: index.totalEntriesCount
        )
    }

    /// Memory-safe downsampled image loader using ImageIO so WidgetKit stays well below 30MB.
    static func loadDownsampledThumbnail(
        relativePath: String,
        directory: URL,
        maxPixelSize: CGFloat
    ) -> UIImage? {
        guard !relativePath.isEmpty else { return nil }
        let url = directory.appendingPathComponent(relativePath)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceShouldCache: false
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, options as CFDictionary) else {
            return UIImage(contentsOfFile: url.path)
        }
        let thumbOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: max(120, Int(maxPixelSize))
        ]
        if let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions as CFDictionary) {
            return UIImage(cgImage: cgImage)
        }
        return UIImage(contentsOfFile: url.path)
    }

    static func deepLinkURL(for item: WidgetMemoryItem?) -> URL {
        if let item, let url = URL(string: "poranekotabi://entry/\(item.id)") {
            return url
        }
        return URL(string: "poranekotabi://home")!
    }

    private static func stableHash(_ value: UInt64) -> UInt64 {
        var x = value &+ 0x9E3779B97F4A7C15
        x = (x ^ (x >> 30)) &* 0xBF58476D1CE4E5B9
        x = (x ^ (x >> 27)) &* 0x94D049BB133111EB
        return x ^ (x >> 31)
    }
}
