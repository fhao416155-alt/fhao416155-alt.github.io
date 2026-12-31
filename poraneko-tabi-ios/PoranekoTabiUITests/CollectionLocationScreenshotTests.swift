import XCTest
import CoreLocation

final class CollectionLocationScreenshotTests: XCTestCase {
    private let outDir = URL(fileURLWithPath: "/tmp/poraneko-collection", isDirectory: true)

    override func setUpWithError() throws {
        continueAfterFailure = false
        try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
    }

    private func element(_ id: String, _ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func shot(_ name: String) {
        try? XCUIScreen.main.screenshot().pngRepresentation.write(
            to: outDir.appendingPathComponent(name + ".png"), options: .atomic)
    }

    private func launch(lang: String = "ja", locale: String = "ja_JP") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_RESET_LANGUAGE", "-UITEST_LOCATION_UNLOCK",
                               "-AppleLanguages", "(\(lang))", "-AppleLocale", locale]
        app.launch()
        XCTAssertTrue(element("screen.home", app).waitForExistence(timeout: 40))
        let tab = element("tab.cat", app)
        XCTAssertTrue(tab.waitForExistence(timeout: 10))
        tab.tap()
        XCTAssertTrue(element("screen.cat", app).waitForExistence(timeout: 10))
        return app
    }

    private func reveal(_ id: String, _ app: XCUIApplication) -> XCUIElement {
        let cell = element(id, app)
        let scroll = element("screen.cat", app)
        for _ in 0..<12 {
            if cell.exists && cell.isHittable && cell.frame.maxY < app.frame.maxY - 110 && cell.frame.minY > 55 {
                return cell
            }
            scroll.swipeUp()
        }
        XCTAssertTrue(cell.exists)
        return cell
    }

    private func checkUnlocked(_ code: String, name: String, preserve: [String] = []) {
        let app = launch()
        let header = element("cat.header.\(code)", app)
        XCTAssertTrue(header.waitForExistence(timeout: 45), "Header did not unlock for \(name)")
        let unlocked = "解除済み"
        Thread.sleep(forTimeInterval: 1)
        shot(name + "_01_header")

        let cell = reveal("cat.cell.\(code)", app)
        XCTAssertEqual(cell.value as? String, unlocked)
        shot(name + "_02_card")
        app.swipeDown()
        app.swipeDown()

        for other in preserve {
            let previous = reveal("cat.cell.\(other)", app)
            XCTAssertEqual(previous.value as? String, unlocked)
        }
        app.terminate()
    }

    func test0PermissionPrompt() {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_RESET_LANGUAGE", "-UITEST_LOCATION_UNLOCK",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let alert = springboard.alerts.firstMatch
        XCTAssertTrue(element("screen.home", app).waitForExistence(timeout: 40))
        XCTAssertFalse(alert.waitForExistence(timeout: 5), "Location permission must not be requested at launch")
        shot("permission_00_home_before_prompt")

        element("tab.settings", app).tap()
        XCTAssertFalse(alert.waitForExistence(timeout: 3), "Location permission must not be requested outside collection or map")
        element("tab.cat", app).tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 15), "Location permission prompt did not appear on opening the collection")
        shot("permission_prompt")
        print("PERMISSION ALERT: \(alert.debugDescription)")
        let allow = alert.buttons.matching(NSPredicate(format: "label IN %@", [
            "Allow While Using App", "Appの使用中は許可", "Appの使用中のみ許可",
            "App使用中のみ許可", "アプリの使用中は許可", "使用App时允许", "使用App期间允许"
        ])).firstMatch
        if allow.exists {
            allow.tap()
        } else {
            let buttons = alert.buttons.allElementsBoundByIndex
            let candidate = buttons.first {
                let label = $0.label
                return !label.contains("許可しない") && !label.contains("Don’t Allow") &&
                       !label.contains("Don't Allow") && !label.contains("一度だけ") &&
                       !label.contains("Once") && !label.contains("一回")
            }
            XCTAssertNotNil(candidate)
            candidate?.tap()
        }
        XCTAssertTrue(element("screen.cat", app).waitForExistence(timeout: 20))
        XCTAssertTrue(element("cat.header.JP-13", app).waitForExistence(timeout: 45))
        Thread.sleep(forTimeInterval: 1)
        shot("tokyo_00_after_permission")
        app.terminate()
    }

    func test1Denied() {
        let app = launch()
        Thread.sleep(forTimeInterval: 3)
        XCTAssertEqual(element("cat.cell.JP-01", app).exists ? "yes" : "no", "yes")
        let hokkaido = reveal("cat.cell.JP-01", app)
        XCTAssertEqual(hokkaido.value as? String, "未解除")
        let tokyo = reveal("cat.cell.JP-13", app)
        XCTAssertEqual(tokyo.value as? String, "未解除")
        shot("denied_tokyo")
        app.terminate()
    }

    func test2Overseas() {
        let app = launch()
        Thread.sleep(forTimeInterval: 12)
        let tokyo = reveal("cat.cell.JP-13", app)
        XCTAssertEqual(tokyo.value as? String, "未解除")
        shot("overseas_tokyo")
        app.terminate()
    }

    func test3Tokyo() {
        checkUnlocked("JP-13", name: "tokyo")
        let zh = launch(lang: "zh-Hans", locale: "zh_CN")
        XCTAssertTrue(zh.staticTexts["到访当地或在当地留下照片，就能得到当地小物"].waitForExistence(timeout: 10))
        XCTAssertTrue(element("cat.header.JP-13", zh).waitForExistence(timeout: 10))
        shot("tokyo_03_zh")
        zh.terminate()

        let en = launch(lang: "en", locale: "en_US")
        XCTAssertTrue(en.staticTexts["Visit a prefecture or save a photo there to unlock its local item"].waitForExistence(timeout: 10))
        shot("tokyo_04_en")
        en.terminate()
    }

    func test4OsakaPersistsTokyo() {
        checkUnlocked("JP-27", name: "osaka", preserve: ["JP-13"])
    }
}
