import XCTest

final class InviteShareScreenshotTests: XCTestCase {
    private let outDir = URL(fileURLWithPath: "/tmp/poraneko-screenshots", isDirectory: true)

    override func setUpWithError() throws {
        continueAfterFailure = false
        try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
    }

    private func element(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func shot(_ name: String) {
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: outDir.appendingPathComponent(name + ".png"), options: .atomic)
    }

    private func run(tag: String, lang: String, locale: String, toast: String, copyToast: String) {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_DEMO_DATA", "-UITEST_RESET_LANGUAGE", "-UITEST_INVITE_SHARE",
                               "-AppleLanguages", "(\(lang))", "-AppleLocale", locale]
        app.launch()
        XCTAssertTrue(element("screen.home", in: app).waitForExistence(timeout: 30))
        let tab = element("tab.settings", in: app)
        XCTAssertTrue(tab.waitForExistence(timeout: 10))
        tab.tap()
        let row = element("settings.invite", in: app)
        for _ in 0..<5 {
            if row.exists && row.isHittable && row.frame.maxY < app.frame.maxY - 140 { break }
            app.swipeUp()
            Thread.sleep(forTimeInterval: 0.5)
        }
        XCTAssertTrue(row.exists && row.isHittable)
        row.tap()
        XCTAssertTrue(element("invite.title", in: app).waitForExistence(timeout: 8))
        XCTAssertEqual(element("invite.code", in: app).label, "DEMO1234")
        let share = element("invite.share", in: app)
        let copy = element("invite.copy", in: app)
        XCTAssertTrue(share.waitForExistence(timeout: 5))
        XCTAssertTrue(share.isEnabled)
        Thread.sleep(forTimeInterval: 1)
        shot("invite_\(tag)_01_page")

        copy.tap()
        XCTAssertTrue(app.staticTexts[copyToast].waitForExistence(timeout: 5))

        share.tap()
        let toastElement = app.staticTexts[toast].firstMatch
        let sawToast = toastElement.waitForExistence(timeout: 5)
        Thread.sleep(forTimeInterval: 1.2)

        let activity = app.otherElements["ActivityListView"].firstMatch
        let close = app.buttons.matching(NSPredicate(format: "label IN %@", ["Close", "閉じる", "关闭", "Cancel", "キャンセル", "取消"])).firstMatch
        let save = app.descendants(matching: .any).matching(NSPredicate(format: "label IN %@", ["Save Image", "画像を保存", "保存图像", "儲存影像", "保存到“照片”", "Save to Files", "“文件”中保存", "ファイルに保存", "存储到“文件”"])).firstMatch

        // Wait until the system share sheet content has actually loaded.
        let content = app.descendants(matching: .any)["shareSheet.activity.contentView"].firstMatch
        func contentReady() -> Bool {
            activity.exists && content.exists && content.frame.width > 0 && content.frame.height > 0 && content.isHittable
        }
        let deadline = Date().addingTimeInterval(20)
        var shareVisible = contentReady()
        while !shareVisible && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.5)
            shareVisible = contentReady()
        }
        Thread.sleep(forTimeInterval: 1.5)
        shareVisible = contentReady()
        shot("invite_\(tag)_02_share_sheet")
        XCTAssertTrue(sawToast, "Copied invite message toast missing")
        XCTAssertTrue(shareVisible, "System share sheet did not appear")
        print("INVITE_SHARE_SHEET \(tag): \(app.debugDescription)")

        if close.exists && close.isHittable {
            close.tap()
        } else {
            app.swipeDown()
        }
        Thread.sleep(forTimeInterval: 0.8)
        app.terminate()
    }

    func test1ChineseInviteShare() {
        run(tag: "zh", lang: "zh-Hans", locale: "zh_CN", toast: "已复制邀请文案", copyToast: "已复制邀请码")
    }

    func test2JapaneseInviteShare() {
        run(tag: "ja", lang: "ja", locale: "ja_JP", toast: "招待文をコピーしました", copyToast: "招待コードをコピーしました")
    }
    func test3EnglishInviteShare() {
        run(tag: "en", lang: "en", locale: "en_US", toast: "Invite message copied", copyToast: "Invite code copied")
    }
}
