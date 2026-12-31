import Foundation

enum ThemeGroup: String, Codable, Equatable, CaseIterable {
    case girl
    case boy

    /// Used when an older themes.json has no `group` key.
    static func inferred(from id: String) -> ThemeGroup {
        switch id {
        case "sakura_sweet", "dreamy_lavender", "strawberry_milk":
            return .girl
        default:
            return .boy
        }
    }

    static let displayOrder: [ThemeGroup] = [.girl, .boy]
}

struct ThemeRGBA: Equatable {
    var red: Double
    var green: Double
    var blue: Double
    var alpha: Double
}

/// Accepts `#RRGGBB`, `#RRGGBBAA`, `rgb()`, and `rgba()`.
enum ThemeColorParser {
    static func parse(_ raw: String) -> ThemeRGBA {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let lowered = text.lowercased()
        if lowered.hasPrefix("rgb") {
            return parseChannels(lowered)
        }
        return parseHex(text)
    }

    private static func parseChannels(_ text: String) -> ThemeRGBA {
        let numbers = text.split { character in
            !(character.isNumber || character == ".")
        }.compactMap { Double($0) }
        guard numbers.count >= 3 else {
            return ThemeRGBA(red: 1, green: 0.95, blue: 0.89, alpha: 1)
        }
        let alpha: Double
        if numbers.count >= 4 {
            alpha = numbers[3] > 1 ? numbers[3] / 255 : numbers[3]
        } else {
            alpha = 1
        }
        return ThemeRGBA(
            red: numbers[0] / 255,
            green: numbers[1] / 255,
            blue: numbers[2] / 255,
            alpha: min(max(alpha, 0), 1)
        )
    }

    private static func parseHex(_ raw: String) -> ThemeRGBA {
        var sanitized = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if sanitized.hasPrefix("#") {
            sanitized.removeFirst()
        }
        var value: UInt64 = 0
        Scanner(string: sanitized).scanHexInt64(&value)
        let red, green, blue, alpha: Double
        if sanitized.count == 8 {
            red = Double((value >> 24) & 0xFF) / 255
            green = Double((value >> 16) & 0xFF) / 255
            blue = Double((value >> 8) & 0xFF) / 255
            alpha = Double(value & 0xFF) / 255
        } else if sanitized.count == 6 {
            red = Double((value >> 16) & 0xFF) / 255
            green = Double((value >> 8) & 0xFF) / 255
            blue = Double(value & 0xFF) / 255
            alpha = 1
        } else {
            red = 1
            green = 0.95
            blue = 0.89
            alpha = 1
        }
        return ThemeRGBA(red: red, green: green, blue: blue, alpha: alpha)
    }
}

struct ThemeGroupInfo: Codable, Equatable {
    var nameZh: String
    var nameJa: String
    var nameEn: String?
    var order: [String]
}

struct ThemeGroupCatalog: Codable, Equatable {
    var girl: ThemeGroupInfo
    var boy: ThemeGroupInfo

    func order(for group: ThemeGroup) -> [String] {
        switch group {
        case .girl: return girl.order
        case .boy: return boy.order
        }
    }
}

extension ThemeDocument {
    func localizedGroupName(_ group: ThemeGroup) -> String {
        let info = group == .girl ? groups?.girl : groups?.boy
        switch AppLanguage.current {
        case .zhHans:
            if let info { return info.nameZh }
            return group == .girl ? "女生向" : "男生向"
        case .en:
            if let nameEn = info?.nameEn, !nameEn.isEmpty { return nameEn }
            return group == .girl ? "Girly" : "Boyish"
        case .ja:
            if let info { return info.nameJa }
            return group == .girl ? "ガーリー" : "ボーイ"
        }
    }
}

struct ThemePattern: Codable, Equatable {
    var type: String
    var color: String?
    var size: Double?
}

struct ThemeSliderSpec: Codable, Equatable {
    var defaultValue: Double
    var min: Double
    var max: Double

    enum CodingKeys: String, CodingKey {
        case defaultValue = "default"
        case min
        case max
    }
}

struct CustomPhotoSpec: Codable, Equatable {
    var id: String
    var nameZh: String
    var nameJa: String
    var nameEn: String?
    var background: CustomPhotoSource
    var frostedOverlay: CustomPhotoFrost
    var cards: CustomPhotoCards
    var textContrast: CustomPhotoTextContrast?
    var backgroundImage: String?
    var mascotImage: String?
    var avatarImage: String?
}

struct CustomPhotoSource: Codable, Equatable {
    var blurRadius: ThemeSliderSpec
}

struct CustomPhotoFrost: Codable, Equatable {
    var light: CustomPhotoTone
    var dark: CustomPhotoTone
}

struct CustomPhotoTone: Codable, Equatable {
    var color: String
    var opacity: ThemeSliderSpec
}

struct CustomPhotoCards: Codable, Equatable {
    var light: CustomPhotoCardTone
    var dark: CustomPhotoCardTone
}

