import XCTest

final class BeautyAndStyleScreenshotTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testPortraitBeautySlimEyesAndStyles() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_DEMO_DATA", "-UITEST_BEAUTY_PORTRAIT", "-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()

        let home = element("screen.home", in: app)
        XCTAssertTrue(home.waitForExistence(timeout: 30), "Home did not appear")

        // Open capture flow (auto-loads the portrait-with-background photo, EXIF date & Tokyo GPS)
        app.buttons["さつえい"].firstMatch.tap()
        let beautyTab = element("capture.tab.beauty", in: app)
        XCTAssertTrue(beautyTab.waitForExistence(timeout: 15), "Beauty tab missing")
        beautyTab.tap()
        settle(1.5)
        capture("b01-portrait-original")

        // Enable beauty -> test skin smoothing, whitening, brightening only (slimFace=0, bigEyes=0)
        toggleBeautySwitch(in: app)
        settle(1.2)
        adjustSlider("beauty.slider.smooth", to: 0.65, in: app)
        adjustSlider("beauty.slider.whiten", to: 0.52, in: app)
        adjustSlider("beauty.slider.brighten", to: 0.35, in: app)
        adjustSlider("beauty.slider.slimFace", to: 0.0, in: app)
        adjustSlider("beauty.slider.bigEyes", to: 0.0, in: app)
        settle(2.2)
        capture("b02-portrait-beauty-skin")

        // Now add face slimming & big eyes so before/after difference is clearly visible
        adjustSlider("beauty.slider.slimFace", to: 0.75, in: app)
        adjustSlider("beauty.slider.bigEyes", to: 0.75, in: app)
        settle(2.5)
        capture("b03-portrait-slim-bigeyes")

        // Tap compare-original button to show original comparison mode
        let compareBtn = element("beauty.compare", in: app)
        XCTAssertTrue(compareBtn.waitForExistence(timeout: 8), "Compare button missing")
        compareBtn.tap()
        settle(0.8)
        capture("b04-portrait-compare-original")
        // Toggle back to edited
        compareBtn.tap()
        settle(0.5)

        // Reset beauty so pure style transfer effects are easy to inspect on portrait
        element("beauty.reset", in: app).tap()
        settle(1.0)

        // Switch to Style tab and capture all on-device styles
        element("capture.tab.style", in: app).tap()
        settle(0.8)

        let portraitStyles: [(String, String)] = [
            ("style.handDrawnAnime", "b05-portrait-style-anime"),
            ("style.warmStoryAnime", "b06-portrait-style-warm-anime"),
            ("style.softWatercolor", "b07-portrait-style-watercolor"),
            ("style.pastelPictureBook", "b08-portrait-style-picturebook"),
            ("style.pencilSketch", "b09-portrait-style-sketch")
        ]
        for (id, name) in portraitStyles {
            let btn = element(id, in: app)
            XCTAssertTrue(btn.waitForExistence(timeout: 8), "Missing style button \(id)")
            btn.tap()
            settle(3.0)
            capture(name)
        }

        // Switch to warmStoryAnime and proceed to editor to verify EXIF date & GPS auto-fill preserved
        element("style.warmStoryAnime", in: app).tap()
        settle(2.5)
        app.buttons["つぎへ"].firstMatch.tap()
        settle(2.0)
        app.buttons["ほぞん"].firstMatch.tap()
        let editor = element("entry.editor", in: app)
        XCTAssertTrue(editor.waitForExistence(timeout: 15), "Editor did not appear")
        settle(1.5)
        capture("b10-portrait-editor-metadata")
    }

    func testLandscapeStylesAndNoFaceProtection() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_DEMO_DATA", "-UITEST_BEAUTY_LANDSCAPE", "-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()

        let home = element("screen.home", in: app)
        XCTAssertTrue(home.waitForExistence(timeout: 30))

        app.buttons["さつえい"].firstMatch.tap()
        let beautyTab = element("capture.tab.beauty", in: app)
        XCTAssertTrue(beautyTab.waitForExistence(timeout: 15))
        beautyTab.tap()
        settle(1.5)
        capture("b11-landscape-original-noface")

        element("capture.tab.style", in: app).tap()
        settle(0.8)

        let landscapeStyles: [(String, String)] = [
            ("style.handDrawnAnime", "b12-landscape-style-anime"),
            ("style.warmStoryAnime", "b13-landscape-style-warm-anime"),
            ("style.softWatercolor", "b14-landscape-style-watercolor"),
            ("style.pencilSketch", "b15-landscape-style-sketch")
        ]
        for (id, name) in landscapeStyles {
            element(id, in: app).tap()
            settle(3.0)
            capture(name)
        }
    }

    func testZhHansBeautyAndStyleUI() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_DEMO_DATA", "-UITEST_BEAUTY_PORTRAIT", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()

        let home = element("screen.home", in: app)
        XCTAssertTrue(home.waitForExistence(timeout: 30))

        app.buttons["拍照"].firstMatch.tap()
        let beautyTab = element("capture.tab.beauty", in: app)
        XCTAssertTrue(beautyTab.waitForExistence(timeout: 15))
        beautyTab.tap()
        settle(1.5)
        toggleBeautySwitch(in: app)
        settle(2.2)
        capture("b16-zh-hans-beauty-ui")

        element("capture.tab.style", in: app).tap()
        settle(0.8)
        element("style.warmStoryAnime", in: app).tap()
        settle(3.0)
        capture("b17-zh-hans-style-ui")
    }

    private func toggleBeautySwitch(in app: XCUIApplication) {
        let sw = app.switches["beauty.toggle"].firstMatch
        if sw.waitForExistence(timeout: 6) {
            sw.tap()
            return
        }
        let any = element("beauty.toggle", in: app)
        XCTAssertTrue(any.waitForExistence(timeout: 6), "beauty.toggle missing")
        any.tap()
    }

    private func adjustSlider(_ id: String, to position: CGFloat, in app: XCUIApplication) {
        let slider = app.sliders[id].firstMatch
        XCTAssertTrue(slider.waitForExistence(timeout: 6), "Slider \(id) missing")
        slider.adjust(toNormalizedSliderPosition: position)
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
