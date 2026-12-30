import SwiftUI
import UIKit

struct AppCanvas: View {
    @EnvironmentObject private var theme: ThemeManager

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if theme.isCustomPhoto {
                    if let image = theme.customBackgroundImage {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .blur(radius: theme.blurRadius)
                        theme.palette.frostVeil.opacity(theme.overlayOpacity)
                    } else if let name = theme.customPalette.backgroundAsset ?? theme.palette.backgroundAsset,
                              UIImage(named: name) != nil {
                        Image(name)
                            .resizable()
                            .scaledToFill()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .blur(radius: theme.blurRadius)
                        theme.palette.frostVeil.opacity(theme.overlayOpacity)
                    } else {
                        LinearGradient(
                            colors: [theme.palette.bgTop, theme.palette.bgBottom],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                } else if let backdrop = HomeBackdrop.forTheme(theme.themeID, season: theme.effectiveSeason) {
                    // T-80: every page (skin list, settings, map, tickets...) follows the
                    // season picked in the skin list, or the anime style skin, like the home.
                    HomeBackdropBackground(backdrop: backdrop)
                } else if let name = theme.palette.backgroundAsset, UIImage(named: name) != nil {
                    Image(name)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                    (theme.palette.isDark ? Color.black.opacity(0.16) : Color.white.opacity(0.1))
                } else {
                    LinearGradient(
                        colors: [theme.palette.bgTop, theme.palette.bgBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    if let pattern = theme.palette.pattern {
                        ThemePatternView(pattern: pattern, fallback: theme.palette.decorDot)
                    } else if let name = theme.palette.paperTexture, UIImage(named: name) != nil {
                        Image(name)
                            .resizable()
                            .scaledToFill()
                            .opacity(0.55)
                            .blendMode(.multiply)
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

struct ThemedCard: ViewModifier {
    @EnvironmentObject private var theme: ThemeManager
    var radius: CGFloat = 22

    func body(content: Content) -> some View {
        content
            .background(fill)
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(theme.isCustomPhoto ? theme.palette.frostCardBorder : theme.palette.cardBorder, lineWidth: 1.6)
            )
            .overlay(
                RoundedRectangle(cornerRadius: max(0, radius - 4), style: .continuous)
                    .stroke(theme.palette.cardInnerRing, lineWidth: 1)
                    .padding(4)
            )
    }

    private var fill: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return Group {
            if theme.isCustomPhoto {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(theme.palette.frostCardFill)
                }
            } else if theme.palette.backgroundAsset != nil {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(theme.palette.cardBg.opacity(theme.palette.isDark ? 0.9 : 0.88))
                }
            } else {
                shape.fill(theme.palette.cardBg)
            }
        }
    }
}

extension View {
    func themedCard(radius: CGFloat = 22) -> some View {
        modifier(ThemedCard(radius: radius))
    }
}

struct CatMascotView: View {
    @EnvironmentObject private var theme: ThemeManager
    var accessoryID: String?

    private var hasAccessoryOverlay: Bool {
        guard let accessoryID else { return false }
        return UIImage(named: accessoryID) != nil
    }

    private var baseName: String {
        // A regional accessory is drawn on top, so start from the bare-headed base cat.
        // Otherwise the theme costume's own hat would stack with the accessory (double hat).
        if hasAccessoryOverlay, UIImage(named: MascotCatalog.baseAsset) != nil {
            return MascotCatalog.baseAsset
        }
        if let name = theme.palette.mascotAsset, UIImage(named: name) != nil {
            return name
        }
        return MascotCatalog.baseAsset
    }

    var body: some View {
        ZStack {
            Image(baseName)
                .resizable()
                .scaledToFit()
            if hasAccessoryOverlay, let accessoryID {
                Image(accessoryID)
                    .resizable()
                    .scaledToFit()
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

struct CatAvatarView: View {
    @EnvironmentObject private var theme: ThemeManager
    var size: CGFloat = 52

    private var avatarName: String {
        if let name = theme.palette.avatarAsset, UIImage(named: name) != nil {
            return name
        }
        return MascotCatalog.avatarAsset
    }

    var body: some View {
        Image(avatarName)
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay(Circle().stroke(Color.white.opacity(0.9), lineWidth: 1))
    }
}

struct StickerGlyph: View {
    var name: String

    var body: some View {
        if UIImage(named: name) != nil {
            Image(name)
                .resizable()
                .scaledToFit()
        } else {
            Image(systemName: "seal.fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(.pink)
        }
    }
}

struct WeatherGlyph: View {
    var symbol: WeatherSymbol
    var size: CGFloat = 18

    var body: some View {
        if UIImage(named: symbol.assetName) != nil {
            Image(symbol.assetName)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
        } else {
            Image(systemName: "sun.max.fill")
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
                .foregroundStyle(.orange)
        }
    }
}

struct StarRow: View {
    var rating: Int
    var tint: Color
    var size: CGFloat = 12
    var onRate: ((Int) -> Void)?

    var body: some View {
        HStack(spacing: 2) {
            ForEach(1...5, id: \.self) { index in
                Image(systemName: index <= rating ? "star.fill" : "star")
                    .font(.system(size: size))
                    .foregroundStyle(index <= rating ? tint : tint.opacity(0.35))
                    .onTapGesture { onRate?(index) }
            }
        }
    }
}

struct TagChip: View {
    var text: String
    var fill: Color
    var textColor: Color

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .bold, design: .rounded))
            .foregroundStyle(textColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(fill))
    }
}

struct ScreenHeader: View {
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.dismiss) private var dismiss
    var title: String
    var showsBack: Bool = true
    var backAction: (() -> Void)? = nil
    var trailing: String?
    var trailingAction: (() -> Void)?

    var body: some View {
        HStack(spacing: 8) {
            if showsBack {
                Button(action: { if let backAction { backAction() } else { dismiss() } }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(theme.palette.textTitle)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg))
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
            Text(title)
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .foregroundStyle(theme.palette.textTitle)
                .lineLimit(1)
            Spacer(minLength: 0)
            if let trailing, let trailingAction {
                Button(trailing, action: trailingAction)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        Capsule().fill(
                            LinearGradient(
                                colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    )
                    .buttonStyle(.plain)
            } else if showsBack {
                Color.clear.frame(width: 36, height: 36)
            }
        }
    }
}

struct ToriiIllustration: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(
                    colors: [Color(hex: "#FFD7C2"), Color(hex: "#FFB38A"), Color(hex: "#F7A3B5")],
                    startPoint: .top,
                    endPoint: .bottom
                )
                ForEach(0..<8, id: \.self) { index in
                    Circle()
                        .fill(Color(hex: "#F7B7C8").opacity(0.85))
                        .frame(width: geo.size.width * 0.16, height: geo.size.width * 0.16)
                        .position(
                            x: geo.size.width * (0.08 + CGFloat(index % 4) * 0.28),
                            y: geo.size.height * (index < 4 ? 0.16 : 0.84)
                        )
                }
                Path { path in
                    path.move(to: CGPoint(x: geo.size.width * 0.38, y: geo.size.height))
                    path.addLine(to: CGPoint(x: geo.size.width * 0.46, y: geo.size.height * 0.42))
                    path.addLine(to: CGPoint(x: geo.size.width * 0.54, y: geo.size.height * 0.42))
                    path.addLine(to: CGPoint(x: geo.size.width * 0.62, y: geo.size.height))
                    path.closeSubpath()
                }
                .fill(Color(hex: "#E7C39A"))
                ForEach(0..<5, id: \.self) { index in
                    let scale = 1 - CGFloat(index) * 0.12
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color(hex: "#E4572E"))
                        .frame(width: geo.size.width * 0.62 * scale, height: 10)
                        .position(x: geo.size.width / 2, y: geo.size.height * (0.28 + CGFloat(index) * 0.11))
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color(hex: "#C73E22"))
                        .frame(width: 8, height: geo.size.height * 0.1)
                        .position(
                            x: geo.size.width / 2 - geo.size.width * 0.22 * scale,
                            y: geo.size.height * (0.33 + CGFloat(index) * 0.11)
                        )
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color(hex: "#C73E22"))
                        .frame(width: 8, height: geo.size.height * 0.1)
                        .position(
                            x: geo.size.width / 2 + geo.size.width * 0.22 * scale,
                            y: geo.size.height * (0.33 + CGFloat(index) * 0.11)
                        )
                }
            }
        }
    }
}