struct CustomPhotoCardTone: Codable, Equatable {
    var background: String
    var border: String
}

struct CustomPhotoTextContrast: Codable, Equatable {
    var light: CustomPhotoInk
    var dark: CustomPhotoInk
}

struct CustomPhotoInk: Codable, Equatable {
    var textPrimary: String
    var textTitle: String
}

struct ThemeDocument: Codable, Equatable {
    var version: String
    var defaultThemeId: String
    var groups: ThemeGroupCatalog?
    var themes: [ThemeRecord]
    var customPhotoBackground: CustomPhotoSpec?
}

struct ThemeRecord: Codable, Equatable, Identifiable {
    var id: String
    var nameJa: String
    var nameZh: String
    var nameEn: String?
    var isDefault: Bool
    var isDark: Bool
    var group: ThemeGroup
    var paperTexture: String?
    var pattern: ThemePattern?
    var backgroundImage: String?
    var mascotImage: String?
    var avatarImage: String?
    var colors: ThemeColorTokens

    var backgroundAsset: String? { ThemeFile.assetName(backgroundImage) }
    var mascotAsset: String? { ThemeFile.assetName(mascotImage) }
    var avatarAsset: String? { ThemeFile.assetName(avatarImage) }

    enum CodingKeys: String, CodingKey {
        case id, nameJa, nameZh, nameEn, isDefault, isDark, group, paperTexture, pattern
        case backgroundImage, mascotImage, avatarImage, colors
    }

    init(
        id: String,
        nameJa: String,
        nameZh: String,
        nameEn: String? = nil,
        isDefault: Bool,
        isDark: Bool,
        group: ThemeGroup,
        paperTexture: String?,
        pattern: ThemePattern?,
        backgroundImage: String?,
        mascotImage: String?,
        avatarImage: String?,
        colors: ThemeColorTokens
    ) {
        self.id = id
        self.nameJa = nameJa
        self.nameZh = nameZh
        self.nameEn = nameEn
        self.isDefault = isDefault
        self.isDark = isDark
        self.group = group
        self.paperTexture = paperTexture
        self.pattern = pattern
        self.backgroundImage = backgroundImage
        self.mascotImage = mascotImage
        self.avatarImage = avatarImage
        self.colors = colors
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        nameJa = try container.decode(String.self, forKey: .nameJa)
        nameZh = try container.decode(String.self, forKey: .nameZh)
        nameEn = try container.decodeIfPresent(String.self, forKey: .nameEn)
        isDefault = try container.decodeIfPresent(Bool.self, forKey: .isDefault) ?? false
        paperTexture = try container.decodeIfPresent(String.self, forKey: .paperTexture)
        pattern = try container.decodeIfPresent(ThemePattern.self, forKey: .pattern)
        backgroundImage = try container.decodeIfPresent(String.self, forKey: .backgroundImage)
        mascotImage = try container.decodeIfPresent(String.self, forKey: .mascotImage)
        avatarImage = try container.decodeIfPresent(String.self, forKey: .avatarImage)
        colors = try container.decode(ThemeColorTokens.self, forKey: .colors)
        group = try container.decodeIfPresent(ThemeGroup.self, forKey: .group) ?? ThemeGroup.inferred(from: id)
        isDark = try container.decodeIfPresent(Bool.self, forKey: .isDark) ?? (id == "midnight_sky")
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(nameJa, forKey: .nameJa)
        try container.encode(nameZh, forKey: .nameZh)
        try container.encodeIfPresent(nameEn, forKey: .nameEn)
        try container.encode(isDefault, forKey: .isDefault)
        try container.encode(isDark, forKey: .isDark)
        try container.encode(group, forKey: .group)
        try container.encodeIfPresent(paperTexture, forKey: .paperTexture)
        try container.encodeIfPresent(pattern, forKey: .pattern)
        try container.encodeIfPresent(backgroundImage, forKey: .backgroundImage)
        try container.encodeIfPresent(mascotImage, forKey: .mascotImage)
        try container.encodeIfPresent(avatarImage, forKey: .avatarImage)
        try container.encode(colors, forKey: .colors)
    }
}

/// Color tokens shipped in `themes.json`. Newer keys stay optional so an older file still decodes.
struct ThemeColorTokens: Codable, Equatable {
    var bgTop: String
    var bgBottom: String
    var bgDecorDot: String?
    var cardBg: String
    var cardBgSecondary: String
    var cardBorder: String
    var cardInnerRing: String
    var heroBannerTop: String
    var heroBannerBottom: String
    var heroBannerBorder: String
    var heroBannerTitle: String
    var heroBannerSub: String
    var tabBarBg: String
    var tabBarBorder: String
    var tabBarActive: String
    var tabBarInactive: String
    var primaryButtonTop: String
    var primaryButtonBottom: String
    var primaryButtonBorder: String?
    var primaryButtonShadow: String
    var textPrimary: String
    var textTitle: String
    var textSecondary: String
    var statusBarText: String?
    var accentPink: String
    var accentGreen: String
    var accentGold: String
    var mapUnvisited: String
    var mapStroke: String
    var mapVisitedPrimary: String
    var mapVisitedSecondary: String
}

