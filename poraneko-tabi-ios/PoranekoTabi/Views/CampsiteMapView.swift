import CoreLocation
import SwiftUI
import UIKit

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

/// Label anchor inside each prefecture (pole-of-inaccessibility style point of the drawn shape), in map units.
enum CampMapPrefLabels {
    static let points: [String: CGPoint] = {
        guard let url = Bundle.main.url(forResource: "camp_map_pref_labels", withExtension: "json")
            ?? Bundle.main.url(forResource: "camp_map_pref_labels", withExtension: "json", subdirectory: "Resources"),
              let data = try? Data(contentsOf: url),
              let raw = try? JSONDecoder().decode([String: [Double]].self, from: data) else { return [:] }
        var out: [String: CGPoint] = [:]
        for (code, xy) in raw where xy.count == 2 { out[code] = CGPoint(x: xy[0], y: xy[1]) }
        return out
    }()
}

struct CampMapLabelPlacer {
    var placed: [CGRect] = []
    var obstacles: [CGRect] = []
    var bounds: CGRect

    static func overlaps(_ a: CGRect, _ b: CGRect, pad: CGFloat) -> Bool {
        !(a.maxX + pad <= b.minX || b.maxX + pad <= a.minX || a.maxY + pad <= b.minY || b.maxY + pad <= a.minY)
    }

    /// Returns the first candidate rect (same size as `size`, centred at anchor + offset) that hits nothing.
    mutating func place(anchor: CGPoint, offsets: [CGSize], size: CGSize, pad: CGFloat = 2) -> CGRect? {
        for off in offsets {
            let r = CGRect(x: anchor.x + off.width - size.width / 2,
                           y: anchor.y + off.height - size.height / 2,
                           width: size.width, height: size.height)
            if !bounds.contains(r) { continue }
            if obstacles.contains(where: { Self.overlaps(r, $0, pad: pad) }) { continue }
            if placed.contains(where: { Self.overlaps(r, $0, pad: pad) }) { continue }
            placed.append(r)
            return r
        }
        return nil
    }
}

struct CampsiteMapView: View {
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    var userLocation: CLLocation?
    var locationState: CampsiteLocator.State = .located
    var onLocate: () -> Void = {}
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