struct EntryPhoto: View {
    @EnvironmentObject private var store: LocalStore
    let entry: JournalEntry
    /// Detail page: show the whole photo at its own aspect ratio (no cropping),
    /// matching what the home card shows. Other screens keep the filled crop.
    var showsWholeImage: Bool = false

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if let image = store.image(for: entry) {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: showsWholeImage ? .fit : .fill)
                        .frame(width: geo.size.width, height: geo.size.height)
                } else if let demo = DemoData.bundledPhoto(for: entry) {
                    Image(uiImage: demo)
                        .resizable()
                        .aspectRatio(contentMode: showsWholeImage ? .fit : .fill)
                        .frame(width: geo.size.width, height: geo.size.height)
                } else {
                    ToriiIllustration()
                    ForEach(entry.stickers) { sticker in
                        StickerGlyph(name: sticker.assetName)
                            .frame(
                                width: geo.size.width * 0.22 * sticker.scale,
                                height: geo.size.width * 0.22 * sticker.scale
                            )
                            .rotationEffect(.radians(sticker.rotationRadians))
                            .position(
                                x: geo.size.width * StickerCompositor.clampedCenter(
                                    sticker.normalizedCenterX,
                                    stickerHalfExtent: geo.size.width * 0.11 * sticker.scale / max(geo.size.width, 1)
                                ),
                                y: geo.size.height * StickerCompositor.clampedCenter(
                                    sticker.normalizedCenterY,
                                    stickerHalfExtent: geo.size.width * 0.11 * sticker.scale / max(geo.size.height, 1)
                                )
                            )
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
    }
}

