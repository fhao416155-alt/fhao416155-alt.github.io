import Foundation

/// 小猫抽签专用：覆盖 47 都道府县的知名观光景点。
/// 不影响景点图鉴、地图和其他功能使用的 SpotCatalog。
enum FamousGachaCatalog {
    static let all: [TravelSpot] = {
        let bundles: [Bundle] = [Bundle.main, Bundle(for: BundleFinder.self)]
        for bundle in bundles {
            if let url = bundle.url(forResource: "famous_gacha_spots", withExtension: "json")
                ?? bundle.url(forResource: "famous_gacha_spots", withExtension: "json", subdirectory: "Resources"),
               let data = try? Data(contentsOf: url),
               let decoded = try? JSONDecoder().decode([TravelSpot].self, from: data),
               !decoded.isEmpty {
                return decoded
            }
        }
        return []
    }()

    static let byID: [String: TravelSpot] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    /// 与原景点图鉴中同一地点保持心愿单兼容。
    static func wishlistNames(for spot: TravelSpot) -> Set<String> {
        var names = Set([spot.nameZH, spot.nameJA, spot.nameEN].map { $0.lowercased() })
        if let famous = byID[spot.id], famous.prefectureCode == spot.prefectureCode,
           let original = SpotCatalog.spot(id: spot.id), original.prefectureCode == spot.prefectureCode {
            let other = spot.id == famous.id && spot.nameJA == famous.nameJA ? original : famous
            names.formUnion([other.nameZH, other.nameJA, other.nameEN].map { $0.lowercased() })
        }
        return names
    }

    private final class BundleFinder {}
}
