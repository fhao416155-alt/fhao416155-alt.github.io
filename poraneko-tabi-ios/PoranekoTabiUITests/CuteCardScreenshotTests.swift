import XCTest

/// T-96: home, ねこずかん and settings for the skins whose plain white cards got decoration.
final class CuteCardScreenshotTests: XCTestCase {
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
        wait(1.2)
        let data = XCUIScreen.main.screenshot().pngRepresentation
        try? data.write(to: outDir.appendingPathComponent("t96_\(name).png"), options: .atomic)
    }

    private func launch(custom: String? = nil, lang: String = "ja", locale: String = "ja_JP") -> XCUIApplication {
        let app = XCUIApplication()
        var args = ["-UITEST_DEMO_DATA", "-UITEST_RESET_LANGUAGE", "-AppleLanguages", "(\(lang))", "-AppleLocale", locale]
        if let custom { args += ["-UITEST_SETTINGS_THEME", custom] }
        app.launchArguments = args
        app.launch()
        XCTAssertTrue(element("screen.home", in: app).waitForExistence(timeout: 30), "Home did not appear")
        wait(1.5)
        return app
    }

    private func choose(_ id: String, in app: XCUIApplication) {
        element("tab.settings", in: app).tap()
        let row = element("settings.theme", in: app)
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Theme row missing")
        row.tap()
        let picker = element("theme.picker", in: app)
        XCTAssertTrue(picker.waitForExistence(timeout: 10), "Theme picker did not open")
        wait(1.0)
        let card = element("theme.\(id)", in: app)
        for _ in 0..<16 {
            if card.exists && card.isHittable {
                let y = card.frame.midY
                if y > app.frame.minY + 100 && y < app.frame.maxY - 80 { break }
            }
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.78))
            let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.30))
            from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.2)
            wait(0.5)
        }
        XCTAssertTrue(card.exists, "Theme card \(id) missing")
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        wait(1.0)
        let close = app.buttons["theme.close"].firstMatch
        if close.waitForExistence(timeout: 5) { close.tap() }
        wait(1.0)
    }

    private func capture(_ tag: String, in app: XCUIApplication) {
        element("tab.journal", in: app).tap()
        XCTAssertTrue(element("screen.home", in: app).waitForExistence(timeout: 10))
        shot("\(tag)_home")
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.68))
        let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.36))
        from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.2)
        shot("\(tag)_home_ticket")
        element("tab.cat", in: app).tap()
        wait(1.0)
        shot("\(tag)_zukan")
        element("tab.tickets", in: app).tap()
        wait(1.0)
        shot("\(tag)_tickets")
        element("tab.map", in: app).tap()
        wait(1.0)
        shot("\(tag)_map")
        element("tab.journal", in: app).tap()
        wait(0.6)
        element("tab.settings", in: app).tap()
        XCTAssertTrue(element("settings.title", in: app).waitForExistence(timeout: 10))
        shot("\(tag)_settings")
    }

    func testCuteCards() throws {
        // Pick winter from the skin list. A previous UI test can leave another skin saved.
        var app = launch()
        choose("season_winter", in: app)
        capture("winter", in: app)
        app.terminate()

        for (id, tag) in [("anime_boy", "anime_summer"), ("anime_girl", "anime_girl"), ("spring", "spring"), ("summer", "summer"), ("autumn", "autumn")] {
            app = launch()
            choose(id == "spring" || id == "summer" || id == "autumn" ? "season_\(id)" : id, in: app)
            capture(tag, in: app)
            app.terminate()
        }

        app = launch(custom: "custom_photo_day")
        choose("custom_photo", in: app)
        capture("custom_photo", in: app)
        app.terminate()

        // Header title plate in English and Simplified Chinese, longest-looking subtitles.
        for (lang, locale, tag) in [("en", "en_US", "anime_summer_en"), ("zh-Hans", "zh_CN", "anime_summer_zh")] {
            app = launch(lang: lang, locale: locale)
            choose("anime_boy", in: app)
            element("tab.journal", in: app).tap()
            XCTAssertTrue(element("screen.home", in: app).waitForExistence(timeout: 10))
            shot("\(tag)_home")
            app.terminate()
        }
    }
}
