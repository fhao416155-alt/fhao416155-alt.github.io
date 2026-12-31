import SwiftUI

/// T-96: per-skin decoration for the plain white cards, panels and polaroid caption strips.
/// Everything is drawn with SwiftUI shapes at display scale, so it stays sharp at any size.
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

    /// Soft tinted paper instead of plain white.
    var paper: Color {
        switch self {
        case .spring: return Color(hex: "#FFF3F7")
        case .summer: return Color(hex: "#F1FAFF")
        case .autumn: return Color(hex: "#FBF0DC")
        case .winter: return Color(hex: "#F1F7FE")
        case .animeGirl: return Color(hex: "#FFF2F8")
        case .animeBoy: return Color(hex: "#F2F9FF")
        case .custom: return Color(hex: "#FBF4E6")
        }
    }

    var paperEdge: Color {
        switch self {
        case .spring: return Color(hex: "#FFE6EF")
        case .summer: return Color(hex: "#E1F3FD")
        case .autumn: return Color(hex: "#F3E0BE")
        case .winter: return Color(hex: "#E3EEFB")
        case .animeGirl: return Color(hex: "#FFE4F0")
        case .animeBoy: return Color(hex: "#E0F1FD")
        case .custom: return Color(hex: "#F3E7D0")
        }
    }

    /// Main decorative line colour.
    var line: Color {
        switch self {
        case .spring: return Color(hex: "#EE7FA6")
        case .summer: return Color(hex: "#3E9BD6")
        case .autumn: return Color(hex: "#C8742E")
        case .winter: return Color(hex: "#6E9BD1")
        case .animeGirl: return Color(hex: "#F06AA6")
        case .animeBoy: return Color(hex: "#3C97E0")
        case .custom: return Color(hex: "#B08A5A")
        }
    }

    var accent: Color {
        switch self {
        case .spring: return Color(hex: "#F7B3CB")
        case .summer: return Color(hex: "#F2B84B")
        case .autumn: return Color(hex: "#D9482B")
        case .winter: return Color(hex: "#A9C8EC")
        case .animeGirl: return Color(hex: "#9B7BE8")
        case .animeBoy: return Color(hex: "#FFFFFF")
        case .custom: return Color(hex: "#D8BE96")
        }
    }
}

// MARK: - Motif shapes

struct CuteHeartShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let w = r.width, h = r.height
        p.move(to: CGPoint(x: r.minX + w * 0.5, y: r.minY + h))
        p.addCurve(to: CGPoint(x: r.minX, y: r.minY + h * 0.3),
                   control1: CGPoint(x: r.minX + w * 0.2, y: r.minY + h * 0.75),
                   control2: CGPoint(x: r.minX, y: r.minY + h * 0.55))
        p.addArc(center: CGPoint(x: r.minX + w * 0.25, y: r.minY + h * 0.3), radius: w * 0.25,
                 startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        p.addArc(center: CGPoint(x: r.minX + w * 0.75, y: r.minY + h * 0.3), radius: w * 0.25,
                 startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        p.addCurve(to: CGPoint(x: r.minX + w * 0.5, y: r.minY + h),
                   control1: CGPoint(x: r.maxX, y: r.minY + h * 0.55),
                   control2: CGPoint(x: r.minX + w * 0.8, y: r.minY + h * 0.75))
        p.closeSubpath()
        return p
    }
}

struct CuteStarShape: Shape {
    var points: Int = 5
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.midY)
        let outer = min(r.width, r.height) / 2
        let inner = outer * 0.45
        for i in 0..<(points * 2) {
            let radius = i % 2 == 0 ? outer : inner
            let a = -Double.pi / 2 + Double(i) * Double.pi / Double(points)
            let pt = CGPoint(x: c.x + CGFloat(cos(a)) * radius, y: c.y + CGFloat(sin(a)) * radius)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

/// Five-petal cherry blossom.
struct CuteSakuraShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.midY)
        let radius = min(r.width, r.height) / 2
        for i in 0..<5 {
            let a = -Double.pi / 2 + Double(i) * 2 * Double.pi / 5
            let pc = CGPoint(x: c.x + CGFloat(cos(a)) * radius * 0.55, y: c.y + CGFloat(sin(a)) * radius * 0.55)
            let petal = CGRect(x: pc.x - radius * 0.42, y: pc.y - radius * 0.42, width: radius * 0.84, height: radius * 0.84)
            p.addEllipse(in: petal)
        }
        return p
    }
}

