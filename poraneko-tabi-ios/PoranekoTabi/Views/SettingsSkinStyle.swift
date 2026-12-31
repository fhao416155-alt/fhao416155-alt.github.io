import SwiftUI
import UIKit

/// Settings-only styling for non-anime skins and the user's own photo.
/// The six illustrated anime skins keep their existing settings appearance.
struct SettingsSkinStyle {
    let background: String?
    let header: Color
    let card: Color
    let secondaryCard: Color
    let ink: Color
    let secondaryInk: Color
    let accent: Color

    @MainActor
    static func current(_ theme: ThemeManager) -> SettingsSkinStyle? {
        if theme.isCustomPhoto {
            switch theme.baseThemeID {
            case "anime_girl", "sakura_sweet", "strawberry_milk":
                return custom(header: "#FFE5EF", accent: "#A65D7D", secondary: "#F9E8EF")
            case "anime_boy", "watercolor_washi":
                return custom(header: "#DDEFF8", accent: "#426B7B", secondary: "#E5F0F4")
            case "dreamy_lavender", "midnight_sky":
                return custom(header: "#E8E3F8", accent: "#71639A", secondary: "#EEEAF7")
            case "matcha_forest":
                return custom(header: "#E2F0D9", accent: "#527651", secondary: "#EAF2E3")
            default:
                switch theme.effectiveSeason {
                case .spring: return custom(header: "#FFE3ED", accent: "#A65D7D", secondary: "#F9EAF0")
                case .summer: return custom(header: "#DDEFFA", accent: "#386F91", secondary: "#E6F1F8")
                case .autumn: return custom(header: "#FFE6C9", accent: "#98683F", secondary: "#F8ECDD")
                case .winter: return custom(header: "#E1ECFA", accent: "#4E6890", secondary: "#E9EFF8")
                }
            }
        }
        #if DEBUG
        let originalWarm = theme.themeID == ThemeFile.defaultThemeID && theme.settingsOriginalWarmPreview
        #else
        let originalWarm = false
        #endif
        if !originalWarm && HomeBackdrop.forTheme(theme.themeID, season: theme.effectiveSeason) != nil {
            return nil
        }
        switch theme.themeID {
        case "watercolor_washi":
            return builtIn("watercolor_washi", "#DCEFF1", "#FFFDF5", "#E6F0EE", "#173642", "#2D4D58", "#426B7B")
        case "sakura_sweet":
            return builtIn("sakura_sweet", "#FFDCE8", "#FFFCFD", "#F9E5ED", "#481C31", "#633149", "#B65D82")
        case "dreamy_lavender":
            return builtIn("dreamy_lavender", "#E7DCFA", "#FEFCFF", "#EEE6FA", "#30204F", "#4C3B6C", "#866DB5")
        case "strawberry_milk":
            return builtIn("strawberry_milk", "#FFDDE0", "#FFFDFB", "#FBE6E7", "#4D1C25", "#68313B", "#BB5364")
        case "matcha_forest":
            return builtIn("matcha_forest", "#DDEED0", "#FCFDF7", "#E7F0DC", "#1D3823", "#34503A", "#527C49")
        case "midnight_sky":
            return builtIn("midnight_sky", "#DDE3FA", "#FCFCFF", "#E8EBF8", "#14203F", "#303E60", "#6573AD")
        case "warm_jp":
            return builtIn("warm_jp", "#FFE4C2", "#FFFCF3", "#F8EBD6", "#402612", "#60401F", "#AA7640")
        default:
            return SettingsSkinStyle(background: theme.palette.backgroundAsset,
                header: Color(hex: "#FAF5EA"), card: Color(hex: "#FFFCF5"),
                secondaryCard: Color(hex: "#F1EFE8"), ink: Color(hex: "#17283A"),
                secondaryInk: Color(hex: "#30445A"), accent: Color(hex: "#66788A"))
        }
    }

    private static func builtIn(_ id: String, _ header: String, _ card: String, _ secondary: String,
                                _ ink: String, _ secondaryInk: String, _ accent: String) -> SettingsSkinStyle {
        SettingsSkinStyle(background: "bg_settings_" + id, header: Color(hex: header),
            card: Color(hex: card), secondaryCard: Color(hex: secondary),
            ink: Color(hex: ink), secondaryInk: Color(hex: secondaryInk), accent: Color(hex: accent))
    }

    private static func custom(header: String, accent: String, secondary: String) -> SettingsSkinStyle {
        SettingsSkinStyle(background: nil, header: Color(hex: header),
            card: Color(hex: "#FFFDF9"), secondaryCard: Color(hex: secondary),
            ink: Color(hex: "#142238"), secondaryInk: Color(hex: "#2C3D52"), accent: Color(hex: accent))
    }
}

struct SettingsSkinBackground: View {
    @EnvironmentObject private var theme: ThemeManager
    let style: SettingsSkinStyle

    var body: some View {
        GeometryReader { geo in
            ZStack {
                style.header
                if theme.isCustomPhoto {
                    if let image = theme.customBackgroundImage {
                        photo(Image(uiImage: image), size: geo.size)
                    } else if let name = theme.customPalette.backgroundAsset ?? theme.palette.backgroundAsset,
                              UIImage(named: name) != nil {
                        photo(Image(name), size: geo.size)
                    }
                    // Keep the user's photo recognizable while following their chosen softness.
                    style.header.opacity(min(0.32, 0.02 + theme.overlayOpacity * 0.16))
                } else if let name = style.background, UIImage(named: name) != nil {
                    Image(name)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func photo(_ image: Image, size: CGSize) -> some View {
        image
            .resizable()
            .scaledToFill()
            .frame(width: size.width, height: size.height)
            .blur(radius: min(5, max(0, theme.blurRadius) * 0.08))
            .clipped()
    }
}

struct SettingsSkinCard: View {
    @EnvironmentObject private var theme: ThemeManager

    var body: some View {
        if theme.palette.isDark {
            if let style = SettingsSkinStyle.current(theme) {
                style.card.opacity(0.96)
            } else {
                theme.palette.cardBg
            }
        } else {
            // T-96: decorated paper. Grouped rows share one card, so the border is drawn
            // by the row background and clipped by the section shape.
            CuteCardDecoration(kind: CuteDecorKind.current(theme), radius: 12, compact: true)
        }
    }
}

private struct RootSettingsBackgroundKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var rootProvidesSettingsBackground: Bool {
        get { self[RootSettingsBackgroundKey.self] }
        set { self[RootSettingsBackgroundKey.self] = newValue }
    }
}