    private var locationMessage: String? {
        switch locationState {
        case .denied: return L10n.campsMapLocationOff
        case .failed: return L10n.campsMapLocationFailed
        case .located: return userLocation == nil ? L10n.campsMapLocationFailed : nil
        default: return L10n.campsLocating
        }
    }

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
                    let liveMarkers = CampMapClusterer.markers(camps: Self.campPoints, viewport: live)
                    drawMarkers(context: &context, markers: liveMarkers, viewport: live)
                    drawLabels(context: &context, size: canvasSize, markers: liveMarkers, viewport: live)
                    // Your location is drawn last so clusters never hide it.
                    drawUserLocation(context: &context, viewport: live)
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
                    zoomButton("location.fill", id: "camps.map.myLocation") {
                        if userLocation != nil { centerOnUser(in: size) } else { onLocate() }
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
            .overlay(alignment: .bottom) {
                if userLocation == nil, let message = locationMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "location.slash.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text(message)
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .multilineTextAlignment(.leading)
                        if locationState == .denied, let url = URL(string: UIApplication.openSettingsURLString) {
                            Link(L10n.campsOpenSettings, destination: url)
                                .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                        } else if locationState == .failed {
                            Button(L10n.campsRetry) { onLocate() }
                                .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                        }
                    }
                    .foregroundStyle(ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.palette.cardBg.opacity(0.95)))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(theme.palette.cardBorder, lineWidth: 1.1))
                    .padding(.horizontal, 56)
                    .padding(.bottom, 12)
                    .accessibilityIdentifier("camps.map.locationStatus")
                }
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

    }

    private func drawUserLocation(context: inout GraphicsContext, viewport: CampMapViewport) {
        guard let userLocation else { return }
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

    // MARK: Labels (prefecture names zoomed out, municipality + campsite names zoomed in)

    private struct CityAnchor {
        var key: String
        var nameJA: String
        var nameEN: String
        var point: CGPoint
        var count: Int
    }

    private static let cityAnchors: [CityAnchor] = {
        var groups: [String: (String, String, String, CGFloat, CGFloat, Int)] = [:]
        for camp in CampsiteCatalog.all {
            guard let city = camp.city, !city.isEmpty else { continue }
            let key = camp.pref + "|" + city
            let p = CampMapProjection.point(lon: camp.lon, lat: camp.lat, pref: camp.pref)
            if let g = groups[key] {
                groups[key] = (g.0, g.1, g.2, g.3 + p.x, g.4 + p.y, g.5 + 1)
            } else {
                groups[key] = (camp.pref, city, camp.cityEN ?? city, p.x, p.y, 1)
            }
        }
        return groups.map { key, g in
            CityAnchor(key: key, nameJA: g.1, nameEN: g.2.isEmpty ? g.1 : g.2,
                       point: CGPoint(x: g.3 / CGFloat(g.5), y: g.4 / CGFloat(g.5)), count: g.5)
        }
        .sorted { $0.count != $1.count ? $0.count > $1.count : $0.key < $1.key }
    }()

    private func haloText(_ text: String, size: CGFloat, weight: Font.Weight, color: Color, halo: Color) -> Text {
        // Canvas cannot stroke text directly; a halo is drawn by the caller with offsets.
        Text(text).font(.system(size: size, weight: weight, design: .rounded)).foregroundColor(color)
    }

    private func drawHalo(_ context: inout GraphicsContext, _ resolved: GraphicsContext.ResolvedText, at center: CGPoint, halo: GraphicsContext.ResolvedText) {
        let o: CGFloat = 1.1
        for dx in [-o, 0, o] {
            for dy in [-o, 0, o] where !(dx == 0 && dy == 0) {
                context.draw(halo, at: CGPoint(x: center.x + dx, y: center.y + dy), anchor: .center)
            }
        }
        context.draw(resolved, at: center, anchor: .center)
    }

    private func drawLabels(context: inout GraphicsContext, size: CGSize, markers: [CampMapMarker], viewport: CampMapViewport) {
        var placer = CampMapLabelPlacer(bounds: CGRect(origin: .zero, size: size).insetBy(dx: 3, dy: 3))
        // keep clear of the zoom buttons (bottom trailing) and the hint (top)
        placer.obstacles.append(CGRect(x: size.width - 62, y: size.height - 160, width: 62, height: 160))
        placer.obstacles.append(CGRect(x: 0, y: 0, width: size.width, height: 40))
        for marker in markers {
            let c = marker.point
            if marker.isCluster {
                let n = marker.camps.count
                let r: CGFloat = (n >= 100 ? 21 : (n >= 10 ? 18 : 15)) + 3
                placer.obstacles.append(CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            } else {
                let r: CGFloat = 11
                placer.obstacles.append(CGRect(x: c.x - r, y: c.y - 2 * r - 5, width: r * 2, height: 2 * r + 5))
            }
        }
        var userPoint: CGPoint?
        if let userLocation {
            let mp = CampMapProjection.point(lon: userLocation.coordinate.longitude, lat: userLocation.coordinate.latitude, pref: "")
            let p = viewport.viewPoint(mp)
            userPoint = p
            placer.obstacles.append(CGRect(x: p.x - 18, y: p.y - 18, width: 36, height: 36))
        }

        func ringOffsets(radii: [CGFloat], startDeg: Double = 0) -> [CGSize] {
            var out: [CGSize] = []
            for r in radii {
                for i in 0..<12 {
                    let a = (startDeg + Double(i) * 30) * .pi / 180
                    out.append(CGSize(width: r * CGFloat(cos(a)), height: r * CGFloat(sin(a))))
                }
            }
            return out
        }

        // 1. Your location label
        if let p = userPoint {
            let label = L10n.campsMapYouAreHere
            let text = Text(label).font(.system(size: 11, weight: .heavy, design: .rounded)).foregroundColor(Color(hex: "#1D4ED8"))
            let halo = Text(label).font(.system(size: 11, weight: .heavy, design: .rounded)).foregroundColor(.white)
            let resolved = context.resolve(text)
            let m = resolved.measure(in: CGSize(width: 200, height: 40))
            let box = CGSize(width: m.width + 12, height: m.height + 5)
            var offsets = [CGSize(width: 0, height: -27), CGSize(width: 0, height: 26),
                           CGSize(width: box.width / 2 + 16, height: 0), CGSize(width: -(box.width / 2 + 16), height: 0)]
            for rad in [CGFloat(34), 42, 52, 62, 74] {
                for i in 0..<16 {
                    let ang = Double(i) * 2 * Double.pi / 16
                    offsets.append(CGSize(width: rad * CGFloat(cos(ang)), height: rad * CGFloat(sin(ang))))
                }
            }
            var spot = placer.place(anchor: p, offsets: offsets, size: box)
            if spot == nil {
                // Never drop the "you are here" label: use the candidate that covers the least.
                var bestScore = CGFloat.greatestFiniteMagnitude
                for off in offsets {
                    let r = CGRect(x: p.x + off.width - box.width / 2, y: p.y + off.height - box.height / 2, width: box.width, height: box.height)
                    guard placer.bounds.contains(r) else { continue }
                    var score: CGFloat = 0
                    for o in placer.obstacles + placer.placed where CampMapLabelPlacer.overlaps(r, o, pad: 0) {
                        let i = r.intersection(o)
                        score += i.width * i.height
                    }
                    if score < bestScore { bestScore = score; spot = r }
                }
                if let spot { placer.placed.append(spot) }
            }
            if let r = spot {
                let rect = Path(roundedRect: r, cornerRadius: r.height / 2)
                context.fill(rect, with: .color(Color.white.opacity(0.95)))
                context.stroke(rect, with: .color(Color(hex: "#3B82F6")), lineWidth: 1.2)
                context.draw(resolved, at: CGPoint(x: r.midX, y: r.midY), anchor: .center)
            }
        }

        let zoom = viewport.zoom
        // 2. Prefecture names when zoomed out. If the spot is covered by a cluster, the name moves to the
        // nearest free spot and gets a thin leader line; if still tight, the type gets slightly smaller.
        if zoom < 4.5 {
            let baseSize: CGFloat = zoom < 1.5 ? 10 : 11
            struct PrefItem {
                var name: String
                var anchor: CGPoint
                var crowd: Int
            }
            var items: [PrefItem] = []
            for pref in PrefectureCatalog.all where pref.code != "JP-47" {
                guard let anchor = CampMapPrefLabels.points[pref.code] else { continue }
                let p = viewport.viewPoint(anchor)
                guard CGRect(origin: .zero, size: size).insetBy(dx: -30, dy: -30).contains(p) else { continue }
                let crowd = placer.obstacles.filter { $0.insetBy(dx: -60, dy: -60).contains(p) }.count
                items.append(PrefItem(name: pref.shortName, anchor: p, crowd: crowd))
            }
            // Crowded prefectures choose first so they still get a nearby spot.
            items.sort { $0.crowd > $1.crowd }
            for item in items {
                var chosen: (CGRect, CGFloat)?
                var fontSizes: [CGFloat] = [baseSize, baseSize - 1, baseSize - 2, baseSize - 3, baseSize - 4]
                for fs in fontSizes {
                    let text = Text(item.name).font(.system(size: fs, weight: .heavy, design: .rounded)).foregroundColor(Color(hex: "#6B4A2B"))
                    let m = context.resolve(text).measure(in: CGSize(width: 300, height: 40))
                    let labelSize = CGSize(width: m.width + 2, height: m.height)
                    var best: (CGFloat, CGRect)?
                    var radii: [CGFloat] = [0]
                    var rr: CGFloat = 6
                    while rr <= 190 { radii.append(rr); rr += 4 }
                    for rad in radii {
                        let steps = rad == 0 ? 1 : 36
                        for i in 0..<steps {
                            let ang = Double(i) * 2 * Double.pi / Double(steps)
                            let dx = rad * CGFloat(cos(ang))
                            let dy = rad * CGFloat(sin(ang))
                            let r = CGRect(x: item.anchor.x + dx - labelSize.width / 2,
                                           y: item.anchor.y + dy - labelSize.height / 2,
                                           width: labelSize.width, height: labelSize.height)
                            guard placer.bounds.contains(r) else { continue }
                            if placer.obstacles.contains(where: { CampMapLabelPlacer.overlaps(r, $0, pad: 2) }) { continue }
                            if placer.placed.contains(where: { CampMapLabelPlacer.overlaps(r, $0, pad: 2) }) { continue }
                            let ddx = max(r.minX - item.anchor.x, 0, item.anchor.x - r.maxX)
                            let ddy = max(r.minY - item.anchor.y, 0, item.anchor.y - r.maxY)
                            let dist = hypot(ddx, ddy) + (baseSize - fs) * 6
                            if best == nil || dist < best!.0 { best = (dist, r) }
                        }
                    }
                    if let best {
                        chosen = (best.1, fs)
                        break
                    }
                }
                if chosen == nil {
                    // Last resort: never drop a prefecture name. Use the spot that covers the least,
                    // strongly preferring not to cover other names.
                    let fs: CGFloat = baseSize - 4
                    let text = Text(item.name).font(.system(size: fs, weight: .heavy, design: .rounded)).foregroundColor(Color(hex: "#6B4A2B"))
                    let m = context.resolve(text).measure(in: CGSize(width: 300, height: 40))
                    let labelSize = CGSize(width: m.width + 2, height: m.height)
                    var bestScore = CGFloat.greatestFiniteMagnitude
                    var bestRect: CGRect?
                    var rr: CGFloat = 0
                    while rr <= 220 {
                        let steps = rr == 0 ? 1 : 48
                        for i in 0..<steps {
                            let ang = Double(i) * 2 * Double.pi / Double(steps)
                            let r = CGRect(x: item.anchor.x + rr * CGFloat(cos(ang)) - labelSize.width / 2,
                                           y: item.anchor.y + rr * CGFloat(sin(ang)) - labelSize.height / 2,
                                           width: labelSize.width, height: labelSize.height)
                            guard placer.bounds.contains(r) else { continue }
                            var score = rr * 0.5
                            for o in placer.obstacles where CampMapLabelPlacer.overlaps(r, o, pad: 1) {
                                let x = r.intersection(o); score += x.width * x.height
                            }
                            for o in placer.placed where CampMapLabelPlacer.overlaps(r, o, pad: 1) {
                                let x = r.intersection(o); score += x.width * x.height * 20
                            }
                            if score < bestScore { bestScore = score; bestRect = r }
                        }
                        rr += 4
                    }
                    if let bestRect { chosen = (bestRect, fs); }
                }
                guard let (r, fs) = chosen else { continue }
                placer.placed.append(r)
                // leader line from the prefecture point to the nearest edge of a displaced label
                let ddx = max(r.minX - item.anchor.x, 0, item.anchor.x - r.maxX)
                let ddy = max(r.minY - item.anchor.y, 0, item.anchor.y - r.maxY)
                if hypot(ddx, ddy) > 12 {
                    let ex = min(max(item.anchor.x, r.minX), r.maxX)
                    let ey = min(max(item.anchor.y, r.minY), r.maxY)
                    var line = Path()
                    line.move(to: item.anchor)
                    line.addLine(to: CGPoint(x: ex, y: ey))
                    context.stroke(line, with: .color(Color(hex: "#9A7A55").opacity(0.85)), lineWidth: 0.9)
                }
                let text = Text(item.name).font(.system(size: fs, weight: .heavy, design: .rounded)).foregroundColor(Color(hex: "#6B4A2B"))
                let halo = Text(item.name).font(.system(size: fs, weight: .heavy, design: .rounded)).foregroundColor(Color(hex: "#FFFAF0"))
                drawHalo(&context, context.resolve(text), at: CGPoint(x: r.midX, y: r.midY), halo: context.resolve(halo))
            }
        }

        // 3. Campsite names beside single pins (placed before municipality names so they win the space)
        if zoom >= 3.2 {
            let singles = markers.filter { !$0.isCluster }.sorted { $0.point.y < $1.point.y }
            for marker in singles {
                guard let camp = marker.camps.first else { continue }
                var name = camp.displayName
                if name.count > 14 { name = String(name.prefix(13)) + "…" }
                let text = Text(name).font(.system(size: 10, weight: .bold, design: .rounded)).foregroundColor(Color(hex: "#3A2A1A"))
                let halo = Text(name).font(.system(size: 10, weight: .bold, design: .rounded)).foregroundColor(.white)
                let resolved = context.resolve(text)
                let m = resolved.measure(in: CGSize(width: 400, height: 40))
                let c = marker.point
                let w = m.width
                let offsets = [
                    CGSize(width: 0, height: 8 + m.height / 2),
                    CGSize(width: 0, height: -(27 + 6 + m.height / 2)),
                    CGSize(width: w / 2 + 15, height: -16),
                    CGSize(width: -(w / 2 + 15), height: -16),
                    CGSize(width: w / 2 + 15, height: 2),
                    CGSize(width: -(w / 2 + 15), height: 2),
                ]
                if let r = placer.place(anchor: c, offsets: offsets, size: CGSize(width: w + 2, height: m.height)) {
                    drawHalo(&context, resolved, at: CGPoint(x: r.midX, y: r.midY), halo: context.resolve(halo))
                }
            }

            // 4. Municipality names
            let visible = CGRect(origin: .zero, size: size).insetBy(dx: -40, dy: -40)
            for city in Self.cityAnchors {
                let p = viewport.viewPoint(city.point)
                guard visible.contains(p) else { continue }
                let name = AppLanguage.isEnglish ? city.nameEN : city.nameJA
                let text = Text(name).font(.system(size: 10, weight: .heavy, design: .rounded)).foregroundColor(Color(hex: "#2F6E48"))
                let halo = Text(name).font(.system(size: 10, weight: .heavy, design: .rounded)).foregroundColor(Color(hex: "#FFFAF0"))
                let resolved = context.resolve(text)
                let m = resolved.measure(in: CGSize(width: 300, height: 40))
                var offsets: [CGSize] = []
                for r in [CGFloat(12), 20, 28, 38] {
                    for deg in [-90.0, -60, -120, -30, -150, 0, 180, 30, 150, 60, 120, 90] {
                        let a = deg * .pi / 180
                        offsets.append(CGSize(width: r * CGFloat(cos(a)), height: r * CGFloat(sin(a))))
                    }
                }
                if let r = placer.place(anchor: p, offsets: offsets, size: CGSize(width: m.width + 2, height: m.height)) {
                    drawHalo(&context, resolved, at: CGPoint(x: r.midX, y: r.midY), halo: context.resolve(halo))
                }
            }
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
