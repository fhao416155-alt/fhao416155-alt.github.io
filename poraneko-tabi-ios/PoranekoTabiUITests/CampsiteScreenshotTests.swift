import XCTest

/// T-72: real simulator captures of the campsite search.
/// Entry on home, prefecture picker, list by prefecture, nearby (fixed demo location via CAMP_DEMO_LOCATION,
/// the only debug switch, used because the simulator has no user to answer the location prompt),
/// detail with a real photo, detail with the placeholder, and the "Book" button opening the link.
final class CampsiteScreenshotTests: XCTestCase {
    private let outDir = URL(fileURLWithPath: "/tmp/poraneko-screenshots", isDirectory: true)

    override func setUpWithError() throws {
        continueAfterFailure = true
        try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
    }

    private func element(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func wait(_ seconds: Double) {
        let exp = expectation(description: "wait")
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { exp.fulfill() }
        _ = XCTWaiter.wait(for: [exp], timeout: seconds + 5)
    }

    private func shot(_ name: String) {
        let data = XCUIScreen.main.screenshot().pngRepresentation
        try? data.write(to: outDir.appendingPathComponent("\(name).png"), options: .atomic)
    }

    private func launch(lang: String, locale: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_DEMO_DATA", "-AppleLanguages", "(\(lang))", "-AppleLocale", locale]
        app.launchEnvironment["CAMP_DEMO_LOCATION"] = "35.6762,139.6503"
        app.launch()
        XCTAssertTrue(element("screen.home", in: app).waitForExistence(timeout: 30), "Home did not appear")
        wait(2.0)
        return app
    }

    private func openCamps(_ app: XCUIApplication) {
        let entry = element("home.camps", in: app)
        XCTAssertTrue(entry.waitForExistence(timeout: 10), "Campsite entry missing")
        entry.tap()
        XCTAssertTrue(element("screen.camps", in: app).waitForExistence(timeout: 10), "Campsite screen did not open")
        wait(1.2)
    }

    private func run(lang: String, locale: String, tag: String, full: Bool) {
        let app = launch(lang: lang, locale: locale)
        shot("camp_\(tag)_01_entry")
        openCamps(app)
        shot("camp_\(tag)_02_prefectures")

        // Tokyo
        let tokyo = element("camps.pref.JP-13", in: app)
        for _ in 0..<6 where !(tokyo.exists && tokyo.isHittable) {
            app.swipeUp()
            wait(0.6)
        }
        XCTAssertTrue(tokyo.exists, "Tokyo chip missing")
        tokyo.tap()
        XCTAssertTrue(element("camps.list.pref", in: app).waitForExistence(timeout: 10))
        wait(1.2)
        shot("camp_\(tag)_03_list_tokyo")

        // Detail of a Tokyo campsite without photo (placeholder)
        let rows = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'camps.row.'"))
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 10), "No campsite rows")
        rows.element(boundBy: 0).tap()
        XCTAssertTrue(element("screen.campDetail", in: app).waitForExistence(timeout: 10), "Detail did not open")
        wait(1.2)
        shot("camp_\(tag)_04_detail_placeholder")

        app.navigationBars.buttons.firstMatch.tap()
        wait(1.0)

        // Hokkaido -> 美笛キャンプ場 has a real photo and a verified booking page
        element("camps.changePref", in: app).tap()
        wait(1.0)
        let hokkaido = element("camps.pref.JP-01", in: app)
        for _ in 0..<6 where !(hokkaido.exists && hokkaido.isHittable) {
            app.swipeUp()
            wait(0.6)
        }
        XCTAssertTrue(hokkaido.exists, "Hokkaido chip missing")
        hokkaido.tap()
        XCTAssertTrue(element("camps.list.pref", in: app).waitForExistence(timeout: 10))
        wait(1.0)
        if full { shot("camp_\(tag)_06_list_hokkaido") }
        let photoRow = element("camps.row.n3704130670", in: app)
        for _ in 0..<20 where !(photoRow.exists && photoRow.isHittable) {
            app.swipeUp()
            wait(0.6)
        }
        XCTAssertTrue(photoRow.exists, "Bibai Midori / Midori camp row missing")
        shot("camp_\(tag)_06b_list_with_photo")
        photoRow.tap()
        XCTAssertTrue(element("screen.campDetail", in: app).waitForExistence(timeout: 10))
        wait(1.2)
        shot("camp_\(tag)_07_detail_photo")

        if !full {
            app.navigationBars.buttons.firstMatch.tap()
            wait(1.0)
            element("camps.mode.nearby", in: app).tap()
            wait(2.5)
            shot("camp_\(tag)_08_nearby_map")
            let locate = element("camps.map.myLocation", in: app)
            if locate.waitForExistence(timeout: 5) {
                locate.tap()
                wait(1.5)
                shot("camp_\(tag)_08a_map_my_location")
            }
        }

