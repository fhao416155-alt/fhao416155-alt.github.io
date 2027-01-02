import SwiftUI
import UIKit

/// Fixed screen-size labels for the zoomed interactive map.
enum PrefectureMapLabels {
    static let threshold: CGFloat = 1.6
    static let fontSize: CGFloat = 12

    // Interior points of the main island avoid putting labels in bays or neighboring prefectures.
    static let anchors: [String: CGPoint] = [
        "JP-01": CGPoint(x: 786.6, y: 185.3),
        "JP-02": CGPoint(x: 662.5, y: 371.4),
        "JP-03": CGPoint(x: 709.1, y: 451.0),
        "JP-04": CGPoint(x: 685.8, y: 512.1),
        "JP-05": CGPoint(x: 658.0, y: 412.3),
        "JP-06": CGPoint(x: 642.1, y: 511.4),
        "JP-07": CGPoint(x: 664.2, y: 590.7),
        "JP-08": CGPoint(x: 648.1, y: 677.2),
        "JP-09": CGPoint(x: 627.1, y: 636.7),
        "JP-10": CGPoint(x: 580.6, y: 650.9),
        "JP-11": CGPoint(x: 596.1, y: 682.6),
        "JP-12": CGPoint(x: 643.3, y: 731.4),
        "JP-13": CGPoint(x: 592.1, y: 702.2),
        "JP-14": CGPoint(x: 596.1, y: 722.6),
        "JP-15": CGPoint(x: 572.2, y: 604.2),
        "JP-16": CGPoint(x: 500.0, y: 642.0),
        "JP-17": CGPoint(x: 449.8, y: 664.0),
        "JP-18": CGPoint(x: 433.0, y: 688.4),
        "JP-19": CGPoint(x: 567.0, y: 711.6),
        "JP-20": CGPoint(x: 531.1, y: 671.0),
        "JP-21": CGPoint(x: 479.8, y: 683.7),
        "JP-22": CGPoint(x: 530.8, y: 751.2),
        "JP-23": CGPoint(x: 490.5, y: 751.6),
        "JP-24": CGPoint(x: 443.4, y: 790.2),
        "JP-25": CGPoint(x: 425.8, y: 743.8),
        "JP-26": CGPoint(x: 398.2, y: 740.9),
        "JP-27": CGPoint(x: 396.7, y: 766.8),
        "JP-28": CGPoint(x: 351.4, y: 749.3),
        "JP-29": CGPoint(x: 412.4, y: 787.7),
        "JP-30": CGPoint(x: 386.0, y: 824.3),
        "JP-31": CGPoint(x: 325.2, y: 726.1),
        "JP-32": CGPoint(x: 253.0, y: 733.0),
        "JP-33": CGPoint(x: 300.1, y: 758.4),
        "JP-34": CGPoint(x: 258.1, y: 773.4),
        "JP-35": CGPoint(x: 176.8, y: 804.1),
        "JP-36": CGPoint(x: 328.6, y: 827.4),
        "JP-37": CGPoint(x: 310.5, y: 804.7),
        "JP-38": CGPoint(x: 250.9, y: 840.1),
        "JP-39": CGPoint(x: 276.1, y: 844.8),
        "JP-40": CGPoint(x: 132.8, y: 845.3),
        "JP-41": CGPoint(x: 98.4, y: 866.5),
        "JP-42": CGPoint(x: 96.5, y: 893.2),
        "JP-43": CGPoint(x: 142.9, y: 902.8),
        "JP-44": CGPoint(x: 176.9, y: 884.4),
        "JP-45": CGPoint(x: 167.9, y: 921.3),
        "JP-46": CGPoint(x: 122.7, y: 960.7),
    ]

    static let priority: [String] = ["JP-47", "JP-01", "JP-03", "JP-07", "JP-20", "JP-05", "JP-15", "JP-21", "JP-02", "JP-06", "JP-34", "JP-22", "JP-28", "JP-04", "JP-45", "JP-39", "JP-33", "JP-09", "JP-10", "JP-46", "JP-32", "JP-43", "JP-44", "JP-08", "JP-35", "JP-24", "JP-38", "JP-23", "JP-12", "JP-40", "JP-26", "JP-30", "JP-19", "JP-16", "JP-18", "JP-17", "JP-36", "JP-25", "JP-11", "JP-31", "JP-29", "JP-14", "JP-41", "JP-42", "JP-27", "JP-13", "JP-37"]

