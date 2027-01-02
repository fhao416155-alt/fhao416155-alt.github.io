import SwiftUI

/// Miniature ご当地アイテム drawn on collected prefectures of the map.
enum MapItemMarker {
    /// Smallest and largest on-screen size (points) of an item sticker.
    static let minSide: CGFloat = 11.5
    static let maxSide: CGFloat = 38
    /// Item size relative to the prefecture's characteristic size (square root of its main area).
    static let ratio: CGFloat = 0.56

    /// Square root of the main landmass area, in viewBox units.
    static let span: [String: CGFloat] = [
        "JP-01": 178.5, "JP-02": 62.0, "JP-03": 76.2, "JP-04": 52.3, "JP-05": 67.1,
        "JP-06": 59.3, "JP-07": 71.6, "JP-08": 46.6, "JP-09": 48.3, "JP-10": 48.3,
        "JP-11": 37.0, "JP-12": 43.1, "JP-13": 25.0, "JP-14": 29.9, "JP-15": 66.0,
        "JP-16": 39.7, "JP-17": 39.1, "JP-18": 39.3, "JP-19": 40.2, "JP-20": 70.5,
        "JP-21": 62.0, "JP-22": 52.9, "JP-23": 43.2, "JP-24": 45.1, "JP-25": 38.0,
        "JP-26": 41.2, "JP-27": 25.5, "JP-28": 52.6, "JP-29": 36.4, "JP-30": 40.5,
        "JP-31": 36.4, "JP-32": 47.8, "JP-33": 49.9, "JP-34": 53.9, "JP-35": 45.6,
        "JP-36": 38.7, "JP-37": 24.9, "JP-38": 43.7, "JP-39": 50.3, "JP-40": 41.8,
        "JP-41": 28.6, "JP-42": 27.3, "JP-43": 47.4, "JP-44": 47.1, "JP-45": 52.2,
        "JP-46": 48.2, "JP-47": 17.6,
    ]

    /// Gentle outward directional bias for dense clusters at default zoom so items fan cleanly toward open space.
    private static let fanBias: [String: CGPoint] = [
        "JP-08": CGPoint(x: 0.9, y: -0.2),  "JP-09": CGPoint(x: 0.2, y: -0.9),
        "JP-10": CGPoint(x: -0.8, y: -0.5), "JP-11": CGPoint(x: -0.3, y: -0.8),
        "JP-12": CGPoint(x: 0.9, y: 0.4),   "JP-13": CGPoint(x: 0.5, y: 0.2),
        "JP-14": CGPoint(x: 0.1, y: 0.95),  "JP-16": CGPoint(x: 0.3, y: -0.8),
        "JP-17": CGPoint(x: -0.7, y: -0.6), "JP-18": CGPoint(x: -0.8, y: 0.4),
        "JP-19": CGPoint(x: -0.9, y: 0.3),  "JP-24": CGPoint(x: 0.85, y: 0.5),
        "JP-25": CGPoint(x: 0.7, y: -0.6),  "JP-26": CGPoint(x: -0.5, y: -0.85),
        "JP-27": CGPoint(x: -0.85, y: 0.15),"JP-28": CGPoint(x: -0.7, y: -0.3),
        "JP-29": CGPoint(x: 0.35, y: 0.75), "JP-30": CGPoint(x: -0.3, y: 0.9),
        "JP-31": CGPoint(x: 0.1, y: -0.9),  "JP-33": CGPoint(x: 0.1, y: 0.3),
        "JP-36": CGPoint(x: 0.85, y: 0.35), "JP-37": CGPoint(x: 0.2, y: -0.9),
        "JP-38": CGPoint(x: -0.9, y: -0.15),"JP-39": CGPoint(x: 0.2, y: 0.9),
        "JP-40": CGPoint(x: 0.2, y: -0.8),  "JP-41": CGPoint(x: -0.85, y: -0.3),
        "JP-42": CGPoint(x: -0.85, y: 0.5), "JP-43": CGPoint(x: -0.2, y: 0.2),
        "JP-44": CGPoint(x: 0.85, y: -0.3), "JP-45": CGPoint(x: 0.75, y: 0.6),
        "JP-46": CGPoint(x: -0.2, y: 0.85),
    ]

    struct Placement: Identifiable {
        let id: String
        let asset: String
        let anchor: CGPoint
        let center: CGPoint
        let side: CGFloat

        var rect: CGRect {
            CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side)
        }