/// Simple six-arm snowflake.
struct CuteSnowflakeShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.midY)
        let radius = min(r.width, r.height) / 2
        for i in 0..<6 {
            let a = Double(i) * Double.pi / 3
            let dx = CGFloat(cos(a)), dy = CGFloat(sin(a))
            p.move(to: c)
            p.addLine(to: CGPoint(x: c.x + dx * radius, y: c.y + dy * radius))
            for side in [-1.0, 1.0] {
                let b = a + side * Double.pi / 3
                let base = CGPoint(x: c.x + dx * radius * 0.6, y: c.y + dy * radius * 0.6)
                p.move(to: base)
                p.addLine(to: CGPoint(x: base.x + CGFloat(cos(b)) * radius * 0.32, y: base.y + CGFloat(sin(b)) * radius * 0.32))
            }
        }
        return p
    }
}

/// Maple leaf silhouette (simplified).
struct CuteMapleShape: Shape {
    func path(in r: CGRect) -> Path {
        let pts: [(CGFloat, CGFloat)] = [
            (0.50, 0.00), (0.58, 0.20), (0.72, 0.12), (0.68, 0.30), (0.92, 0.30),
            (0.78, 0.46), (0.98, 0.58), (0.72, 0.62), (0.74, 0.78), (0.55, 0.70),
            (0.56, 1.00), (0.44, 1.00), (0.45, 0.70), (0.26, 0.78), (0.28, 0.62),
            (0.02, 0.58), (0.22, 0.46), (0.08, 0.30), (0.32, 0.30), (0.28, 0.12),
            (0.42, 0.20)
        ]
        var p = Path()
        for (i, pt) in pts.enumerated() {
            let q = CGPoint(x: r.minX + pt.0 * r.width, y: r.minY + pt.1 * r.height)
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        p.closeSubpath()
        return p
    }
}

/// Scallop shell fan.
struct CuteShellShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.maxY - r.height * 0.08)
        let radius = min(r.width / 2, r.height * 0.9)
        p.move(to: c)
        p.addArc(center: c, radius: radius, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        p.closeSubpath()
        return p
    }
}

/// Small cloud made of three bumps.
struct CuteCloudShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let w = r.width, h = r.height
        p.addEllipse(in: CGRect(x: r.minX, y: r.minY + h * 0.40, width: w * 0.45, height: h * 0.60))
        p.addEllipse(in: CGRect(x: r.minX + w * 0.25, y: r.minY, width: w * 0.50, height: h * 0.85))
        p.addEllipse(in: CGRect(x: r.minX + w * 0.55, y: r.minY + h * 0.35, width: w * 0.45, height: h * 0.65))
        p.addRoundedRect(in: CGRect(x: r.minX + w * 0.05, y: r.minY + h * 0.62, width: w * 0.90, height: h * 0.38),
                         cornerSize: CGSize(width: h * 0.19, height: h * 0.19))
        return p
    }
}

// MARK: - Card decoration

