import Foundation
import UIKit

/// Prefecture storybook illustrations (ねこずかん): a fairy-tale girl visiting local sights.
/// All 47 prefectures JP-01 ... JP-47 ship a `story_jpXX` imageset, with titles from prefectures.json.
struct PrefectureStorybook: Decodable, Equatable {
    var id: String
    var prefectureJa: String?
    var prefectureZh: String?
    var titleJa: String
    var titleZh: String?

    /// "jp26" -> "JP-26"
    var code: String {
        "JP-" + id.lowercased().replacingOccurrences(of: "jp", with: "")
    }

    var localizedTitle: String {
        switch AppLanguage.current {
        case .zhHans:
            if let titleZh, !titleZh.isEmpty { return titleZh }
            return titleJa
        case .en:
            return PrefectureCatCatalog.englishTitles[code] ?? titleJa
        case .ja:
            return titleJa
        }
    }
}

private struct PrefectureStorybookFile: Decodable {
    var prefectures: [PrefectureStorybook]
}

enum PrefectureCatCatalog {
    /// English storybook titles (prefectures.json only ships Japanese and Chinese).
    static let englishTitles: [String: String] = [
        "JP-01": "Hokkaido · Snow lanterns of Otaru",
        "JP-02": "Aomori · Apples and cherry blossom hills",
        "JP-03": "Iwate · Autumn leaves and wanko soba",
        "JP-04": "Miyagi · A small boat around Matsushima",
        "JP-05": "Akita · Weeping cherry trees and an Akita dog",
        "JP-06": "Yamagata · Snowy night at Ginzan Onsen",
        "JP-07": "Fukushima · Ouchi-juku and the red Akabeko cow",
        "JP-08": "Ibaraki · Blue hills of nemophila",
        "JP-09": "Tochigi · Wisteria flower tunnel",
        "JP-10": "Gunma · Rising steam of Kusatsu",
        "JP-11": "Saitama · A stroll by the Toki no Kane bell of Kawagoe",
        "JP-12": "Chiba · Canola flowers and a retro train",
        "JP-13": "Tokyo · Cherry blossom picnic by the tower",
        "JP-14": "Kanagawa · Seaside train of Shonan",
        "JP-15": "Niigata · Great fireworks in the summer night sky",
        "JP-16": "Toyama · Tulips and snowy mountains",
        "JP-17": "Ishikawa · Kenrokuen and gold leaf soft serve",
        "JP-18": "Fukui · Little dinosaur explorer",
        "JP-19": "Yamanashi · Mt. Fuji and peach season",
        "JP-20": "Nagano · Cozy hot spring with snow monkeys",
        "JP-21": "Gifu · Snow lanterns of Shirakawa-go",
        "JP-22": "Shizuoka · Tea fields and Mt. Fuji",
        "JP-23": "Aichi · Golden shachihoko and cherry blossoms",
        "JP-24": "Mie · Sunrise over the Meoto Iwa rocks",
        "JP-25": "Shiga · Torii gate in Lake Biwa",
        "JP-26": "Kyoto · Matcha tea house in the old capital",
        "JP-27": "Osaka · A lively takoyaki trip",
        "JP-28": "Hyogo · Cherry blossom stroll at the White Heron Castle",
        "JP-29": "Nara · Autumn leaves and friendly deer",
        "JP-30": "Wakayama · Nachi Falls and the three-story pagoda",
        "JP-31": "Tottori · Sand dunes and a little camel",
        "JP-32": "Shimane · Wishing for good ties at Izumo Taisha",
        "JP-33": "Okayama · Kurashiki river boat and white peaches",
        "JP-34": "Hiroshima · Sunset torii gate of Miyajima",
        "JP-35": "Yamaguchi · Spring in full bloom at Kintai Bridge",
        "JP-36": "Tokushima · Awa Odori lantern festival",
        "JP-37": "Kagawa · Olive windmill of Shodoshima",
        "JP-38": "Ehime · Dogo Onsen and sweet mandarins",
        "JP-39": "Kochi · Collecting shells at Katsurahama",
        "JP-40": "Fukuoka · Red plum blossoms and Amaou strawberries",
        "JP-41": "Saga · Hot air balloons filling the sky",
        "JP-42": "Nagasaki · Harbor night view and castella",
        "JP-43": "Kumamoto · Aso grasslands and a little pony",
        "JP-44": "Oita · Beppu steam and pudding",
        "JP-45": "Miyazaki · Waterfall and boat at Takachiho Gorge",
        "JP-46": "Kagoshima · Sakurajima and Shirokuma shaved ice",
        "JP-47": "Okinawa · Emerald sea and Shisa lions",
    ]

    /// "JP-26" -> "story_jp26"
    static func assetName(for code: String) -> String? {
        let digits = code.uppercased().replacingOccurrences(of: "JP-", with: "")
        guard digits.count == 2, Int(digits) != nil else { return nil }
        return "story_jp\(digits)"
    }

    /// Returns the storybook asset name only when the illustration is bundled.
    static func availableAsset(for code: String) -> String? {
        guard let name = assetName(for: code), UIImage(named: name) != nil else { return nil }
        return name
    }

    private static var cache: [String: PrefectureStorybook]?

    static func load(bundle: Bundle = .main) -> [String: PrefectureStorybook] {
        if let cache { return cache }
        var result: [String: PrefectureStorybook] = [:]
        if let url = bundle.url(forResource: "prefectures", withExtension: "json")
            ?? bundle.url(forResource: "prefectures", withExtension: "json", subdirectory: "Resources"),
           let data = try? Data(contentsOf: url),
           let file = try? JSONDecoder().decode(PrefectureStorybookFile.self, from: data) {
            for row in file.prefectures { result[row.code] = row }
        }
        cache = result
        return result
    }

    static func postcard(for code: String) -> PrefectureStorybook? {
        load()[code]
    }

    /// Storybook title (Japanese / Chinese / English), falling back to the prefecture name when missing.
    static func title(for code: String) -> String {
        if let postcard = postcard(for: code) { return postcard.localizedTitle }
        return PrefectureCatalog.prefecture(code: code)?.localizedName ?? code
    }
}
