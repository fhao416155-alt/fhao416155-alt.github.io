import XCTest

final class MapZoomScreenshotTests: XCTestCase {
    private let outDir = URL(fileURLWithPath: "/tmp/poraneko-screenshots", isDirectory: true)

    private let anchors: [String: CGPoint] = [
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

    override func setUpWithError() throws {
        continueAfterFailure = false
        try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
    }

    private func element(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func launch(_ lang: String, _ locale: String, extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-UITEST_DEMO_DATA", "-UITEST_RESET_LANGUAGE", "-UITEST_SETTINGS_THEME", "original_warm",
            "-AppleLanguages", "(\(lang))", "-AppleLocale", locale
        ] + extraArguments
        app.launch()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let deny = springboard.alerts.buttons.matching(NSPredicate(format: "label IN %@", ["Don't Allow", "Don’t Allow"])).firstMatch
        if deny.exists { deny.tap() }
        XCTAssertTrue(element("screen.home", in: app).waitForExistence(timeout: 30))
        element("tab.map", in: app).tap()
        XCTAssertTrue(element("screen.map", in: app).waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["map.zoomIn"].firstMatch.waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1.5)
        return app
    }

    private func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 0.6)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: outDir.appendingPathComponent(name + ".png"), options: .atomic)
    }

    private var relocatedIDs: Set<String> = []

    private func visibleLabels(_ app: XCUIApplication) throws -> [(String, String, CGRect)] {
        let snapshot = try app.snapshot()
        var result: [(String, String, CGRect)] = []
        func walk(_ node: XCUIElementSnapshot) {
            if node.identifier.hasPrefix("map.label.") {
                let suffix = String(node.identifier.dropFirst("map.label.".count))
                let relocated = suffix.hasSuffix(".relocated")
                let code = relocated ? String(suffix.dropLast(".relocated".count)) : suffix
                if !result.contains(where: { $0.0 == code }) {
                    result.append((code, node.label, node.frame))
                    if relocated { relocatedIDs.insert(code) }
                    else { relocatedIDs.remove(code) }
                }
            }
            for child in node.children { walk(child) }
        }
        walk(snapshot)
        return result
    }

    private func checkLabels(_ app: XCUIApplication, expectedPresent: Bool, minimumCount: Int = 4) throws -> [(String, String, CGRect)] {
        let labels = try visibleLabels(app)
        if expectedPresent {
            XCTAssertGreaterThanOrEqual(labels.count, minimumCount, "Zoomed map should show prefecture names")
        } else {
            XCTAssertTrue(labels.isEmpty, "Default map should hide zoom labels")
        }
        let right = app.buttons["map.zoomOut"].firstMatch.frame.maxX + 10
        let bottom = app.buttons["map.zoomOut"].firstMatch.frame.maxY + 10
        let left = app.frame.width - right
        for (i, a) in labels.enumerated() {
            XCTAssertGreaterThanOrEqual(a.2.minX, left - 1, a.1)
            XCTAssertLessThanOrEqual(a.2.maxX, right + 1, a.1)
            XCTAssertLessThanOrEqual(a.2.maxY, bottom + 1, a.1)
            for b in labels.dropFirst(i + 1) {
                XCTAssertFalse(a.2.intersects(b.2), "\(a.1) overlaps \(b.1)")
            }
        }
        return labels
    }

    private func drag(_ dx: CGFloat, _ dy: CGFloat, center: CGPoint, height: CGFloat, app: XCUIApplication) {
        let maxX: CGFloat = 180
        let maxY: CGFloat = min(180, height * 0.55)
        let steps = max(1, Int(ceil(max(abs(dx) / maxX, abs(dy) / maxY))))
        let sx = dx / CGFloat(steps)
        let sy = dy / CGFloat(steps)
        let origin = app.coordinate(withNormalizedOffset: .zero)
        for _ in 0..<steps {
            // Stay clear of the zoom buttons at the lower right.
            let mid = CGPoint(x: center.x - 15, y: center.y - 15)
            let from = origin.withOffset(CGVector(dx: mid.x - sx / 2, dy: mid.y - sy / 2))
            let to = origin.withOffset(CGVector(dx: mid.x + sx / 2, dy: mid.y + sy / 2))
            from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.2)
            Thread.sleep(forTimeInterval: 0.3)
        }
    }

    func test1JapaneseMapZoom() throws {
        let app = launch("ja", "ja_JP")
        _ = try checkLabels(app, expectedPresent: false)
        shot("t97_ja_01_map_default")

        let plus = app.buttons["map.zoomIn"].firstMatch
        let minus = app.buttons["map.zoomOut"].firstMatch
        plus.tap() // 1.35
        _ = try checkLabels(app, expectedPresent: false)
        plus.tap() // 1.70
        plus.tap() // 2.05
        plus.tap() // 2.40
        let labels = try checkLabels(app, expectedPresent: true)
        shot("t97_ja_02_map_zoomed")

        let known = labels.filter { anchors[$0.0] != nil && !relocatedIDs.contains($0.0) }
        var center = CGPoint(x: app.frame.midX, y: 395)
        var scale: CGFloat = 0.88
        var pair: ((String, String, CGRect), (String, String, CGRect))?
        var largest: CGFloat = 0
        for a in known {
            for b in known {
                let distance = abs(anchors[a.0]!.x - anchors[b.0]!.x)
                if distance > largest {
                    largest = distance
                    pair = (a, b)
                }
            }
        }
        if let pair = pair, largest > 0 {
            scale = (pair.1.2.midX - pair.0.2.midX) / (anchors[pair.1.0]!.x - anchors[pair.0.0]!.x)
        }

        let right = minus.frame.maxX + 10
        let bottom = minus.frame.maxY + 10
        let mapWidth = right - (app.frame.width - right)
        var mapHeight: CGFloat = 362

        // Infer the current map center independently from a visible, unshifted label.
        func centerNow(_ target: CGPoint, _ currentZoom: CGFloat, initialZoom: CGFloat) throws -> CGPoint? {
            let current = try visibleLabels(app).filter { anchors[$0.0] != nil && !relocatedIDs.contains($0.0) }
            guard let ref = current.min(by: {
                hypot($0.2.midX - center.x, $0.2.midY - center.y) <
                hypot($1.2.midX - center.x, $1.2.midY - center.y)
            }), let a = anchors[ref.0] else { return nil }
            let s = scale * currentZoom / initialZoom
            return CGPoint(
                x: ref.2.midX + (target.x - a.x) * s,
                y: ref.2.midY + (target.y - a.y) * s
            )
        }

        if let ref = known.first(where: { $0.0 == "JP-20" }) ?? known.first, let a = anchors[ref.0] {
            let cy = ref.2.midY - (a.y - 556) * scale
            let h = 2 * (bottom - cy)
            if h > 200 && h < app.frame.height {
                center = CGPoint(x: app.frame.midX, y: cy)
                mapHeight = h
            }
        }
        print("MAP TEST bounds width=\(mapWidth) height=\(mapHeight) center=\(center) scale=\(scale)")

        func focus(_ target: CGPoint, zoom: CGFloat) throws {
            var lastDistance: CGFloat = .greatestFiniteMagnitude
            for _ in 0..<3 {
                guard let p = try centerNow(target, zoom, initialZoom: 2.4) else { return }
                let dx = center.x - p.x
                let dy = center.y - p.y
                let distance = hypot(dx, dy)
                if distance < 12 { return }
                // If the estimated scale is inaccurate, avoid looping on the same movement forever.
                if abs(distance - lastDistance) < 2 { return }
                lastDistance = distance
                drag(dx, dy, center: center, height: mapHeight, app: app)
            }
        }

        // Kansai includes visited Kyoto and Osaka.
        try focus(CGPoint(x: 380, y: 775), zoom: 2.4)
        let kansaiLabels = try checkLabels(app, expectedPresent: true)
        for code in ["JP-25", "JP-26", "JP-27", "JP-28", "JP-29", "JP-30"] {
            XCTAssertTrue(kansaiLabels.contains(where: { $0.0 == code }), "Missing Kansai label \(code)")
        }
        shot("t97_ja_03_map_kansai")

        // Move toward Kanto before increasing the zoom, then capture the smallest prefectures.
        try focus(CGPoint(x: 610, y: 700), zoom: 2.4)
        for _ in 0..<8 { plus.tap() } // maximum 5.0
        try focus(CGPoint(x: 610, y: 700), zoom: 5)
        _ = try checkLabels(app, expectedPresent: true)
        XCTAssertTrue(element("map.label.JP-13", in: app).exists || element("map.label.JP-13.relocated", in: app).exists)
        shot("t97_ja_04_map_kanto_max")

        for _ in 0..<8 { minus.tap() } // back to about 2.2
        for _ in 0..<12 { minus.tap() }
        _ = try checkLabels(app, expectedPresent: false)
        shot("t97_ja_06_map_zoomed_out")
        app.terminate()
    }

    func test2LocalizedMapZoom() throws {
        for (tag, lang, locale, name) in [
            ("zh", "zh-Hans", "zh_CN", "长野"),
            ("en", "en", "en_US", "Nagano")
        ] {
            let app = launch(lang, locale)
            let plus = app.buttons["map.zoomIn"].firstMatch
            for _ in 0..<4 { plus.tap() }
            let labels = try checkLabels(app, expectedPresent: true)
            XCTAssertTrue(labels.contains(where: { $0.1 == name }), "Missing localized label \(name)")
            shot("t97_\(tag)_map_zoomed")
            if tag == "zh" {
                let known = labels.filter { anchors[$0.0] != nil && !relocatedIDs.contains($0.0) }
                if known.count >= 2 {
                    let sorted = known.sorted { anchors[$0.0]!.x < anchors[$1.0]!.x }
                    let first = sorted.first!
                    let last = sorted.last!
                    let scale = (last.2.midX - first.2.midX) / (anchors[last.0]!.x - anchors[first.0]!.x)
                    let ref = known.first(where: { $0.0 == "JP-20" }) ?? first
                    let a = anchors[ref.0]!
                    let center = CGPoint(
                        x: app.frame.midX,
                        y: ref.2.midY + (556 - a.y) * scale
                    )
                    let target = CGPoint(
                        x: center.x + (166 - 504.5) * scale,
                        y: center.y + (174 - 556) * scale
                    )
                    let minus = app.buttons["map.zoomOut"].firstMatch
                    let height = 2 * (minus.frame.maxY + 10 - center.y)
                    drag(center.x - target.x, center.y - target.y, center: center, height: max(250, height), app: app)
                    let okinawa = element("map.label.JP-47", in: app)
                    XCTAssertTrue(okinawa.waitForExistence(timeout: 5))
                    XCTAssertEqual(okinawa.label, "冲绳")
                    shot("t97_zh_map_okinawa")
                    // The isolated Okinawa inset may be the only visible region.
                    _ = try checkLabels(app, expectedPresent: true, minimumCount: 1)
                }
            }
            if tag == "en" {
                let known = labels.filter { anchors[$0.0] != nil && !relocatedIDs.contains($0.0) }
                XCTAssertGreaterThanOrEqual(known.count, 2)
                let sorted = known.sorted { anchors[$0.0]!.x < anchors[$1.0]!.x }
                let first = sorted.first!
                let last = sorted.last!
                let scale = (last.2.midX - first.2.midX) / (anchors[last.0]!.x - anchors[first.0]!.x)
                if let ref = known.first(where: { $0.0 == "JP-20" }) ?? known.first,
                   let a = anchors[ref.0] {
                    let target = CGPoint(
                        x: ref.2.midX + (610 - a.x) * scale,
                        y: ref.2.midY + (700 - a.y) * scale
                    )
                    let centerY = ref.2.midY + (556 - a.y) * scale
                    let center = CGPoint(x: app.frame.midX, y: centerY)
                    let minus = app.buttons["map.zoomOut"].firstMatch
                    let height = 2 * (minus.frame.maxY + 10 - center.y)
                    drag(center.x - target.x, center.y - target.y, center: center,
                         height: max(250, height), app: app)
                    for _ in 0..<8 { plus.tap() }
                    for _ in 0..<3 {
                        let current = try visibleLabels(app).filter {
                            anchors[$0.0] != nil && !relocatedIDs.contains($0.0)
                        }
                        guard let currentRef = current.min(by: {
                            hypot($0.2.midX - center.x, $0.2.midY - center.y) <
                            hypot($1.2.midX - center.x, $1.2.midY - center.y)
                        }), let currentAnchor = anchors[currentRef.0] else { break }
                        let currentScale = scale * 5 / 2.4
                        let dx = center.x - (currentRef.2.midX + (610 - currentAnchor.x) * currentScale)
                        let dy = center.y - (currentRef.2.midY + (700 - currentAnchor.y) * currentScale)
                        if hypot(dx, dy) < 12 { break }
                        drag(dx, dy, center: center, height: max(250, height), app: app)
                    }
                    Thread.sleep(forTimeInterval: 0.6)
                    shot("t97_en_map_kanto_max")
                    _ = try checkLabels(app, expectedPresent: true)
                    for code in ["JP-08", "JP-11", "JP-12", "JP-13", "JP-14"] {
                        XCTAssertTrue(element("map.label.\(code)", in: app).exists ||
                                      element("map.label.\(code).relocated", in: app).exists,
                                      "Missing English Kanto label \(code)")
                    }
                }
            }
            app.terminate()
        }
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_DEMO_DATA", "-UITEST_RESET_LANGUAGE", "-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()
        app.terminate()
    }

    /// Collected items on the map: demo Tokyo / Kyoto / Osaka plus Hokkaido seeded as a location visit.
    func test3CollectedItemMarkers() throws {
        let app = launch("ja", "ja_JP", extraArguments: ["-UITEST_MAP_ITEM_HOKKAIDO"])
        _ = try checkLabels(app, expectedPresent: false)
        for code in ["JP-01", "JP-13", "JP-26", "JP-27"] {
            XCTAssertTrue(element("map.item.\(code)", in: app).waitForExistence(timeout: 5), "Missing item marker \(code)")
        }
        XCTAssertTrue(app.staticTexts["4/47 県"].firstMatch.waitForExistence(timeout: 5), "Count should follow collected items")
        shot("t97_items_01_default")

        let plus = app.buttons["map.zoomIn"].firstMatch
        let minus = app.buttons["map.zoomOut"].firstMatch
        for _ in 0..<3 { plus.tap() } // 2.05
        var labels = try checkLabels(app, expectedPresent: true)
        shot("t97_items_02_zoomed")

        // Estimate scale and map centre from unshifted labels, as in the Japanese zoom test.
        var known = labels.filter { anchors[$0.0] != nil && !relocatedIDs.contains($0.0) && !["JP-01", "JP-13", "JP-26", "JP-27"].contains($0.0) }
        var best: CGFloat = 0
        var scale: CGFloat = 0.88
        for a in known {
            for b in known {
                let d = anchors[b.0]!.x - anchors[a.0]!.x
                if abs(d) > abs(best) && abs(d) > 1 {
                    best = d
                    scale = (b.2.midX - a.2.midX) / d
                }
            }
        }
        let center = CGPoint(x: app.frame.midX, y: 395)
        let bottom = minus.frame.maxY + 10
        let mapHeight: CGFloat = 362
        print("MAP ITEM TEST scale=\(scale) known=\(known.map { $0.0 }) labels=\(labels.count) center=\(center) bottom=\(bottom)")

        func focus(_ target: CGPoint, zoom: CGFloat) throws {
            for _ in 0..<4 {
                let current = try visibleLabels(app).filter {
                    anchors[$0.0] != nil && !relocatedIDs.contains($0.0) && !["JP-01", "JP-13", "JP-26", "JP-27"].contains($0.0)
                }
                guard let ref = current.min(by: {
                    hypot($0.2.midX - center.x, $0.2.midY - center.y) < hypot($1.2.midX - center.x, $1.2.midY - center.y)
                }), let a = anchors[ref.0] else { return }
                let s = scale * zoom / 2.05
                let p = CGPoint(x: ref.2.midX + (target.x - a.x) * s, y: ref.2.midY + (target.y - a.y) * s)
                let dx = center.x - p.x
                let dy = center.y - p.y
                if hypot(dx, dy) < 12 { return }
                drag(dx, dy, center: center, height: mapHeight, app: app)
            }
        }

        func checkItemsClearOfNames(_ codes: [String]) throws {
            let names = try visibleLabels(app)
            for code in codes {
                let item = element("map.item.\(code)", in: app)
                guard item.exists else { continue }
                for name in names {
                    XCTAssertFalse(item.frame.insetBy(dx: 1, dy: 1).intersects(name.2), "Item \(code) covers \(name.1)")
                }
            }
        }

        try focus(CGPoint(x: 380, y: 775), zoom: 2.05)
        labels = try checkLabels(app, expectedPresent: true)
        try checkItemsClearOfNames(["JP-26", "JP-27"])
        shot("t97_items_03_kansai")

        plus.tap() // 2.40
        try focus(CGPoint(x: 380, y: 775), zoom: 2.4)
        try checkItemsClearOfNames(["JP-26", "JP-27"])
        shot("t97_items_04_kansai_closer")

        for _ in 0..<2 { minus.tap() }
        try focus(CGPoint(x: 786, y: 200), zoom: 1.7)
        try checkItemsClearOfNames(["JP-01"])
        XCTAssertTrue(element("map.item.JP-01", in: app).exists, "Hokkaido item should be visible")
        shot("t97_items_05_hokkaido")
        app.terminate()
    }

    /// T-100: every prefecture collected, so all 47 local specialty items show on the map and in the item row.
    func test4AllPrefectureItems() throws {
        let app = launch("ja", "ja_JP", extraArguments: ["-UITEST_MAP_ITEMS_ALL"])
        XCTAssertTrue(element("map.item.JP-02", in: app).waitForExistence(timeout: 5), "Aomori item should be visible")
        shot("t97_t100_01_default_all")

        let plus = app.buttons["map.zoomIn"].firstMatch
        let minus = app.buttons["map.zoomOut"].firstMatch
        for _ in 0..<3 { plus.tap() } // 2.05
        var labels = try checkLabels(app, expectedPresent: true)

        var known = labels.filter { anchors[$0.0] != nil && !relocatedIDs.contains($0.0) }
        var best: CGFloat = 0
        var scale: CGFloat = 0.88
        for a in known {
            for b in known {
                let d = anchors[b.0]!.x - anchors[a.0]!.x
                if abs(d) > abs(best) && abs(d) > 1 {
                    best = d
                    scale = (b.2.midX - a.2.midX) / d
                }
            }
        }
        let center = CGPoint(x: app.frame.midX, y: 395)
        let mapHeight: CGFloat = 362
        print("T100 scale=\(scale) known=\(known.map { $0.0 })")

        func focus(_ target: CGPoint, zoom: CGFloat) throws {
            for _ in 0..<5 {
                let current = try visibleLabels(app).filter { anchors[$0.0] != nil && !relocatedIDs.contains($0.0) }
                guard let ref = current.min(by: {
                    hypot($0.2.midX - center.x, $0.2.midY - center.y) < hypot($1.2.midX - center.x, $1.2.midY - center.y)
                }), let a = anchors[ref.0] else { return }
                let s = scale * zoom / 2.05
                let p = CGPoint(x: ref.2.midX + (target.x - a.x) * s, y: ref.2.midY + (target.y - a.y) * s)
                let dx = center.x - p.x
                let dy = center.y - p.y
                if hypot(dx, dy) < 12 { return }
                drag(dx, dy, center: center, height: mapHeight, app: app)
            }
        }

        try focus(CGPoint(x: 786, y: 200), zoom: 2.05)
        shot("t97_t100_02_hokkaido")

        try focus(CGPoint(x: 610, y: 690), zoom: 2.05)
        plus.tap() // 2.40
        try focus(CGPoint(x: 610, y: 690), zoom: 2.4)
        shot("t97_t100_03_kanto")

        try focus(CGPoint(x: 390, y: 770), zoom: 2.4)
        shot("t97_t100_04_kansai")

        try focus(CGPoint(x: 150, y: 890), zoom: 2.4)
        shot("t97_t100_04b_kyushu")

        // Zoom all the way back out to default 1.0 and verify map recenters (both Hokkaido and Okinawa visible).
        for _ in 0..<6 { minus.tap() }
        Thread.sleep(forTimeInterval: 0.8)
        let hokkaidoAfter = element("map.item.JP-01", in: app)
        let okinawaAfter = element("map.item.JP-47", in: app)
        XCTAssertTrue(hokkaidoAfter.exists && hokkaidoAfter.frame.midY > 180 && hokkaidoAfter.frame.midY < 580,
                      "Hokkaido should recenter after zoom-out: \(hokkaidoAfter.frame)")
        XCTAssertTrue(okinawaAfter.exists && okinawaAfter.frame.midX > 20 && okinawaAfter.frame.midY > 180,
                      "Okinawa should recenter after zoom-out: \(okinawaAfter.frame)")
        shot("t97_t100_05_items_row")
        let row = app.scrollViews.allElementsBoundByIndex.last
        if let row, row.exists {
            row.swipeLeft()
            shot("t97_t100_06_items_row_scrolled")
            row.swipeLeft()
            shot("t97_t100_07_items_row_scrolled2")
        }
        let seeAll = app.buttons["ぜんぶ見る"].firstMatch
        if seeAll.exists {
            seeAll.tap()
            Thread.sleep(forTimeInterval: 1.2)
            shot("t97_t100_08_see_all")
            app.swipeUp()
            shot("t97_t100_09_see_all_scrolled")
        }
        app.terminate()

        // Restore the plain demo state for later screenshots.
        let reset = launch("ja", "ja_JP")
        reset.terminate()
    }
}
