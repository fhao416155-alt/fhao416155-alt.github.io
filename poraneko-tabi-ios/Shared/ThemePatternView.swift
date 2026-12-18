import SwiftUI

/// Subtle canvas patterns named by `themes.json` (`polka_dots`, `starfield`).
struct ThemePatternView: View {
    var pattern: ThemePattern
    var fallback: Color

    var body: some View {
        Canvas { context, size in
            switch pattern.type {
            case "polka_dots":
                drawPolka(in: &context, size: size)
            case "starfield":
                drawStars(in: &context, size: size)
            default:
                break
            }
        }
        .allowsHitTesting(false)
    }

    private var ink: Color {
        guard let token = pattern.color else { return fallback }
        let parsed = ThemeColorParser.parse(token)
        let color = Color(themeToken: token)
        return parsed.alpha >= 0.99 ? color.opacity(0.62) : color
    }

    private func drawPolka(in context: inout GraphicsContext, size: CGSize) {
        let step = CGFloat(pattern.size ?? 26)
        let radius = max(2.2, step * 0.1)
        var y = step * 0.5
        var row = 0
        while y < size.height + radius {
            var x = row.isMultiple(of: 2) ? step * 0.5 : step
            while x < size.width + radius {
                let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: rect), with: .color(ink))
                x += step
            }
            y += step
            row += 1
        }
    }

    private func drawStars(in context: inout GraphicsContext, size: CGSize) {
        for index in 0..<56 {
            let x = unit(index, salt: 3) * size.width
            let y = unit(index, salt: 11) * size.height
            let bright = index % 7 == 0
            let radius: CGFloat = bright ? 1.7 : 0.85
            let color = bright ? Color.white.opacity(0.55) : ink
            let rect = CGRect(x: x, y: y, width: radius * 2, height: radius * 2)
            context.fill(Path(ellipseIn: rect), with: .color(color))
        }
    }

    private func unit(_ index: Int, salt: Int) -> CGFloat {
        var value = UInt64(index &* 1103515245 &+ salt &* 12345 &+ 7919)
        value = value &* 1664525 &+ 1013904223
        return CGFloat(value % 10_000) / 10_000
    }
}
