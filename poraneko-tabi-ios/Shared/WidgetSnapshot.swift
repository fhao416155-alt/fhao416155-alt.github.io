import Foundation

struct WidgetSnapshot: Codable, Equatable {
    var hasMemory: Bool
    var location: String
    var dateText: String
    var progressText: String
    var subtitle: String
    var hasPhoto: Bool

    // Computed so the placeholder follows the current in-app language.
    static var empty: WidgetSnapshot { WidgetSnapshot(
        hasMemory: false,
        location: AppLanguage.pick(zh: "喵拍旅账", en: "Poraneko Tabi", ja: "ぽらねこ旅"),
        dateText: "",
        progressText: "0/47",
        subtitle: AppLanguage.pick(zh: "今天的回忆", en: "Today's memories", ja: "きょうの思い出"),
        hasPhoto: false
    )
    }
}