    struct Placement: Identifiable {
        let id: String
        let text: String
        let point: CGPoint
        let rect: CGRect
        var relocated: Bool = false
        var leaderFrom: CGPoint? = nil
    }

    private static let relocationOffsets: [CGPoint] = {
        var result: [CGPoint] = []
        let radii: [CGFloat] = [8, 14, 20, 27, 35, 44, 54, 65, 77, 90, 105]
        for radius in radii {
            for index in 0..<16 {
                let angle = CGFloat(index) * CGFloat.pi / 8
                result.append(CGPoint(x: cos(angle) * radius * 1.15, y: sin(angle) * radius))
            }
        }
        return result
    }()

    /// Point on the item's edge toward the label, so a leader starts outside the sticker.
    static func leaderEnd(from anchor: CGPoint, to rect: CGRect, item: CGRect) -> CGPoint {
        let target = leaderEnd(from: anchor, to: rect)
        let dx = target.x - anchor.x
        let dy = target.y - anchor.y
        let length = hypot(dx, dy)
        guard length > 0.01 else { return anchor }
        let half = item.width / 2 + 1
        let step = min(length, half / max(abs(dx), abs(dy)) * length)
        return CGPoint(x: anchor.x + dx / length * step, y: anchor.y + dy / length * step)
    }

    static func leaderEnd(from anchor: CGPoint, to rect: CGRect) -> CGPoint {
        CGPoint(x: min(max(anchor.x, rect.minX), rect.maxX),
                y: min(max(anchor.y, rect.minY), rect.maxY))
    }

    static func segmentCrosses(_ start: CGPoint, _ end: CGPoint, _ rect: CGRect, inset: CGFloat = -1.5) -> Bool {
        let area = rect.insetBy(dx: inset, dy: inset)
        if area.contains(start) || area.contains(end) { return true }
        let dx = end.x - start.x
        let dy = end.y - start.y
        var tMin: CGFloat = 0
        var tMax: CGFloat = 1
        let checks: [(CGFloat, CGFloat)] = [
            (-dx, start.x - area.minX),
            (dx, area.maxX - start.x),
            (-dy, start.y - area.minY),
            (dy, area.maxY - start.y),
        ]
        for (p, q) in checks {
            if abs(p) < 1e-6 {
                if q < 0 { return false }
            } else {
                let r = q / p
                if p < 0 {
                    if r > tMax { return false }
                    if r > tMin { tMin = r }
                } else {
                    if r < tMin { return false }
                    if r < tMax { tMax = r }
                }
            }
        }
        return tMin <= tMax
    }