enum ThemeFile {
    static let customPhotoID = "custom_photo"
    static let defaultThemeID = "warm_jp"

    static func assetName(_ path: String?) -> String? {
        guard let path, !path.isEmpty else { return nil }
        let name = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
        return name.isEmpty ? nil : name
    }
    static let girlOrder = ["sakura_sweet", "dreamy_lavender", "strawberry_milk", "anime_girl"]
    static let boyOrder = ["warm_jp", "matcha_forest", "midnight_sky", "anime_boy"]

    static func load(bundle: Bundle = .main) -> ThemeDocument {
        let fallback = embeddedDocument
        guard let url = resourceURL(name: "themes", ext: "json", bundle: bundle),
              let data = try? Data(contentsOf: url),
              let parsed = try? decode(data),
              !parsed.themes.isEmpty else {
            return fallback
        }
        return merge(base: fallback, override: parsed)
    }

    static func decode(_ data: Data) throws -> ThemeDocument {
        try JSONDecoder().decode(ThemeDocument.self, from: data)
    }

    /// Artist tokens replace the built-in record with the same id.
    /// Built-in themes missing from a partial file stay available.
    static func merge(base: ThemeDocument, override: ThemeDocument) -> ThemeDocument {
        var byID = Dictionary(uniqueKeysWithValues: base.themes.map { ($0.id, $0) })
        for theme in override.themes {
            byID[theme.id] = theme
        }
        let preferred = (override.groups?.girl.order ?? base.groups?.girl.order ?? girlOrder)
            + (override.groups?.boy.order ?? base.groups?.boy.order ?? boyOrder)
        var themes: [ThemeRecord] = []
        var seen = Set<String>()
        for id in preferred {
            if let theme = byID[id] {
                themes.append(theme)
                seen.insert(id)
            }
        }
        for theme in override.themes where !seen.contains(theme.id) {
            themes.append(theme)
            seen.insert(theme.id)
        }
        for theme in base.themes where !seen.contains(theme.id) {
            themes.append(theme)
        }
        let defaultID = themes.contains(where: { $0.id == override.defaultThemeId })
            ? override.defaultThemeId
            : (themes.contains(where: { $0.id == base.defaultThemeId }) ? base.defaultThemeId : ThemeFile.defaultThemeID)
        return ThemeDocument(
            version: override.version,
            defaultThemeId: defaultID,
            groups: override.groups ?? base.groups,
            themes: themes,
            customPhotoBackground: override.customPhotoBackground ?? base.customPhotoBackground
        )
    }

    static func resourceURL(name: String, ext: String, bundle: Bundle) -> URL? {
        if let url = bundle.url(forResource: name, withExtension: ext) {
            return url
        }
        return bundle.url(forResource: name, withExtension: ext, subdirectory: "Resources")
    }

    /// Built-in lineup used when `themes.json` is missing or only partially updated.
    static var embeddedDocument: ThemeDocument {
        (try? decode(Data(embeddedJSON.utf8)))
            ?? ThemeDocument(version: "3.0", defaultThemeId: defaultThemeID, groups: nil, themes: [], customPhotoBackground: nil)
    }

