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
        if Locale.preferredLanguages.first?.hasPrefix("zh") == true, let titleZh, !titleZh.isEmpty {
            return titleZh
        }
        return titleJa
    }
}

private struct PrefectureStorybookFile: Decodable {
    var prefectures: [PrefectureStorybook]
}

enum PrefectureCatCatalog {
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

    /// Storybook title (titleJa / titleZh), falling back to the prefecture name when missing.
    static func title(for code: String) -> String {
        if let postcard = postcard(for: code) { return postcard.localizedTitle }
        return PrefectureCatalog.prefecture(code: code)?.localizedName ?? code
    }
}