    static func segmentsIntersect(_ a1: CGPoint, _ a2: CGPoint, _ b1: CGPoint, _ b2: CGPoint) -> Bool {
        func cross(_ o: CGPoint, _ p: CGPoint, _ q: CGPoint) -> CGFloat {
            (p.x - o.x) * (q.y - o.y) - (p.y - o.y) * (q.x - o.x)
        }
        func onSeg(_ p: CGPoint, _ q: CGPoint, _ r: CGPoint) -> Bool {
            q.x <= max(p.x, r.x) + 0.01 && q.x >= min(p.x, r.x) - 0.01 &&
            q.y <= max(p.y, r.y) + 0.01 && q.y >= min(p.y, r.y) - 0.01
        }
        let d1 = cross(a1, a2, b1)
        let d2 = cross(a1, a2, b2)
        let d3 = cross(b1, b2, a1)
        let d4 = cross(b1, b2, a2)
        if ((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) && ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0)) {
            return true
        }
        if abs(d1) < 1e-4 && onSeg(a1, b1, a2) { return true }
        if abs(d2) < 1e-4 && onSeg(a1, b2, a2) { return true }
        if abs(d3) < 1e-4 && onSeg(b1, a1, b2) { return true }
        if abs(d4) < 1e-4 && onSeg(b1, a2, b2) { return true }
        return false
    }

    static let font: UIFont = {
        let base = UIFont.systemFont(ofSize: fontSize, weight: .bold)
        if let descriptor = base.fontDescriptor.withDesign(.rounded) {
            return UIFont(descriptor: descriptor, size: fontSize)
        }
        return base
    }()

    private static let tight: Set<String> = [
        "JP-11", "JP-26", "JP-27", "JP-29", "JP-37", "JP-41", "JP-42"
    ]
    private static let smallest: Set<String> = ["JP-13", "JP-14"]

    static func minimumZoom(for code: String) -> CGFloat {
        if smallest.contains(code) { return 2.35 }
        if tight.contains(code) { return 2.0 }
        if code == "JP-01" || code == "JP-47" { return threshold }
        return threshold
    }

    static func placements(shapes: [PrefectureShape], viewport: MapViewport, itemCodes: Set<String> = []) -> [Placement] {
        guard viewport.zoom >= threshold - 0.001 else { return [] }
        let size = viewport.viewSize
        let bounds = CGRect(origin: .zero, size: size).insetBy(dx: 5, dy: 5)
        let controls = CGRect(x: size.width - 45, y: size.height - 85, width: 45, height: 85)
        let available = Set(shapes.map(\.id))
        var placed: [Placement] = []
        var visible: [Placement] = []
        var deferred: [Placement] = []
        var anchorPoints: [String: CGPoint] = [:]

        // Collected items use their collision-free layout; their own name sits close by,
        // and other names (and leader lines) keep clear of every item and every other leader.
        var items: [String: CGRect] = [:]
        var itemCenters: [String: CGPoint] = [:]
        for placement in MapItemMarker.layout(shapes: shapes, collectedCodes: itemCodes, viewport: viewport) {
            items[placement.id] = placement.rect
            itemCenters[placement.id] = placement.center
        }
        func hitsItem(_ rect: CGRect, except own: String? = nil) -> Bool {
            let padded = rect.insetBy(dx: -1.5, dy: -1.5)
            return items.contains { $0.key != own && $0.value.intersects(padded) }
        }

        for code in priority where available.contains(code) {
            guard viewport.zoom >= minimumZoom(for: code) - 0.001,
                  let prefecture = PrefectureCatalog.prefecture(code: code) else { continue }
            let text = prefecture.shortName
            let measured = (text as NSString).size(withAttributes: [.font: font])
            let width = ceil(measured.width) + 5
            let height = ceil(max(measured.height, font.lineHeight)) + 4

            var point: CGPoint
            if code == "JP-47" {
                let inset = SVGMapParser.okinawaInset.applying(viewport.transform)
                point = CGPoint(x: inset.minX + 8 + width / 2, y: inset.minY + 6 + height / 2)
            } else if let anchor = anchors[code] {
                point = viewport.viewPoint(from: anchor)
            } else {
                continue
            }

            if let itemCenter = itemCenters[code], code != "JP-47" {
                point = itemCenter
            }
            anchorPoints[code] = point
            if let item = items[code], code != "JP-47" {
                point.y = item.maxY + 2 + height / 2
            }
            let rect = CGRect(x: point.x - width / 2, y: point.y - height / 2, width: width, height: height)
            let placement = Placement(id: code, text: text, point: point, rect: rect)
            if placed.contains(where: { $0.rect.intersects(rect) }) || hitsItem(rect, except: code) {
                if code != "JP-47" && (bounds.contains(point)
                    || (!items.isEmpty && bounds.contains(anchorPoints[code] ?? point))) {
                    deferred.append(placement)
                }
                continue
            }
            placed.append(placement)

            // Keep names whole: nudge slightly inward near an edge, otherwise hide until panned into view.
            var visiblePlacement = placement
            var visibleRect = rect
            if code != "JP-47" {
                var dx: CGFloat = 0
                var dy: CGFloat = 0
                if visibleRect.minX < bounds.minX { dx = bounds.minX - visibleRect.minX }
                else if visibleRect.maxX > bounds.maxX { dx = bounds.maxX - visibleRect.maxX }
                if visibleRect.minY < bounds.minY { dy = bounds.minY - visibleRect.minY }
                else if visibleRect.maxY > bounds.maxY { dy = bounds.maxY - visibleRect.maxY }
                if abs(dx) > 10 || abs(dy) > 8 || !bounds.contains(point) {
                    // A name moved below its item may be pushed past the map edge; keep it for relocation.
                    if !items.isEmpty, code != "JP-47", let anchor = anchorPoints[code], bounds.contains(anchor) {
                        deferred.append(placement)
                    }
                    continue
                }
                if dx != 0 || dy != 0 {
                    visibleRect = rect.offsetBy(dx: dx, dy: dy)
                    let conflicts = placed.dropLast().contains(where: { $0.rect.insetBy(dx: -2, dy: -2).intersects(visibleRect) })
                    if conflicts || hitsItem(visibleRect, except: code) {
                        if !items.isEmpty { deferred.append(placement) }
                        continue
                    }
                    visiblePlacement = Placement(
                        id: code, text: text,
                        point: CGPoint(x: point.x + dx, y: point.y + dy),
                        rect: visibleRect
                    )
                    placed[placed.count - 1] = visiblePlacement
                }
            }
            guard bounds.insetBy(dx: -0.01, dy: -0.01).contains(visibleRect), !controls.intersects(visibleRect) else {
                if !items.isEmpty, code != "JP-47", let anchor = anchorPoints[code], bounds.contains(anchor) {
                    deferred.append(placement)
                }
                continue
            }
            if code == "JP-47" {
                let inset = SVGMapParser.okinawaInset.applying(viewport.transform)
                guard inset.contains(visibleRect) else { continue }
            }
            visible.append(visiblePlacement)
        }
        // Keep the original positions where possible, then place crowded names close to their prefecture/item
        // with leader lines that never cross another item, label, or leader line.
        if (viewport.zoom >= 2 - 0.001 || (!items.isEmpty && viewport.zoom >= threshold - 0.001)) && !deferred.isEmpty {
            var paths: [String: Path] = [:]
            for shape in shapes { paths[shape.id] = shape.path }
            let maxDistance = min(105, 42 + max(0, viewport.zoom - 2) * 24)
            let fallbackDistance = min(115, maxDistance + 36)
            let inset = SVGMapParser.okinawaInset.applying(viewport.transform)

            func leaderSegment(for label: Placement) -> (CGPoint, CGPoint)? {
                guard let anchor = label.leaderFrom else { return nil }
                let start = items[label.id].map { leaderEnd(from: anchor, to: label.rect, item: $0) } ?? anchor
                let end = leaderEnd(from: anchor, to: label.rect)
                return (start, end)
            }

            func placeDeferred(_ list: [Placement], allowSoftCrossings: Bool) {
                let limit = allowSoftCrossings ? fallbackDistance : maxDistance
                for item in list {
                    if visible.contains(where: { $0.id == item.id }) { continue }
                    let anchor = anchorPoints[item.id] ?? item.point
                    let ownItem = items[item.id]
                    var best: Placement? = nil
                    var bestScore = CGFloat.greatestFiniteMagnitude
                    let width = item.rect.width
                    let height = item.rect.height

                    for offset in relocationOffsets {
                        let distance = hypot(offset.x / 1.15, offset.y)
                        if distance > limit || distance >= bestScore { break }
                        // Search around the prefecture/item anchor so labels sit close in any direction (up/down/left/right).
                        let point = CGPoint(x: anchor.x + offset.x, y: anchor.y + offset.y)
                        let rect = CGRect(x: point.x - width / 2, y: point.y - height / 2,
                                          width: width, height: height)
                        guard bounds.contains(rect), !controls.intersects(rect), !inset.intersects(rect) else { continue }
                        let padded = rect.insetBy(dx: -2, dy: -2)
                        if visible.contains(where: { $0.rect.intersects(padded) }) { continue }
                        if hitsItem(rect, except: item.id) { continue }
                        if let ownItem, rect.insetBy(dx: -1.5, dy: -1.5).intersects(ownItem) { continue }

                        let own = paths[item.id]?.contains(viewport.viewBoxPoint(from: point)) ?? false
                        var score = distance + (own ? 0 : 12)
                        if score >= bestScore { continue }

                        var leaderBlocked = false
                        if !own {
                            let start = ownItem.map { leaderEnd(from: anchor, to: rect, item: $0) } ?? anchor
                            let end = leaderEnd(from: anchor, to: rect)
                            // 1. Leader must not pass through any other item.
                            let hitsOtherItem = items.contains { key, otherRect in
                                key != item.id && segmentCrosses(start, end, otherRect, inset: -2.0)
                            }
                            if hitsOtherItem {
                                if !allowSoftCrossings { continue }
                                score += 180
                                leaderBlocked = true
                            }
                            // 2. Leader must not pass through any existing label.
                            if visible.contains(where: { segmentCrosses(start, end, $0.rect, inset: -1.5) }) {
                                if !allowSoftCrossings { continue }
                                score += 140
                                leaderBlocked = true
                            }
                            // 3. Leader must not cross any existing leader line.
                            if visible.contains(where: { other in
                                guard let seg = leaderSegment(for: other) else { return false }
                                return segmentsIntersect(start, end, seg.0, seg.1)
                            }) {
                                if !allowSoftCrossings { continue }
                                score += 160
                                leaderBlocked = true
                            }
                        }
                        // 4. Candidate label rect must not sit on top of any existing leader line.
                        let coversExistingLeader = visible.contains(where: { other in
                            guard let seg = leaderSegment(for: other) else { return false }
                            return segmentCrosses(seg.0, seg.1, padded, inset: -1.0)
                        })
                        if coversExistingLeader {
                            if !allowSoftCrossings { continue }
                            score += 120
                        }
                        if leaderBlocked && score >= bestScore { continue }

                        for other in deferred where other.id != item.id {
                            let otherAnchor = anchorPoints[other.id] ?? other.point
                            if rect.contains(otherAnchor) { score += 10 }
                        }
                        if score < bestScore {
                            bestScore = score
                            best = Placement(id: item.id, text: item.text, point: point, rect: rect,
                                             relocated: true, leaderFrom: own ? nil : anchor)
                        }
                    }
                    if let best = best { visible.append(best) }
                }
            }

            placeDeferred(deferred, allowSoftCrossings: false)
            if !items.isEmpty {
                placeDeferred(deferred, allowSoftCrossings: true)
            }
        }
        return visible
    }
}

