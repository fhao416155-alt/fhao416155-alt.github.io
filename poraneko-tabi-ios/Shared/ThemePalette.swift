import SwiftUI

struct ThemePalette: Equatable {
    var id: String
    var nameJa: String
    var nameZh: String
    var nameEn: String? = nil
    var group: ThemeGroup
    var isDark: Bool
    var isCustomPhoto: Bool
    var paperTexture: String?
    var pattern: ThemePattern?
    var backgroundAsset: String?
    var mascotAsset: String?
    var avatarAsset: String?
    var decorDot: Color
    var primaryButtonBorder: Color
    var statusBarText: Color
    var frostVeil: Color
    var frostCardFill: Color
    var frostCardBorder: Color
    var bgTop: Color
    var bgBottom: Color
    var cardBg: Color
    var cardBgSecondary: Color
    var cardBorder: Color
    var cardInnerRing: Color
    var heroBannerTop: Color
    var heroBannerBottom: Color
    var heroBannerBorder: Color
    var heroBannerTitle: Color
    var heroBannerSub: Color
    var tabBarBg: Color
    var tabBarBorder: Color
    var tabBarActive: Color
    var tabBarInactive: Color
    var primaryButtonTop: Color
    var primaryButtonBottom: Color
    var primaryButtonShadow: Color
    var textPrimary: Color
    var textTitle: Color
    var textSecondary: Color
    var accentPink: Color
    var accentGreen: Color
    var accentGold: Color
    var mapUnvisited: Color
    var mapStroke: Color
    var mapVisitedPrimary: Color
    var mapVisitedSecondary: Color

    var localizedName: String {
        switch AppLanguage.current {
        case .zhHans: return nameZh
        case .ja: return nameJa
        case .en:
            if let nameEn, !nameEn.isEmpty { return nameEn }
            return ThemeEnglishNames.name(for: id) ?? nameJa
        }
    }

    /// English names used when themes.json has no `nameEn`.
    enum ThemeEnglishNames {
        static let names = [
            "sakura_sweet": "Sakura Sweets",
            "dreamy_lavender": "Dreamy Lavender",
            "strawberry_milk": "Strawberry Milk",
            "warm_jp": "Cozy Japanese",
            "matcha_forest": "Matcha Forest",
            "midnight_sky": "Midnight Navy",
            "custom_photo": "My Photo Background"
        ]
        static func name(for id: String) -> String? { names[id] }
    }

    /// `isDark` from themes.json. よぞらネイビー and any future night theme use light text.
    var prefersDarkChrome: Bool { isDark }

    static func make(from record: ThemeRecord, customPhoto: Bool = false) -> ThemePalette {
        let colors = record.colors
        let texture = record.paperTexture ?? (customPhoto || record.pattern != nil ? nil : "paper_\(record.id)")
        return ThemePalette(
            id: record.id,
            nameJa: record.nameJa,
            nameZh: record.nameZh,
            nameEn: record.nameEn,
            group: record.group,
            isDark: record.isDark,
            isCustomPhoto: customPhoto,
            paperTexture: texture,
            pattern: customPhoto ? nil : record.pattern,
            backgroundAsset: record.backgroundAsset,
            mascotAsset: record.mascotAsset,
            avatarAsset: record.avatarAsset,
            decorDot: Color(themeToken: colors.bgDecorDot ?? colors.bgBottom),
            primaryButtonBorder: Color(themeToken: colors.primaryButtonBorder ?? "#FFFFFF"),
            statusBarText: Color(themeToken: colors.statusBarText ?? colors.textPrimary),
            frostVeil: Color(themeToken: "#FFF6EC"),
            frostCardFill: Color(themeToken: "rgba(255,253,248,0.84)"),
            frostCardBorder: Color(themeToken: "rgba(255,255,255,0.92)"),
            bgTop: Color(themeToken: colors.bgTop),
            bgBottom: Color(themeToken: colors.bgBottom),
            cardBg: Color(themeToken: colors.cardBg),
            cardBgSecondary: Color(themeToken: colors.cardBgSecondary),
            cardBorder: Color(themeToken: colors.cardBorder),
            cardInnerRing: Color(themeToken: colors.cardInnerRing),
            heroBannerTop: Color(themeToken: colors.heroBannerTop),
            heroBannerBottom: Color(themeToken: colors.heroBannerBottom),
            heroBannerBorder: Color(themeToken: colors.heroBannerBorder),
            heroBannerTitle: Color(themeToken: colors.heroBannerTitle),
            heroBannerSub: Color(themeToken: colors.heroBannerSub),
            tabBarBg: Color(themeToken: colors.tabBarBg),
            tabBarBorder: Color(themeToken: colors.tabBarBorder),
            tabBarActive: Color(themeToken: colors.tabBarActive),
            tabBarInactive: Color(themeToken: colors.tabBarInactive),
            primaryButtonTop: Color(themeToken: colors.primaryButtonTop),
            primaryButtonBottom: Color(themeToken: colors.primaryButtonBottom),
            primaryButtonShadow: Color(themeToken: colors.primaryButtonShadow),
            textPrimary: Color(themeToken: colors.textPrimary),
            textTitle: Color(themeToken: colors.textTitle),
            textSecondary: Color(themeToken: colors.textSecondary),
            accentPink: Color(themeToken: colors.accentPink),
            accentGreen: Color(themeToken: colors.accentGreen),
            accentGold: Color(themeToken: colors.accentGold),
            mapUnvisited: Color(themeToken: colors.mapUnvisited),
            mapStroke: Color(themeToken: colors.mapStroke),
            mapVisitedPrimary: Color(themeToken: colors.mapVisitedPrimary),
            mapVisitedSecondary: Color(themeToken: colors.mapVisitedSecondary)
        )
    }
}

