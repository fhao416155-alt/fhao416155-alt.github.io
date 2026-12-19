import Foundation

enum StickerCategory: String, CaseIterable, Identifiable {
    case face, weather, souvenir
    var id: String { rawValue }
}

struct StickerArt: Identifiable, Hashable {
    var assetName: String
    var category: StickerCategory
    var nameJa: String
    var nameZh: String
    var nameEn: String
    var id: String { assetName }

    var localizedName: String {
        AppLanguage.pick(zh: nameZh, en: nameEn, ja: nameJa)
    }
}

enum StickerCatalog {
    static let faceCoverAssets = [
        "face_strawberry", "face_heart", "face_flower", "face_cat",
        "face_star", "face_cloud", "face_ribbon", "face_paw"
    ]

    static let all: [StickerArt] = [
        StickerArt(assetName: "face_strawberry", category: .face, nameJa: "いちご", nameZh: "草莓", nameEn: "Strawberry"),
        StickerArt(assetName: "face_heart", category: .face, nameJa: "ハート", nameZh: "爱心", nameEn: "Heart"),
        StickerArt(assetName: "face_flower", category: .face, nameJa: "おはな", nameZh: "小花", nameEn: "Flower"),
        StickerArt(assetName: "face_cat", category: .face, nameJa: "ねこ", nameZh: "小猫", nameEn: "Cat"),
        StickerArt(assetName: "face_star", category: .face, nameJa: "スター", nameZh: "星星", nameEn: "Star"),
        StickerArt(assetName: "face_cloud", category: .face, nameJa: "くも", nameZh: "云朵", nameEn: "Cloud"),
        StickerArt(assetName: "face_ribbon", category: .face, nameJa: "リボン", nameZh: "蝴蝶结", nameEn: "Ribbon"),
        StickerArt(assetName: "face_paw", category: .face, nameJa: "にくきゅう", nameZh: "猫爪", nameEn: "Paw print"),
        StickerArt(assetName: "weather_sunny", category: .weather, nameJa: "はれ", nameZh: "晴", nameEn: "Sunny"),
        StickerArt(assetName: "weather_cloudy", category: .weather, nameJa: "くもり", nameZh: "多云", nameEn: "Cloudy"),
        StickerArt(assetName: "weather_rainy", category: .weather, nameJa: "あめ", nameZh: "雨", nameEn: "Rain"),
        StickerArt(assetName: "weather_snowy", category: .weather, nameJa: "ゆき", nameZh: "雪", nameEn: "Snow"),
        StickerArt(assetName: "weather_sakura", category: .weather, nameJa: "さくら", nameZh: "樱", nameEn: "Cherry blossoms"),
        StickerArt(assetName: "souvenir_kyoto_foxmask", category: .souvenir, nameJa: "きつねめん", nameZh: "狐狸面具", nameEn: "Fox mask"),
        StickerArt(assetName: "souvenir_tokyo_tower", category: .souvenir, nameJa: "東京タワー", nameZh: "东京塔", nameEn: "Tokyo Tower"),
        StickerArt(assetName: "souvenir_osaka_takoyaki", category: .souvenir, nameJa: "たこ焼き", nameZh: "章鱼烧", nameEn: "Takoyaki"),
        StickerArt(assetName: "souvenir_hokkaido_snow", category: .souvenir, nameJa: "ゆきみみ", nameZh: "雪绒耳罩", nameEn: "Snow earmuffs"),
        StickerArt(assetName: "souvenir_okinawa_hibiscus", category: .souvenir, nameJa: "ハイビスカス", nameZh: "扶桑花", nameEn: "Hibiscus"),
        StickerArt(assetName: "souvenir_fuji_bandana", category: .souvenir, nameJa: "ふじさん", nameZh: "富士山", nameEn: "Mt. Fuji")
    ]

    static func items(in category: StickerCategory) -> [StickerArt] {
        all.filter { $0.category == category }
    }

    static let pinkStamp = "stamp_paw_pink"
    static let goldStamp = "stamp_paw_gold"
}
