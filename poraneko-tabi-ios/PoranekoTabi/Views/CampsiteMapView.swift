import CoreLocation
import SwiftUI

// MARK: - T-72 nearby tab: big illustrated Japan map with campsite markers and clusters

/// Places longitude/latitude on the app's illustrated prefecture map (JapanMapScreen SVG).
/// The main islands use one linear fit (mean error < 0.4 map units over the 46 prefecture centres);
/// Okinawa is drawn in its own inset, so it uses a separate fit.
enum CampMapProjection {
    static let okinawaInset = SVGMapParser.okinawaInset
    /// Map area shown by the campsite map: the illustrated map plus the southern islands added below Kyushu.
    static let contentRect = CGRect(x: 2, y: 44, width: 992, height: 1252)

    static func point(lon: Double, lat: Double, pref: String) -> CGPoint {
        if pref == "JP-47" {
            return CGPoint(x: 46.876710994182 * lon - 5742.235789011343,
                           y: -61.31369128615984 * lat + 1754.2679434847682)
        }
        return CGPoint(
            x: 54.148311959654464 * lon - 0.026557166903579253 * lat - 6944.473853403342,
            y: 0.06832844887606025 * lon - 67.18118751311333 * lat + 3095.041495789156
        )
    }
}

/// Small islands that have campsites but are not drawn on the illustrated map
/// (Yakushima, Amami islands, Niijima, Kozushima, Aguni, Zamami ...), in map units.
enum CampMapExtraIslands {
    struct Island: Decodable {
        var pref: String
        var pts: [[Double]]
    }

    static let paths: [Path] = {
        guard let url = Bundle.main.url(forResource: "camp_map_extra_islands", withExtension: "json")
            ?? Bundle.main.url(forResource: "camp_map_extra_islands", withExtension: "json", subdirectory: "Resources"),
              let data = try? Data(contentsOf: url),
              let islands = try? JSONDecoder().decode([Island].self, from: data) else { return [] }
        return islands.compactMap { island in
            guard island.pts.count >= 3 else { return nil }
            var p = Path()
            p.move(to: CGPoint(x: island.pts[0][0], y: island.pts[0][1]))
            for pt in island.pts.dropFirst() { p.addLine(to: CGPoint(x: pt[0], y: pt[1])) }
            p.closeSubpath()
            // Tiny islands get a minimum visible size.
            let b = p.boundingRect
            let minSide: CGFloat = 5
            if b.width < minSide || b.height < minSide {
                let sx = max(1, minSide / max(b.width, 0.1))
                let sy = max(1, minSide / max(b.height, 0.1))
                let t = CGAffineTransform(translationX: b.midX, y: b.midY).scaledBy(x: sx, y: sy).translatedBy(x: -b.midX, y: -b.midY)
                p = p.applying(t)
            }
            return p
        }
    }()
}

struct CampMapViewport: Equatable {
    var viewSize: CGSize
    var zoom: CGFloat
    var pan: CGSize

    var scale: CGFloat {
        let rect = CampMapProjection.contentRect
        return min(viewSize.width / rect.width, viewSize.height / rect.height) * zoom
    }

    var transform: CGAffineTransform {
        let rect = CampMapProjection.contentRect
        let s = scale
        let ox = (viewSize.width - rect.width * s) / 2 - rect.minX * s + pan.width
        let oy = (viewSize.height - rect.height * s) / 2 - rect.minY * s + pan.height
        return CGAffineTransform(a: s, b: 0, c: 0, d: s, tx: ox, ty: oy)
    }

    func viewPoint(_ mapPoint: CGPoint) -> CGPoint { mapPoint.applying(transform) }
}

struct CampMapMarker: Identifiable {
    var id: String
    var point: CGPoint
    var camps: [Campsite]
    var isCluster: Bool { camps.count > 1 }
}