enum ThemeLibrary {
    static func palette(id: String, document: ThemeDocument, baseID: String? = nil) -> ThemePalette {
        let custom = id == ThemeFile.customPhotoID
        let resolvedID = custom ? (baseID ?? document.defaultThemeId) : id
        let record = document.themes.first(where: { $0.id == resolvedID })
            ?? document.themes.first(where: \.isDefault)
            ?? document.themes.first
        guard let record else {
            return ThemePalette.make(from: ThemeFile.embeddedDocument.themes[0])
        }
        var palette = ThemePalette.make(from: record, customPhoto: custom)
        if custom {
            palette.id = ThemeFile.customPhotoID
            applyCustomPhoto(&palette, document: document, isDark: record.isDark)
        }
        return palette
    }

    /// Photo mode keeps the selected built-in theme's hero and tab colors, and uses the file's frost defaults.
    private static func applyCustomPhoto(_ palette: inout ThemePalette, document: ThemeDocument, isDark: Bool) {
        guard let spec = document.customPhotoBackground else { return }
        palette.nameJa = spec.nameJa
        palette.nameZh = spec.nameZh
        palette.nameEn = spec.nameEn
        palette.backgroundAsset = ThemeFile.assetName(spec.backgroundImage) ?? palette.backgroundAsset
        palette.mascotAsset = ThemeFile.assetName(spec.mascotImage) ?? palette.mascotAsset
        palette.avatarAsset = ThemeFile.assetName(spec.avatarImage) ?? palette.avatarAsset
        let tone = isDark ? spec.frostedOverlay.dark : spec.frostedOverlay.light
        let card = isDark ? spec.cards.dark : spec.cards.light
        palette.frostVeil = Color(themeToken: tone.color)
        palette.frostCardFill = Color(themeToken: card.background)
        palette.frostCardBorder = Color(themeToken: card.border)
        if let ink = isDark ? spec.textContrast?.dark : spec.textContrast?.light {
            palette.textPrimary = Color(themeToken: ink.textPrimary)
            palette.textTitle = Color(themeToken: ink.textTitle)
        }
    }

    static func builtinPalettes(document: ThemeDocument) -> [ThemePalette] {
        document.themes.map { ThemePalette.make(from: $0) }
    }

    static func palettes(in group: ThemeGroup, document: ThemeDocument) -> [ThemePalette] {
        let order = document.groups?.order(for: group) ?? (group == .girl ? ThemeFile.girlOrder : ThemeFile.boyOrder)
        let matching = document.themes.filter { $0.group == group }
        let ranked = matching.sorted { lhs, rhs in
            let left = order.firstIndex(of: lhs.id) ?? Int.max
            let right = order.firstIndex(of: rhs.id) ?? Int.max
            if left == right { return lhs.id < rhs.id }
            return left < right
        }
        return ranked.map { ThemePalette.make(from: $0) }
    }
}

extension Color {
    init(themeToken: String) {
        let parsed = ThemeColorParser.parse(themeToken)
        self.init(.sRGB, red: parsed.red, green: parsed.green, blue: parsed.blue, opacity: parsed.alpha)
    }

    init(hex: String) {
        self.init(themeToken: hex)
    }
}
