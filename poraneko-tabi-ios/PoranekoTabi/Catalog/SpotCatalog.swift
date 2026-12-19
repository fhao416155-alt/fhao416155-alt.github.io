import Foundation

enum SpotCategory: String, Codable, CaseIterable, Identifiable {
    case classic
    case local

    var id: String { rawValue }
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

    var localizedName: String {
        AppLanguage.pick(zh: nameZH, en: nameEN, ja: nameJA)
    }

    var localizedTip: String {
        AppLanguage.pick(zh: tipZH, en: tipEN, ja: tipJA)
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

    func matchesQuery(_ query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return true }
        if nameZH.lowercased().contains(q)
            || nameJA.lowercased().contains(q)
            || nameEN.lowercased().contains(q)
            || tipZH.lowercased().contains(q)
            || tipJA.lowercased().contains(q)
            || tipEN.lowercased().contains(q) {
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
