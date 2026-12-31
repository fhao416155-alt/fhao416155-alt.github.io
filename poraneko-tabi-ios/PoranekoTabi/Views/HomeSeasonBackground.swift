import SwiftUI

/// Four seasons for the default home background (boss request 2026-12-20).
/// Chosen automatically from the phone's current month:
/// 3-5 spring, 6-8 summer, 9-11 autumn, 12-2 winter.
enum HomeSeason: String, CaseIterable {
    case spring, summer, autumn, winter

    static func current(date: Date = Date(), calendar: Calendar = .current) -> HomeSeason {
        switch calendar.component(.month, from: date) {
        case 3...5: return .spring
        case 6...8: return .summer
        case 9...11: return .autumn
        default: return .winter
        }
    }

    var backgroundAsset: String {
        switch self {
        case .spring: return "bg_season_spring"
        case .summer: return "bg_season_summer"
        case .autumn: return "bg_season_autumn"
        case .winter: return "bg_season_winter"
        }
    }

    /// Soft paper base colour shown under the illustration.
    var baseColor: Color {
        switch self {
        case .spring: return Color(red: 0.36, green: 0.66, blue: 0.95)
        case .summer: return Color(red: 0.10, green: 0.52, blue: 0.93)
        case .autumn: return Color(red: 0.20, green: 0.50, blue: 0.85)
        case .winter: return Color(red: 0.12, green: 0.45, blue: 0.88)
        }
    }
}

/// Seasonal hand-drawn journal background for the default home.
struct HomeSeasonBackground: View {
    var season: HomeSeason

    var body: some View {
        GeometryReader { geo in
            ZStack {
                season.baseColor
                if UIImage(named: season.backgroundAsset) != nil {
                    Image(season.backgroundAsset)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .allowsHitTesting(false)
    }
}

/// The six animated home backgrounds (boss requests 2026-12-20):
/// four seasons on the default background, plus two optional styles in the skin list.
enum HomeBackdrop: String, CaseIterable {
    case spring, summer, autumn, winter, animeGirl, animeBoy

    static let animeGirlThemeID = "anime_girl"
    static let animeBoyThemeID = "anime_boy"

    init(season: HomeSeason) {
        switch season {
        case .spring: self = .spring
        case .summer: self = .summer
        case .autumn: self = .autumn
        case .winter: self = .winter
        }
    }

    /// Backdrop for a theme id, or nil when the theme keeps its own skin / photo background.
    static func forTheme(_ themeID: String, season: HomeSeason? = nil) -> HomeBackdrop? {
        if themeID == ThemeFile.defaultThemeID { return HomeBackdrop(season: season ?? HomeSeason.current()) }
        if themeID == animeGirlThemeID { return .animeGirl }
        if themeID == animeBoyThemeID { return .animeBoy }
        return nil
    }

    var backgroundAsset: String {
        switch self {
        case .spring: return "bg_season_spring"
        case .summer: return "bg_season_summer"
        case .autumn: return "bg_season_autumn"
        case .winter: return "bg_season_winter"
        case .animeGirl: return "bg_style_anime_girl"
        case .animeBoy: return "bg_style_anime_boy"
        }
    }

    var baseColor: Color {
        switch self {
        case .spring: return Color(red: 0.36, green: 0.66, blue: 0.95)
        case .summer: return Color(red: 0.10, green: 0.52, blue: 0.93)
        case .autumn: return Color(red: 0.20, green: 0.50, blue: 0.85)
        case .winter: return Color(red: 0.12, green: 0.45, blue: 0.88)
        case .animeGirl: return Color(red: 0.45, green: 0.62, blue: 0.96)
        case .animeBoy: return Color(red: 0.16, green: 0.55, blue: 0.90)
        }
    }
}

/// Illustrated background for one of the six animated home backdrops.
struct HomeBackdropBackground: View {
    var backdrop: HomeBackdrop

    var body: some View {
        ScreenPinnedBackground { size in
            ZStack {
                backdrop.baseColor
                if UIImage(named: backdrop.backgroundAsset) != nil {
                    Image(backdrop.backgroundAsset)
                        .resizable()
                        .scaledToFill()
                        .frame(width: size.width, height: size.height, alignment: .bottom)
                        .clipped()
                }
            }
            .frame(width: size.width, height: size.height)
        }
        .allowsHitTesting(false)
    }
}