/// Decorative paper fill + border for cards and panels. Drawn behind the content.
struct CuteCardDecoration: View {
    var kind: CuteDecorKind
    var radius: CGFloat
    /// Compact cards (small grid cells, short rows) get smaller motifs.
    var compact: Bool = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        ZStack {
            shape.fill(
                LinearGradient(colors: [kind.paper, kind.paperEdge], startPoint: .top, endPoint: .bottom)
            )
            pattern.clipShape(shape)
            border
            corners
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var inset: CGFloat { compact ? 3.5 : 5 }

    @ViewBuilder
    private var pattern: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            switch kind {
            case .summer:
                // faint blue/white vertical stripes
                Path { p in
                    var x: CGFloat = 0
                    while x < w {
                        p.addRect(CGRect(x: x, y: 0, width: 7, height: h))
                        x += 14
                    }
                }
                .fill(kind.line.opacity(0.07))
            case .custom:
                // washi fibres
                Path { p in
                    var seed: CGFloat = 0
                    var y: CGFloat = 3
                    while y < h {
                        let x = (seed * 37).truncatingRemainder(dividingBy: max(1, w - 18))
                        p.move(to: CGPoint(x: x, y: y))
                        p.addLine(to: CGPoint(x: x + 10 + seed.truncatingRemainder(dividingBy: 8), y: y + 1.2))
                        seed += 1
                        y += 7
                    }
                }
                .stroke(kind.accent.opacity(0.35), lineWidth: 0.7)
            case .winter:
                // tiny dots like knit texture near the edges only
                EmptyView()
            default:
                EmptyView()
            }
        }
    }

    @ViewBuilder
    private var border: some View {
        let inner = RoundedRectangle(cornerRadius: max(2, radius - inset), style: .continuous)
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .stroke(kind.line.opacity(0.75), lineWidth: 1.4)
            switch kind {
            case .spring, .animeGirl:
                inner.stroke(kind.line.opacity(0.85), style: StrokeStyle(lineWidth: 1.1, lineCap: .round, dash: [0.1, 3.2]))
            case .winter, .custom:
                inner.stroke(kind.line.opacity(0.8), style: StrokeStyle(lineWidth: 1.0, dash: [3.5, 2.5]))
            case .autumn:
                inner.stroke(kind.line.opacity(0.7), style: StrokeStyle(lineWidth: 1.0, dash: [5, 2.5]))
            case .summer:
                inner.stroke(kind.line.opacity(0.7), lineWidth: 1.0)
            case .animeBoy:
                scallops
            }
        }
    }

    /// Sky-blue scalloped inner edge.
    private var scallops: some View {
        GeometryReader { geo in
            let rect = CGRect(origin: .zero, size: geo.size).insetBy(dx: inset, dy: inset)
            Path { p in
                let step: CGFloat = compact ? 8 : 10
                let depth = step * 0.42
                // Top edge: bumps hang down into the card.
                var x = rect.minX
                p.move(to: CGPoint(x: x, y: rect.minY))
                while x + step <= rect.maxX + 0.5 {
                    p.addQuadCurve(to: CGPoint(x: x + step, y: rect.minY), control: CGPoint(x: x + step / 2, y: rect.minY + depth * 2))
                    x += step
                }
                // Bottom edge: bumps rise into the card.
                x = rect.minX
                p.move(to: CGPoint(x: x, y: rect.maxY))
                while x + step <= rect.maxX + 0.5 {
                    p.addQuadCurve(to: CGPoint(x: x + step, y: rect.maxY), control: CGPoint(x: x + step / 2, y: rect.maxY - depth * 2))
                    x += step
                }
                // Left edge.
                var y = rect.minY
                p.move(to: CGPoint(x: rect.minX, y: y))
                while y + step <= rect.maxY + 0.5 {
                    p.addQuadCurve(to: CGPoint(x: rect.minX, y: y + step), control: CGPoint(x: rect.minX + depth * 2, y: y + step / 2))
                    y += step
                }
                // Right edge.
                y = rect.minY
                p.move(to: CGPoint(x: rect.maxX, y: y))
                while y + step <= rect.maxY + 0.5 {
                    p.addQuadCurve(to: CGPoint(x: rect.maxX, y: y + step), control: CGPoint(x: rect.maxX - depth * 2, y: y + step / 2))
                    y += step
                }
            }
            .stroke(kind.line.opacity(0.75), lineWidth: 1.0)
        }
    }

    private var motifSize: CGFloat { compact ? 7 : 10 }

    @ViewBuilder
    private func motif() -> some View {
        let s = motifSize
        switch kind {
        case .spring:
            CuteSakuraShape().fill(kind.line.opacity(0.9)).frame(width: s, height: s)
        case .summer:
            CuteShellShape().fill(kind.accent.opacity(0.95)).overlay(CuteShellShape().stroke(kind.line.opacity(0.8), lineWidth: 0.7)).frame(width: s, height: s * 0.9)
        case .autumn:
            CuteMapleShape().fill(kind.accent.opacity(0.9)).frame(width: s, height: s)
        case .winter:
            CuteSnowflakeShape().stroke(kind.line.opacity(0.95), lineWidth: 0.9).frame(width: s, height: s)
        case .animeGirl:
            CuteHeartShape().fill(kind.line.opacity(0.9)).frame(width: s, height: s * 0.92)
        case .animeBoy:
            CuteCloudShape().fill(Color.white).overlay(CuteCloudShape().stroke(kind.line.opacity(0.85), lineWidth: 0.8)).frame(width: s * 1.3, height: s * 0.9)
        case .custom:
            CuteStarShape(points: 4).fill(kind.line.opacity(0.75)).frame(width: s * 0.8, height: s * 0.8)
        }
    }

    /// Small motifs tucked into the corners, away from text.
    private var corners: some View {
        let pad = inset + (compact ? 3.5 : 5.5)
        return ZStack {
            motif().position(x: pad + motifSize / 2, y: pad + motifSize / 2)
            GeometryReader { geo in
                motif()
                    .position(x: geo.size.width - pad - motifSize / 2, y: geo.size.height - pad - motifSize / 2)
                if kind == .animeGirl && !compact {
                    CuteStarShape().fill(kind.accent.opacity(0.9))
                        .frame(width: 6, height: 6)
                        .position(x: geo.size.width - pad - 4, y: pad + 3)
                }
            }
        }
    }
}

