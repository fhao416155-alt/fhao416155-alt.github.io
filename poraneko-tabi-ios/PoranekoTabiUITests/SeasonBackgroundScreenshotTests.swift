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

    /// Scroll the skin list until the card is on screen, then tap it.
    private func tapCard(_ id: String, picker: XCUIElement, in app: XCUIApplication) {
        let card = element("theme.\(id)", in: app)
        for _ in 0..<8 {
            if card.exists && card.isHittable { break }
            picker.swipeUp()
            wait(0.6)
        }
        if !(card.exists && card.isHittable) {
            for _ in 0..<8 {
                if card.exists && card.isHittable { break }
                picker.swipeDown()
                wait(0.6)
            }
        }
        XCTAssertTrue(card.exists, "Theme card \(id) missing")
        card.tap()
        wait(1.0)
    }

    private func closePicker(_ picker: XCUIElement, in app: XCUIApplication) {
        let close = app.buttons["theme.close"].firstMatch
        if close.exists { close.tap() } else { picker.swipeDown() }
        XCTAssertTrue(element("screen.home", in: app).waitForExistence(timeout: 10))
        wait(2.0)
    }

    private func chooseSeason(_ season: String, in app: XCUIApplication) {
        let picker = openPicker(app)
        tapCard("season_\(season)", picker: picker, in: app)
        closePicker(picker, in: app)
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
        var app = launch()
        shot("01_home_default_december")

        // Skin list: must show exactly the 7 choices.
        var picker = openPicker(app)
        shot("03_skin_list_top")
        picker.swipeUp(); wait(1.0)
        shot("04_skin_list_middle")
        picker.swipeUp(); wait(1.0)
        shot("05_skin_list_bottom")
        var seen = Set<String>()
        for _ in 0..<3 { picker.swipeDown(); wait(0.5) }
        for pass in 0..<4 {
            for id in ["season_spring", "season_summer", "season_autumn", "season_winter", "anime_girl", "anime_boy", "custom_photo",
                       "sakura_sweet", "dreamy_lavender", "strawberry_milk", "warm_jp", "matcha_forest", "midnight_sky"] {
                if element("theme.\(id)", in: app).exists { seen.insert(id) }
            }
            if pass < 3 { picker.swipeUp(); wait(0.6) }
        }
        let report = "cards seen: " + seen.sorted().joined(separator: ",") + " count=\(seen.count)"
        try? Data(report.utf8).write(to: outDir.appendingPathComponent("skin_list_cards.txt"))
        app.buttons["theme.close"].firstMatch.tap()
        wait(1.0)
        app.terminate()

        // Four seasons chosen from the skin list (no -HOME_SEASON).
        for season in ["spring", "summer", "autumn", "winter"] {
            app = launch()
            chooseSeason(season, in: app)
            shot("02_home_season_\(season)")
            burst("season_\(season)")
            app.terminate()
        }

        app = launch()
        chooseTheme("anime_girl", in: app)
        shot("06_home_anime_girl")
        burst("anime_girl")
        picker = openPicker(app)
        for _ in 0..<3 { picker.swipeUp(); wait(0.5) }
        shot("07_skin_list_anime_girl_selected")
        app.buttons["theme.close"].firstMatch.tap()
        wait(1.0)
        app.terminate()

        app = launch()
        chooseTheme("anime_boy", in: app)
        shot("08_home_anime_boy")
        burst("anime_boy")
        picker = openPicker(app)
        for _ in 0..<3 { picker.swipeUp(); wait(0.5) }
        shot("09_skin_list_anime_boy_selected")
        app.buttons["theme.close"].firstMatch.tap()
        wait(1.0)
        app.terminate()

        // Custom photo choice still present.
        app = launch()
        picker = openPicker(app)
        for _ in 0..<3 { picker.swipeUp(); wait(0.5) }
        shot("11_skin_list_custom_photo")
        app.buttons["theme.close"].firstMatch.tap()
        wait(1.0)

        // Back to the default for the recordings.
        chooseSeason("winter", in: app)
        shot("10_home_default_again")
    }

    /// Several screenshots about 1 s apart on the home screen, to check the drifting motion.
    private func burst(_ name: String) {
        for i in 0..<5 {
            shot(String(format: "burst_%@_f%d", name, i))
            wait(1.0)
        }
    }

    // MARK: Recordings (marker-driven)

    private func recordHold(_ name: String, seconds: Double) {
        marker("record_\(name).start")
        wait(seconds)
        marker("record_\(name).stop")
        wait(3.0)
    }

    func testRecordWinter() throws {
        let app = launch()
        chooseSeason("winter", in: app)
        recordHold("winter", seconds: 12)
    }

    func testRecordSpring() throws {
        let app = launch()
        chooseSeason("spring", in: app)
        recordHold("spring", seconds: 12)
    }

    func testRecordSummer() throws {
        let app = launch()
        chooseSeason("summer", in: app)
        recordHold("summer", seconds: 12)
    }

    func testRecordAutumn() throws {
        let app = launch()
        chooseSeason("autumn", in: app)
        recordHold("autumn", seconds: 12)
    }

    func testRecordAnimeGirl() throws {
        let app = launch()
        chooseTheme("anime_girl", in: app)
        recordHold("anime_girl", seconds: 12)
    }

    func testRecordAnimeBoy() throws {
        let app = launch()
        chooseTheme("anime_boy", in: app)
        recordHold("anime_boy", seconds: 12)
    }
}
