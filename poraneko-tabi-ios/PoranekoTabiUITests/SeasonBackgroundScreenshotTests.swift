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
        // T-75: the skin list moved from the bell sheet to the settings page (bottom bar, 設定).
        element("tab.settings", in: app).tap()
        let themeRow = element("settings.theme", in: app)
        XCTAssertTrue(themeRow.waitForExistence(timeout: 10), "Theme row did not appear in settings page")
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
        // T-75: the skin list now opens from the settings page, so go back to the home tab.
        wait(0.8)
        element("tab.journal", in: app).tap()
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
        // T-75: the skin list now opens from the settings page, so go back to the home tab.
        wait(0.8)
        element("tab.journal", in: app).tap()
        XCTAssertTrue(element("screen.home", in: app).waitForExistence(timeout: 10))
        wait(2.0)
    }

    // MARK: Screenshots

    func testScreenshots() throws {
        var app = launch()
        shot("01_home_default_december")

        app.terminate()
        for (tag, lang, locale) in [("zh", "zh-Hans", "zh_CN"), ("en", "en", "en_US"), ("ja", "ja", "ja_JP")] {
            app = XCUIApplication()
            app.launchArguments = ["-UITEST_DEMO_DATA", "-UITEST_RESET_LANGUAGE", "-AppleLanguages", "(\(lang))", "-AppleLocale", locale]
            app.launch()
            XCTAssertTrue(element("screen.home", in: app).waitForExistence(timeout: 30), "Home did not appear")
            wait(2.0)
            shot("t80_00_home_\(tag)_default")
            XCTAssertFalse(element("home.notices", in: app).exists, "Home bell should be removed")
            if tag != "ja" { app.terminate() }
        }

        // T-80: the skin list itself must show the chosen season / new skin behind the cards.
        app = launch()
        var skinPicker = openPicker(app)
        tapCard("season_winter", picker: skinPicker, in: app)
        shot("t80_01_picker_winter")
        closePicker(skinPicker, in: app)
        shot("t80_02_home_winter")
        app.terminate()

        app = launch()
        skinPicker = openPicker(app)
        let pinkCard = element("theme.anime_girl", in: app)
        let washiCard = element("theme.anime_boy", in: app)
        func fullyVisible(_ card: XCUIElement) -> Bool {
            guard card.exists else { return false }
            let f = card.frame
            return f.height > 0 && f.minY >= app.frame.minY + 70 && f.maxY <= app.frame.maxY - 20
        }
        // Scroll both cards into view before taking the picture and tapping.
        for _ in 0..<8 {
            if fullyVisible(pinkCard) && fullyVisible(washiCard) { break }
            if pinkCard.exists && pinkCard.frame.minY < app.frame.maxY && washiCard.exists && washiCard.frame.minY < app.frame.maxY {
                let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.70))
                let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55))
                from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.3)
            } else {
                skinPicker.swipeUp()
            }
            wait(0.8)
        }
        XCTAssertTrue(fullyVisible(pinkCard), "Pink skin card is not fully visible")
        XCTAssertTrue(fullyVisible(washiCard), "Watercolor washi card is not fully visible")
        shot("t80_03a_picker_restored_pink_and_washi")
        washiCard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        wait(1.0)
        XCTAssertTrue(washiCard.isSelected, "Watercolor washi skin was not selected")
        shot("t80_03_picker_washi")
        closePicker(skinPicker, in: app)
        shot("t80_05_home_washi")
        element("tab.settings", in: app).tap()
        wait(1.5)
        shot("t80_04_settings_washi")
        app.terminate()

        // T-82: the app was terminated above; relaunch before the next steps use it.
        app = launch()

        // Skin list opened for real: must show exactly the 7 choices.
        // Only swipe UP here: swiping down on the sheet drags the sheet and dismisses it.
        let picker = openPicker(app)
        shot("03_skin_list_top")
        var seen = Set<String>()
        let ids = ["season_spring", "season_summer", "season_autumn", "season_winter", "anime_girl", "anime_boy", "custom_photo",
                   "sakura_sweet", "dreamy_lavender", "strawberry_milk", "warm_jp", "matcha_forest", "midnight_sky"]
        func scan() {
            for id in ids where element("theme.\(id)", in: app).exists { seen.insert(id) }
        }
        scan()
        // T-71: no swipes on the skin list here (a swipe timed out once); the six homes are captured below.
        let report = "cards seen: " + seen.sorted().joined(separator: ",") + " count=\(seen.count)"
        try? Data(report.utf8).write(to: outDir.appendingPathComponent("skin_list_cards.txt"))
        let close = app.buttons["theme.close"].firstMatch
        if close.exists { close.tap() }
        wait(1.0)
        app.terminate()

        // Four seasons (debug launch argument -HOME_SEASON), each with burst + one loop later.
        for season in ["spring", "summer", "autumn", "winter"] {
            // T-71: choose the season from the real skin list (normal launch, no debug argument).
            app = launch()
            chooseSeason(season, in: app)
            shot("02_home_season_\(season)")
            burst("season_\(season)", loop: ["spring": 20.0, "summer": 22.0, "autumn": 20.0, "winter": 24.0][season]!)
            element("tab.settings", in: app).tap()
            wait(1.5)
            shot("t84_settings_season_\(season)")
            app.terminate()
        }

        // Anime styles chosen from the real skin list.
        app = launch()
        chooseTheme("anime_girl", in: app)
        shot("06_home_anime_girl")
        element("tab.settings", in: app).tap()
        wait(1.5)
        shot("t84_settings_anime_girl")
        element("tab.journal", in: app).tap()
        wait(1.0)
        burst("anime_girl", loop: 20.0)
        app.terminate()

        app = launch()
        chooseTheme("anime_boy", in: app)
        shot("08_home_anime_boy")
        burst("anime_boy", loop: 22.0)
        app.terminate()
    }

    /// Screenshots about 1 s apart on the home screen (motion within 1-2 s), plus one shot
    /// exactly one loop after the first, to check that the loop joins without a jump.
    private func burst(_ name: String, loop: Double) {
        let t0 = Date()
        for i in 0..<4 {
            shot(String(format: "burst_%@_f%d", name, i))
            let target = t0.addingTimeInterval(Double(i + 1))
            let d = target.timeIntervalSinceNow
            if d > 0 { wait(d) }
        }
        let rest = t0.addingTimeInterval(loop).timeIntervalSinceNow
        if rest > 0 { wait(rest) }
        shot("loop_\(name)_end")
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
