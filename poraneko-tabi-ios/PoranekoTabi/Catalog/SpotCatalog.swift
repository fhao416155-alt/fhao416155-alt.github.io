import Foundation
import SwiftUI

enum SpotCategory: String, Codable, CaseIterable, Identifiable {
    case classic
    case local

    var id: String { rawValue }
}

enum SpotSeason: String, Codable, CaseIterable, Identifiable {
    case spring
    case summer
    case autumn
    case winter
    case allYear

    var id: String { rawValue }

    var emoji: String {
        switch self {
        case .spring: return "🌸"
        case .summer: return "🌊"
        case .autumn: return "🍁"
        case .winter: return "❄️"
        case .allYear: return "✨"
        }
    }

    var localizedShortTitle: String {
        switch self {
        case .spring: return L10n.spotsSeasonSpring
        case .summer: return L10n.spotsSeasonSummer
        case .autumn: return L10n.spotsSeasonAutumn
        case .winter: return L10n.spotsSeasonWinter
        case .allYear: return L10n.spotsSeasonAllYear
        }
    }

    var pillTitle: String {
        "\(emoji) \(localizedShortTitle)"
    }

    var tintColor: Color {
        switch self {
        case .spring: return Color(hex: "#E85D9A")
        case .summer: return Color(hex: "#2B95D6")
        case .autumn: return Color(hex: "#D96A2B")
        case .winter: return Color(hex: "#587FD6")
        case .allYear: return Color(hex: "#2E9E76")
        }
    }

    var softBackground: Color {
        tintColor.opacity(0.14)
    }

    static var current: SpotSeason {
        let month = Calendar.current.component(.month, from: Date())
        switch month {
        case 3, 4, 5: return .spring
        case 6, 7, 8: return .summer
        case 9, 10, 11: return .autumn
        default: return .winter
        }
    }
}

/// 8 major Japan region groups for the nationwide stamp book.
enum SpotRegionGroup: String, CaseIterable, Identifiable {
    case hokkaido
    case tohoku
    case kanto
    case chubu
    case kansai
    case chugoku
    case shikoku
    case kyushuOkinawa

    var id: String { rawValue }

    var regions: [JapanRegion] {
        switch self {
        case .hokkaido: return [.hokkaido]
        case .tohoku: return [.tohoku]
        case .kanto: return [.kanto]
        case .chubu: return [.chubu]
        case .kansai: return [.kansai]
        case .chugoku: return [.chugoku]
        case .shikoku: return [.shikoku]
        case .kyushuOkinawa: return [.kyushu, .okinawa]
        }
    }

    var localizedTitle: String {
        switch self {
        case .hokkaido: return L10n.region(.hokkaido)
        case .tohoku: return L10n.region(.tohoku)
        case .kanto: return L10n.region(.kanto)
        case .chubu: return L10n.region(.chubu)
        case .kansai: return L10n.region(.kansai)
        case .chugoku: return L10n.region(.chugoku)
        case .shikoku: return L10n.region(.shikoku)
        case .kyushuOkinawa: return L10n.spotsRegionKyushuOkinawa
        }
    }

    static func group(for region: JapanRegion) -> SpotRegionGroup {
        switch region {
        case .hokkaido: return .hokkaido
        case .tohoku: return .tohoku
        case .kanto: return .kanto
        case .chubu: return .chubu
        case .kansai: return .kansai
        case .chugoku: return .chugoku
        case .shikoku: return .shikoku
        case .kyushu, .okinawa: return .kyushuOkinawa
        }
    }
}

struct TravelSpot: Identifiable, Codable, Hashable {
    let id: String
    let prefectureCode: String
    let category: SpotCategory
    let nameZH: String
    let nameJA: String
    let nameEN: String
    let tipZH: String
    let tipJA: String
    let tipEN: String
    let seasons: [SpotSeason]
    let bestMonths: [Int]
    let bestTimeZH: String
    let bestTimeJA: String
    let bestTimeEN: String
    let photoTipZH: String
    let photoTipJA: String
    let photoTipEN: String

