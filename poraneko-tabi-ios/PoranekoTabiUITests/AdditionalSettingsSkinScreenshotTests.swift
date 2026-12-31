import XCTest

/// Settings screenshots for the watercolor skin, custom photos and retained non-anime skins.
final class AdditionalSettingsSkinScreenshotTests: XCTestCase {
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

    private func launch(_ requested: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        var args = ["-UITEST_DEMO_DATA", "-UITEST_RESET_LANGUAGE", "-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        if let requested { args += ["-UITEST_SETTINGS_THEME", requested] }
        app.launchArguments = args
        app.launch()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let deny = springboard.alerts.buttons.matching(NSPredicate(format: "label IN %@", ["Don’t Allow", "Don't Allow"])).firstMatch
        if deny.exists { deny.tap() }
        XCTAssertTrue(element("screen.home", in: app).waitForExistence(timeout: 30), "Home did not appear")
        let tab = element("tab.settings", in: app)
        XCTAssertTrue(tab.waitForExistence(timeout: 10))
        tab.tap()
        XCTAssertTrue(element("settings.language", in: app).waitForExistence(timeout: 10), "Settings did not open")
        wait(1.0)
        return app
    }

    private func shot(_ name: String) {
        wait(1.0)
        let data = XCUIScreen.main.screenshot().pngRepresentation
        do {
            try data.write(to: outDir.appendingPathComponent("t89_settings_\(name).png"), options: .atomic)
        } catch {
            XCTFail("Could not save settings screenshot \(name): \(error)")
        }
    }

    private func choose(_ id: String, in app: XCUIApplication) {
        let row = element("settings.theme", in: app)
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        let picker = element("theme.picker", in: app)
        XCTAssertTrue(picker.waitForExistence(timeout: 10), "Theme picker did not open")
        wait(1.0)
        let card = element("theme.\(id)", in: app)

        func visible() -> Bool {
            guard card.exists && card.isHittable else { return false }
            let y = card.frame.midY
            return y > app.frame.minY + 100 && y < app.frame.maxY - 80
        }

        for _ in 0..<16 {
            if visible() { break }
            XCTAssertFalse(element("theme.watercolor_washi", in: app).exists, "Retired watercolor skin must not appear in the picker")
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.78))
            let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.30))
            from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.2)
            wait(0.5)
        }
        XCTAssertFalse(element("theme.watercolor_washi", in: app).exists, "Retired watercolor skin must not appear in the picker")
        XCTAssertTrue(visible(), "Theme card \(id) is not visible")
        if visible() {
            card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            wait(1.0)
            XCTAssertTrue(card.isSelected, "Theme \(id) was not selected")
        }
        let close = app.buttons["theme.close"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        close.tap()
        wait(1.0)
        XCTAssertTrue(element("settings.title", in: app).waitForExistence(timeout: 10))
    }

    func testAdditionalSettingsSkins() throws {
        // Available skins are selected through the real skin list.
        for (id, name) in [
            ("custom_photo", "custom_photo_day"),
            ("custom_photo", "custom_photo_night"),
            ("custom_photo", "custom_photo_none")
        ] {
            let app = launch(id == "custom_photo" ? name : nil)
            choose(id, in: app)
            shot(name)
            if name == "custom_photo_day" {
                app.swipeUp()
                wait(0.5)
                app.swipeUp()
                shot(name + "_bottom")
            }
            app.terminate()
        }

        // These older skins are no longer offered in the skin list.
        // Explicit debug launches render their actual settings pages.
        for id in ["watercolor_washi", "sakura_sweet", "dreamy_lavender", "strawberry_milk", "matcha_forest", "midnight_sky", "original_warm"] {
            let app = launch(id)
            shot(id)
            if id == "watercolor_washi" {
                app.swipeUp()
                wait(0.5)
                app.swipeUp()
                shot(id + "_bottom")
            }
            app.terminate()
        }

        // Restore the state saved before the debug screenshot launches.
        let app = launch()
        app.terminate()
    }
}
