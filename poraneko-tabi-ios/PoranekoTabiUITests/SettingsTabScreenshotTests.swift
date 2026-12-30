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

    private let languageNames: [String: [String]] = [
        "system": ["跟随系统", "システムに合わせる", "Follow system"],
        "zh-Hans": ["简体中文"],
        "en": ["English"],
        "ja": ["日本語"]
    ]

    private func languageName(_ code: String, current: String) -> String {
        if code == "system" {
            return ["zh-Hans": "跟随系统", "ja": "システムに合わせる", "en": "Follow system"][current] ?? ""
        }
        return languageNames[code]?.first ?? ""
    }

    private func openLanguageMenu(_ app: XCUIApplication) {
        let menu = element("settings.language.menu", in: app)
        for _ in 0..<4 {
            if menu.exists && menu.isHittable { break }
            app.swipeDown()
            wait(0.5)
        }
        XCTAssertTrue(menu.exists && menu.isHittable, "Language dropdown missing")
        menu.tap()
        wait(0.6)
    }

    private func chooseLanguage(_ code: String, in app: XCUIApplication, screenshot: String? = nil) {
        openLanguageMenu(app)
        let labels = languageNames[code] ?? []
        let option = app.buttons.matching(NSPredicate(
            format: "identifier == %@ OR label IN %@", "language.\(code)", labels
        )).firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 6), "Language option missing: \(code)")
        if let screenshot {
            for (id, names) in languageNames {
                let item = app.buttons.matching(NSPredicate(
                    format: "identifier == %@ OR label IN %@", "language.\(id)", names
                )).firstMatch
                XCTAssertTrue(item.exists, "Dropdown option missing: \(id)")
            }
            shot(screenshot)
        }
        if option.exists { option.tap() }
        wait(1.2)
    }

    private func assertLanguage(_ choice: String, current: String, in app: XCUIApplication) {
        let menu = element("settings.language.menu", in: app)
        XCTAssertTrue(menu.waitForExistence(timeout: 5), "Language dropdown missing")
        let titles = ["zh-Hans": "语言", "ja": "言語", "en": "Language"]
        let notes = [
            "zh-Hans": "相机、麦克风等系统权限提示的语言，跟随 iPhone 的语言设置。",
            "ja": "カメラやマイクなど、システム権限の確認メッセージの言語は iPhone の言語設定に従います。",
            "en": "The language of system permission prompts, such as those for the camera and microphone, follows your iPhone’s language settings."
        ]
        XCTAssertEqual(element("settings.language", in: app).label, titles[current] ?? "")
        XCTAssertEqual(menu.value as? String, languageName(choice, current: current), "Dropdown does not show the selected language")
        let note = element("settings.language.note", in: app)
        XCTAssertTrue(note.exists, "Language note missing")
        XCTAssertEqual(note.label, notes[current] ?? "")
        XCTAssertGreaterThanOrEqual(note.frame.minX, app.frame.minX)
        XCTAssertLessThanOrEqual(note.frame.maxX, app.frame.maxX)
    }

    private func openInviteAndCapture(_ app: XCUIApplication, tag: String) {
        let row = element("settings.invite", in: app)
        for _ in 0..<4 {
            if row.exists && row.isHittable && row.frame.maxY < app.frame.maxY - 140 { break }
            app.swipeUp()
            wait(0.5)
        }
        XCTAssertTrue(row.exists && row.isHittable, "Invite row missing in settings")
        if row.exists { row.tap() }

        let title = element("invite.title", in: app)
        XCTAssertTrue(title.waitForExistence(timeout: 8), "Invite page did not open")
        XCTAssertEqual(title.label, ["zh": "邀请朋友", "ja": "友だちを招待", "en": "Invite friends"][tag] ?? "")
        wait(1.0)

        let input = app.textFields["invite.input"].firstMatch
        let confirm = app.buttons["invite.enter"].firstMatch
        XCTAssertTrue(input.exists, "Friend invite code input missing")
        XCTAssertTrue(confirm.exists, "Invite code confirm button missing")
        XCTAssertTrue(element("invite.copy", in: app).exists, "Copy button missing")
        XCTAssertTrue(element("invite.share", in: app).exists, "Share button missing")
        shot("set_\(tag)_04b_invite")

        if !input.isHittable || !confirm.isHittable {
            app.swipeUp()
            wait(0.5)
        }
        XCTAssertTrue(input.isHittable, "Friend invite code input is not visible")
        XCTAssertTrue(confirm.isHittable, "Invite code confirm button is not visible")
        shot("set_\(tag)_04c_invite_input")

        if element("invite.locked", in: app).exists && confirm.isHittable {
            confirm.tap()
            wait(0.5)
            let locked = [
                "zh": "订阅（正式付费）后才能用",
                "ja": "登録（有料課金）のあとで使えます",
                "en": ""
            ]
            let message = element("invite.message", in: app)
            XCTAssertTrue(message.waitForExistence(timeout: 3), "Locked invite submission should explain the requirement")
            if let expected = locked[tag], !expected.isEmpty {
                XCTAssertEqual(message.label, expected)
            }
        }

        app.swipeUp()
        wait(0.5)
        shot("set_\(tag)_04d_invite_rules")

        let back = element("invite.back", in: app)
        XCTAssertTrue(back.exists && back.isHittable, "Invite back button missing")
        if back.exists { back.tap() }
        wait(0.8)
        let menu = element("settings.language.menu", in: app)
        for _ in 0..<4 {
            if menu.exists && menu.isHittable { break }
            app.swipeDown()
            wait(0.5)
        }
        XCTAssertTrue(menu.exists, "Did not return to settings")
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

        // The settings page shows one dropdown; choices appear after opening it.
        let title = element("settings.title", in: app)
        let expectedTitle = ["zh": "设置", "ja": "設定", "en": "Settings"][tag] ?? ""
        XCTAssertTrue(title.waitForExistence(timeout: 5), "Settings title missing")
        XCTAssertEqual(title.label, expectedTitle)
        assertLanguage("system", current: lang, in: app)
        XCTAssertFalse(element("language.ja", in: app).exists, "Language options should stay hidden until the dropdown opens")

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
            chooseLanguage("en", in: app, screenshot: "set_\(tag)_03b_language_menu")
            XCTAssertEqual(element("settings.title", in: app).label, "Settings")
            assertLanguage("en", current: "en", in: app)
            assertSubscriptionLanguage("en")
        }

        chooseLanguage("ja", in: app, screenshot: lang == "ja" ? nil : "set_\(tag)_03b_language_menu")
        shot("set_\(tag)_04_language_ja")
        assertLanguage("ja", current: "ja", in: app)
        XCTAssertEqual(element("tab.settings", in: app).label, "設定")
        XCTAssertEqual(element("settings.title", in: app).label, "設定")
        assertSubscriptionLanguage("ja")

        let backName = lang == "zh-Hans" ? "zh-Hans" : lang
        chooseLanguage(backName, in: app)
        XCTAssertEqual(element("settings.title", in: app).label, expectedTitle)
        assertLanguage(backName, current: lang, in: app)
        assertSubscriptionLanguage(lang)

        openInviteAndCapture(app, tag: tag)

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
        chooseLanguage("system", in: app)
        assertLanguage("system", current: lang, in: app)
        app.terminate()
    }

    func testSettingsZH() throws { run(lang: "zh-Hans", locale: "zh_CN", tag: "zh") }
    func testSettingsJA() throws { run(lang: "ja", locale: "ja_JP", tag: "ja") }
    func testSettingsEN() throws { run(lang: "en", locale: "en_US", tag: "en") }
}
