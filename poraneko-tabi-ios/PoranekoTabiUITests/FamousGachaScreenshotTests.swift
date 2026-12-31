import XCTest

final class FamousGachaScreenshotTests: XCTestCase {
    private let outDir = URL(fileURLWithPath: "/tmp/poraneko-gacha-screenshots", isDirectory: true)
    private let zh: Set<String> = [
        "札幌大通公园",
        "小樽运河",
        "函馆山",
        "弘前城",
        "奥入濑溪流",
        "十和田湖",
        "中尊寺",
        "净土之滨",
        "猊鼻溪",
        "松岛",
        "瑞凤殿",
        "仙台城遗址",
        "角馆武家屋敷",
        "田泽湖",
        "乳头温泉",
        "银山温泉",
        "山寺立石寺",
        "藏王温泉",
        "会津若松鹤城",
        "大内宿",
        "福岛五色沼",
        "国营常陆海滨公园",
        "水户偕乐园",
        "袋田瀑布",
        "日光东照宫",
        "华严瀑布",
        "足利花卉公园",
        "草津温泉",
        "伊香保温泉",
        "富冈制丝厂",
        "川越",
        "秩父神社",
        "秩父芝樱丘",
        "东京迪士尼乐园",
        "东京迪士尼海洋",
        "成田山新胜寺",
        "浅草寺",
        "东京塔",
        "东京晴空塔",
        "镰仓大佛",
        "箱根",
        "江之岛",
        "佐渡岛",
        "越后汤泽温泉",
        "清津峡",
        "立山黑部阿尔卑斯路线",
        "五箇山",
        "黑部峡谷",
        "兼六园",
        "金泽东茶屋街",
        "金泽城",
        "东寻坊",
        "永平寺",
        "福井县立恐龙博物馆",
        "富士山",
        "河口湖",
        "新仓山浅间公园",
        "松本城",
        "上高地",
        "轻井泽",
        "白川乡",
        "飞驒高山",
        "下吕温泉",
        "三保松原",
        "热海温泉",
        "滨名湖",
        "名古屋城",
        "犬山城",
        "热田神宫",
        "伊势神宫",
        "二见浦夫妻岩",
        "鸟羽水族馆",
        "琵琶湖",
        "彦根城",
        "延历寺",
        "清水寺",
        "伏见稻荷大社",
        "金阁寺",
        "道顿堀",
        "大阪城",
        "日本环球影城",
        "姬路城",
        "城崎温泉",
        "明石海峡大桥",
        "奈良公园",
        "东大寺",
        "春日大社",
        "那智瀑布",
        "高野山",
        "白良滨",
        "鸟取沙丘",
        "大山",
        "三朝温泉",
        "出云大社",
        "足立美术馆",
        "松江城",
        "仓敷美观地区",
        "冈山后乐园",
        "冈山城",
        "严岛神社",
        "广岛和平纪念公园",
        "大久野岛",
        "锦带桥",
        "秋芳洞",
        "元乃隅神社",
        "鸣门漩涡",
        "祖谷藤桥",
        "大冢国际美术馆",
        "栗林公园",
        "金刀比罗宫",
        "直岛",
        "道后温泉",
        "松山城",
        "石锤山",
        "桂滨",
        "高知城",
        "四万十川",
        "太宰府天满宫",
        "大濠公园",
        "门司港怀旧区",
        "吉野里历史公园",
        "祐德稻荷神社",
        "嬉野温泉",
        "哥拉巴园",
        "豪斯登堡",
        "稻佐山",
        "熊本城",
        "阿苏山",
        "黑川温泉",
        "别府地狱温泉",
        "由布院温泉",
        "九重梦大吊桥",
        "高千穗峡",
        "青岛神社",
        "鹈户神宫",
        "樱岛",
        "屋久岛",
        "仙严园",
        "冲绳美丽海水族馆",
        "首里城",
        "川平湾"
    ]
    private let ja: Set<String> = [
        "札幌大通公園",
        "小樽運河",
        "函館山",
        "弘前城",
        "奥入瀬渓流",
        "十和田湖",
        "中尊寺",
        "浄土ヶ浜",
        "猊鼻渓",
        "松島",
        "瑞鳳殿",
        "仙台城跡",
        "角館",
        "田沢湖",
        "乳頭温泉",
        "銀山温泉",
        "山寺",
        "蔵王温泉",
        "鶴ヶ城",
        "大内宿",
        "裏磐梯五色沼",
        "国営ひたち海浜公園",
        "偕楽園",
        "袋田の滝",
        "日光東照宮",
        "華厳滝",
        "あしかがフラワーパーク",
        "草津温泉",
        "伊香保温泉",
        "富岡製糸場",
        "川越",
        "秩父神社",
        "羊山公園 芝桜の丘",
        "東京ディズニーランド",
        "東京ディズニーシー",
        "成田山新勝寺",
        "浅草寺",
        "東京タワー",
        "東京スカイツリー",
        "鎌倉大仏",
        "箱根",
        "江の島",
        "佐渡島",
        "越後湯沢温泉",
        "清津峡",
        "立山黒部アルペンルート",
        "五箇山",
        "黒部峡谷",
        "兼六園",
        "ひがし茶屋街",
        "金沢城",
        "東尋坊",
        "永平寺",
        "福井県立恐竜博物館",
        "富士山",
        "河口湖",
        "新倉山浅間公園",
        "松本城",
        "上高地",
        "軽井沢",
        "白川郷",
        "飛騨高山",
        "下呂温泉",
        "三保の松原",
        "熱海温泉",
        "浜名湖",
        "名古屋城",
        "犬山城",
        "熱田神宮",
        "伊勢神宮",
        "二見浦の夫婦岩",
        "鳥羽水族館",
        "琵琶湖",
        "彦根城",
        "延暦寺",
        "清水寺",
        "伏見稲荷大社",
        "金閣寺",
        "道頓堀",
        "大阪城",
        "ユニバーサル・スタジオ・ジャパン",
        "姫路城",
        "城崎温泉",
        "明石海峡大橋",
        "奈良公園",
        "東大寺",
        "春日大社",
        "那智の滝",
        "高野山",
        "白良浜",
        "鳥取砂丘",
        "大山",
        "三朝温泉",
        "出雲大社",
        "足立美術館",
        "松江城",
        "倉敷美観地区",
        "岡山後楽園",
        "岡山城",
        "厳島神社",
        "広島平和記念公園",
        "大久野島",
        "錦帯橋",
        "秋芳洞",
        "元乃隅神社",
        "鳴門の渦潮",
        "祖谷のかずら橋",
        "大塚国際美術館",
        "栗林公園",
        "金刀比羅宮",
        "直島",
        "道後温泉",
        "松山城",
        "石鎚山",
        "桂浜",
        "高知城",
        "四万十川",
        "太宰府天満宮",
        "大濠公園",
        "門司港レトロ",
        "吉野ヶ里歴史公園",
        "祐徳稲荷神社",
        "嬉野温泉",
        "グラバー園",
        "ハウステンボス",
        "稲佐山",
        "熊本城",
        "阿蘇山",
        "黒川温泉",
        "別府地獄めぐり",
        "由布院温泉",
        "九重夢大吊橋",
        "高千穂峡",
        "青島神社",
        "鵜戸神宮",
        "桜島",
        "屋久島",
        "仙巌園",
        "沖縄美ら海水族館",
        "首里城",
        "川平湾"
    ]

