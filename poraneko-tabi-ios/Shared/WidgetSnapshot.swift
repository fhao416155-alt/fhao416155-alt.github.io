import Foundation

struct WidgetSnapshot: Codable, Equatable {
    var hasMemory: Bool
    var location: String
    var dateText: String
    var progressText: String
    var subtitle: String
    var hasPhoto: Bool

    static let empty = WidgetSnapshot(
        hasMemory: false,
        location: "ぽらねこ旅",
        dateText: "",
        progressText: "0/47",
        subtitle: "きょうの思い出",
        hasPhoto: false
    )
}