enum CampMapClusterer {
    /// Grid clustering in screen points: nearby camps fall in the same cell and become one counted marker.
    static func markers(camps: [(Campsite, CGPoint)], viewport: CampMapViewport, cell: CGFloat = 46) -> [CampMapMarker] {
        var buckets: [Int: [(Campsite, CGPoint)]] = [:]
        let size = viewport.viewSize
        for (camp, mapPoint) in camps {
            let p = viewport.viewPoint(mapPoint)
            guard p.x > -cell, p.y > -cell, p.x < size.width + cell, p.y < size.height + cell else { continue }
            let key = Int(floor(p.x / cell)) &* 100_000 &+ Int(floor(p.y / cell))
            buckets[key, default: []].append((camp, p))
        }
        return buckets.values.map { items in
            let cx = items.map { $0.1.x }.reduce(0, +) / CGFloat(items.count)
            let cy = items.map { $0.1.y }.reduce(0, +) / CGFloat(items.count)
            let sorted = items.map { $0.0 }.sorted { $0.id < $1.id }
            let id = sorted.count == 1 ? "pin.\(sorted[0].id)" : "cluster.\(sorted.count).\(sorted[0].id)"
            return CampMapMarker(id: id, point: CGPoint(x: cx, y: cy), camps: sorted)
        }
        .sorted { $0.point.y < $1.point.y }
    }
}

struct CampsiteMapView: View {
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    var userLocation: CLLocation?
    var onOpen: (Campsite) -> Void

    @State private var shapes: [PrefectureShape] = []
    @State private var zoom: CGFloat = 1
    @State private var pan: CGSize = .zero
    @State private var gestureZoom: CGFloat?
    @State private var gesturePan: CGSize?
    @State private var anchor: Campsite?

    private let maxZoom: CGFloat = 40
    private static let campPoints: [(Campsite, CGPoint)] = CampsiteCatalog.all.map {
        ($0, CampMapProjection.point(lon: $0.lon, lat: $0.lat, pref: $0.pref))
    }

