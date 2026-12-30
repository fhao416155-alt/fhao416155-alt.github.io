import XCTest

/// T-75: bottom bar docked to the bottom edge with the 設定 button at the far right,
/// and the settings page (language, skin, subscription, invite, legal links) in zh / ja / en.
final class SettingsTabScreenshotTests: XCTestCase {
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

    private func launch(lang: String, locale: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_DEMO_DATA", "-UITEST_RESET_LANGUAGE", "-AppleLanguages", "(\(lang))", "-AppleLocale", locale]
        app.launch()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let deny = springboard.alerts.buttons.matching(NSPredicate(format: "label IN %@", ["Don't Allow", "Don’t Allow"])).firstMatch
        if deny.exists { deny.tap() }
        XCTAssertTrue(element("screen.home", in: app).waitForExistence(timeout: 30), "Home did not appear")
        wait(2.0)
        return app
    }

    private func shot(_ name: String) {
        let data = XCUIScreen.main.screenshot().pngRepresentation
        try? data.write(to: outDir.appendingPathComponent("\(name).png"), options: .atomic)
    }

    private func openSettings(_ app: XCUIApplication) {
        let tab = element("tab.settings", in: app)
        XCTAssertTrue(tab.waitForExistence(timeout: 10), "Settings button missing from bottom bar")
        tab.tap()
        XCTAssertTrue(element("settings.language", in: app).waitForExistence(timeout: 10), "Settings page did not open")
        wait(1.2)
    }