        if full {
            app.navigationBars.buttons.firstMatch.tap()
            wait(1.0)
            // Nearby
            element("camps.mode.nearby", in: app).tap()
            wait(2.5)
            // Nearby is now a big map: zoomed out it shows counted clusters.
            shot("camp_\(tag)_08_nearby")
            // Back to your location (demo location: central Tokyo), zoomed in so the blue dot and its label show.
            let locate = element("camps.map.myLocation", in: app)
            if locate.waitForExistence(timeout: 5) {
                locate.tap()
                wait(1.5)
                shot("camp_\(tag)_08a_map_my_location")
                let zoomOut = element("camps.map.zoomOut", in: app)
                for _ in 0..<4 {
                    zoomOut.tap()
                    wait(0.6)
                }
                wait(0.8)
            }
            let zoomIn = element("camps.map.zoomIn", in: app)
            if zoomIn.waitForExistence(timeout: 5) {
                for _ in 0..<6 {
                    zoomIn.tap()
                    wait(0.7)
                }
                wait(1.0)
                shot("camp_\(tag)_08b_map_zoomed")
                let pins = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'camps.map.pin.'"))
                var tapped = false
                for i in 0..<pins.count {
                    let pin = pins.element(boundBy: i)
                    if pin.exists && pin.frame.midY > 220 && pin.frame.midY < 700 && pin.frame.midX > 30 && pin.frame.midX < 360 {
                        pin.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                        tapped = true
                        break
                    }
                }
                if tapped, element("screen.campDetail", in: app).waitForExistence(timeout: 8) {
                    wait(1.2)
                    shot("camp_\(tag)_08c_map_pin_detail")
                    app.navigationBars.buttons.firstMatch.tap()
                    wait(1.0)
                }
            }

        }
    }

    func testCampsitesJA() { run(lang: "ja", locale: "ja_JP", tag: "ja", full: true) }
    /// Booking link-out, captured last (separate test) so no later screenshot carries "< Safari".
    func testCampsitesZZBookJA() {
        let lang = "ja", locale = "ja_JP", tag = "ja"
            // Book button -> external link. Runs in its own test after all languages,
            // so the "< Safari" back-link that iOS shows after opening Safari does not appear on any
            // list / detail / nearby screenshot.
            let fresh = launch(lang: lang, locale: locale)
            openCamps(fresh)
            let tokyo2 = element("camps.pref.JP-13", in: fresh)
            for _ in 0..<6 where !(tokyo2.exists && tokyo2.isHittable) {
                fresh.swipeUp()
                wait(0.6)
            }
            tokyo2.tap()
            XCTAssertTrue(element("camps.list.pref", in: fresh).waitForExistence(timeout: 10))
            wait(1.2)
            // 山田大橋キャンプ場 (now 3rdプレイスあきる野) — Book opens its nap-camp booking page.
            let yamada = element("camps.row.n2327838891", in: fresh)
            for _ in 0..<12 where !(yamada.exists && yamada.isHittable) {
                fresh.swipeUp()
                wait(0.6)
            }
            XCTAssertTrue(yamada.exists, "Yamada Ohashi / 3rd Place row missing")
            yamada.tap()
            XCTAssertTrue(element("screen.campDetail", in: fresh).waitForExistence(timeout: 10))
            wait(1.2)
            shot("camp_\(tag)_09_detail_before_book")
            let book = element("camp.book", in: fresh)
            XCTAssertTrue(book.waitForExistence(timeout: 5), "Book button missing")
            book.tap()
            wait(8.0)
            let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
            // Do NOT tap any "Close" button here: on the previous run XCUITest resolved
            // buttons["Close"] to Safari's StopButton and stopped the page load, leaving the Start Page.
            // The "Start Page" tip card has its own small close button labelled "close" (lowercase).
            wait(12.0)
            let tip = safari.buttons["close"].firstMatch
            // Only the tip card's small "x" (top area of the card); never a toolbar button.
            if tip.exists && tip.identifier != "StopButton" && tip.frame.minY < 200 && tip.frame.width < 60 && tip.isHittable {
                tip.tap()
                wait(3.0)
            }
            wait(8.0)
            shot("camp_\(tag)_10_book_opened_site")
            try? safari.debugDescription.write(to: outDir.appendingPathComponent("safari_hierarchy_site.txt"), atomically: true, encoding: .utf8)
    }

    func testCampsitesZH() { run(lang: "zh-Hans", locale: "zh_CN", tag: "zh", full: false) }
    func testCampsitesEN() { run(lang: "en", locale: "en_US", tag: "en", full: false) }
}
