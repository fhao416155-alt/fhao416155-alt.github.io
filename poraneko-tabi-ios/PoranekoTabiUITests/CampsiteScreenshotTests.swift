import XCTest

/// T-72: real simulator captures of the campsite search.
/// Prefecture list (Osaka count), Osaka list, nearby map,
/// web-only detail (no Book), and Book opening an external reservation page.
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
        app.launchEnvironment["CAMP_DEMO_LOCATION"] = "34.6937,135.5023" // Osaka center for nearby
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

    private func tapPref(_ code: String, in app: XCUIApplication) {
        let chip = element("camps.pref.\(code)", in: app)
        for _ in 0..<10 where !(chip.exists && chip.isHittable) {
            app.swipeUp()
            wait(0.5)
        }
        XCTAssertTrue(chip.exists, "Pref chip \(code) missing")
        chip.tap()
        XCTAssertTrue(element("camps.list.pref", in: app).waitForExistence(timeout: 10))
        wait(1.2)
    }

    private func run(lang: String, locale: String, tag: String, full: Bool) {
        let app = launch(lang: lang, locale: locale)
        shot("camp_\(tag)_01_entry")
        openCamps(app)
        // Prefecture grid — Osaka count is visible on the JP-27 chip
        for _ in 0..<8 {
            let osakaChip = element("camps.pref.JP-27", in: app)
            if osakaChip.exists && osakaChip.isHittable { break }
            app.swipeUp()
            wait(0.5)
        }
        shot("camp_\(tag)_02_prefectures_osaka_visible")

        // Osaka list
        tapPref("JP-27", in: app)
        shot("camp_\(tag)_03_list_osaka")

        // Web-only detail: 豊国崎オートキャンプ場 (no book button)
        let webOnly = element("camps.row.cm5714", in: app)
        for _ in 0..<20 where !(webOnly.exists && webOnly.isHittable) {
            app.swipeUp()
            wait(0.5)
        }
        if webOnly.exists {
            webOnly.tap()
            XCTAssertTrue(element("screen.campDetail", in: app).waitForExistence(timeout: 10))
            wait(1.2)
            shot("camp_\(tag)_04_detail_web_only")
            // Book button must NOT exist for web-only
            XCTAssertFalse(element("camp.book", in: app).exists, "Web-only camp should not show Book")
            app.navigationBars.buttons.firstMatch.tap()
            wait(1.0)
        }

        // Book-capable Osaka detail (杜のテラス) — button present; open in ZZ test
        let booked = element("camps.row.cm2571", in: app)
        for _ in 0..<20 where !(booked.exists && booked.isHittable) {
            app.swipeUp()
            wait(0.5)
        }
        if booked.exists {
            booked.tap()
            XCTAssertTrue(element("screen.campDetail", in: app).waitForExistence(timeout: 10))
            wait(1.2)
            shot("camp_\(tag)_05_detail_with_book")
            XCTAssertTrue(element("camp.book", in: app).waitForExistence(timeout: 5), "Book button missing")
            app.navigationBars.buttons.firstMatch.tap()
            wait(1.0)
        }

        // Nearby map (demo location = Osaka) — wait for Apple Maps tiles to paint
        element("camps.mode.nearby", in: app).tap()
        wait(6.0)
        shot("camp_\(tag)_08_nearby_map")
        // MapKit keeps the app from reporting idle, so element taps can hang for minutes.
        // Tap the overlay buttons by screen position instead (iPhone 16, 393x852 pt).
        let locate = app.coordinate(withNormalizedOffset: CGVector(dx: 352.0 / 393.0, dy: 777.0 / 852.0))
        locate.tap()
        wait(6.0)
        shot("camp_\(tag)_08a_map_my_location")

        if full {
            let zoomIn = app.coordinate(withNormalizedOffset: CGVector(dx: 352.0 / 393.0, dy: 685.0 / 852.0))
            for _ in 0..<5 {
                zoomIn.tap()
                wait(1.2)
            }
            wait(6.0)
            shot("camp_\(tag)_08b_map_zoomed")
        }
    }

    func testCampsitesJA() { run(lang: "ja", locale: "ja_JP", tag: "ja", full: true) }

    /// Booking link-out, captured last so later screenshots are not affected by Safari chrome.
    func testCampsitesZZBookJA() {
        let lang = "ja", locale = "ja_JP", tag = "ja"
        let fresh = launch(lang: lang, locale: locale)
        openCamps(fresh)
        for _ in 0..<8 {
            let chip = element("camps.pref.JP-27", in: fresh)
            if chip.exists && chip.isHittable { break }
            fresh.swipeUp(); wait(0.5)
        }
        tapPref("JP-27", in: fresh)
        // 杜のテラス — confirmed reservation page
        let row = element("camps.row.cm2571", in: fresh)
        for _ in 0..<20 where !(row.exists && row.isHittable) {
            fresh.swipeUp(); wait(0.5)
        }
        XCTAssertTrue(row.exists, "Mori no Terrace row missing")
        row.tap()
        XCTAssertTrue(element("screen.campDetail", in: fresh).waitForExistence(timeout: 10))
        wait(1.2)
        shot("camp_\(tag)_09_detail_before_book")
        let book = element("camp.book", in: fresh)
        XCTAssertTrue(book.waitForExistence(timeout: 5), "Book button missing")
        book.tap()
        wait(8.0)
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        wait(12.0)
        let tip = safari.buttons["close"].firstMatch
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