    static let embeddedJSON = ##"""
{
  "version": "3.0",
  "defaultThemeId": "warm_jp",
  "groups": {
    "girl": {
      "nameZh": "女生向（少女/甜美风）",
      "nameJa": "ガーリー",
      "nameEn": "Girly (cute & sweet)",
      "order": [
        "sakura_sweet",
        "dreamy_lavender",
        "strawberry_milk",
        "anime_girl"
      ]
    },
    "boy": {
      "nameZh": "男生向（清爽/质感风）",
      "nameJa": "ボーイ",
      "nameEn": "Boyish (fresh & stylish)",
      "order": [
        "warm_jp",
        "matcha_forest",
        "midnight_sky",
        "anime_boy"
      ]
    }
  },
  "themes": [
    {
      "id": "sakura_sweet",
      "group": "girl",
      "nameJa": "さくらスイーツ",
      "nameEn": "Sakura Sweets",
      "nameZh": "樱花甜粉",
      "isDefault": false,
      "isDark": false,
      "description": "温柔樱花粉奶油底 + 柔粉卡片描边 + 莓果粉红顶卡/底栏与主按钮",
      "colors": {
        "bgTop": "#FFF3F7",
        "bgBottom": "#FFE1EB",
        "bgDecorDot": "#F9C6D6",
        "cardBg": "#FFFCFD",
        "cardBgSecondary": "#FFF1F6",
        "cardBorder": "#F6B6C9",
        "cardInnerRing": "#FFFFFF",
        "heroBannerTop": "#B8436E",
        "heroBannerBottom": "#8E2C53",
        "heroBannerBorder": "#FFD3E0",
        "heroBannerTitle": "#FFFFFF",
        "heroBannerSub": "#FFE1EB",
        "tabBarBg": "#9C3560",
        "tabBarBorder": "#F7C3D3",
        "tabBarActive": "#FFFFFF",
        "tabBarInactive": "#F3C2D2",
        "primaryButtonTop": "#FF9AB8",
        "primaryButtonBottom": "#E4537F",
        "primaryButtonBorder": "#FFD6E2",
        "primaryButtonShadow": "#B23760",
        "textPrimary": "#6E2E45",
        "textTitle": "#C23C68",
        "textSecondary": "#A8677E",
        "statusBarText": "#6E2E45",
        "accentPink": "#E8557F",
        "accentGreen": "#7AB874",
        "accentGold": "#FFD978",
        "mapUnvisited": "#FCE3EB",
        "mapStroke": "#E5A9BD",
        "mapVisitedPrimary": "#E8557F",
        "mapVisitedSecondary": "#FF94B2"
      },
      "backgroundImage": "themes/bg_sakura_sweet.png",
      "mascotImage": "themes/cat_sakura_sweet.png",
      "avatarImage": "themes/avatar_sakura_sweet.png",
      "samplePhoto": "themes/photos/photo_sakura_sweet.jpg",
      "homeScreen": "themes/screens/home_sakura_sweet.png",
      "skin": {
        "background": "樱花树枝与飘落花瓣的春日粉背景",
        "mascotOutfit": "粉色樱花小和服 + 樱花发饰 + 樱花团子",
        "decorationStyle": "半透明暖白卡 + 粉色纸胶带 + 樱花贴纸角饰",
        "samplePhoto": "京都哲学之道樱花小径"
      }
    },
    {
      "id": "dreamy_lavender",
      "group": "girl",
      "nameJa": "ゆめかわラベンダー",
      "nameEn": "Dreamy Lavender",
      "nameZh": "梦幻淡紫少女风",
      "isDefault": false,
      "isDark": false,
      "description": "淡紫罗兰奶油底 + 浅紫星月描边 + 薰衣草紫顶卡/底栏与粉紫主按钮",
      "colors": {
        "bgTop": "#F8F3FF",
        "bgBottom": "#EDE3FB",
        "bgDecorDot": "#DCCCF6",
        "cardBg": "#FEFCFF",
        "cardBgSecondary": "#F4EEFD",
        "cardBorder": "#CDB8EE",
        "cardInnerRing": "#FFFFFF",
        "heroBannerTop": "#7B5DB8",
        "heroBannerBottom": "#5A3F92",
        "heroBannerBorder": "#E3D6FA",
        "heroBannerTitle": "#FFFFFF",
        "heroBannerSub": "#EDE3FB",
        "tabBarBg": "#5F4399",
        "tabBarBorder": "#D9C9F4",
        "tabBarActive": "#FFFFFF",
        "tabBarInactive": "#CDBCEB",
        "primaryButtonTop": "#E39BE6",
        "primaryButtonBottom": "#B35CCB",
        "primaryButtonBorder": "#F4D6F6",
        "primaryButtonShadow": "#84419A",
        "textPrimary": "#4A3870",
        "textTitle": "#7A4FB0",
        "textSecondary": "#83729F",
        "statusBarText": "#4A3870",
        "accentPink": "#D77BDD",
        "accentGreen": "#8DBB86",
        "accentGold": "#F3D27A",
        "mapUnvisited": "#EDE5F8",
        "mapStroke": "#C3B0E4",
        "mapVisitedPrimary": "#B97BE0",
        "mapVisitedSecondary": "#E29AE4"
      },
      "backgroundImage": "themes/bg_dreamy_lavender.png",
      "mascotImage": "themes/cat_dreamy_lavender.png",
      "avatarImage": "themes/avatar_dreamy_lavender.png",
      "samplePhoto": "themes/photos/photo_dreamy_lavender.jpg",
      "homeScreen": "themes/screens/home_dreamy_lavender.png",
      "skin": {
        "background": "ゆめかわ星月云海梦幻夜空",
        "mascotOutfit": "金色小皇冠 + 淡紫披风 + 发光星星抱枕",
        "decorationStyle": "柔紫星光边框 + 弯月/星星/闪光角饰",
        "samplePhoto": "湘南黄昏海面"
      }
    },
    {
      "id": "strawberry_milk",
      "group": "girl",
      "nameJa": "いちごミルク",
      "nameEn": "Strawberry Milk",
      "nameZh": "草莓牛奶甜心风",
      "isDefault": false,
      "isDark": false,
      "description": "奶呼呼草莓奶白底 + 甜粉圆点/奶油红描边 + 草莓红粉顶卡/底栏与主按钮",
      "pattern": {
        "type": "polka_dots",
        "color": "#FBC9D4",
        "size": 26
      },
      "colors": {
        "bgTop": "#FFF7F4",
        "bgBottom": "#FFEAEC",
        "bgDecorDot": "#FBC9D4",
        "cardBg": "#FFFEFC",
        "cardBgSecondary": "#FFF2F2",
        "cardBorder": "#F2A3A8",
        "cardInnerRing": "#FFFFFF",
        "heroBannerTop": "#E4485F",
        "heroBannerBottom": "#C02F47",
        "heroBannerBorder": "#FFE3DA",
        "heroBannerTitle": "#FFFFFF",
        "heroBannerSub": "#FFE6E6",
        "tabBarBg": "#CC3650",
        "tabBarBorder": "#FFD9D2",
        "tabBarActive": "#FFFFFF",
        "tabBarInactive": "#F7C3C6",
        "primaryButtonTop": "#FF8C96",
        "primaryButtonBottom": "#E23D54",
        "primaryButtonBorder": "#FFD9DC",
        "primaryButtonShadow": "#A8273B",
        "textPrimary": "#6F2B33",
        "textTitle": "#D2364C",
        "textSecondary": "#A8666C",
        "statusBarText": "#6F2B33",
        "accentPink": "#E84A60",
        "accentGreen": "#86B872",
        "accentGold": "#FFD273",
        "mapUnvisited": "#FDE6E4",
        "mapStroke": "#E7A9AB",
        "mapVisitedPrimary": "#E23D54",
        "mapVisitedSecondary": "#FF8C96"
      },
      "backgroundImage": "themes/bg_strawberry_milk.png",
      "mascotImage": "themes/cat_strawberry_milk.png",
      "avatarImage": "themes/avatar_strawberry_milk.png",
      "samplePhoto": "themes/photos/photo_strawberry_milk.jpg",
      "homeScreen": "themes/screens/home_strawberry_milk.png",
      "skin": {
        "background": "草莓牛奶格子 + 蕾丝边 + 草莓蝴蝶结",
        "mascotOutfit": "草莓蕾丝围裙 + 大红蝴蝶结 + 大红草莓",
        "decorationStyle": "奶白蕾丝虚线花边框 + 蝴蝶结/草莓角饰",
        "samplePhoto": "草莓蛋糕与草莓牛奶"
      }
    },
    {
      "id": "anime_girl",
      "group": "girl",
      "nameJa": "アニメ少女ポップ",
      "nameEn": "Anime Girl Pop",
      "nameZh": "动漫少女风",
      "isDefault": false,
      "isDark": false,
      "description": "鲜艳柔和的粉紫少女底 + 彩虹、蝴蝶结、爱心星星轻轻飘",
      "colors": {
        "bgTop": "#FFE3EF",
        "bgBottom": "#F1E3FF",
        "bgDecorDot": "#F8B8D2",
        "cardBg": "#FFFCFD",
        "cardBgSecondary": "#FFF1F6",
        "cardBorder": "#F4A3C4",
        "cardInnerRing": "#FFFFFF",
        "heroBannerTop": "#E0457F",
        "heroBannerBottom": "#B72A62",
        "heroBannerBorder": "#FFD3E0",
        "heroBannerTitle": "#FFFFFF",
        "heroBannerSub": "#FFE1EB",
        "tabBarBg": "#C9356F",
        "tabBarBorder": "#F7C3D3",
        "tabBarActive": "#FFFFFF",
        "tabBarInactive": "#F3C2D2",
        "primaryButtonTop": "#FF8FBE",
        "primaryButtonBottom": "#EE4F8E",
        "primaryButtonBorder": "#FFD6E2",
        "primaryButtonShadow": "#B23760",
        "textPrimary": "#6E2E45",
        "textTitle": "#D2336C",
        "textSecondary": "#A8677E",
        "statusBarText": "#6E2E45",
        "accentPink": "#E8557F",
        "accentGreen": "#7AB874",
        "accentGold": "#FFD978",
        "mapUnvisited": "#FCE3EB",
        "mapStroke": "#E5A9BD",
        "mapVisitedPrimary": "#E8557F",
        "mapVisitedSecondary": "#FF94B2"
      },
      "backgroundImage": "themes/bg_style_anime_girl.png",
      "mascotImage": "themes/cat_sakura_sweet.png",
      "avatarImage": "themes/avatar_sakura_sweet.png",
      "samplePhoto": "themes/photos/photo_sakura_sweet.jpg",
      "homeScreen": "themes/screens/home_sakura_sweet.png",
      "skin": {
        "background": "粉紫渐变 + 彩虹 + 蝴蝶结 + 爱心星星，樱花瓣/爱心/星星轻轻飘",
        "mascotOutfit": "沿用樱花甜粉小猫",
        "decorationStyle": "亮粉描边卡片",
        "samplePhoto": ""
      }
    },
    {
      "id": "warm_jp",
      "group": "boy",
      "nameJa": "ぽかぽか和風",
      "nameEn": "Cozy Japanese",
      "nameZh": "和风深蓝金（默认）",
      "isDefault": true,
      "isDark": false,
      "description": "已定稿的暖奶油底 + 深蓝金边顶卡 + 深紫金边底栏 + 暖橘按钮",
      "colors": {
        "bgTop": "#FFF3E2",
        "bgBottom": "#FFE7D6",
        "bgDecorDot": "#FFE3BF",
        "cardBg": "#FFFAF0",
        "cardBgSecondary": "#FFF3DE",
        "cardBorder": "#F0C27A",
        "cardInnerRing": "#FFF9EE",
        "heroBannerTop": "#2C3C6E",
        "heroBannerBottom": "#1A2447",
        "heroBannerBorder": "#D9A94F",
        "heroBannerTitle": "#FFE07A",
        "heroBannerSub": "#F6E7C8",
        "tabBarBg": "#322152",
        "tabBarBorder": "#D9A94F",
        "tabBarActive": "#FFE07A",
        "tabBarInactive": "#C9B28E",
        "primaryButtonTop": "#FFC36E",
        "primaryButtonBottom": "#D96F1C",
        "primaryButtonBorder": "#FFD978",
        "primaryButtonShadow": "#C26A1C",
        "textPrimary": "#6A3E18",
        "textTitle": "#C45A1A",
        "textSecondary": "#A8703E",
        "statusBarText": "#4A2A12",
        "accentPink": "#F27F9C",
        "accentGreen": "#5D9440",
        "accentGold": "#FFD54A",
        "mapUnvisited": "#F1DFC0",
        "mapStroke": "#D8B27E",
        "mapVisitedPrimary": "#F27F9C",
        "mapVisitedSecondary": "#F58F86"
      },
      "backgroundImage": "themes/bg_warm_jp.png",
      "mascotImage": "themes/cat_warm_jp.png",
      "avatarImage": "themes/avatar_warm_jp.png",
      "samplePhoto": "themes/photos/photo_warm_jp.jpg",
      "homeScreen": "themes/screens/home_warm_jp.png",
      "skin": {
        "background": "暖色和纸 + 纸灯笼 + 远山红叶 + 和风祥云",
        "mascotOutfit": "定稿抹茶贝雷帽 + 相机 + 狐狸面具旅行装",
        "decorationStyle": "暖奶油金边 + 小灯笼点缀",
        "samplePhoto": "京都岚山千本鸟居"
      }
    },
    {
      "id": "matcha_forest",
      "group": "boy",
      "nameJa": "まっちゃの森",
      "nameEn": "Matcha Forest",
      "nameZh": "抹茶森系",
      "isDefault": false,
      "isDark": false,
      "description": "清透抹茶奶油底 + 森林深绿顶卡/底栏 + 暖焦糖橘金按钮",
      "colors": {
        "bgTop": "#F4F8EC",
        "bgBottom": "#E4EED4",
        "bgDecorDot": "#D6E6BE",
        "cardBg": "#FCFDF8",
        "cardBgSecondary": "#F1F6E6",
        "cardBorder": "#B3CB8F",
        "cardInnerRing": "#FFFFFF",
        "heroBannerTop": "#2F4F3E",
        "heroBannerBottom": "#1E362A",
        "heroBannerBorder": "#D9C27A",
        "heroBannerTitle": "#F7E59C",
        "heroBannerSub": "#DCE8D5",
        "tabBarBg": "#264234",
        "tabBarBorder": "#D9C27A",
        "tabBarActive": "#F7E59C",
        "tabBarInactive": "#A6BDA9",
        "primaryButtonTop": "#F2B15A",
        "primaryButtonBottom": "#C97A24",
        "primaryButtonBorder": "#F3D48A",
        "primaryButtonShadow": "#945613",
        "textPrimary": "#354A32",
        "textTitle": "#3F6B34",
        "textSecondary": "#6F856A",
        "statusBarText": "#2C3E2A",
        "accentPink": "#EB8A9C",
        "accentGreen": "#6C9E44",
        "accentGold": "#E8C35A",
        "mapUnvisited": "#E6EED8",
        "mapStroke": "#A8BF8A",
        "mapVisitedPrimary": "#7BB052",
        "mapVisitedSecondary": "#EB8A9C"
      },
      "backgroundImage": "themes/bg_matcha_forest.png",
      "mascotImage": "themes/cat_matcha_forest.png",
      "avatarImage": "themes/avatar_matcha_forest.png",
      "samplePhoto": "themes/photos/photo_matcha_forest.jpg",
      "homeScreen": "themes/screens/home_matcha_forest.png",
      "skin": {
        "background": "森林山野 + 松树 + 小木屋 + 露营帐篷",
        "mascotOutfit": "卡其色露营渔夫帽 + 绿色户外背包 + 迷你露营灯",
        "decorationStyle": "牛皮纸/木色边框 + 松树/指南针徽章",
        "samplePhoto": "森林露营帐篷"
      }
    },
    {
      "id": "midnight_sky",
      "group": "boy",
      "nameJa": "よぞらネイビー",
      "nameEn": "Midnight Navy",
      "nameZh": "星空暗夜蓝",
      "isDefault": false,
      "isDark": true,
      "description": "高级深海夜蓝底 + 磨砂深蓝卡片与浅金细边 + 星光蓝/暖金按钮与白色高对比文字（深色模式高级感）",
      "pattern": {
        "type": "starfield"
      },
      "colors": {
        "bgTop": "#15204A",
        "bgBottom": "#0B1230",
        "bgDecorDot": "rgba(150,170,255,0.16)",
        "cardBg": "#253465",
        "cardBgSecondary": "#1F2C58",
        "cardBorder": "#C9A85A",
        "cardInnerRing": "rgba(255,255,255,0.06)",
        "heroBannerTop": "#2B3D7A",
        "heroBannerBottom": "#1A2552",
        "heroBannerBorder": "#E0C27A",
        "heroBannerTitle": "#FFE39A",
        "heroBannerSub": "#DDE4F7",
        "tabBarBg": "#111A3C",
        "tabBarBorder": "#C9A85A",
        "tabBarActive": "#FFD978",
        "tabBarInactive": "#A6B1D6",
        "primaryButtonTop": "#7FB4FF",
        "primaryButtonBottom": "#3F6FD8",
        "primaryButtonBorder": "#FFD978",
        "primaryButtonShadow": "#1E3F8A",
        "textPrimary": "#F3F5FC",
        "textTitle": "#FFFFFF",
        "textSecondary": "#C3CCE8",
        "statusBarText": "#F3F5FC",
        "accentPink": "#FF9BB5",
        "accentGreen": "#9AD48A",
        "accentGold": "#FFD978",
        "mapUnvisited": "#4C5D99",
        "mapStroke": "#8B9BD0",
        "mapVisitedPrimary": "#FF9BB5",
        "mapVisitedSecondary": "#FFC2CF"
      },
      "backgroundImage": "themes/bg_midnight_sky.png",
      "mascotImage": "themes/cat_midnight_sky.png",
      "avatarImage": "themes/avatar_midnight_sky.png",
      "samplePhoto": "themes/photos/photo_midnight_sky.jpg",
      "homeScreen": "themes/screens/home_midnight_sky.png",
      "skin": {
        "background": "蓝黑银河繁星 + 淡金星座线 + 流星 + 城市灯火剪影",
        "mascotOutfit": "白色迷你宇航服（头盔敞开）+ 迷你望远镜",
        "decorationStyle": "深蓝半透明玻璃卡 + 流金细边 + 发光星星/星座连线",
        "samplePhoto": "星空银河下的湖畔"
      }
    },
    {
      "id": "anime_boy",
      "group": "boy",
      "nameJa": "アニメ夏空",
      "nameEn": "Anime Summer Sky",
      "nameZh": "动漫夏空",
      "isDefault": false,
      "isDark": false,
      "description": "动漫夏日海边小镇：通透蓝天、积云、闪耀的海与坡道电车",
      "colors": {
        "bgTop": "#3FA9F5",
        "bgBottom": "#1E88E5",
        "bgDecorDot": "#BFE6FF",
        "cardBg": "#FFFFFF",
        "cardBgSecondary": "#EAF6FF",
        "cardBorder": "#6FBDF2",
        "cardInnerRing": "#FFFFFF",
        "heroBannerTop": "#1E88E5",
        "heroBannerBottom": "#0D5FB5",
        "heroBannerBorder": "#BFE3FF",
        "heroBannerTitle": "#FFFFFF",
        "heroBannerSub": "#E3F3FF",
        "tabBarBg": "#0F5FB0",
        "tabBarBorder": "#9FD3FA",
        "tabBarActive": "#FFFFFF",
        "tabBarInactive": "#BFDFF7",
        "primaryButtonTop": "#FFC04D",
        "primaryButtonBottom": "#F28C1E",
        "primaryButtonBorder": "#FFF1D6",
        "primaryButtonShadow": "#B5651A",
        "textPrimary": "#123A5E",
        "textTitle": "#0D5FB5",
        "textSecondary": "#4A6C8C",
        "statusBarText": "#123A5E",
        "accentPink": "#FF8A65",
        "accentGreen": "#2BB3A3",
        "accentGold": "#FFC233",
        "mapUnvisited": "#DCEFFC",
        "mapStroke": "#8CC4EE",
        "mapVisitedPrimary": "#1E88E5",
        "mapVisitedSecondary": "#5FB8F5"
      },
      "backgroundImage": "themes/bg_style_anime_boy.png",
      "mascotImage": "themes/cat_anime_summer.png",
      "avatarImage": "themes/avatar_anime_summer.png",
      "samplePhoto": "themes/photos/photo_warm_jp.jpg",
      "homeScreen": "themes/screens/home_warm_jp.png",
      "skin": {
        "background": "动漫风夏日蓝天积云与海边小镇坡道电车",
        "mascotOutfit": "同一只和服相机旅行猫，动漫风重绘",
        "decorationStyle": "晴空蓝描边卡片",
        "samplePhoto": ""
      }
    },
    {
      "id": "watercolor_washi",
      "group": "boy",
      "nameJa": "水彩和紙",
      "nameEn": "Watercolor Washi",
      "nameZh": "水彩和纸",
      "isDefault": false,
      "isDark": false,
      "description": "清爽水彩和纸底 + 牵牛花、淡蓝富士山与旅行箱",
      "colors": {
        "bgTop": "#EAF1F3",
        "bgBottom": "#FAF6EC",
        "bgDecorDot": "#D5E2E6",
        "cardBg": "#FFFCF5",
        "cardBgSecondary": "#F1F3ED",
        "cardBorder": "#C5D3D8",
        "cardInnerRing": "#FFFFFF",
        "heroBannerTop": "#527F91",
        "heroBannerBottom": "#3E6577",
        "heroBannerBorder": "#DCE8EB",
        "heroBannerTitle": "#FFFFFF",
        "heroBannerSub": "#EAF2F3",
        "tabBarBg": "#426B7B",
        "tabBarBorder": "#DCE6E5",
        "tabBarActive": "#FFFFFF",
        "tabBarInactive": "#D5E3E6",
        "primaryButtonTop": "#D99A72",
        "primaryButtonBottom": "#C47F57",
        "primaryButtonBorder": "#FFF6E8",
        "primaryButtonShadow": "#8E6046",
        "textPrimary": "#45525A",
        "textTitle": "#3E6577",
        "textSecondary": "#6B6259",
        "statusBarText": "#45525A",
        "accentPink": "#8AAFC0",
        "accentGreen": "#639D70",
        "accentGold": "#5F8FA3",
        "mapUnvisited": "#E9EEEA",
        "mapStroke": "#B9CBCF",
        "mapVisitedPrimary": "#527F91",
        "mapVisitedSecondary": "#8AAFC0"
      },
      "backgroundImage": "themes/bg_settings_watercolor_washi.jpg",
      "mascotImage": "themes/cat_warm_jp.png",
      "avatarImage": "themes/avatar_warm_jp.png",
      "samplePhoto": "themes/photos/photo_warm_jp.jpg",
      "homeScreen": "themes/screens/home_warm_jp.png",
      "skin": {
        "background": "水彩和纸 + 少量淡彩花瓣轻轻飘",
        "mascotOutfit": "沿用和风旅行猫",
        "decorationStyle": "淡蓝描边和纸卡片",
        "samplePhoto": ""
      }
    }
  ],
  "customPhotoBackground": {
    "id": "custom_photo",
    "nameZh": "自选照片背景",
    "nameJa": "じぶんの写真背景",
    "nameEn": "My Photo Background",
    "description": "用户从相册选择一张喜欢的照片（或本 App 里的旅行照片）作为整屏背景，叠加可调柔雾磨砂遮罩与半透明磨砂卡片。",
    "background": {
      "source": "userPhotoLibrary | inAppTravelPhoto",
      "contentMode": "aspectFill",
      "blurRadius": {
        "default": 14,
        "min": 0,
        "max": 30,
        "unit": "pt"
      }
    },
    "frostedOverlay": {
      "light": {
        "color": "#FFF6EC",
        "opacity": {
          "default": 0.42,
          "min": 0.15,
          "max": 0.75
        }
      },
      "dark": {
        "color": "#1A1428",
        "opacity": {
          "default": 0.45,
          "min": 0.2,
          "max": 0.8
        }
      },
      "adjustableByUser": true
    },
    "cards": {
      "style": "frostedGlass",
      "light": {
        "background": "rgba(255,253,248,0.84)",
        "border": "rgba(255,255,255,0.92)",
        "material": "ultraThinMaterial"
      },
      "dark": {
        "background": "rgba(28,34,60,0.72)",
        "border": "rgba(255,255,255,0.35)",
        "material": "ultraThinMaterial"
      }
    },
    "heroAndTabBar": {
      "inheritFromTheme": true,
      "note": "顶卡与底栏沿用当前所选内置主题的配色，保证对比度"
    },
    "textContrast": {
      "autoByLuminance": true,
      "light": {
        "textPrimary": "#5A3418",
        "textTitle": "#A84A14"
      },
      "dark": {
        "textPrimary": "#F5F3FA",
        "textTitle": "#FFFFFF"
      }
    },
    "backgroundImage": "themes/bg_custom_photo_demo.png",
    "demoBackgroundNote": "示例底图：富士山 + 河口湖夕阳倒影实拍风格照片（不是京都鸟居图）",
    "mascotImage": "themes/cat_warm_jp.png",
    "avatarImage": "themes/avatar_warm_jp.png",
    "homeScreen": "themes/screens/home_custom_photo.png",
    "skin": {
      "background": "用户相册照片铺满整屏 + 轻度模糊与柔雾遮罩",
      "decorationStyle": "极简白色毛玻璃半透明卡片 + 半透明深色顶卡/底栏 + 白色标题"
    }
  },
  "comparisonPreview": "preview_themes_comparison.png"
}
"""##
}