    enum CodingKeys: String, CodingKey {
        case id, prefectureCode, category
        case nameZH, nameJA, nameEN
        case tipZH, tipJA, tipEN
        case seasons, bestMonths
        case bestTimeZH, bestTimeJA, bestTimeEN
        case photoTipZH, photoTipJA, photoTipEN
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        prefectureCode = try c.decode(String.self, forKey: .prefectureCode)
        category = try c.decode(SpotCategory.self, forKey: .category)
        nameZH = try c.decode(String.self, forKey: .nameZH)
        nameJA = try c.decode(String.self, forKey: .nameJA)
        nameEN = try c.decode(String.self, forKey: .nameEN)
        tipZH = try c.decode(String.self, forKey: .tipZH)
        tipJA = try c.decode(String.self, forKey: .tipJA)
        tipEN = try c.decode(String.self, forKey: .tipEN)
        seasons = try c.decodeIfPresent([SpotSeason].self, forKey: .seasons) ?? [.allYear]
        bestMonths = try c.decodeIfPresent([Int].self, forKey: .bestMonths) ?? Array(1...12)
        bestTimeZH = try c.decodeIfPresent(String.self, forKey: .bestTimeZH) ?? "四季皆宜"
        bestTimeJA = try c.decodeIfPresent(String.self, forKey: .bestTimeJA) ?? "通年おすすめ"
        bestTimeEN = try c.decodeIfPresent(String.self, forKey: .bestTimeEN) ?? "Year-Round"
        photoTipZH = try c.decodeIfPresent(String.self, forKey: .photoTipZH) ?? tipZH
        photoTipJA = try c.decodeIfPresent(String.self, forKey: .photoTipJA) ?? tipJA
        photoTipEN = try c.decodeIfPresent(String.self, forKey: .photoTipEN) ?? tipEN
    }

    var localizedName: String {
        AppLanguage.pick(zh: nameZH, en: nameEN, ja: nameJA)
    }

    var localizedTip: String {
        AppLanguage.pick(zh: tipZH, en: tipEN, ja: tipJA)
    }

    var localizedBestTime: String {
        AppLanguage.pick(zh: bestTimeZH, en: bestTimeEN, ja: bestTimeJA)
    }

    var localizedPhotoTip: String {
        AppLanguage.pick(zh: photoTipZH, en: photoTipEN, ja: photoTipJA)
    }

    var prefecture: Prefecture? {
        PrefectureCatalog.prefecture(code: prefectureCode)
    }

    var regionGroup: SpotRegionGroup {
        if let region = prefecture?.region {
            return SpotRegionGroup.group(for: region)
        }
        return .kanto
    }

    var isCurrentlyInBestSeason: Bool {
        let currentMonth = Calendar.current.component(.month, from: Date())
        return bestMonths.contains(currentMonth)
    }

    func matchesSeason(_ filter: SpotSeason?) -> Bool {
        guard let filter else { return true }
        return seasons.contains(filter)
    }

    var mapSearchQuery: String {
        if let prefJA = prefecture?.nameJA {
            return "\(prefJA) \(nameJA)"
        }
        return nameJA
    }

    var appleMapsURL: URL? {
        let encoded = mapSearchQuery.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        return URL(string: "https://maps.apple.com/?q=\(encoded)")
    }

    var googleMapsURL: URL? {
        let encoded = mapSearchQuery.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        return URL(string: "https://www.google.com/maps/search/?api=1&query=\(encoded)")
    }

    func nearbySpots(limit: Int = 3) -> [TravelSpot] {
        let siblings = SpotCatalog.spots(forPrefecture: prefectureCode).filter { $0.id != id }
        return Array(siblings.prefix(limit))
    }

    func matchesQuery(_ query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return true }
        if nameZH.lowercased().contains(q)
            || nameJA.lowercased().contains(q)
            || nameEN.lowercased().contains(q)
            || tipZH.lowercased().contains(q)
            || tipJA.lowercased().contains(q)
            || tipEN.lowercased().contains(q)
            || bestTimeZH.lowercased().contains(q)
            || bestTimeJA.lowercased().contains(q)
            || bestTimeEN.lowercased().contains(q) {
            return true
        }
        if let pref = prefecture {
            if pref.nameZH.lowercased().contains(q)
                || pref.nameJA.lowercased().contains(q)
                || pref.nameEN.lowercased().contains(q) {
                return true
            }
        }
        return false
    }
}

enum SpotCatalog {
    static let all: [TravelSpot] = loadBundledSpots()

    private static let byID: [String: TravelSpot] = {
        Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
    }()

    private static let byPrefecture: [String: [TravelSpot]] = {
        Dictionary(grouping: all, by: { $0.prefectureCode })
    }()

    static func spot(id: String) -> TravelSpot? {
        byID[id]
    }

    static func spots(forPrefecture code: String) -> [TravelSpot] {
        byPrefecture[code] ?? []
    }

    static func prefectures(in group: SpotRegionGroup) -> [Prefecture] {
        PrefectureCatalog.all.filter { group.regions.contains($0.region) }
    }

    private static func loadBundledSpots() -> [TravelSpot] {
        let bundles: [Bundle] = [Bundle.main, Bundle(for: BundleFinder.self)]
        for bundle in bundles {
            if let url = bundle.url(forResource: "japan_spots", withExtension: "json")
                ?? bundle.url(forResource: "japan_spots", withExtension: "json", subdirectory: "Resources"),
               let data = try? Data(contentsOf: url),
               let decoded = try? JSONDecoder().decode([TravelSpot].self, from: data),
               !decoded.isEmpty {
                return decoded
            }
        }
        return []
    }

    private final class BundleFinder {}
}