struct FramedPhoto<Content: View>: View {
    var frame: PolaroidFrame
    /// When set (e.g. 4/3), the photo window keeps the frame's width and top edge but uses this
    /// aspect ratio, so landscape photos and their stickers are not cropped by the square window.
    /// The frame art stays undistorted; the freed strip below the photo becomes a taller caption
    /// area filled with the frame's own paper colour.
    var photoAspectRatio: CGFloat? = nil
    var paperColor: Color = Color(hex: "#FFF9ED")
    @ViewBuilder var content: () -> Content

    var body: some View {
        let canvasWidth = CGFloat(FrameCatalog.canvasWidth)
        let canvasHeight = CGFloat(FrameCatalog.canvasHeight)
        Color.clear
            .aspectRatio(canvasWidth / canvasHeight, contentMode: .fit)
            .overlay {
                GeometryReader { geo in
                    let rect = frame.photoRectNormalized
                    let width = geo.size.width
                    let height = geo.size.height
                    let windowWidth = width * rect.w
                    let holeHeight = height * rect.h
                    let wanted = photoAspectRatio.map { windowWidth / $0 } ?? holeHeight
                    let windowHeight = min(holeHeight, wanted)
                    let holeTop = height * rect.y
                    let holeBottom = holeTop + holeHeight
                    let windowBottom = holeTop + windowHeight
                    ZStack(alignment: .top) {
                        if windowHeight < holeHeight - 0.5 {
                            // Paper strip filling the part of the square hole below the 4:3 photo.
                            paperColor
                                .frame(width: windowWidth + 2, height: holeBottom - windowBottom + 2)
                                .position(x: width * (rect.x + rect.w / 2), y: (windowBottom + holeBottom) / 2)
                        }
                        content()
                            .frame(width: windowWidth, height: windowHeight)
                            .clipShape(
                                RoundedRectangle(
                                    cornerRadius: width * rect.cornerRadiusNorm,
                                    style: .continuous
                                )
                            )
                            .position(
                                x: width * (rect.x + rect.w / 2),
                                y: holeTop + windowHeight / 2
                            )
                        if UIImage(named: frame.assetName) != nil {
                            Image(frame.assetName)
                                .resizable()
                                .frame(width: width, height: height)
                        }
                        if windowHeight < holeHeight - 0.5 {
                            // Paint over the square hole's thin outline in the strip below the 4:3 photo,
                            // so no leftover empty box outline shows under the picture.
                            let strokePad = max(3, 7 * width / CGFloat(FrameCatalog.canvasWidth))
                            paperColor
                                .frame(
                                    width: windowWidth + strokePad * 2,
                                    height: holeBottom + strokePad - windowBottom
                                )
                                .position(
                                    x: width * (rect.x + rect.w / 2),
                                    y: (windowBottom + holeBottom + strokePad) / 2
                                )
                        }
                    }
                    .frame(width: width, height: height, alignment: .top)
                }
            }
    }
}

