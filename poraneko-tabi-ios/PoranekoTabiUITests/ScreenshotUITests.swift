import XCTest

final class ScreenshotUITests: XCTestCase {
    private let skins = [
        "sakura_sweet",
        "dreamy_lavender",
        "strawberry_milk",
        "warm_jp",
        "matcha_forest",
        "midnight_sky"
    ]

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testCaptureMainScreens() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_DEMO_DATA", "-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()

        let home = element("screen.home", in: app)
        XCTAssertTrue(home.waitForExistence(timeout: 30), "Home did not appear with demo memories")
        settle()
        capture("01-home")

        element("tab.map", in: app).tap()
        let map = element("screen.map", in: app)
        XCTAssertTrue(map.waitForExistence(timeout: 10))
        settle()
        capture("02-prefecture-map")

        element("tab.cat", in: app).tap()
        let cat = element("screen.cat", in: app)
        XCTAssertTrue(cat.waitForExistence(timeout: 10))
        settle()
        capture("03-cat-mascot")

        // Scrolled view of the prefecture grid so more of the 47 storybook cells can be checked.
        cat.swipeUp()
        settle()
        capture("03b-cat-mascot-scrolled")
        cat.swipeUp()
        settle()
        capture("03c-cat-mascot-scrolled-more")
        cat.swipeUp()
        settle()
        capture("03d-cat-mascot-jp31-onward")
        cat.swipeUp()
        settle()
        capture("03e-cat-mascot-jp31-onward-2")
        cat.swipeUp()
        cat.swipeUp()
        settle()
        capture("03f-cat-mascot-bottom-okinawa")

        element("tab.journal", in: app).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(home.waitForExistence(timeout: 10))
        element("home.theme", in: app).tap()
        let picker = element("theme.picker", in: app)
        XCTAssertTrue(picker.waitForExistence(timeout: 10))
        for id in skins.prefix(3) {
            XCTAssertTrue(element("theme.\(id)", in: app).waitForExistence(timeout: 8), "Theme card \(id) is missing")
        }
        settle()
        capture("04-theme-picker")

        reveal("theme.midnight_sky", in: app, scrolling: picker)
        reveal("theme.custom_photo", in: app, scrolling: picker)
        for id in skins.suffix(3) {
            XCTAssertTrue(element("theme.\(id)", in: app).exists, "Theme card \(id) is missing")
        }
        XCTAssertTrue(element("theme.custom_photo", in: app).exists)
        settle()
        capture("05-theme-picker-skins")

        app.buttons["theme.close"].firstMatch.tap()
        let featured = element("home.featured", in: app)
        reveal("home.featured", in: app, scrolling: home)
        XCTAssertTrue(featured.waitForExistence(timeout: 8))
        featured.tap()

        let detail = element("entry.detail", in: app)
        XCTAssertTrue(detail.waitForExistence(timeout: 10))
        settle()
        capture("06-polaroid-detail")

        reveal("entry.edit", in: app, scrolling: detail)
        element("entry.edit", in: app).tap()
        let editor = element("entry.editor", in: app)
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
        settle()
        capture("07-polaroid-editor")
    }

    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    private func reveal(_ identifier: String, in app: XCUIApplication, scrolling container: XCUIElement) {
        let target = element(identifier, in: app)
        for _ in 0..<5 {
            if target.exists && target.isHittable { return }
            if container.exists {
                container.swipeUp()
            } else {
                app.swipeUp()
            }
        }
    }

    private func settle() {
        let exp = expectation(description: "screen settled")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            exp.fulfill()
        }
        wait(for: [exp], timeout: 2)
    }

    private func capture(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        let data = screenshot.pngRepresentation
        for directory in screenshotDirectories() {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = directory.appendingPathComponent("\(name).png")
            if (try? data.write(to: url, options: .atomic)) != nil {
                print("SCREENSHOT_FILE \(url.path)")
            }
        }
    }

    /// The UI test runner lives in the simulator. These folders stay on the runner disk
    /// after xcodebuild exits, so the workflow can copy the PNGs into the artifact.
    private func screenshotDirectories() -> [URL] {
        var directories = [
            URL(fileURLWithPath: "/tmp/poraneko-screenshots", isDirectory: true),
            URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
                .appendingPathComponent("poraneko-screenshots", isDirectory: true)
        ]
        if let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            directories.append(documents.appendingPathComponent("poraneko-screenshots", isDirectory: true))
        }
        if let path = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"], !path.isEmpty {
            directories.append(URL(fileURLWithPath: path, isDirectory: true))
        }
        return directories
    }
}

