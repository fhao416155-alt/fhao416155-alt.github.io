import UIKit
import SwiftUI
import XCTest
@testable import PoranekoTabi

final class MapItemMarkerTests: XCTestCase {
    @MainActor
    func testMapCountFollowsCollectedItemsIncludingLocationVisits() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("map-items-\(UUID().uuidString)")
        let suite = "map-items.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer {
            try? FileManager.default.removeItem(at: directory)
            defaults.removePersistentDomain(forName: suite)
        }
        let store = LocalStore(directory: directory, defaults: defaults, loadDemo: false)
        XCTAssertTrue(store.collectedItemPrefectureCodes.isEmpty)

        // A location visit unlocks the local item without any photo.
        store.unlockCollection(forVisitedPrefecture: "JP-27")
        XCTAssertTrue(store.entries.isEmpty)
        XCTAssertTrue(store.visitedPrefectureCodes.isEmpty)
        XCTAssertEqual(store.collectedItemPrefectureCodes, ["JP-27"])

        store.unlockCollection(forVisitedPrefecture: "JP-01")
        store.unlockCollection(forVisitedPrefecture: "JP-01")
        XCTAssertEqual(store.collectedItemPrefectureCodes, ["JP-01", "JP-27"])
        XCTAssertEqual(store.collectedItemPrefectureCodes.count, 2)
    }

    func testItemSizeFollowsPrefectureSizeWithinLimits() {
        let size = CGSize(width: 361, height: 366)
        let normal = MapViewport(viewSize: size, zoom: 1, pan: .zero)
        let osaka = MapItemMarker.side(for: "JP-27", viewport: normal)
        let kyoto = MapItemMarker.side(for: "JP-26", viewport: normal)
        let hokkaido = MapItemMarker.side(for: "JP-01", viewport: normal)
        XCTAssertGreaterThanOrEqual(osaka, MapItemMarker.minSide)
        XCTAssertGreaterThanOrEqual(kyoto, osaka)
        XCTAssertGreaterThan(hokkaido, kyoto)
        XCTAssertLessThanOrEqual(hokkaido, MapItemMarker.maxSide)

        let close = MapViewport(viewSize: size, zoom: 5, pan: .zero)
        XCTAssertGreaterThan(MapItemMarker.side(for: "JP-27", viewport: close), osaka)
        XCTAssertLessThanOrEqual(MapItemMarker.side(for: "JP-01", viewport: close), MapItemMarker.maxSide)
        XCTAssertGreaterThanOrEqual(MapItemMarker.side(for: "JP-47", viewport: normal), MapItemMarker.minSide)

        // Only prefectures with an item image get a marker; the paw stamp is never used.
        XCTAssertEqual(MapItemMarker.asset(for: "JP-27"), "souvenir_osaka_takoyaki")
        XCTAssertEqual(MapItemMarker.asset(for: "JP-13"), "souvenir_jp13_tokyo_banana")
        // Every prefecture now has its own local specialty image.
        for prefecture in PrefectureCatalog.all {
            let asset = MapItemMarker.asset(for: prefecture.code)
            XCTAssertNotNil(asset, "Missing item image for \(prefecture.code)")
            if let asset { XCTAssertNotNil(UIImage(named: asset), "Missing asset \(asset)") }
        }
        XCTAssertEqual(Set(PrefectureCatalog.all.compactMap(\.souvenirAsset)).count, 47, "Item images must not be shared")
    }

    func testCollectedItemNamesSitBelowTheirItem() {
        let shapes = SVGMapParser.load(bundle: .main)
        let size = CGSize(width: 361, height: 366)
        let kansai = CGPoint(x: 398, y: 755)
        for zoom: CGFloat in [2.4, 3.5] {
            let initial = MapViewport(viewSize: size, zoom: zoom, pan: .zero)
            let p = initial.viewPoint(from: kansai)
            let viewport = MapViewport(viewSize: size, zoom: zoom,
                                       pan: CGSize(width: size.width / 2 - p.x, height: size.height / 2 - p.y))
            let items = Set(["JP-26", "JP-27"])
            let labels = PrefectureMapLabels.placements(shapes: shapes, viewport: viewport, itemCodes: items)
            for shape in shapes where items.contains(shape.id) {
                guard let item = MapItemMarker.rect(for: shape, viewport: viewport),
                      let label = labels.first(where: { $0.id == shape.id }) else {
                    XCTFail("Missing item or label for \(shape.id) at zoom \(zoom)")
                    continue
                }
                XCTAssertFalse(label.rect.intersects(item), "\(shape.id) name covers its item")
                if !label.relocated {
                    XCTAssertGreaterThanOrEqual(label.rect.minY, item.maxY - 0.5, shape.id)
                }
            }
            for label in labels {
                for shape in shapes where items.contains(shape.id) && shape.id != label.id {
                    if let item = MapItemMarker.rect(for: shape, viewport: viewport) {
                        XCTAssertFalse(label.rect.intersects(item), "\(label.text) covers item \(shape.id)")
                    }
                }
            }
        }
    }

    func testAllItemsHaveZeroOverlapAtDefaultZoom() {
        let shapes = SVGMapParser.load(bundle: .main)
        let allCodes = Set(PrefectureCatalog.all.map(\.code))
        for size in [CGSize(width: 343, height: 365), CGSize(width: 361, height: 366), CGSize(width: 398, height: 450)] {
            let viewport = MapViewport(viewSize: size, zoom: 1, pan: .zero)
            let items = MapItemMarker.layout(shapes: shapes, collectedCodes: allCodes, viewport: viewport)
            XCTAssertEqual(items.count, 47)
            for i in 0..<items.count {
                for j in (i + 1)..<items.count {
                    XCTAssertFalse(
                        items[i].rect.intersects(items[j].rect),
                        "\(size): \(items[i].id) overlaps \(items[j].id)"
                    )
                }
            }
        }
    }

    func testZoomOutClampsAndRecentersToZero() {
        let size = CGSize(width: 361, height: 366)
        let recentered = MapViewport.clampedPan(CGSize(width: 240, height: -180), zoom: 1, viewSize: size)
        XCTAssertEqual(recentered, .zero)
        let clamped = MapViewport.clampedPan(CGSize(width: 900, height: -900), zoom: 2.4, viewSize: size)
        XCTAssertLessThan(abs(clamped.width), 400)
        XCTAssertLessThan(abs(clamped.height), 400)
    }
}
