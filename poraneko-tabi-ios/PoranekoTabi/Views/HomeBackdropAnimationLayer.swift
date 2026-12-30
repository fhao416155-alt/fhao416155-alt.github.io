import SwiftUI

/// Real-time animation layer for the six home backdrops, drawn behind every card.
///
/// Seamless loop: every motion is a function of the loop phase u = (t mod P) / P.
///  - falling / rising items travel a whole number of screen passes per loop,
///    and fade out at the bottom and back in at the top, so the wrap is invisible;
///  - swaying, spinning, flutter, twinkle, drifting clouds, glow and waves all use
///    whole numbers of sine cycles per loop.
/// So the frame at the end of a loop is exactly the frame at its start.
/// One Canvas inside a TimelineView capped at 30 fps; frozen when "Reduce Motion" is on.
struct HomeBackdropAnimationLayer: View {
    var backdrop: HomeBackdrop
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
            Canvas(opaque: false, rendersAsynchronously: false) { ctx, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let P = HomeBackdropMotion.loopSeconds(backdrop)
                let u = reduceMotion ? 0 : (t / P - floor(t / P))
                HomeBackdropMotion.draw(backdrop: backdrop, in: &ctx, size: size, u: u)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

enum HomeBackdropMotion {
    static let tau = 2 * Double.pi

    /// Loop length per backdrop. Every item crosses the screen a whole number of times per loop.
    static func loopSeconds(_ b: HomeBackdrop) -> Double {
        switch b {
        case .spring: return 20
        case .summer: return 22
        case .autumn: return 20
        case .winter: return 24
        case .animeGirl: return 20
        case .animeBoy: return 22
        }
    }

    static func frac(_ v: Double) -> Double { v - floor(v) }

    struct Item {
        var x: Double
        var phase: Double
        var passes: Int       // whole screen passes per loop
        var size: Double
        var sway: Double
        var swayCycles: Int
        var spinTurns: Int    // whole turns per loop (sign = direction)
        var tilt: Double
        var flutterCycles: Int
        var variant: Int
        var alpha: Double
    }

    /// Big, clearly visible drifting items (boss 2026-12-20: the motion must be obvious).
    /// Generated deterministically with the golden-ratio sequence so the layout is stable.
    static func rnd(_ i: Int, _ salt: Double) -> Double { frac(Double(i) * 0.7548776662 + salt * 0.5698402909 + 0.137) }

    static func makeItems(count: Int, sizeLo: Double, sizeHi: Double, passes: [Int], swayLo: Double, swayHi: Double, salt: Double) -> [Item] {
        (0..<count).map { i in
            let f = Double(i)
            let size = sizeLo + rnd(i, salt + 1) * (sizeHi - sizeLo)
            return Item(
                x: frac(f / Double(count) + (rnd(i, salt + 2) - 0.5) * 0.6 / Double(count) + 0.02),
                phase: frac(f * 0.6180339887 + rnd(i, salt + 3) * 0.2),
                passes: passes[i % passes.count],
                size: size,
                sway: swayLo + rnd(i, salt + 4) * (swayHi - swayLo),
                swayCycles: 3 + (i % 3),
                spinTurns: (i % 2 == 0 ? 1 : -1) * (1 + i % 2),
                tilt: rnd(i, salt + 5) * tau,
                flutterCycles: 4 + (i % 3),
                variant: i % 3,
                alpha: 0.88 + rnd(i, salt + 6) * 0.10
            )
        }
    }

    /// Foreground items: large and quick.
    static func frontItems(_ b: HomeBackdrop) -> [Item] {
        switch b {
        case .winter: return makeItems(count: 30, sizeLo: 20, sizeHi: 34, passes: [2, 3, 2], swayLo: 22, swayHi: 40, salt: 1)
        case .summer: return makeItems(count: 24, sizeLo: 26, sizeHi: 40, passes: [2, 2, 3], swayLo: 30, swayHi: 52, salt: 2)
        // T-80: the clean watercolor washi skin keeps only a few small drifting petals.
        case .animeGirl: return makeItems(count: 7, sizeLo: 12, sizeHi: 18, passes: [1, 2, 1], swayLo: 16, swayHi: 30, salt: 3)
        default: return makeItems(count: 26, sizeLo: 26, sizeHi: 40, passes: [2, 3, 2], swayLo: 30, swayHi: 52, salt: 3)
        }
    }

    /// Background items: a bit smaller and slower, for depth.
    static func backItems(_ b: HomeBackdrop) -> [Item] {
        switch b {
        case .winter: return makeItems(count: 26, sizeLo: 12, sizeHi: 18, passes: [1, 2, 1], swayLo: 14, swayHi: 26, salt: 4)
        case .animeGirl: return makeItems(count: 4, sizeLo: 8, sizeHi: 12, passes: [1, 1, 2], swayLo: 12, swayHi: 22, salt: 5)
        default: return makeItems(count: 16, sizeLo: 15, sizeHi: 22, passes: [1, 1, 2], swayLo: 18, swayHi: 34, salt: 5)
        }
    }

    struct Mote { var x: Double; var y: Double; var r: Double; var cycles: Int; var phase: Double; var rise: Int }
    static let motes: [Mote] = (0..<16).map { i in
        let f = Double(i)
        return Mote(
            x: frac(f * 0.6180339887 + 0.07),
            y: frac(f * 0.3819660113 + 0.13),
            r: 1.3 + frac(f * 0.37) * 1.3,
            cycles: 6 + (i % 5),
            phase: f * 1.7,
            rise: 1 + (i % 2)
        )
    }

    // MARK: - Entry

    static func draw(backdrop b: HomeBackdrop, in ctx: inout GraphicsContext, size: CGSize, u: Double) {
        drawAmbient(b, &ctx, size: size, u: u)
        switch b {
        case .spring:
            drawMotes(&ctx, size: size, u: u, color: Color(red: 1.0, green: 0.78, blue: 0.87), strength: 0.6, rising: false)
        case .summer:
            drawMotes(&ctx, size: size, u: u, color: Color(red: 1.0, green: 0.84, blue: 0.36), strength: 1.0, rising: true)
        case .animeGirl:
            drawMotes(&ctx, size: size, u: u, color: Color(red: 1.0, green: 0.86, blue: 0.50), strength: 0.8, rising: false)
        case .animeBoy:
            drawMotes(&ctx, size: size, u: u, color: Color(red: 1.0, green: 0.88, blue: 0.55), strength: 0.7, rising: true)
        case .autumn, .winter:
            break
        }
        drawItems(b, &ctx, size: size, u: u)
    }

    // MARK: - Ambient background motion (clouds, glow, shimmer), all loop-periodic

    static func drawAmbient(_ b: HomeBackdrop, _ ctx: inout GraphicsContext, size: CGSize, u: Double) {
        let w = Double(size.width), h = Double(size.height)
        switch b {
        case .spring:
            drawGlow(&ctx, cx: w * 0.75, cy: h * 0.18, r: w * 0.55, color: Color(red: 1.0, green: 0.80, blue: 0.88), base: 0.10, amp: 0.06, u: u, cycles: 2)
        case .summer:
            drawGlow(&ctx, cx: w * 0.86, cy: h * 0.08, r: w * 0.6, color: Color(red: 1.0, green: 0.93, blue: 0.60), base: 0.16, amp: 0.08, u: u, cycles: 3)
            drawWaves(&ctx, size: size, u: u, color: Color.white, alpha: 0.45)
        case .autumn:
            drawGlow(&ctx, cx: w * 0.25, cy: h * 0.22, r: w * 0.6, color: Color(red: 1.0, green: 0.80, blue: 0.50), base: 0.10, amp: 0.06, u: u, cycles: 2)
        case .winter:
            drawGlow(&ctx, cx: w * 0.5, cy: h * 0.35, r: w * 0.7, color: Color.white, base: 0.10, amp: 0.06, u: u, cycles: 2)
        case .animeGirl:
            drawGlow(&ctx, cx: w * 0.3, cy: h * 0.25, r: w * 0.6, color: Color(red: 1.0, green: 0.75, blue: 0.88), base: 0.10, amp: 0.07, u: u, cycles: 3)
            drawGlow(&ctx, cx: w * 0.75, cy: h * 0.7, r: w * 0.55, color: Color(red: 0.82, green: 0.72, blue: 1.0), base: 0.08, amp: 0.06, u: u, cycles: 2)
        case .animeBoy:
            drawGlow(&ctx, cx: w * 0.82, cy: h * 0.1, r: w * 0.6, color: Color(red: 1.0, green: 0.94, blue: 0.66), base: 0.12, amp: 0.07, u: u, cycles: 2)
        }
    }

    static func drawGlow(_ ctx: inout GraphicsContext, cx: Double, cy: Double, r: Double, color: Color, base: Double, amp: Double, u: Double, cycles: Int) {
        let a = base + amp * 0.5 * (1 + sin(tau * Double(cycles) * u))
        let rect = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
        ctx.fill(Path(ellipseIn: rect), with: .radialGradient(
            Gradient(colors: [color.opacity(a), color.opacity(0)]),
            center: CGPoint(x: cx, y: cy), startRadius: 0, endRadius: CGFloat(r)))
    }

    /// Soft cloud crossing the screen once per loop, fading in at the left edge and out at the right.
    static func drawCloud(_ ctx: inout GraphicsContext, size: CGSize, u: Double, y: Double, scale: Double, start: Double, alpha: Double) {
        let w = Double(size.width)
        let cw = 110.0 * scale
        let p = frac(u + start)
        let x = -cw + p * (w + 2 * cw)
        let fade = min(1.0, min(p / 0.12, (1 - p) / 0.12))
        let a = alpha * max(0, fade)
        guard a > 0.01 else { return }
        let bob = sin(tau * 2 * u) * 3
        var path = Path()
        let parts: [(Double, Double, Double)] = [(-0.45, 0.08, 0.30), (0, -0.14, 0.40), (0.45, 0.06, 0.32), (0.05, 0.14, 0.36)]
        for (dx, dy, r) in parts {
            let rr = cw * r
            path.addEllipse(in: CGRect(x: x + dx * cw - rr, y: y + bob + dy * cw - rr, width: rr * 2, height: rr * 2))
        }
        ctx.fill(path, with: .color(Color.white.opacity(a)))
    }

    /// Summer sea shimmer near the bottom: short white wave strokes sliding sideways by whole wavelengths.
    static func drawWaves(_ ctx: inout GraphicsContext, size: CGSize, u: Double, color: Color, alpha: Double) {
        let w = Double(size.width), h = Double(size.height)
        let rows: [(Double, Double, Int)] = [(0.875, 34, 1), (0.905, 28, -1), (0.935, 32, 1)]
        for (ry, wl, dir) in rows {
            var path = Path()
            let shift = Double(dir) * u * wl * 2
            var x = -wl * 2 + shift.truncatingRemainder(dividingBy: wl * 2)
            while x < w + wl {
                let y = ry * h
                path.move(to: CGPoint(x: x, y: y))
                path.addQuadCurve(to: CGPoint(x: x + wl * 0.5, y: y), control: CGPoint(x: x + wl * 0.25, y: y - 4))
                x += wl
            }
            ctx.stroke(path, with: .color(color.opacity(alpha)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        }
    }

    // MARK: - Drifting items

    static func drawItems(_ b: HomeBackdrop, _ ctx: inout GraphicsContext, size: CGSize, u: Double) {
        drawItemLayer(b, backItems(b), depth: 0.0, &ctx, size: size, u: u)
        drawItemLayer(b, frontItems(b), depth: 1.0, &ctx, size: size, u: u)
    }

    /// depth 0 = far layer (softer), 1 = near layer (crisp, with a soft shadow so it stands out on the painting).
    static func drawItemLayer(_ b: HomeBackdrop, _ layer: [Item], depth: Double, _ ctx: inout GraphicsContext, size: CGSize, u: Double) {
        let w = Double(size.width), h = Double(size.height)
        let margin = 60.0
        for f in layer {
            let p = frac(f.phase + Double(f.passes) * u)
            let y = -margin + p * (h + margin * 2)
            let swayPhase = tau * Double(f.swayCycles) * u + f.tilt * 3
            let swayAmp = b == .winter ? f.sway * 0.7 : f.sway
            // sideways drift: one slow sweep back and forth per loop plus the sway
            let drift = sin(tau * u + f.tilt) * (b == .winter ? 10 : 22)
            let x = f.x * w + sin(swayPhase) * swayAmp + drift
            let spinTurns = b == .winter ? Double(f.spinTurns > 0 ? 1 : -1) : Double(f.spinTurns)
            let angle = f.tilt + tau * spinTurns * u + sin(tau * Double(max(1, f.swayCycles / 2)) * u + f.tilt) * 0.45
            let flip = b == .winter ? 1.0 : 0.35 + 0.65 * abs(cos(tau * Double(f.flutterCycles) * u + f.tilt * 2))
            let edge = min(1.0, min(p / 0.06, (1 - p) / 0.06))
            var alpha = f.alpha * max(0, edge)
            if depth < 0.5 { alpha *= 0.72 }
            guard alpha > 0.01 else { continue }

            var c = ctx
            if depth >= 0.5 {
                c.addFilter(.shadow(color: Color.black.opacity(0.22 * alpha), radius: 2.5, x: 1.0, y: 2.0))
            }
            c.translateBy(x: CGFloat(x), y: CGFloat(y))
            c.rotate(by: .radians(angle))
            c.scaleBy(x: CGFloat(flip), y: 1)
            let s = CGFloat(f.size)
            switch b {
            case .spring:
                if f.variant == 1 {
                    drawPetal(&c, length: s, base: Color(red: 1.0, green: 0.66, blue: 0.80), tip: Color(red: 0.90, green: 0.38, blue: 0.62), alpha: alpha)
                } else {
                    drawPetal(&c, length: s, base: Color(red: 1.0, green: 0.74, blue: 0.85), tip: Color(red: 0.96, green: 0.50, blue: 0.70), alpha: alpha)
                }
            case .summer:
                drawLeaf(&c, length: s * 1.2, base: Color(red: 0.22, green: 0.56, blue: 0.22), tip: Color(red: 0.48, green: 0.76, blue: 0.32), alpha: min(1, alpha + 0.05))
            case .autumn:
                let cols: [(Color, Color)] = [
                    (Color(red: 0.84, green: 0.24, blue: 0.18), Color(red: 0.95, green: 0.44, blue: 0.28)),
                    (Color(red: 0.92, green: 0.46, blue: 0.14), Color(red: 0.98, green: 0.64, blue: 0.28)),
                    (Color(red: 0.92, green: 0.66, blue: 0.16), Color(red: 0.99, green: 0.82, blue: 0.36))
                ]
                let cc = cols[f.variant % 3]
                drawMaple(&c, length: s * 1.2, base: cc.0, tip: cc.1, alpha: min(1, alpha + 0.04))
            case .winter:
                drawSnowflake(&c, radius: s * 0.55, alpha: min(1, alpha + 0.1))
            case .animeGirl:
                switch f.variant % 3 {
                // T-80: soft petals only (no hearts or stars) so the washi background stays clean.
                case 0: drawPetal(&c, length: s, base: Color(red: 0.72, green: 0.84, blue: 0.95), tip: Color(red: 0.52, green: 0.70, blue: 0.90), alpha: alpha * 0.7)
                case 1: drawPetal(&c, length: s, base: Color(red: 0.99, green: 0.84, blue: 0.80), tip: Color(red: 0.96, green: 0.70, blue: 0.66), alpha: alpha * 0.7)
                default: drawPetal(&c, length: s * 0.9, base: Color(red: 0.80, green: 0.88, blue: 0.96), tip: Color(red: 0.62, green: 0.76, blue: 0.92), alpha: alpha * 0.6)
                }
            case .animeBoy:
                switch f.variant % 3 {
                case 0: drawStar(&c, radius: s * 0.52, color: Color(red: 1.0, green: 0.80, blue: 0.24), alpha: min(1, alpha + 0.04))
                case 1: drawMaple(&c, length: s * 1.15, base: Color(red: 0.82, green: 0.22, blue: 0.17), tip: Color(red: 0.94, green: 0.42, blue: 0.26), alpha: min(1, alpha + 0.04))
                default: drawSpark(&c, radius: s * 0.5, alpha: alpha)
                }
            }
        }
    }

    // MARK: - Shapes

    static func petalPath(length L: CGFloat) -> Path {
        let w = L * 0.36
        var p = Path()
        p.move(to: CGPoint(x: 0, y: L * 0.5))
        p.addCurve(to: CGPoint(x: -w, y: -L * 0.05), control1: CGPoint(x: -w * 0.9, y: L * 0.42), control2: CGPoint(x: -w * 1.15, y: L * 0.15))
        p.addCurve(to: CGPoint(x: -w * 0.28, y: -L * 0.40), control1: CGPoint(x: -w * 0.95, y: -L * 0.36), control2: CGPoint(x: -w * 0.55, y: -L * 0.50))
        p.addQuadCurve(to: CGPoint(x: w * 0.28, y: -L * 0.40), control: CGPoint(x: 0, y: -L * 0.26))
        p.addCurve(to: CGPoint(x: w, y: -L * 0.05), control1: CGPoint(x: w * 0.55, y: -L * 0.50), control2: CGPoint(x: w * 0.95, y: -L * 0.36))
        p.addCurve(to: CGPoint(x: 0, y: L * 0.5), control1: CGPoint(x: w * 1.15, y: L * 0.15), control2: CGPoint(x: w * 0.9, y: L * 0.42))
        p.closeSubpath()
        return p
    }

    static func drawPetal(_ c: inout GraphicsContext, length L: CGFloat, base: Color, tip: Color, alpha: Double) {
        let path = petalPath(length: L)
        c.fill(path, with: .linearGradient(Gradient(colors: [tip.opacity(alpha), base.opacity(alpha)]),
                                           startPoint: CGPoint(x: 0, y: -L * 0.5), endPoint: CGPoint(x: 0, y: L * 0.5)))
        c.stroke(path, with: .color(Color.white.opacity(0.55 * alpha)), lineWidth: 0.6)
        var vein = Path()
        vein.move(to: CGPoint(x: 0, y: L * 0.38))
        vein.addQuadCurve(to: CGPoint(x: 0, y: -L * 0.18), control: CGPoint(x: L * 0.04, y: L * 0.1))
        c.stroke(vein, with: .color(tip.opacity(0.45 * alpha)), lineWidth: 0.5)
    }

    static func drawLeaf(_ c: inout GraphicsContext, length L: CGFloat, base: Color, tip: Color, alpha: Double) {
        let w = L * 0.30
        var p = Path()
        p.move(to: CGPoint(x: 0, y: L * 0.5))
        p.addQuadCurve(to: CGPoint(x: 0, y: -L * 0.5), control: CGPoint(x: -w * 1.7, y: 0))
        p.addQuadCurve(to: CGPoint(x: 0, y: L * 0.5), control: CGPoint(x: w * 1.7, y: 0))
        p.closeSubpath()
        c.fill(p, with: .linearGradient(Gradient(colors: [base.opacity(alpha), tip.opacity(alpha)]),
                                        startPoint: CGPoint(x: 0, y: -L * 0.5), endPoint: CGPoint(x: 0, y: L * 0.5)))
        c.stroke(p, with: .color(Color.white.opacity(0.35 * alpha)), lineWidth: 0.5)
        var vein = Path()
        vein.move(to: CGPoint(x: 0, y: L * 0.45))
        vein.addLine(to: CGPoint(x: 0, y: -L * 0.42))
        c.stroke(vein, with: .color(Color(red: 0.36, green: 0.55, blue: 0.30).opacity(0.55 * alpha)), lineWidth: 0.5)
    }

    static func maplePath(length L: CGFloat) -> Path {
        let pts: [(CGFloat, CGFloat)] = [
            (0.00, -0.50), (0.10, -0.30), (0.30, -0.36), (0.22, -0.16),
            (0.46, -0.08), (0.28, 0.04), (0.34, 0.20), (0.10, 0.14),
            (0.06, 0.30), (0.00, 0.26), (-0.06, 0.30), (-0.10, 0.14),
            (-0.34, 0.20), (-0.28, 0.04), (-0.46, -0.08), (-0.22, -0.16),
            (-0.30, -0.36), (-0.10, -0.30)
        ]
        var p = Path()
        p.move(to: CGPoint(x: pts[0].0 * L, y: pts[0].1 * L))
        for q in pts.dropFirst() { p.addLine(to: CGPoint(x: q.0 * L, y: q.1 * L)) }
        p.closeSubpath()
        return p
    }

    static func drawMaple(_ c: inout GraphicsContext, length L: CGFloat, base: Color, tip: Color, alpha: Double) {
        var stem = Path()
        stem.move(to: CGPoint(x: 0, y: L * 0.24))
        stem.addQuadCurve(to: CGPoint(x: L * 0.04, y: L * 0.52), control: CGPoint(x: -L * 0.02, y: L * 0.4))
        c.stroke(stem, with: .color(Color(red: 0.55, green: 0.32, blue: 0.18).opacity(0.8 * alpha)), lineWidth: 0.9)
        let path = maplePath(length: L)
        c.fill(path, with: .linearGradient(Gradient(colors: [tip.opacity(alpha), base.opacity(alpha)]),
                                           startPoint: CGPoint(x: 0, y: -L * 0.5), endPoint: CGPoint(x: 0, y: L * 0.3)))
        c.stroke(path, with: .color(base.opacity(0.9 * alpha)), lineWidth: 0.5)
        var vein = Path()
        vein.move(to: CGPoint(x: 0, y: L * 0.24))
        vein.addLine(to: CGPoint(x: 0, y: -L * 0.42))
        c.stroke(vein, with: .color(Color.white.opacity(0.35 * alpha)), lineWidth: 0.5)
    }

    static func drawSnowflake(_ c: inout GraphicsContext, radius R: CGFloat, alpha: Double) {
        c.fill(Path(ellipseIn: CGRect(x: -R * 1.25, y: -R * 1.25, width: R * 2.5, height: R * 2.5)),
               with: .color(Color(red: 0.55, green: 0.70, blue: 0.92).opacity(0.38 * alpha)))
        var p = Path()
        for i in 0..<6 {
            let a = CGFloat(i) * .pi / 3
            let dx = cos(a), dy = sin(a)
            p.move(to: .zero)
            p.addLine(to: CGPoint(x: dx * R, y: dy * R))
            for (fr, len) in [(CGFloat(0.55), CGFloat(0.32)), (CGFloat(0.8), CGFloat(0.22))] {
                let bx = dx * R * fr, by = dy * R * fr
                for s in [CGFloat(1), CGFloat(-1)] {
                    let ba = a + s * .pi / 4
                    p.move(to: CGPoint(x: bx, y: by))
                    p.addLine(to: CGPoint(x: bx + cos(ba) * R * len, y: by + sin(ba) * R * len))
                }
            }
        }
        c.stroke(p, with: .color(Color(red: 0.36, green: 0.55, blue: 0.84).opacity(0.85 * alpha)), style: StrokeStyle(lineWidth: max(2.0, R * 0.36), lineCap: .round))
        c.stroke(p, with: .color(Color.white.opacity(0.98 * alpha)), style: StrokeStyle(lineWidth: max(1.0, R * 0.20), lineCap: .round))
        c.stroke(p, with: .color(Color(red: 0.66, green: 0.78, blue: 0.95).opacity(0.55 * alpha)), style: StrokeStyle(lineWidth: max(0.4, R * 0.07), lineCap: .round))
    }

    static func heartPath(size s: CGFloat) -> Path {
        var p = Path()
        let n = 40
        for i in 0...n {
            let t = Double(i) / Double(n) * tau
            let x = 16 * pow(sin(t), 3)
            let y = -(13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t))
            let pt = CGPoint(x: CGFloat(x) * s / 16, y: CGFloat(y) * s / 16)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }

    static func drawHeart(_ c: inout GraphicsContext, size s: CGFloat, color: Color, alpha: Double) {
        let p = heartPath(size: s)
        c.fill(p, with: .linearGradient(Gradient(colors: [color.opacity(alpha), Color(red: 1.0, green: 0.72, blue: 0.82).opacity(alpha)]),
                                        startPoint: CGPoint(x: 0, y: -s), endPoint: CGPoint(x: 0, y: s)))
        c.stroke(p, with: .color(Color.white.opacity(0.7 * alpha)), lineWidth: 0.7)
    }

    static func starPath(radius R: CGFloat, ratio: CGFloat = 0.46) -> Path {
        var p = Path()
        for k in 0..<10 {
            let a = CGFloat(k) * .pi / 5 - .pi / 2
            let r = k % 2 == 0 ? R : R * ratio
            let pt = CGPoint(x: cos(a) * r, y: sin(a) * r)
            if k == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }

    static func drawStar(_ c: inout GraphicsContext, radius R: CGFloat, color: Color, alpha: Double) {
        let p = starPath(radius: R)
        c.fill(p, with: .color(color.opacity(alpha)))
        c.stroke(p, with: .color(Color.white.opacity(0.75 * alpha)), lineWidth: 0.6)
    }

    /// Four-point light spark.
    static func drawSpark(_ c: inout GraphicsContext, radius R: CGFloat, alpha: Double) {
        c.fill(Path(ellipseIn: CGRect(x: -R * 1.8, y: -R * 1.8, width: R * 3.6, height: R * 3.6)),
               with: .color(Color(red: 1.0, green: 0.90, blue: 0.60).opacity(0.25 * alpha)))
        c.fill(starPath(radius: R * 1.4, ratio: 0.28), with: .color(Color.white.opacity(0.95 * alpha)))
    }

    static func drawMotes(_ ctx: inout GraphicsContext, size: CGSize, u: Double, color: Color, strength: Double, rising: Bool) {
        let w = Double(size.width), h = Double(size.height)
        for m in motes {
            let tw = 0.5 + 0.5 * sin(tau * Double(m.cycles) * u + m.phase)
            let a = (0.15 + 0.7 * tw * tw) * strength
            let dir = rising ? -1.0 : 1.0
            let q = frac(m.y + dir * Double(m.rise) * u)
            let edge = min(1.0, min(q / 0.06, (1 - q) / 0.06))
            let y = q * h
            let x = m.x * w + sin(tau * 2 * u + m.phase) * 8
            let r = CGFloat(m.r * (0.8 + 0.35 * tw))
            let cx = CGFloat(x), cy = CGFloat(y)
            let aa = a * max(0, edge)
            ctx.fill(Path(ellipseIn: CGRect(x: cx - r * 2.6, y: cy - r * 2.6, width: r * 5.2, height: r * 5.2)), with: .color(color.opacity(0.18 * aa)))
            ctx.fill(Path(ellipseIn: CGRect(x: cx - r * 1.4, y: cy - r * 1.4, width: r * 2.8, height: r * 2.8)), with: .color(color.opacity(0.32 * aa)))
            ctx.fill(Path(ellipseIn: CGRect(x: cx - r * 0.6, y: cy - r * 0.6, width: r * 1.2, height: r * 1.2)), with: .color(Color.white.opacity(0.9 * aa)))
        }
    }
}