    private var ink: Color { theme.palette.textTitle }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let viewport = CampMapViewport(viewSize: size, zoom: zoom, pan: pan)
            let markers = CampMapClusterer.markers(camps: Self.campPoints, viewport: viewport)
            ZStack {
                Canvas { context, canvasSize in
                    let _ = language.effective
                    let live = CampMapViewport(viewSize: canvasSize, zoom: zoom, pan: pan)
                    drawMap(context: &context, size: canvasSize, viewport: live)
                    drawMarkers(context: &context, markers: CampMapClusterer.markers(camps: Self.campPoints, viewport: live), viewport: live)
                }
                // Accessibility / UI-test targets for each visible marker.
                ForEach(markers) { marker in
                    Color.clear
                        .frame(width: 30, height: 30)
                        .contentShape(Circle())
                        .position(marker.point)
                        .accessibilityElement()
                        .accessibilityIdentifier("camps.map.\(marker.id)")
                        .accessibilityLabel(marker.isCluster ? L10n.campsMapCluster(marker.camps.count) : (marker.camps.first?.displayName ?? ""))
                        .accessibilityAddTraits(.isButton)
                        .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
            .gesture(dragGesture(in: size))
            .simultaneousGesture(magnification(in: size))
            .overlay(alignment: .bottomTrailing) {
                VStack(spacing: 8) {
                    zoomButton("plus", id: "camps.map.zoomIn") { setZoom(zoom * 1.7, anchor: anchorPoint(in: size), in: size) }
                    zoomButton("minus", id: "camps.map.zoomOut") { setZoom(zoom / 1.7, anchor: anchorPoint(in: size), in: size) }
                    if userLocation != nil {
                        zoomButton("location.fill", id: "camps.map.myLocation") { centerOnUser(in: size) }
                    }
                }
                .padding(12)
            }
            .overlay(alignment: .top) {
                Text(L10n.campsMapHint)
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundStyle(ink.opacity(0.85))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(theme.palette.cardBg.opacity(0.9)))
                    .padding(.top, 8)
                    .allowsHitTesting(false)
            }
            .overlay(alignment: .bottomLeading) {
                Text(L10n.campsMapAttribution)
                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(theme.palette.cardBg.opacity(0.85)))
                    .padding(10)
                    .allowsHitTesting(false)
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(theme.palette.cardBorder, lineWidth: 1.2))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("camps.map")
        }
        .task {
            if shapes.isEmpty { shapes = SVGMapParser.load() }
        }
    }

    // MARK: Drawing

    private func drawMap(context: inout GraphicsContext, size: CGSize, viewport: CampMapViewport) {
        let sea = Color(hex: "#DCEBF5")
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(sea))
        let t = viewport.transform
        let lineScale = max(1, min(2.2, sqrt(zoom)))

        let inset = CampMapProjection.okinawaInset.applying(t)
        let insetPath = Path(roundedRect: inset, cornerRadius: min(22, max(4, inset.width * 0.09)))
        context.fill(insetPath, with: .color(theme.palette.cardBgSecondary.opacity(0.35)))
        context.stroke(insetPath, with: .color(theme.palette.mapStroke),
                       style: StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
        let okinawaLabel = PrefectureCatalog.prefecture(code: "JP-47")?.shortName
            ?? AppLanguage.pick(zh: "冲绳", en: "Okinawa", ja: "沖縄")
        let label = Text(okinawaLabel)
            .font(.system(size: min(16, max(9, inset.width * 0.11)), weight: .bold, design: .rounded))
            .foregroundColor(theme.palette.textSecondary)
        context.draw(context.resolve(label),
                     at: CGPoint(x: inset.minX + max(6, inset.width * 0.08), y: inset.minY + max(5, inset.height * 0.07)),
                     anchor: .topLeading)

        for shape in shapes {
            let path = shape.path.applying(t)
            context.fill(path, with: .color(theme.palette.mapUnvisited))
            context.stroke(path, with: .color(theme.palette.mapStroke), lineWidth: 0.8 * lineScale)
        }
        for island in CampMapExtraIslands.paths {
            let path = island.applying(t)
            context.fill(path, with: .color(theme.palette.mapUnvisited))
            context.stroke(path, with: .color(theme.palette.mapStroke), lineWidth: 0.8 * lineScale)
        }

        if let userLocation {
            let pref = ""
            let mp = CampMapProjection.point(lon: userLocation.coordinate.longitude, lat: userLocation.coordinate.latitude, pref: pref)
            let p = viewport.viewPoint(mp)
            let r: CGFloat = 9
            context.fill(Path(ellipseIn: CGRect(x: p.x - r * 2, y: p.y - r * 2, width: r * 4, height: r * 4)),
                         with: .color(Color(hex: "#3B82F6").opacity(0.18)))
            context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                         with: .color(Color.white))
            context.fill(Path(ellipseIn: CGRect(x: p.x - r + 2.5, y: p.y - r + 2.5, width: (r - 2.5) * 2, height: (r - 2.5) * 2)),
                         with: .color(Color(hex: "#3B82F6")))
        }
    }

    private func drawMarkers(context: inout GraphicsContext, markers: [CampMapMarker], viewport: CampMapViewport) {
        let green = Color(hex: "#3E8E5E")
        let greenDark = Color(hex: "#2F6E48")
        let orange = Color(hex: "#F2A04B")
        // clusters first, single pins on top
        for marker in markers where marker.isCluster {
            let n = marker.camps.count
            let r: CGFloat = n >= 100 ? 21 : (n >= 10 ? 18 : 15)
            let c = marker.point
            context.fill(Path(ellipseIn: CGRect(x: c.x - r - 3, y: c.y - r - 3, width: (r + 3) * 2, height: (r + 3) * 2)),
                         with: .color(green.opacity(0.25)))
            context.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                         with: .color(green))
            context.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                           with: .color(.white), lineWidth: 2.2)
            let text = Text("\(n)")
                .font(.system(size: n >= 100 ? 12 : 12.5, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
            context.draw(context.resolve(text), at: c, anchor: .center)
        }
        for marker in markers where !marker.isCluster {
            let c = marker.point
            // pin: circle with a small tent, tip at the campsite location
            let r: CGFloat = 11
            let center = CGPoint(x: c.x, y: c.y - r - 5)
            var tip = Path()
            tip.move(to: CGPoint(x: center.x - 5, y: center.y + r - 3))
            tip.addLine(to: CGPoint(x: c.x, y: c.y))
            tip.addLine(to: CGPoint(x: center.x + 5, y: center.y + r - 3))
            tip.closeSubpath()
            context.fill(tip, with: .color(greenDark))
            let circle = Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
            context.fill(circle, with: .color(.white))
            context.stroke(circle, with: .color(greenDark), lineWidth: 2)
            var tent = Path()
            tent.move(to: CGPoint(x: center.x, y: center.y - 6))
            tent.addLine(to: CGPoint(x: center.x - 6.5, y: center.y + 5))
            tent.addLine(to: CGPoint(x: center.x + 6.5, y: center.y + 5))
            tent.closeSubpath()
            context.fill(tent, with: .color(orange))
            context.stroke(tent, with: .color(Color(hex: "#8A5A33")), lineWidth: 1.1)
        }
    }

    // MARK: Gestures

    private func magnification(in size: CGSize) -> some Gesture {
        MagnificationGesture()
            .onChanged { value in
                if gestureZoom == nil { gestureZoom = zoom }
                let target = min(maxZoom, max(1, (gestureZoom ?? 1) * value))
                setZoom(target, anchor: anchorPoint(in: size), in: size, keepGestureBase: true)
            }
            .onEnded { _ in gestureZoom = nil }
    }

    private func dragGesture(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let distance = hypot(value.translation.width, value.translation.height)
                guard distance > 8 else { return }
                if gesturePan == nil { gesturePan = pan }
                pan = clampedPan(CGSize(
                    width: (gesturePan?.width ?? 0) + value.translation.width,
                    height: (gesturePan?.height ?? 0) + value.translation.height
                ), zoom: zoom, in: size)
            }
            .onEnded { value in
                let distance = hypot(value.translation.width, value.translation.height)
                gesturePan = nil
                guard distance < 8 else { return }
                handleTap(at: value.location, in: size)
            }
    }

    private func handleTap(at location: CGPoint, in size: CGSize) {
        let viewport = CampMapViewport(viewSize: size, zoom: zoom, pan: pan)
        let markers = CampMapClusterer.markers(camps: Self.campPoints, viewport: viewport)
        var best: (CampMapMarker, CGFloat)?
        for marker in markers {
            // single pins are drawn above their point
            let hitCenter = marker.isCluster ? marker.point : CGPoint(x: marker.point.x, y: marker.point.y - 16)
            let d = min(hypot(marker.point.x - location.x, marker.point.y - location.y),
                        hypot(hitCenter.x - location.x, hitCenter.y - location.y))
            if d <= 24, best == nil || d < best!.1 { best = (marker, d) }
        }
        guard let (marker, _) = best else { return }
        if marker.isCluster {
            if zoom >= maxZoom - 0.01, let first = marker.camps.first {
                onOpen(first)
            } else {
                zoomTo(marker: marker, in: size)
            }
        } else if let camp = marker.camps.first {
            anchor = camp
            onOpen(camp)
        }
    }

    private func zoomTo(marker: CampMapMarker, in size: CGSize) {
        // Zoom in around the cluster until it splits, keeping the cluster under its screen position.
        let target = min(maxZoom, zoom * 2.2)
        let mapCenter = clusterMapCenter(marker)
        let s = CampMapViewport(viewSize: size, zoom: target, pan: .zero).scale
        let rect = CampMapProjection.contentRect
        let baseOx = (size.width - rect.width * s) / 2 - rect.minX * s
        let baseOy = (size.height - rect.height * s) / 2 - rect.minY * s
        let newPan = CGSize(width: marker.point.x - (mapCenter.x * s + baseOx),
                            height: marker.point.y - (mapCenter.y * s + baseOy))
        withAnimation(.easeInOut(duration: 0.25)) {
            zoom = target
            pan = clampedPan(newPan, zoom: target, in: size)
        }
    }

    private func clusterMapCenter(_ marker: CampMapMarker) -> CGPoint {
        let pts = marker.camps.map { CampMapProjection.point(lon: $0.lon, lat: $0.lat, pref: $0.pref) }
        let x = pts.map { $0.x }.reduce(0, +) / CGFloat(max(1, pts.count))
        let y = pts.map { $0.y }.reduce(0, +) / CGFloat(max(1, pts.count))
        return CGPoint(x: x, y: y)
    }

    private func anchorPoint(in size: CGSize) -> CGPoint {
        if let anchor {
            return CampMapProjection.point(lon: anchor.lon, lat: anchor.lat, pref: anchor.pref)
        }
        return CGPoint(x: CampMapProjection.contentRect.midX, y: CampMapProjection.contentRect.midY)
    }

    /// Changes zoom while keeping `mapAnchor` at the same screen position (or the view centre when nothing is anchored).
    private func setZoom(_ newZoom: CGFloat, anchor mapAnchor: CGPoint, in size: CGSize, keepGestureBase: Bool = false) {
        let z = min(maxZoom, max(1, newZoom))
        let old = CampMapViewport(viewSize: size, zoom: zoom, pan: pan)
        let screenAnchor: CGPoint
        if anchor != nil {
            screenAnchor = old.viewPoint(mapAnchor)
        } else {
            screenAnchor = CGPoint(x: size.width / 2, y: size.height / 2)
        }
        let mapUnderAnchor = screenAnchor.applying(old.transform.inverted())
        let s = CampMapViewport(viewSize: size, zoom: z, pan: .zero).scale
        let rect = CampMapProjection.contentRect
        let baseOx = (size.width - rect.width * s) / 2 - rect.minX * s
        let baseOy = (size.height - rect.height * s) / 2 - rect.minY * s
        let newPan = CGSize(width: screenAnchor.x - (mapUnderAnchor.x * s + baseOx),
                            height: screenAnchor.y - (mapUnderAnchor.y * s + baseOy))
        zoom = z
        pan = z <= 1.001 ? .zero : clampedPan(newPan, zoom: z, in: size)
    }

    private func centerOnUser(in size: CGSize) {
        guard let userLocation else { return }
        let mp = CampMapProjection.point(lon: userLocation.coordinate.longitude, lat: userLocation.coordinate.latitude, pref: "")
        let z = max(zoom, 8)
        let s = CampMapViewport(viewSize: size, zoom: z, pan: .zero).scale
        let rect = CampMapProjection.contentRect
        let baseOx = (size.width - rect.width * s) / 2 - rect.minX * s
        let baseOy = (size.height - rect.height * s) / 2 - rect.minY * s
        withAnimation(.easeInOut(duration: 0.25)) {
            zoom = z
            pan = clampedPan(CGSize(width: size.width / 2 - (mp.x * s + baseOx),
                                    height: size.height / 2 - (mp.y * s + baseOy)), zoom: z, in: size)
        }
    }

    private func clampedPan(_ p: CGSize, zoom z: CGFloat, in size: CGSize) -> CGSize {
        let rect = CampMapProjection.contentRect
        let s = CampMapViewport(viewSize: size, zoom: z, pan: .zero).scale
        let contentW = rect.width * s
        let contentH = rect.height * s
        let maxX = max(0, (contentW - size.width) / 2) + size.width * 0.25
        let maxY = max(0, (contentH - size.height) / 2) + size.height * 0.25
        return CGSize(width: min(maxX, max(-maxX, p.width)), height: min(maxY, max(-maxY, p.height)))
    }

    private func zoomButton(_ symbol: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .heavy))
                .foregroundStyle(ink)
                .frame(width: 38, height: 38)
                .background(Circle().fill(theme.palette.cardBg.opacity(0.95)))
                .overlay(Circle().stroke(theme.palette.cardBorder, lineWidth: 1.1))
                .shadow(color: .black.opacity(0.08), radius: 3, y: 1)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}
