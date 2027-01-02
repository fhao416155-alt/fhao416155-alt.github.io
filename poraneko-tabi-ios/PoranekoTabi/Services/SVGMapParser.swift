import Foundation
import SwiftUI

struct PrefectureShape: Identifiable {
    var id: String
    var nameJA: String
    var path: Path
    var boundingBox: CGRect
}

enum SVGMapParser {
    static let viewBox = CGRect(x: 0, y: 0, width: 1000, height: 1100)
    /// Tight bounding rect of all 47 prefectures + Okinawa inset, removing excess outer whitespace.
    static let contentRect = CGRect(x: 15, y: 44, width: 979, height: 1024)
    /// Dashed Okinawa inset drawn in the artist SVG, in viewBox coordinates.
    static let okinawaInset = CGRect(x: 46, y: 72, width: 240, height: 205)

    static func load(bundle: Bundle = .main) -> [PrefectureShape] {
        guard let url = bundle.url(forResource: "japan_47_prefectures", withExtension: "svg")
            ?? bundle.url(forResource: "japan_47_prefectures", withExtension: "svg", subdirectory: "Resources"),
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            return []
        }
        return parse(svg: text)
    }

    static func parse(svg: String) -> [PrefectureShape] {
        guard let expression = try? NSRegularExpression(
            pattern: #"<path\s+id="(JP-\d+)"\s+data-name-ja="([^"]*)"\s+d="([^"]*)""#,
            options: []
        ) else {
            return []
        }
        let range = NSRange(svg.startIndex..., in: svg)
        return expression.matches(in: svg, options: [], range: range).compactMap { match in
            guard let idRange = Range(match.range(at: 1), in: svg),
                  let nameRange = Range(match.range(at: 2), in: svg),
                  let dRange = Range(match.range(at: 3), in: svg) else {
                return nil
            }
            let id = String(svg[idRange])
            var parsedPath = path(from: String(svg[dRange]))
            if id == "JP-47" {
                // Slightly enlarge Okinawa islands inside the inset box for visibility & tap ease,
                // shifted down slightly to leave the top-left corner clear for the trilingual label.
                let box = parsedPath.boundingRect
                let cx = box.midX
                let cy = box.midY
                let scale: CGFloat = 1.24
                let dy: CGFloat = 14
                let transform = CGAffineTransform(translationX: cx, y: cy + dy)
                    .scaledBy(x: scale, y: scale)
                    .translatedBy(x: -cx, y: -cy)
                parsedPath = parsedPath.applying(transform)
            }
            return PrefectureShape(
                id: id,
                nameJA: String(svg[nameRange]),
                path: parsedPath,
                boundingBox: parsedPath.boundingRect
            )
        }
    }

    /// Parses absolute and relative M/L/H/V/Z commands. The artist file uses absolute M/L/Z.
    static func path(from d: String) -> Path {
        var path = Path()
        let chars = Array(d)
        var index = 0
        var command: Character = " "

        func peek() -> Character? {
            index < chars.count ? chars[index] : nil
        }

        func skipSeparators() {
            while let character = peek(), character == " " || character == "," || character == "\n" || character == "\r" || character == "\t" {
                index += 1
            }
        }

        func readNumber() -> Double? {
            skipSeparators()
            guard index < chars.count else { return nil }
            let start = index
            if chars[index] == "-" || chars[index] == "+" {
                index += 1
            }
            var sawDigit = false
            var sawDot = false
            while index < chars.count {
                let character = chars[index]
                if character.isNumber {
                    sawDigit = true
                    index += 1
                } else if character == "." && !sawDot {
                    sawDot = true
                    index += 1
                } else {
                    break
                }
            }
            guard sawDigit, start < index else { return nil }
            return Double(String(chars[start..<index]))
        }

        while index < chars.count {
            skipSeparators()
            guard index < chars.count else { break }
            let character = chars[index]
            if character.isLetter {
                command = character
                index += 1
                if command == "Z" || command == "z" {
                    path.closeSubpath()
                    continue
                }
            }
            switch command {
            case "M":
                guard let x = readNumber(), let y = readNumber() else { return path }
                path.move(to: CGPoint(x: x, y: y))
                command = "L"
            case "m":
                guard let x = readNumber(), let y = readNumber() else { return path }
                let origin = path.currentPoint ?? .zero
                path.move(to: CGPoint(x: origin.x + x, y: origin.y + y))
                command = "l"
            case "L":
                guard let x = readNumber(), let y = readNumber() else { return path }
                path.addLine(to: CGPoint(x: x, y: y))
            case "l":
                guard let x = readNumber(), let y = readNumber() else { return path }
                let origin = path.currentPoint ?? .zero
                path.addLine(to: CGPoint(x: origin.x + x, y: origin.y + y))
            case "H":
                guard let x = readNumber() else { return path }
                let origin = path.currentPoint ?? .zero
                path.addLine(to: CGPoint(x: x, y: origin.y))
            case "h":
                guard let x = readNumber() else { return path }
                let origin = path.currentPoint ?? .zero
                path.addLine(to: CGPoint(x: origin.x + x, y: origin.y))
            case "V":
                guard let y = readNumber() else { return path }
                let origin = path.currentPoint ?? .zero
                path.addLine(to: CGPoint(x: origin.x, y: y))
            case "v":
                guard let y = readNumber() else { return path }
                let origin = path.currentPoint ?? .zero
                path.addLine(to: CGPoint(x: origin.x, y: origin.y + y))
            default:
                index += 1
            }
        }
        return path
    }
}

struct MapViewport: Equatable {
    var viewSize: CGSize
    var zoom: CGFloat
    var pan: CGSize

    var transform: CGAffineTransform {
        let rect = SVGMapParser.contentRect
        let base = min(viewSize.width / rect.width, viewSize.height / rect.height)
        let scale = base * zoom
        let contentWidth = rect.width * scale
        let contentHeight = rect.height * scale
        let originX = (viewSize.width - contentWidth) / 2 - rect.minX * scale + pan.width
        let originY = (viewSize.height - contentHeight) / 2 - rect.minY * scale + pan.height
        return CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: originX, ty: originY)
    }

    func viewBoxPoint(from viewPoint: CGPoint) -> CGPoint {
        viewPoint.applying(transform.inverted())
    }

    func viewPoint(from viewBoxPoint: CGPoint) -> CGPoint {
        viewBoxPoint.applying(transform)
    }

    /// Clamps pan so the map stays framed inside the viewport and always recenters to .zero at zoom == 1.
    static func clampedPan(_ pan: CGSize, zoom: CGFloat, viewSize: CGSize) -> CGSize {
        guard zoom > 1.001, viewSize.width > 0, viewSize.height > 0 else { return .zero }
        let rect = SVGMapParser.contentRect
        let base = min(viewSize.width / rect.width, viewSize.height / rect.height)
        let contentW = rect.width * base * zoom
        let contentH = rect.height * base * zoom
        let maxX = max(0, (contentW - viewSize.width) / 2)
        let maxY = max(0, (contentH - viewSize.height) / 2)
        return CGSize(
            width: min(maxX, max(-maxX, pan.width)),
            height: min(maxY, max(-maxY, pan.height))
        )
    }
}
