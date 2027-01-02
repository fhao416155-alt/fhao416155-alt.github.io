import SwiftUI

/// Miniature ご当地アイテム drawn on collected prefectures of the map.
enum MapItemMarker {
    /// Smallest and largest on-screen size (points) of an item sticker.
    static let minSide: CGFloat = 15
    static let maxSide: CGFloat = 40
    /// Item size relative to the prefecture's characteristic size (square root of its main area).
    static let ratio: CGFloat = 0.62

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