        var needsLeader: Bool {
            hypot(center.x - anchor.x, center.y - anchor.y) > side * 0.48
        }
    }

    /// The item image used by the collected item row, when the prefecture has one.
    static func asset(for code: String) -> String? {
        PrefectureCatalog.prefecture(code: code)?.souvenirAsset
    }

    /// Label point of the prefecture (Okinawa uses the centre of its enlarged islands).
    static func anchor(for shape: PrefectureShape) -> CGPoint {
        if shape.id != "JP-47", let anchor = PrefectureMapLabels.anchors[shape.id] {
            return anchor
        }
        return CGPoint(x: shape.boundingBox.midX, y: shape.boundingBox.midY)
    }

    static func side(for code: String, viewport: MapViewport) -> CGFloat {
        let scale = viewport.transform.a
        let characteristic = (span[code] ?? 40) * scale
        return min(maxSide, max(minSide, characteristic * ratio))
    }

    static func side(for shape: PrefectureShape, viewport: MapViewport) -> CGFloat {
        side(for: shape.id, viewport: viewport)
    }

    /// Screen rect occupied by the item of a collected prefecture, if it has an item image.
    static func rect(for shape: PrefectureShape, viewport: MapViewport) -> CGRect? {
        guard asset(for: shape.id) != nil else { return nil }
        let center = viewport.viewPoint(from: anchor(for: shape))
        let side = side(for: shape, viewport: viewport)
        return CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side)
    }

    /// Collision-free layout for all collected items so no two stickers overlap at default or zoomed views.
    static func layout(shapes: [PrefectureShape], collectedCodes: Set<String>, viewport: MapViewport) -> [Placement] {
        struct Node {
            let id: String
            let asset: String
            let anchor: CGPoint
            var x: CGFloat
            var y: CGFloat
            let side: CGFloat
        }

        let eligible = shapes
            .filter { collectedCodes.contains($0.id) && asset(for: $0.id) != nil }
            .sorted { $0.id < $1.id }

        let lowZoom = viewport.zoom < 1.5
        var nodes: [Node] = eligible.compactMap { shape in
            guard let assetName = asset(for: shape.id) else { return nil }
            let a = viewport.viewPoint(from: anchor(for: shape))
            let s = side(for: shape, viewport: viewport)
            let bias = lowZoom ? (fanBias[shape.id] ?? .zero) : .zero
            return Node(id: shape.id, asset: assetName, anchor: a, x: a.x + bias.x * 0.6, y: a.y + bias.y * 0.6, side: s)
        }

        let pad: CGFloat = 1.0
        let spring: CGFloat = 0.08
        let maxDrift: CGFloat = lowZoom ? 20 : 14
        let viewW = viewport.viewSize.width
        let viewH = viewport.viewSize.height

        for iter in 0..<50 {
            var anyOverlap = false
            for i in 0..<nodes.count {
                for j in (i + 1)..<nodes.count {
                    if nodes[i].id == "JP-47" || nodes[j].id == "JP-47" { continue }
                    let req = (nodes[i].side + nodes[j].side) / 2 + pad
                    var dx = nodes[j].x - nodes[i].x
                    var dy = nodes[j].y - nodes[i].y
                    let ox = req - abs(dx)
                    let oy = req - abs(dy)
                    if ox > 0 && oy > 0 {
                        anyOverlap = true
                        let dist = hypot(dx, dy)
                        if dist < 0.01 { dx = 1; dy = 0.5 }
                        let push = min(ox, oy) * 0.55 + 0.15
                        var ux: CGFloat
                        var uy: CGFloat
                        if ox < oy {
                            ux = dx >= 0 ? 1 : -1
                            uy = (dy / max(dist, 1)) * 0.25
                        } else {
                            ux = (dx / max(dist, 1)) * 0.25
                            uy = dy >= 0 ? 1 : -1
                        }
                        let ul = max(hypot(ux, uy), 0.001)
                        ux /= ul; uy /= ul
                        let wa: CGFloat = nodes[i].side > 25 ? 0.25 : 0.5
                        let wb: CGFloat = nodes[j].side > 25 ? 0.25 : 0.5
                        let wsum = wa + wb
                        nodes[i].x -= ux * push * (wa / wsum) * 2
                        nodes[i].y -= uy * push * (wa / wsum) * 2
                        nodes[j].x += ux * push * (wb / wsum) * 2
                        nodes[j].y += uy * push * (wb / wsum) * 2
                    }
                }
            }
            if iter < 38 {
                for i in 0..<nodes.count where nodes[i].id != "JP-47" {
                    let bias = lowZoom ? (fanBias[nodes[i].id] ?? .zero) : .zero
                    let tx = nodes[i].anchor.x + bias.x * 1.5
                    let ty = nodes[i].anchor.y + bias.y * 1.5
                    nodes[i].x += (tx - nodes[i].x) * spring
                    nodes[i].y += (ty - nodes[i].y) * spring
                    let ddx = nodes[i].x - nodes[i].anchor.x
                    let ddy = nodes[i].y - nodes[i].anchor.y
                    let dd = hypot(ddx, ddy)
                    if dd > maxDrift {
                        nodes[i].x = nodes[i].anchor.x + (ddx / dd) * maxDrift
                        nodes[i].y = nodes[i].anchor.y + (ddy / dd) * maxDrift
                    }
                }
            }
            if viewport.zoom <= 1.01 && viewW > 0 && viewH > 0 {
                for i in 0..<nodes.count {
                    let half = nodes[i].side / 2 + 2
                    nodes[i].x = max(half, min(viewW - half, nodes[i].x))
                    nodes[i].y = max(half, min(viewH - half, nodes[i].y))
                }
            }
            if !anyOverlap && iter > 10 { break }
        }

        return nodes.map {
            Placement(id: $0.id, asset: $0.asset, anchor: $0.anchor, center: CGPoint(x: $0.x, y: $0.y), side: $0.side)
        }
    }
}

struct MapItemMarkerView: View {
    let asset: String
    let side: CGFloat

    var body: some View {
        StickerGlyph(name: asset)
            .frame(width: side, height: side)
            // Thin white sticker edge so the item reads on the highlighted prefecture.
            .shadow(color: .white.opacity(0.95), radius: 0.6)
            .shadow(color: .white.opacity(0.85), radius: 1.1)
            .shadow(color: Color(red: 0.35, green: 0.22, blue: 0.14).opacity(0.28), radius: 1.4, x: 0, y: 1)
    }
}
