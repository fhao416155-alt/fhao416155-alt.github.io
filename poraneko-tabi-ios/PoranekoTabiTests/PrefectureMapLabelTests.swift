import SwiftUI
import XCTest
@testable import PoranekoTabi

final class PrefectureMapLabelTests: XCTestCase {
    func testLabelsAppearWhenZoomedAndRemainInsideMap() {
        let shapes = SVGMapParser.load(bundle: .main)
        XCTAssertEqual(shapes.count, 47)
        XCTAssertEqual(Set(PrefectureMapLabels.priority), Set(shapes.map(\.id)))

        for shape in shapes where shape.id != "JP-47" {
            guard let anchor = PrefectureMapLabels.anchors[shape.id] else {
                XCTFail("Missing anchor for \(shape.id)")
                continue
            }
            XCTAssertTrue(shape.path.contains(anchor), shape.id)
        }

        for size in [CGSize(width: 343, height: 365), CGSize(width: 361, height: 414), CGSize(width: 398, height: 450)] {
            let initial = MapViewport(viewSize: size, zoom: 1, pan: .zero)
            XCTAssertTrue(PrefectureMapLabels.placements(shapes: shapes, viewport: initial).isEmpty)
            for zoom: CGFloat in [1.7, 2.4, 3.1, 5] {
                let viewport = MapViewport(viewSize: size, zoom: zoom, pan: .zero)
                let labels = PrefectureMapLabels.placements(shapes: shapes, viewport: viewport)
                XCTAssertFalse(labels.isEmpty)
                let bounds = CGRect(origin: .zero, size: size)
                for (i, label) in labels.enumerated() {
                    XCTAssertTrue(bounds.contains(label.rect), label.text)
                    for other in labels.dropFirst(i + 1) {
                        XCTAssertFalse(label.rect.intersects(other.rect), "\(label.text) / \(other.text)")
                    }
                }
            }
        }
    }
}