    override func setUpWithError() throws {
        continueAfterFailure = false
        try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
    }

    private func visibleLabels(_ app: XCUIApplication) -> [String] {
        guard let root = try? app.snapshot() else { return [] }
        var labels: [String] = []
        func walk(_ node: XCUIElementSnapshot) {
            if node.elementType == .staticText { labels.append(node.label) }
            for child in node.children { walk(child) }
        }
        walk(root)
        return labels
    }

    private func capture(_ file: String, app: XCUIApplication, chinese: Bool, previous: String? = nil) -> String {
        let again = app.buttons[chinese ? "再摇一签" : "もう一回振る"].firstMatch
        let deadline = Date().addingTimeInterval(20)
        var result: String?
        repeat {
            let labels = visibleLabels(app)
            if again.exists && again.isEnabled {
                result = labels.first { (chinese ? zh : ja).contains($0) }
                if result != nil && result != previous { break }
            }
            Thread.sleep(forTimeInterval: 0.7)
        } while Date() < deadline

        Thread.sleep(forTimeInterval: 1.2)
        let labels = visibleLabels(app)
        result = labels.first { (chinese ? zh : ja).contains($0) } ?? result
        let data = XCUIScreen.main.screenshot().pngRepresentation
        try? data.write(to: outDir.appendingPathComponent(file + ".png"), options: .atomic)
        print("FAMOUS_GACHA_SCREENSHOT FILE:", file)
        print("FAMOUS_GACHA_SCREENSHOT RESULT: " + (result ?? "NOT FOUND"))
        XCTAssertNotNil(result, "No famous attraction displayed. Labels: \(labels)")
        XCTAssertFalse(labels.contains { $0.contains("貴志駅") || $0.contains("下灘駅") || $0.contains("贵志站") || $0.contains("下滩站") })
        if let previous { XCTAssertNotEqual(result, previous) }
        return result ?? ""
    }

    private func start(chinese: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_DEMO_DATA", "-UITEST_RESET_LANGUAGE",
                               "-AppleLanguages", chinese ? "(zh-Hans)" : "(ja)",
                               "-AppleLocale", chinese ? "zh_CN" : "ja_JP"]
        app.launch()
        let home = app.descendants(matching: .any)["screen.home"].firstMatch
        XCTAssertTrue(home.waitForExistence(timeout: 30))
        let cta = chinese ? "摇一摇抽签" : "筒を振って引く"
        let text = app.staticTexts[cta].firstMatch
        let scroll = app.scrollViews.firstMatch
        for _ in 0..<14 {
            if text.exists && text.isHittable && text.frame.midY > 120 && text.frame.midY < app.frame.height - 150 {
                break
            }
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72))
            let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
            if scroll.exists { from.press(forDuration: 0.05, thenDragTo: to) }
            Thread.sleep(forTimeInterval: 0.4)
        }
        if text.exists {
            XCTAssertTrue(text.isHittable)
            text.tap()
        } else {
            let card = app.descendants(matching: .any)["home.catGacha"].firstMatch
            XCTAssertTrue(card.exists, "Home fortune card missing")
            XCTAssertTrue(card.isHittable)
            card.tap()
        }
        return app
    }

    func testChineseHomeFortune() {
        let app = start(chinese: true)
        let first = capture("01_zh_home_fortune", app: app, chinese: true)
        let again = app.buttons["再摇一签"].firstMatch
        XCTAssertTrue(again.waitForExistence(timeout: 5))
        again.tap()
        _ = capture("02_zh_redraw_fortune", app: app, chinese: true, previous: first)
        app.terminate()
    }

    func testJapaneseHomeFortune() {
        let app = start(chinese: false)
        _ = capture("03_ja_home_fortune", app: app, chinese: false)
        app.terminate()
    }
}