struct PrefectureMapLabelLayer: View {
    let shapes: [PrefectureShape]
    let viewport: MapViewport
    var itemCodes: Set<String> = []

    private func itemRects() -> [String: CGRect] {
        var items: [String: CGRect] = [:]
        for placement in MapItemMarker.layout(shapes: shapes, collectedCodes: itemCodes, viewport: viewport) {
            items[placement.id] = placement.rect
        }
        return items
    }

    var body: some View {
        let labels = PrefectureMapLabels.placements(shapes: shapes, viewport: viewport, itemCodes: itemCodes)
        let items = itemRects()
        ZStack(alignment: .topLeading) {
            PrefectureLabelLeaders(labels: labels.filter { $0.leaderFrom != nil }, dots: false, items: items)
                .stroke(Color(red: 0.337, green: 0.212, blue: 0.137).opacity(0.75),
                        style: StrokeStyle(lineWidth: 1, lineCap: .round))
                .accessibilityHidden(true)
            PrefectureLabelLeaders(labels: labels.filter { $0.leaderFrom != nil }, dots: true, items: items)
                .fill(Color(red: 0.337, green: 0.212, blue: 0.137).opacity(0.85))
                .accessibilityHidden(true)
            ForEach(labels) { label in
                PrefectureMapLabelView(text: label.text)
                    .opacity(Double(min(1, max(0, (viewport.zoom - 1.5) / 0.2))))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(label.text))
                    .accessibilityIdentifier(label.relocated ? "map.label.\(label.id).relocated" : "map.label.\(label.id)")
                    .accessibilityAddTraits(.isStaticText)
                    .position(label.point)
            }
        }
        .frame(width: viewport.viewSize.width, height: viewport.viewSize.height)
        .allowsHitTesting(false)
    }
}