private struct DockedTabBarBorder: Shape {
    func path(in rect: CGRect) -> Path {
        let r: CGFloat = 22
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        path.addQuadCurve(to: CGPoint(x: rect.minX + r, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + r), control: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        return path
    }
}

/// T-80: five equal-width tab slots. The left side has two tabs (手帖, 地図) and the
/// right side three (きっぷ, ねこずかん, 設定) plus the divider before 設定, so both
/// sides get the same width and the camera stays in the middle. The two left tabs use
/// the same slot width as the right ones and are spaced evenly in the left half.
private struct BalancedTabsLayout: Layout {
    let cameraGap: CGFloat
    let dividerWidth: CGFloat

    private struct Plan {
        var slot: CGFloat
        var leftGap: CGFloat
        var half: CGFloat
    }

    private func plan(_ total: CGFloat) -> Plan {
        let half = max(0, (total - cameraGap) / 2)
        let slot = max(0, (half - dividerWidth) / 3)
        let leftGap = max(0, (half - 2 * slot) / 3)
        return Plan(slot: slot, leftGap: leftGap, half: half)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 390
        let p = plan(width)
        var height: CGFloat = 0
        for i in subviews.indices where i != 2 && i != 5 {
            height = max(height, subviews[i].sizeThatFits(ProposedViewSize(width: p.slot, height: nil)).height)
        }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let p = plan(bounds.width)
        // index: 0 journal, 1 map, 2 camera gap, 3 tickets, 4 cat book, 5 divider, 6 settings
        var xs: [CGFloat] = []
        let left0 = bounds.minX + p.leftGap
        xs.append(left0)                               // 0
        xs.append(left0 + p.slot + p.leftGap)          // 1
        xs.append(bounds.minX + p.half)                // 2 gap
        let right0 = bounds.minX + p.half + cameraGap
        xs.append(right0)                              // 3
        xs.append(right0 + p.slot)                     // 4
        xs.append(right0 + 2 * p.slot)                 // 5 divider
        xs.append(right0 + 2 * p.slot + dividerWidth)  // 6
        for i in subviews.indices {
            let w: CGFloat = i == 2 ? cameraGap : (i == 5 ? dividerWidth : p.slot)
            subviews[i].place(
                at: CGPoint(x: xs[i] + w / 2, y: bounds.midY),
                anchor: .center,
                proposal: ProposedViewSize(width: w, height: nil)
            )
        }
    }
}

struct FloatingTabBar: View {
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    @Binding var tab: AppTab
    var bottomInset: CGFloat = 0
    var onCapture: () -> Void

