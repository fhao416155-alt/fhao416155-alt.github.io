import XCTest

/// T-69: real simulator captures of the six animated home backgrounds.
/// Screenshots: default home (December = winter), spring/summer/autumn via -HOME_SEASON,
/// the skin list, and anime girl / anime boy chosen from the skin list.
/// Recordings: each test writes marker files (record_<name>.start / .stop) into the
/// screenshot folder; the workflow records the simulator screen between the markers.
final class SeasonBackgroundScreenshotTests: XCTestCase {
    private let outDir = URL(fileURLWithPath: "/tmp/poraneko-screenshots", isDirectory: true)

    override func setUpWithError() throws {
        continueAfterFailure = false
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

    private func launch(season: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        var args = ["-UITEST_DEMO_DATA", "-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        if let season { args += ["-HOME_SEASON", season] }
        app.launchArguments = args
        app.launch()
        XCTAssertTrue(element("screen.home", in: app).waitForExistence(timeout: 30), "Home did not appear")
        wait(2.0)
        return app
    }

    private func shot(_ name: String) {
        let data = XCUIScreen.main.screenshot().pngRepresentation
        try? data.write(to: outDir.appendingPathComponent("\(name).png"), options: .atomic)
    }

    private func marker(_ name: String) {
        try? Data("1".utf8).write(to: outDir.appendingPathComponent(name))
    }

    private func openPicker(_ app: XCUIApplication) -> XCUIElement {
        // Build 26 has no theme button on the home header; the skin list opens from
        // the bell (notices/settings) sheet -> "着せ替え" row.
        element("home.notices", in: app).tap()
        let themeRow = app.buttons["着せ替え"].firstMatch
        XCTAssertTrue(themeRow.waitForExistence(timeout: 10), "Theme row did not appear in notices sheet")
        themeRow.tap()
        let picker = element("theme.picker", in: app)
        XCTAssertTrue(picker.waitForExistence(timeout: 10), "Theme picker did not open")
        wait(1.2)
        return picker
    }

    private func chooseTheme(_ id: String, in app: XCUIApplication) {
        let picker = openPicker(app)
        let card = element("theme.\(id)", in: app)
        for _ in 0..<8 {
            if card.exists && card.isHittable { break }
            picker.swipeUp()
            wait(0.6)
        }
        XCTAssertTrue(card.exists, "Theme card \(id) missing")
        card.tap()
        wait(1.0)
        let close = app.buttons["theme.close"].firstMatch
        if close.exists { close.tap() } else { picker.swipeDown() }
        XCTAssertTrue(element("screen.home", in: app).waitForExistence(timeout: 10))
        wait(2.0)
    }

    // MARK: Screenshots

    func testScreenshots() throws {
        // Make sure the default skin is selected (fresh state).
        var app = launch()
        shot("01_home_default_december_winter")
        for season in ["spring", "summer", "autumn", "winter"] {
            app.terminate()
            app = launch(season: season)
            shot("02_home_season_\(season)")
        }
        app.terminate()
        app = launch()
        var picker = openPicker(app)
        shot("03_skin_list_top")
        picker.swipeUp(); wait(1.0)
        shot("04_skin_list_scrolled")
        picker.swipeUp(); wait(1.0)
        shot("05_skin_list_bottom")
        app.buttons["theme.close"].firstMatch.tap()
        wait(1.0)

        chooseTheme("anime_girl", in: app)
        shot("06_home_anime_girl")
        picker = openPicker(app)
        for _ in 0..<3 { picker.swipeUp(); wait(0.5) }
        shot("07_skin_list_anime_girl_selected")
        app.buttons["theme.close"].firstMatch.tap()
        wait(1.0)

        chooseTheme("anime_boy", in: app)
        shot("08_home_anime_boy")
        picker = openPicker(app)
        for _ in 0..<3 { picker.swipeUp(); wait(0.5) }
        shot("09_skin_list_anime_boy_selected")
        app.buttons["theme.close"].firstMatch.tap()
        wait(1.0)

        // Back to the default skin for the recordings.
        chooseTheme("warm_jp", in: app)
        shot("10_home_default_again")
    }

    // MARK: Recordings (marker-driven)

    private func recordHold(_ name: String, seconds: Double) {
        marker("record_\(name).start")
        wait(seconds)
        marker("record_\(name).stop")
        wait(3.0)
    }

    func testRecordWinter() throws {
        _ = launch()
        recordHold("winter", seconds: 76)
    }

    func testRecordSpring() throws {
        _ = launch(season: "spring")
        recordHold("spring", seconds: 62)
    }

    func testRecordSummer() throws {
        _ = launch(season: "summer")
        recordHold("summer", seconds: 62)
    }

    func testRecordAutumn() throws {
        _ = launch(season: "autumn")
        recordHold("autumn", seconds: 62)
    }

    func testRecordAnimeGirl() throws {
        let app = launch()
        chooseTheme("anime_girl", in: app)
        recordHold("anime_girl", seconds: 62)
    }

    func testRecordAnimeBoy() throws {
        let app = launch()
        chooseTheme("anime_boy", in: app)
        recordHold("anime_boy", seconds: 70)
    }
}
