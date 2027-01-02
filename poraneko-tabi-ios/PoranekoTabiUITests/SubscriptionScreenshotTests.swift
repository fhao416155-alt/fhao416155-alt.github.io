import XCTest

/// Real simulator screenshots of the subscription paywall + settings invite block.
/// Uses -UITEST_FORCE_LOCKED so capture is gated and the paywall appears.
final class SubscriptionScreenshotTests: XCTestCase {
    private var app: XCUIApplication!

    private func launch(lang: String, locale: String) {
        app = XCUIApplication()
        app.launchArguments = [
            "-UITEST_DEMO_DATA", "-UITEST_RESET_LANGUAGE",
            "-UITEST_FORCE_LOCKED",
            "-AppleLanguages", "(\(lang))",
            "-AppleLocale", locale,
        ]
        app.launch()
    }

    private func shot(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        // UI tests inside the simulator do not inherit SCREENSHOT_DIR, so always
        // write the same folder the other screenshot tests use.
        let data = shot.pngRepresentation
        var dirs = [URL(fileURLWithPath: "/tmp/poraneko-screenshots", isDirectory: true)]
        if let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"], !dir.isEmpty {
            dirs.append(URL(fileURLWithPath: dir, isDirectory: true))
        }
        for dir in dirs {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try? data.write(to: dir.appendingPathComponent(name + ".png"))
        }
    }

    private func tapCapture() {
        let capture = app.descendants(matching: .any)["tab.capture"]
        if capture.waitForExistence(timeout: 4) {
            capture.tap()
            return
        }
        // Center button on the floating tab bar
        let c = app.coordinate(withNormalizedOffset: CGVector(dx: 2.5 / 6.0, dy: 0.93))
        c.tap()
    }

    private func openNotices() {
        // T-75: subscription and invite moved from the bell sheet to the settings page.
        let gear = app.descendants(matching: .any)["tab.settings"]
        if gear.waitForExistence(timeout: 5) {
            gear.tap()
        } else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.95)).tap()
        }
        _ = app.descendants(matching: .any)["settings.language"].waitForExistence(timeout: 8)
            || app.descendants(matching: .any)["settings.subscription"].waitForExistence(timeout: 4)
    }

    func testPaywallZH() throws {
        launch(lang: "zh-Hans", locale: "zh_CN")
        tapCapture()
        let pw = app.descendants(matching: .any)["pw.main"]
        XCTAssertTrue(pw.waitForExistence(timeout: 10), "paywall should open when locked capture is tapped")
        shot("sub_zh_01_paywall")
        _ = app.descendants(matching: .any)["pw.fine"].waitForExistence(timeout: 2)
        shot("sub_zh_02_paywall_fine")
    }

    func testPaywallJA() throws {
        launch(lang: "ja", locale: "ja_JP")
        tapCapture()
        XCTAssertTrue(app.descendants(matching: .any)["pw.main"].waitForExistence(timeout: 10))
        shot("sub_ja_01_paywall")
    }

    func testPaywallEN() throws {
        launch(lang: "en", locale: "en_US")
        tapCapture()
        XCTAssertTrue(app.descendants(matching: .any)["pw.main"].waitForExistence(timeout: 10))
        shot("sub_en_01_paywall")
    }

    func testSettingsInviteZH() throws {
        launch(lang: "zh-Hans", locale: "zh_CN")
        openNotices()
        let sub = app.descendants(matching: .any)["settings.subscription"]
        if sub.waitForExistence(timeout: 6) {
            app.swipeUp()
            shot("sub_zh_03_settings_invite")
            sub.tap()
        } else {
            app.swipeUp()
            shot("sub_zh_03_settings_invite")
        }
        _ = app.descendants(matching: .any)["pw.main"].waitForExistence(timeout: 6)
        shot("sub_zh_04_settings_to_paywall")
    }

    func testTrialPaywallZH() throws {
        app = XCUIApplication()
        app.launchArguments = [
            "-AppleLanguages", "(zh-Hans)",
            "-AppleLocale", "zh_CN",
        ]
        app.launch()
        tapCapture()
        let pw = app.descendants(matching: .any)["pw.main"]
        XCTAssertTrue(pw.waitForExistence(timeout: 10), "new-user paywall should open")
        shot("sub_zh_05_trial_paywall")
    }

    func testJapaneseHomeAndDetail() throws {
        app = XCUIApplication()
        app.launchArguments = [
            "-UITEST_DEMO_DATA", "-UITEST_RESET_LANGUAGE",
            "-UITEST_PORTRAIT_DEMO",
            "-AppleLanguages", "(ja)",
            "-AppleLocale", "ja_JP",
        ]
        app.launch()
        let featured = app.descendants(matching: .any)["home.featured"]
        XCTAssertTrue(featured.waitForExistence(timeout: 12), "home featured photo should appear")
        shot("kanji_ja_01_home")
        featured.tap()
        let detail = app.descendants(matching: .any)["entry.detail"]
        if !detail.waitForExistence(timeout: 4), featured.exists {
            featured.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)).tap()
        }
        XCTAssertTrue(detail.waitForExistence(timeout: 10), "detail should open")
        shot("kanji_ja_02_detail")
    }
}