    /// Width reserved in the middle for the raised camera button.
    private let cameraGap: CGFloat = 64
    /// Space reserved for the vertical divider left of 設定.
    private let dividerWidth: CGFloat = 7

    var body: some View {
        BalancedTabsLayout(cameraGap: cameraGap, dividerWidth: dividerWidth) {
            tabButton(.journal, title: L10n.tabJournal, symbol: "book.closed.fill")
            tabButton(.map, title: L10n.tabMap, symbol: "map.fill")
            Color.clear.frame(width: cameraGap, height: 1)
            tabButton(.tickets, title: L10n.tabTickets, symbol: "ticket.fill")
            catButton
            Rectangle()
                .fill(theme.palette.tabBarActive.opacity(0.85))
                .frame(width: 1.5, height: 32)
            settingsButton
        }
        .padding(.horizontal, 2)
        .padding(.top, 9)
        .padding(.bottom, 6 + bottomInset)
        .frame(maxWidth: .infinity)
        .background(
            // The bar itself includes the Home indicator area, so its background
            // reaches the physical bottom edge of the screen.
            UnevenRoundedRectangle(topLeadingRadius: 22, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 22, style: .continuous)
                .fill(theme.palette.tabBarBg)
                .overlay(
                    DockedTabBarBorder()
                        .stroke(theme.palette.tabBarBorder, lineWidth: 1.5)
                )
                .shadow(color: theme.palette.tabBarBg.opacity(0.25), radius: 10, y: -4)
        )
        // Overlay keeps the camera from increasing the height of the bar.
        .overlay(alignment: .top) {
            Button(action: onCapture) {
                ZStack {
                    Circle()
                        .fill(theme.palette.primaryButtonShadow.opacity(0.35))
                        .frame(width: 76, height: 76)
                        .offset(y: 4)
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 68, height: 68)
                        .overlay(Circle().stroke(theme.palette.primaryButtonBorder, lineWidth: 3))
                    Image(systemName: "camera.fill")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            .accessibilityIdentifier("tab.capture")
            .accessibilityLabel(L10n.tabCapture)
            .buttonStyle(.plain)
            .offset(y: -22)
        }
    }

    private func tabLabel(title: String, active: Bool, @ViewBuilder icon: () -> some View) -> some View {
        VStack(spacing: 3) {
            icon()
            Text(title)
                .font(language.effective == .en
                    ? .system(size: 10.5, weight: .semibold).width(.condensed)
                    : .system(size: 10.5, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .allowsTightening(true)
                .padding(.horizontal, 1)
        }
        .foregroundStyle(active ? theme.palette.tabBarActive : theme.palette.tabBarInactive)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    private func tabButton(_ value: AppTab, title: String, symbol: String) -> some View {
        Button {
            tab = value
        } label: {
            tabLabel(title: title, active: tab == value) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .frame(height: 20)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tab.\(String(describing: value))")
    }

    private var catButton: some View {
        Button {
            tab = .cat
        } label: {
            tabLabel(title: L10n.tabCat, active: tab == .cat) {
                CatTabIcon()
                    .frame(width: 20, height: 16)
                    .frame(height: 20)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tab.cat")
    }

    private var settingsButton: some View {
        Button {
            tab = .settings
        } label: {
            tabLabel(title: L10n.tabSettings, active: tab == .settings) {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .frame(height: 20)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tab.settings")
    }
}

struct CatTabIcon: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                Circle().frame(width: w * 0.34, height: w * 0.34).position(x: w * 0.22, y: h * 0.28)
                Circle().frame(width: w * 0.34, height: w * 0.34).position(x: w * 0.78, y: h * 0.28)
                Circle().frame(width: w * 0.72, height: h * 0.78).position(x: w * 0.5, y: h * 0.58)
            }
        }
    }
}

enum AppTab: Hashable {
    case journal, map, tickets, cat, settings
}