    private func run(lang: String, locale: String, tag: String) {
        var app = launch(lang: lang, locale: locale)
        shot("set_\(tag)_01_home_bar")

        // The bell now only shows notifications.
        element("home.notices", in: app).tap()
        wait(1.5)
        shot("set_\(tag)_02_bell_notices")
        let noticeTitle = ["zh": "通知", "ja": "お知らせ", "en": "Notices"][tag] ?? ""
        XCTAssertTrue(app.navigationBars[noticeTitle].waitForExistence(timeout: 8) || app.staticTexts[noticeTitle].exists, "Bell did not open notifications")
        XCTAssertFalse(element("settings.language", in: app).exists, "Language choice should no longer be in the bell sheet")
        app.terminate()

        app = launch(lang: lang, locale: locale)
        openSettings(app)
        shot("set_\(tag)_03_settings_top")

        // Language choices are visible directly in the settings page.
        let title = element("settings.title", in: app)
        let expectedTitle = ["zh": "设置", "ja": "設定", "en": "Settings"][tag] ?? ""
        XCTAssertTrue(title.waitForExistence(timeout: 5), "Settings title missing")
        XCTAssertEqual(title.label, expectedTitle)
        XCTAssertTrue(element("language.system", in: app).isSelected, "Test did not start with the system language")

        let subscriptionRestore = ["zh-Hans": "恢复购买", "ja": "購入を復元", "en": "Restore purchases"]
        let subscriptionHeaders = ["zh-Hans": "订阅", "ja": "サブスク", "en": "Subscription"]
        func assertSubscriptionLanguage(_ code: String) {
            let restore = element("settings.restore", in: app)
            XCTAssertTrue(restore.waitForExistence(timeout: 5), "Subscription restore row missing")
            XCTAssertEqual(restore.label, subscriptionRestore[code] ?? "", "Subscription section did not change language")
            XCTAssertTrue(app.staticTexts[subscriptionHeaders[code] ?? ""].exists, "Subscription header did not change language")
        }
        assertSubscriptionLanguage(lang)

        // The Japanese test also switches away first, so every language tests a real change.
        if lang == "ja" {
            let english = element("language.en", in: app)
            XCTAssertTrue(english.waitForExistence(timeout: 6))
            english.tap()
            wait(0.8)
            XCTAssertEqual(element("settings.title", in: app).label, "Settings")
            assertSubscriptionLanguage("en")
        }

        let ja = element("language.ja", in: app).exists ? element("language.ja", in: app) : app.buttons["日本語"].firstMatch
        XCTAssertTrue(ja.waitForExistence(timeout: 6), "Japanese language choice missing")
        ja.tap()
        wait(1.2)
        shot("set_\(tag)_04_language_ja")
        XCTAssertTrue(ja.isSelected, "Japanese language was not selected")
        XCTAssertEqual(element("tab.settings", in: app).label, "設定")
        XCTAssertEqual(element("settings.title", in: app).label, "設定")
        assertSubscriptionLanguage("ja")

        let backName = lang == "zh-Hans" ? "zh-Hans" : lang
        let back = element("language.\(backName)", in: app)
        XCTAssertTrue(back.waitForExistence(timeout: 6), "Original language choice missing")
        back.tap()
        wait(1.2)
        XCTAssertEqual(element("settings.title", in: app).label, expectedTitle)
        XCTAssertTrue(back.isSelected, "Original language was not selected")
        assertSubscriptionLanguage(lang)

        // Skin list opens from the settings page.
        let themeRow = element("settings.theme", in: app)
        XCTAssertTrue(themeRow.waitForExistence(timeout: 6), "Skin row missing in settings")
        themeRow.tap()
        XCTAssertTrue(element("theme.picker", in: app).waitForExistence(timeout: 10), "Skin list did not open from settings")
        wait(1.2)
        shot("set_\(tag)_05_skin_list")
        // Actually select a skin and verify it is applied.
        let spring = element("theme.season_spring", in: app)
        XCTAssertTrue(spring.waitForExistence(timeout: 6), "Spring skin missing")
        spring.tap()
        wait(1.0)
        XCTAssertTrue(spring.isSelected, "Spring skin was not selected")
        let close = app.buttons["theme.close"].firstMatch
        XCTAssertTrue(close.exists, "Skin list close button missing")
        if close.exists { close.tap() }
        wait(1.0)
        shot("set_\(tag)_05b_skin_selected")

        // Reopen the list to verify persistence, then restore the dark anime skin.
        themeRow.tap()
        XCTAssertTrue(element("theme.picker", in: app).waitForExistence(timeout: 10))
        wait(0.8)
        XCTAssertTrue(element("theme.season_spring", in: app).isSelected, "Selected skin did not persist")
        let picker = element("theme.picker", in: app)
        let anime = element("theme.anime_boy", in: app)
        for _ in 0..<4 {
            if anime.exists && anime.isHittable { break }
            picker.swipeUp()
            wait(0.6)
        }
        XCTAssertTrue(anime.exists && anime.isHittable, "Anime skin missing")
        anime.tap()
        wait(0.8)
        XCTAssertTrue(anime.isSelected, "Anime skin was not selected")
        close.tap()
        wait(1.0)

        app.swipeUp()
        wait(1.0)
        shot("set_\(tag)_06_settings_bottom")
        XCTAssertTrue(element("settings.subscription", in: app).exists || element("settings.terms", in: app).exists, "Subscription / legal rows missing")

        // Subscription opens from the settings page.
        let subscription = element("settings.subscription", in: app)
        for _ in 0..<3 {
            if subscription.exists && subscription.isHittable { break }
            app.swipeDown()
            wait(0.6)
        }
        XCTAssertTrue(subscription.exists && subscription.isHittable, "Subscription row missing in settings")
        if subscription.exists && subscription.isHittable {
            subscription.tap()
            let paywall = element("pw.main", in: app)
            XCTAssertTrue(paywall.waitForExistence(timeout: 10) || element("pw.buy", in: app).exists, "Subscription did not open from settings")
            wait(1.0)
            shot("set_\(tag)_06b_subscription")
            let closeNames = ["zh": "关闭", "ja": "とじる", "en": "Close"]
            let closePaywall = app.buttons[closeNames[tag] ?? "Close"].firstMatch
            if closePaywall.exists {
                closePaywall.tap()
            } else {
                app.swipeDown()
            }
            wait(1.0)
        }

        // Other tabs still work with the new bar.
        element("tab.map", in: app).tap()
        wait(2.0)
        shot("set_\(tag)_07_map_bar")
        element("tab.tickets", in: app).tap()
        wait(2.0)
        shot("set_\(tag)_08_tickets_bar")
        element("tab.cat", in: app).tap()
        wait(2.0)
        shot("set_\(tag)_09_cat_bar")

        // Leave subsequent tests following their own simulated system language.
        openSettings(app)
        let system = element("language.system", in: app)
        for _ in 0..<4 {
            if system.exists && system.isHittable { break }
            app.swipeDown()
            wait(0.5)
        }
        XCTAssertTrue(system.exists && system.isHittable, "System language choice missing")
        system.tap()
        wait(0.8)
        XCTAssertTrue(system.isSelected, "System language was not restored")
        app.terminate()
    }

    func testSettingsZH() throws { run(lang: "zh-Hans", locale: "zh_CN", tag: "zh") }
    func testSettingsJA() throws { run(lang: "ja", locale: "ja_JP", tag: "ja") }
    func testSettingsEN() throws { run(lang: "en", locale: "en_US", tag: "en") }
}