private struct PrefectureLabelLeaders: Shape {
    let labels: [PrefectureMapLabels.Placement]
    let dots: Bool
    var items: [String: CGRect] = [:]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for label in labels {
            guard let anchor = label.leaderFrom else { continue }
            let start = items[label.id].map { PrefectureMapLabels.leaderEnd(from: anchor, to: label.rect, item: $0) } ?? anchor
            if dots {
                if items[label.id] == nil {
                    path.addEllipse(in: CGRect(x: anchor.x - 1.5, y: anchor.y - 1.5, width: 3, height: 3))
                }
            } else {
                path.move(to: start)
                path.addLine(to: PrefectureMapLabels.leaderEnd(from: anchor, to: label.rect))
            }
        }
        return path
    }
}

private struct PrefectureMapLabelView: View {
    let text: String
    private let cream = Color(red: 1.0, green: 0.976, blue: 0.925)
    private let brown = Color(red: 0.337, green: 0.212, blue: 0.137)

    private var label: Text {
        Text(text)
            .font(.system(size: PrefectureMapLabels.fontSize, weight: .bold, design: .rounded))
    }

    var body: some View {
        label
            .foregroundColor(brown)
            .lineLimit(1)
            .fixedSize()
            .background {
                ZStack {
                    ForEach(0..<12, id: \.self) { index in
                        let angle = Double(index) * Double.pi / 6
                        label
                            .foregroundColor(cream)
                            .lineLimit(1)
                            .fixedSize()
                            .offset(
                                x: CGFloat(cos(angle)) * 1.35,
                                y: CGFloat(sin(angle)) * 1.35
                            )
                    }
                }
                .shadow(color: cream.opacity(0.95), radius: 1.2)
                .accessibilityHidden(true)
            }
    }
}
