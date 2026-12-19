import Foundation

struct MascotAccessory: Identifiable, Equatable {
    var id: String
    var assetName: String
    var souvenirAsset: String
    var slot: String
    var prefectureCode: String
    var nameJa: String
    var nameZh: String
    var nameEn: String

    var localizedName: String {
        AppLanguage.pick(zh: nameZh, en: nameEn, ja: nameJa)
    }
}

enum MascotCatalog {
    static let canvasSize = 1024
    static let baseAsset = "cat_base"
    static let avatarAsset = "cat_avatar"

    private static let chineseNames = [
        "acc_kyoto_foxmask": "京都狐狸贝雷",
        "acc_tokyo_tower": "东京草莓塔",
        "acc_osaka_takoyaki": "大阪章鱼烧帽",
        "acc_hokkaido_snow": "北海道雪绒耳罩",
        "acc_okinawa_hibiscus": "冲绳扶桑花帽",
        "acc_fuji_bandana": "富士山头巾"
    ]

    private static let englishNames = [
        "acc_kyoto_foxmask": "Kyoto fox beret",
        "acc_tokyo_tower": "Tokyo strawberry tower",
        "acc_osaka_takoyaki": "Osaka takoyaki hat",
        "acc_hokkaido_snow": "Hokkaido snow earmuffs",
        "acc_okinawa_hibiscus": "Okinawa hibiscus hat",
        "acc_fuji_bandana": "Mt. Fuji bandana"
    ]

    static func load(bundle: Bundle = .main) -> [MascotAccessory] {
        guard let url = bundle.url(forResource: "mascot_layers", withExtension: "json")
            ?? bundle.url(forResource: "mascot_layers", withExtension: "json", subdirectory: "Resources"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(MascotFile.self, from: data) else {
            return fallback
        }
        return file.accessories.map { item in
            let asset = URL(fileURLWithPath: item.file).deletingPathExtension().lastPathComponent
            let souvenir = URL(fileURLWithPath: item.souvenirSticker).deletingPathExtension().lastPathComponent
            return MascotAccessory(
                id: item.id,
                assetName: asset,
                souvenirAsset: souvenir,
                slot: item.slot,
                prefectureCode: item.prefectureId,
                nameJa: item.nameJa,
                nameZh: chineseNames[item.id] ?? item.nameJa,
                nameEn: englishNames[item.id] ?? item.nameJa
            )
        }
    }

    static func accessory(id: String, bundle: Bundle = .main) -> MascotAccessory? {
        load(bundle: bundle).first { $0.id == id }
    }

    static func accessory(forPrefecture code: String, bundle: Bundle = .main) -> MascotAccessory? {
        load(bundle: bundle).first { $0.prefectureCode == code }
    }

    private static let fallback: [MascotAccessory] = [
        MascotAccessory(id: "acc_kyoto_foxmask", assetName: "acc_kyoto_foxmask", souvenirAsset: "souvenir_kyoto_foxmask", slot: "hat", prefectureCode: "JP-26", nameJa: "京都きつねベレー", nameZh: "京都狐狸贝雷", nameEn: "Kyoto fox beret")
    ]
}

private struct MascotFile: Codable {
    var canvasSize: MascotCanvasSize
    var base: String
    var accessories: [MascotAccessoryFile]
}

private struct MascotCanvasSize: Codable {
    var width: Int
    var height: Int
}

private struct MascotAccessoryFile: Codable {
    var id: String
    var file: String
    var souvenirSticker: String
    var slot: String
    var prefectureId: String
    var nameJa: String
}
