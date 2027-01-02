import SwiftUI

/// T-99: illustrated Japanese stationery 9-slice card frames, polaroid caption strips,
/// and readable hint labels for all 7 skins. Authored at @2x/@3x display scale.
enum CuteDecorKind {
    case spring, summer, autumn, winter, animeGirl, animeBoy, custom

    @MainActor
    static func current(_ theme: ThemeManager) -> CuteDecorKind {
        if theme.isCustomPhoto { return .custom }
        if theme.themeID == HomeBackdrop.animeGirlThemeID { return .animeGirl }
        if theme.themeID == HomeBackdrop.animeBoyThemeID { return .animeBoy }
        if let backdrop = HomeBackdrop.forTheme(theme.themeID, season: theme.effectiveSeason) {
            switch backdrop {
            case .spring: return .spring
            case .summer: return .summer
            case .autumn: return .autumn
            case .winter: return .winter
            case .animeGirl: return .animeGirl
            case .animeBoy: return .animeBoy
            }
        }
        return .custom
    }

    var assetKey: String {
        switch self {
        case .spring: return "spring"
        case .summer: return "summer"
        case .autumn: return "autumn"
        case .winter: return "winter"
        case .animeGirl: return "animeGirl"
        case .animeBoy: return "animeBoy"
        case .custom: return "custom"
        }
    }

    /// Subtle rim tint harmonizing with each illustrated stationery card.
    var line: Color {
        switch self {
        case .spring: return Color(hex: "#E68AA8")
        case .summer: return Color(hex: "#58A6C8")
        case .autumn: return Color(hex: "#B97A42")
        case .winter: return Color(hex: "#789FC9")
        case .animeGirl: return Color(hex: "#E882B2")
        case .animeBoy: return Color(hex: "#6AA9E0")
        case .custom: return Color(hex: "#BDA27E")
        }
    }

    /// High-contrast dark ink harmonized with each skin's paper tint.
    var ink: Color {
        switch self {
        case .spring: return Color(hex: "#5E263D")
        case .summer: return Color(hex: "#163B54")
        case .autumn: return Color(hex: "#4E2F18")
        case .winter: return Color(hex: "#18375B")
        case .animeGirl: return Color(hex: "#632245")
        case .animeBoy: return Color(hex: "#13395E")
        case .custom: return Color(hex: "#4A3623")
        }
    }
}

// MARK: - Illustrated 9-slice card decoration

/// Illustrated 9-slice stationery paper background for cards, rows, and panels.
struct CuteCardDecoration: View {
    var kind: CuteDecorKind
    var radius: CGFloat
    /// Compact cards (rows, headers, small cells, ticket windows) use the compact 9-slice asset
    /// whose corners stay proportional on short heights (34–64 pt).
    var compact: Bool = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let assetName = compact ? "cute_row_\(kind.assetKey)" : "cute_card_\(kind.assetKey)"
        let insets = compact
            ? EdgeInsets(top: 15, leading: 26, bottom: 15, trailing: 26)
            : EdgeInsets(top: 30, leading: 36, bottom: 30, trailing: 36)

        Image(decorative: assetName)
            .resizable(capInsets: insets, resizingMode: .stretch)
            .interpolation(.high)
            .clipShape(shape)
            .overlay(
                shape.strokeBorder(kind.line.opacity(0.36), lineWidth: 0.85)
            )
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

extension View {
    /// Replaces a plain white card surface with the active skin's illustrated stationery card.
    func cuteCardBackground(radius: CGFloat, compact: Bool = false) -> some View {
        modifier(CuteCardBackgroundModifier(radius: radius, compact: compact))
    }
}

private struct CuteCardBackgroundModifier: ViewModifier {
    @EnvironmentObject private var theme: ThemeManager
    var radius: CGFloat
    var compact: Bool

    func body(content: Content) -> some View {
        content.background(CuteCardDecoration(kind: CuteDecorKind.current(theme), radius: radius, compact: compact))
    }
}

// MARK: - Polaroid caption strip paper

/// Illustrated matte stationery paper over the plain white bottom strip of home Polaroid frames.
struct CuteCaptionPaper: View {
    var kind: CuteDecorKind
    var style: HomePolaroidFrameStyle
    var width: CGFloat
    var height: CGFloat

    var body: some View {
        let stripW = width * 0.87
        let stripH = height * (style == .sakuraRibbon ? 0.21 : 0.19)
        let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)

        Image(decorative: "cute_row_\(kind.assetKey)")
            .resizable(capInsets: EdgeInsets(top: 14, leading: 22, bottom: 14, trailing: 22), resizingMode: .stretch)
            .interpolation(.high)
            .frame(width: stripW, height: stripH)
            .clipShape(shape)
            .overlay(
                shape.strokeBorder(kind.line.opacity(0.32), lineWidth: 0.7)
            )
            .position(x: width * 0.50, y: height * style.captionCenterY)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - Small hint label

/// Illustrated skin-matched stationery strip for explanatory text over busy backgrounds (e.g. ねこずかん).
struct CuteHintLabel: View {
    @EnvironmentObject private var theme: ThemeManager
    var text: String

    var body: some View {
        let kind = CuteDecorKind.current(theme)
        Text(text)
            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
            .foregroundStyle(kind.ink)
            .multilineTextAlignment(.leading)
            .lineLimit(3)
            .minimumScaleFactor(0.85)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background {
                CuteCardDecoration(kind: kind, radius: 11, compact: true)
            }
            .shadow(color: Color.black.opacity(0.08), radius: 4, y: 2)
            .accessibilityElement(children: .combine)
    }
}

// Small illustrated plate for page titles that sit directly over the background.
struct CutePageTitle: ViewModifier {
    @EnvironmentObject private var theme: ThemeManager
    var enabled: Bool = true

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            let kind = CuteDecorKind.current(theme)
            content
                .padding(.horizontal, 22)
                .padding(.vertical, 5)
                .background {
                    CuteCardDecoration(kind: kind, radius: 12, compact: true)
                        .shadow(color: Color.black.opacity(0.08), radius: 3, y: 1)
                        .accessibilityHidden(true)
                }
        } else {
            content
        }
    }
}
