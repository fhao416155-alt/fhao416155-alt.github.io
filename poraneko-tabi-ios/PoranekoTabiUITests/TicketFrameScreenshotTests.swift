import XCTest

/// T-70: real simulator screenshots of the ticket camera with each of the four frames,
/// the post-capture preview with each frame, and saved tickets opened in the detail sheet.
final class TicketFrameScreenshotTests: XCTestCase {
    private let outDir = URL(fileURLWithPath: "/tmp/poraneko-screenshots", isDirectory: true)
    private let styles = ["vintageRail", "shrineStamp", "cafeScrap", "cleanStub"]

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
        let data = XCUIScreen.main.screenshot().pngRepresentation
        try? data.write(to: outDir.appendingPathComponent("\(name).png"), options: .atomic)
    }

    private func allowCameraIfAsked() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for label in ["Allow", "OK", "許可", "允许"] {
            let b = springboard.buttons[label].firstMatch
            if b.waitForExistence(timeout: 1.5) {
                b.tap()
                return
            }
        }
    }

    private func launch(preview: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        var args = ["-UITEST_DEMO_DATA", "-UITEST_RESET_LANGUAGE", "-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        if preview { args.append("-UITEST_TICKET_PREVIEW") }
        app.launchArguments = args
        app.launch()
        XCTAssertTrue(element("screen.home", in: app).waitForExistence(timeout: 30), "Home did not appear")
        wait(1.5)
        let tab = element("tab.tickets", in: app)
        XCTAssertTrue(tab.waitForExistence(timeout: 10), "Tickets tab missing")
        tab.tap()
        wait(1.2)
        let cam = app.buttons["きっぷを撮影"].firstMatch
        XCTAssertTrue(cam.waitForExistence(timeout: 10), "Ticket camera button missing")
        cam.tap()
        allowCameraIfAsked()
        XCTAssertTrue(element("ticket.border.vintageRail", in: app).waitForExistence(timeout: 15), "Frame picker missing")
        wait(1.5)
        return app
    }

    private func choose(_ style: String, in app: XCUIApplication) {
        let b = element("ticket.border.\(style)", in: app)
        XCTAssertTrue(b.waitForExistence(timeout: 8), "Frame \(style) missing")
        b.tap()
        wait(1.2)
    }

    func testTicketFrames() throws {
        // Live ticket camera, switching frames.
        var app = launch(preview: false)
        for style in styles {
            choose(style, in: app)
            shot("live_\(style)")
        }
        app.terminate()

        // Post-capture preview (sample photo injected only by the test argument), then save
        // each frame so the folder detail can be checked too.
        for style in styles {
            app = launch(preview: true)
            choose(style, in: app)
            wait(2.5)
            shot("preview_\(style)")
            let save = app.buttons["きっぷ帳に貼る"].firstMatch
            if save.waitForExistence(timeout: 8) {
                save.tap()
                wait(1.5)
            } else {
                shot("preview_\(style)_nosave")
            }
            app.terminate()
        }

        // Saved tickets: open the folder and screenshot each saved photo ticket detail.
        app = XCUIApplication()
        app.launchArguments = ["-UITEST_DEMO_DATA", "-UITEST_RESET_LANGUAGE", "-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()
        XCTAssertTrue(element("screen.home", in: app).waitForExistence(timeout: 30))
        wait(1.2)
        element("tab.tickets", in: app).tap()
        wait(1.5)
        shot("folder_list")
        // Newest saved ticket is first: cleanStub, cafeScrap, shrineStamp, vintageRail.
        let order = ["cleanStub", "cafeScrap", "shrineStamp", "vintageRail"]
        for (i, style) in order.enumerated() {
            let card = element("ticket.card.\(i)", in: app)
            for _ in 0..<6 {
                if card.exists && card.isHittable { break }
                app.swipeUp()
                wait(0.6)
            }
            if card.exists && card.isHittable {
                card.tap()
                wait(1.4)
                shot("saved_detail_\(style)")
                let close = app.buttons["キャンセル"].firstMatch
                if close.exists { close.tap() } else { app.swipeDown() }
                wait(1.0)
            } else {
                shot("saved_detail_\(style)_missing")
            }
        }
        app.terminate()
    }
}