extension View {
    /// Replaces a plain card background with the per-skin decorated paper.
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

// MARK: - Polaroid caption strip

/// Patterned paper laid over the plain caption strip of a home polaroid, behind the caption text.
struct CuteCaptionPaper: View {
    var kind: CuteDecorKind
    var style: HomePolaroidFrameStyle
    var width: CGFloat
    var height: CGFloat

    var body: some View {
        let top = (style.holeY + style.holeH) * height + height * 0.012
        let bottom = height * 0.975
        let left = width * 0.035
        let right = width * 0.965
        let rect = CGRect(x: left, y: top, width: right - left, height: max(0, bottom - top))
        ZStack(alignment: .topLeading) {
            strip
                .frame(width: rect.width, height: rect.height)
                .clipShape(RoundedRectangle(cornerRadius: width * 0.02, style: .continuous))
                .offset(x: rect.minX, y: rect.minY)
        }
        .frame(width: width, height: height, alignment: .topLeading)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private var strip: some View {
        ZStack {
            LinearGradient(colors: [kind.paper, kind.paperEdge], startPoint: .top, endPoint: .bottom)
            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height
                switch kind {
                case .summer:
                    Path { p in
                        var x: CGFloat = 0
                        while x < w { p.addRect(CGRect(x: x, y: 0, width: w * 0.035, height: h)); x += w * 0.07 }
                    }
                    .fill(kind.line.opacity(0.10))
                case .spring, .animeGirl:
                    Path { p in
                        p.addRoundedRect(in: CGRect(x: 2, y: 2, width: w - 4, height: h - 4), cornerSize: CGSize(width: 4, height: 4))
                    }
                    .stroke(kind.line.opacity(0.7), style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [0.1, 3]))
                case .winter, .custom, .autumn:
                    Path { p in
                        p.addRoundedRect(in: CGRect(x: 2.5, y: 2.5, width: w - 5, height: h - 5), cornerSize: CGSize(width: 4, height: 4))
                    }
                    .stroke(kind.line.opacity(0.65), style: StrokeStyle(lineWidth: 0.9, dash: [3, 2.2]))
                case .animeBoy:
                    Path { p in
                        let step = max(8, w / 12)
                        let depth = min(5, h * 0.16)
                        var x: CGFloat = 0
                        p.move(to: CGPoint(x: 0, y: 1.5))
                        while x + step <= w + 0.5 {
                            p.addQuadCurve(to: CGPoint(x: x + step, y: 1.5), control: CGPoint(x: x + step / 2, y: 1.5 + depth * 2))
                            x += step
                        }
                        x = 0
                        p.move(to: CGPoint(x: 0, y: h - 1.5))
                        while x + step <= w + 0.5 {
                            p.addQuadCurve(to: CGPoint(x: x + step, y: h - 1.5), control: CGPoint(x: x + step / 2, y: h - 1.5 - depth * 2))
                            x += step
                        }
                    }
                    .stroke(kind.line.opacity(0.7), lineWidth: 1)
                }
                // side motifs, clear of the centered caption text
                motifSmall
                    .position(x: w * 0.10, y: h * 0.5)
                motifSmall
                    .position(x: w * 0.90, y: h * 0.5)
            }
        }
    }