/// Captures ねこずかん / map before and after 北海道 is unlocked through the app's own
/// save-photo flow: library photo -> つぎへ -> sticker ほぞん -> choose 北海道 -> ほぞん.
final class HokkaidoUnlockScreenshotUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testHokkaidoUnlockThroughSaveFlow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_DEMO_DATA", "-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()

        let home = element("screen.home", in: app)
        XCTAssertTrue(home.waitForExistence(timeout: 30), "Home did not appear with demo memories")
        settle()
        capture("h00-home-before")

        element("tab.map", in: app).tap()
        XCTAssertTrue(element("screen.map", in: app).waitForExistence(timeout: 10))
        settle()
        capture("h01-map-before")

        element("tab.cat", in: app).tap()
        XCTAssertTrue(element("screen.cat", in: app).waitForExistence(timeout: 10))
        settle()
        capture("h02-cat-before-hokkaido-locked")

        // Tap the locked 北海道 cell: the big top card should switch to locked 北海道.
        let hokkaidoCell = element("cat.cell.JP-01", in: app)
        XCTAssertTrue(hokkaidoCell.waitForExistence(timeout: 8), "北海道 cell missing")
        hokkaidoCell.tap()
        settle()
        capture("h03-cat-before-tap-hokkaido-locked-big")

        // --- Normal save-photo flow ---
        app.buttons["さつえい"].firstMatch.tap()
        let libraryButton = app.images["photo.on.rectangle"].firstMatch
        if libraryButton.waitForExistence(timeout: 10) {
            libraryButton.tap()
        } else {
            // Fallback: the library button sits at the lower left of the capture screen.
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.105, dy: 0.90)).tap()
        }
        settle(2.5)
        // The system picker can show "読み込み中" for a while; wait until the photo grid is up.
        _ = app.staticTexts["写真へのプライベートアクセス"].waitForExistence(timeout: 30)
        settle(2.0)
        capture("h04-photo-library-picker")

        // Tap a landscape photo (top-middle tile: pink flowers) so the editor preview does not overflow over the header.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.435)).tap()
        settle(3.0)
        capture("h05-capture-photo-chosen")

        app.buttons["つぎへ"].firstMatch.tap()
        settle()
        capture("h06-sticker-step")
        app.buttons["ほぞん"].firstMatch.tap()
        let editor = element("entry.editor", in: app)
        XCTAssertTrue(editor.waitForExistence(timeout: 10), "Editor did not appear")
        settle()
        capture("h07-editor-before-prefecture")

        // The editor's prefecture button shows "県をえらぶ" when unset, otherwise the prefecture name.
        let choose = app.buttons["県をえらぶ"].firstMatch
        if choose.waitForExistence(timeout: 3) {
            choose.tap()
            let hokkaidoRow = app.buttons["北海道"].firstMatch
            XCTAssertTrue(hokkaidoRow.waitForExistence(timeout: 8), "北海道 row missing")
            hokkaidoRow.tap()
        } else {
            XCTAssertTrue(app.buttons["北海道"].firstMatch.exists, "Photo resolved to a prefecture other than 北海道")
        }
        settle()
        capture("h08-editor-hokkaido-chosen")

        app.buttons["ほぞん"].firstMatch.tap()
        settle(2.0)
        capture("h08b-after-save-tap")
        var dumpDirs = [URL(fileURLWithPath: "/tmp/poraneko-screenshots", isDirectory: true)]
        if let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            dumpDirs.append(documents.appendingPathComponent("poraneko-screenshots", isDirectory: true))
        }
        for directory in dumpDirs {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try? app.debugDescription.write(to: directory.appendingPathComponent("h08b-hierarchy.txt"), atomically: true, encoding: .utf8)
        }
        // Capture was opened from the ねこずかん tab, so saving returns to ねこずかん.
        let cat = element("screen.cat", in: app)
        XCTAssertTrue(cat.waitForExistence(timeout: 15), "Did not return to ねこずかん after save")
        XCTAssertFalse(editor.exists, "Editor still open after save")
        settle()
        capture("h09-cat-after-save")
        element("tab.journal", in: app).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(home.waitForExistence(timeout: 10))
        settle()
        capture("h09b-home-after-save")

        element("tab.cat", in: app).tap()
        XCTAssertTrue(element("screen.cat", in: app).waitForExistence(timeout: 10))
        settle()
        capture("h10-cat-after-hokkaido-unlocked")
        // Tap 北海道 cell again so the big card is explicitly 北海道.
        element("cat.cell.JP-01", in: app).tap()
        settle()
        capture("h11-cat-after-tap-hokkaido-unlocked-big")

        element("tab.map", in: app).tap()
        XCTAssertTrue(element("screen.map", in: app).waitForExistence(timeout: 10))
        settle()
        capture("h12-map-after-hokkaido-unlocked")
        let map = element("screen.map", in: app)
        map.swipeUp()
        settle()
        capture("h13-map-after-scrolled")
    }

    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    private func settle(_ seconds: Double = 0.8) {
        let exp = expectation(description: "screen settled")
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { exp.fulfill() }
        wait(for: [exp], timeout: seconds + 5)
    }

    private func capture(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        let data = screenshot.pngRepresentation
        for directory in [
            URL(fileURLWithPath: "/tmp/poraneko-screenshots", isDirectory: true),
            URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true).appendingPathComponent("poraneko-screenshots", isDirectory: true)
        ] {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try? data.write(to: directory.appendingPathComponent("\(name).png"), options: .atomic)
        }
        if let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            let d = documents.appendingPathComponent("poraneko-screenshots", isDirectory: true)
            try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
            try? data.write(to: d.appendingPathComponent("\(name).png"), options: .atomic)
        }
    }
}
