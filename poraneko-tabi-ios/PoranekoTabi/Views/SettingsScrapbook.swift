import SwiftUI

/// Settings stationery: patterned washi mat, lace-edged paper and a complete tape strip.
/// Every decoration stays within its list row; no shared home artwork is changed.
@MainActor
enum SettingsScrapbook {
    static func enabled(_ theme: ThemeManager) -> Bool {
        !theme.palette.isDark || SettingsSkinStyle.current(theme) != nil
    }
}

struct SettingsDecoratedCard: View {
    var kind: CuteDecorKind
    var tape: SettingsTapeCorner
    var sticker: String?
    var grouped: Bool

    private var key: String { kind.assetKey }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let top: CGFloat = tape == .none ? 0 : 5
            let bh = max(0, h - top)
            ZStack(alignment: .topLeading) {
                paper(w: w, h: bh)
                    .frame(width: w, height: bh)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .position(x: w / 2, y: top + bh / 2)

                if tape != .none {
                    strip
                        .rotationEffect(.degrees(tape == .topTrailing ? 3 : -3))
                        .position(x: w * (tape == .topTrailing ? 0.68 : 0.36), y: 8)
                }

            }
            .frame(width: w, height: h, alignment: .topLeading)
            .clipped()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var strip: some View {
        Image(decorative: "settings_tape_\(key)")
            .resizable()
            .interpolation(.high)
            .frame(width: 56, height: 14)
            .shadow(color: Color.black.opacity(0.12), radius: 0.8, y: 0.7)
    }

    private func tiled(_ name: String, width: CGFloat, height: CGFloat) -> some View {
        Image(decorative: name)
            .resizable(resizingMode: .tile)
            .interpolation(.high)
            .frame(width: max(0, width), height: max(0, height), alignment: .topLeading)
            .clipped()
    }

    private func paper(w: CGFloat, h: CGFloat) -> some View {
        let lw = max(0, w - 32)
        let lh = max(0, h - 32)
        return ZStack(alignment: .topLeading) {
            tiled("settings_pattern_\(key)", width: w, height: h)
            Image(decorative: "settings_paper_\(key)")
                .resizable(capInsets: EdgeInsets(top: 24, leading: 24, bottom: 24, trailing: 24), resizingMode: .stretch)
                .interpolation(.high)
                .frame(width: w, height: h)
            tiled("settings_lace_\(key)", width: lw, height: 6)
                .position(x: w / 2, y: 9)
            tiled("settings_lace_\(key)", width: lw, height: 6)
                .scaleEffect(x: 1, y: -1)
                .position(x: w / 2, y: h - 9)
            tiled("settings_lace_v_\(key)", width: 6, height: lh)
                .position(x: 11, y: h / 2)
            tiled("settings_lace_v_\(key)", width: 6, height: lh)
                .scaleEffect(x: -1, y: 1)
                .position(x: w - 11, y: h / 2)
        }
    }
}

struct SettingsContentInset: ViewModifier {
    @EnvironmentObject private var theme: ThemeManager
    var top: CGFloat = 4
    var bottom: CGFloat = 2

    func body(content: Content) -> some View {
        content
            .padding(.top, SettingsScrapbook.enabled(theme) ? top : 0)
            .padding(.bottom, SettingsScrapbook.enabled(theme) ? bottom : 0)
    }
}

/// Replace system glyphs in settings with illustrated objects while keeping the original label.
struct SettingsIllustratedLabelStyle: LabelStyle {
    let asset: String
    var size: CGFloat = 34

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 7) {
            Image(decorative: asset)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: size, height: size)
                .rotationEffect(.degrees(-4))
                .accessibilityHidden(true)
            configuration.title
        }
    }
}

struct SettingsSeasonSticker: View {
    @EnvironmentObject private var theme: ThemeManager
    var width: CGFloat = 50
    var height: CGFloat = 36

    var body: some View {
        Image(decorative: "settings_season_\(CuteDecorKind.current(theme).assetKey)")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: width, height: height)
            .rotationEffect(.degrees(5))
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}

struct SettingsTornTape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let n = 5
        p.move(to: CGPoint(x: rect.minX + 1, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - 1, y: rect.minY))
        for i in 1...n {
            let y = rect.minY + rect.height * CGFloat(i) / CGFloat(n)
            p.addLine(to: CGPoint(x: rect.maxX - (i % 2 == 0 ? 1 : 3.5), y: y - rect.height / CGFloat(n) / 2))
            p.addLine(to: CGPoint(x: rect.maxX - 1, y: y))
        }
        p.addLine(to: CGPoint(x: rect.minX + 1, y: rect.maxY))
        for i in stride(from: n, through: 1, by: -1) {
            let y = rect.minY + rect.height * CGFloat(i) / CGFloat(n)
            p.addLine(to: CGPoint(x: rect.minX + (i % 2 == 0 ? 1 : 3.5), y: y - rect.height / CGFloat(n) / 2))
            p.addLine(to: CGPoint(x: rect.minX + 1, y: y - rect.height / CGFloat(n)))
        }
        p.closeSubpath()
        return p
    }
}

struct SettingsSectionTape: View {
    var kind: CuteDecorKind

    var body: some View {
        ZStack {
            SettingsTornTape().fill(Color(red: 1, green: 0.985, blue: 0.95))
            Image(decorative: "settings_pattern_\(kind.assetKey)")
                .resizable(resizingMode: .tile)
                .mask(SettingsTornTape())
                .opacity(0.42)
            SettingsTornTape()
                .stroke(kind.line.opacity(0.75), lineWidth: 0.8)
            InsetTapeStitch()
                .stroke(kind.ink.opacity(0.35), style: StrokeStyle(lineWidth: 0.65, dash: [2.5, 2.5]))
        }
        .rotationEffect(.degrees(-2))
        .shadow(color: Color.black.opacity(0.10), radius: 1, y: 1)
        .accessibilityHidden(true)
    }
}

private struct InsetTapeStitch: Shape {
    func path(in rect: CGRect) -> Path {
        Path(roundedRect: rect.insetBy(dx: 6, dy: 3), cornerRadius: 2)
    }
}