    @ViewBuilder
    private var motifSmall: some View {
        let s = max(6, width * 0.055)
        switch kind {
        case .spring: CuteSakuraShape().fill(kind.line.opacity(0.85)).frame(width: s, height: s)
        case .summer: CuteShellShape().fill(kind.accent.opacity(0.9)).frame(width: s, height: s * 0.9)
        case .autumn: CuteMapleShape().fill(kind.accent.opacity(0.85)).frame(width: s, height: s)
        case .winter: CuteSnowflakeShape().stroke(kind.line, lineWidth: 0.9).frame(width: s, height: s)
        case .animeGirl: CuteHeartShape().fill(kind.line.opacity(0.85)).frame(width: s, height: s * 0.92)
        case .animeBoy: CuteCloudShape().fill(Color.white).overlay(CuteCloudShape().stroke(kind.line.opacity(0.8), lineWidth: 0.7)).frame(width: s * 1.3, height: s * 0.9)
        case .custom: CuteStarShape(points: 4).fill(kind.line.opacity(0.7)).frame(width: s * 0.8, height: s * 0.8)
        }
    }
}


// MARK: - Small hint label

/// A small skin-matched paper label for explanatory text drawn directly over a background.
struct CuteHintLabel: View {
    @EnvironmentObject private var theme: ThemeManager
    var text: String

    private var ink: Color {
        switch CuteDecorKind.current(theme) {
        case .spring: return Color(hex: "#682B43")
        case .summer: return Color(hex: "#153D59")
        case .autumn: return Color(hex: "#59371D")
        case .winter: return Color(hex: "#183A61")
        case .animeGirl: return Color(hex: "#70264E")
        case .animeBoy: return Color(hex: "#143C65")
        case .custom: return Color(hex: "#513B27")
        }
    }

    var body: some View {
        let kind = CuteDecorKind.current(theme)
        HStack(spacing: 6) {
            motif(kind)
            Text(text)
                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                .foregroundStyle(ink)
                .multilineTextAlignment(.leading)
                .lineLimit(3)
                .minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 8)
        .background {
            CuteHintPaper(kind: kind)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func motif(_ kind: CuteDecorKind) -> some View {
        Group {
            switch kind {
            case .spring:
                CuteSakuraShape().fill(kind.line)
            case .summer:
                CuteShellShape().fill(kind.accent)
                    .overlay(CuteShellShape().stroke(kind.line, lineWidth: 0.8))
            case .autumn:
                CuteMapleShape().fill(kind.accent)
            case .winter:
                CuteSnowflakeShape().stroke(Color(hex: "#477DBD"), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
            case .animeGirl:
                CuteHeartShape().fill(kind.line)
            case .animeBoy:
                CuteCloudShape().fill(Color.white)
                    .overlay(CuteCloudShape().stroke(kind.line, lineWidth: 0.9))
            case .custom:
                CuteStarShape(points: 4).fill(kind.line)
            }
        }
        .frame(width: kind == .animeBoy ? 16 : 12, height: 12)
        .accessibilityHidden(true)
    }
}

private struct CuteHintPaper: View {
    var kind: CuteDecorKind

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        let inner = RoundedRectangle(cornerRadius: 7.5, style: .continuous)
        ZStack {
            shape.fill(kind.paper)
            if kind == .animeBoy {
                GeometryReader { geo in
                    Path { p in
                        let w = geo.size.width, h = geo.size.height
                        guard w > 24, h > 10 else { return }
                        let n = max(1, Int((w - 24) / 9))
                        let step = (w - 24) / CGFloat(n)
                        for i in 0..<n {
                            let x = 12 + CGFloat(i) * step
                            p.move(to: CGPoint(x: x, y: 3))
                            p.addQuadCurve(to: CGPoint(x: x + step, y: 3),
                                           control: CGPoint(x: x + step / 2, y: 7))
                            p.move(to: CGPoint(x: x, y: h - 3))
                            p.addQuadCurve(to: CGPoint(x: x + step, y: h - 3),
                                           control: CGPoint(x: x + step / 2, y: h - 7))
                        }
                        p.move(to: CGPoint(x: 3.5, y: 9))
                        p.addLine(to: CGPoint(x: 3.5, y: h - 9))
                        p.move(to: CGPoint(x: w - 3.5, y: 9))
                        p.addLine(to: CGPoint(x: w - 3.5, y: h - 9))
                    }
                    .stroke(kind.line.opacity(0.75), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))
                }
            } else if kind == .spring || kind == .animeGirl {
                inner.stroke(kind.line.opacity(0.8), style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [0.1, 3]))
                    .padding(3)
            } else {
                inner.stroke(kind.line.opacity(0.8), style: StrokeStyle(lineWidth: 0.9, dash: [3, 2]))
                    .padding(3)
            }
            shape.strokeBorder(kind.line.opacity(0.85), lineWidth: 1.1)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
