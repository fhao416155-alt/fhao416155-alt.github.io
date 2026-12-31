import UIKit
import XCTest
@testable import PoranekoTabi

final class InviteShareCardTests: XCTestCase {
    @MainActor
    func testInviteCardRendersForCurrentSkins() throws {
        let document = ThemeFile.embeddedDocument
        for id in ["anime_boy", "warm_jp", "midnight_sky"] {
            let palette = ThemeLibrary.palette(id: id, document: document)
            let card = InviteShareCard(
                code: "DEMO1234",
                message: id == "midnight_sky"
                    ? "Use my invite code DEMO1234 to join Poraneko Tabi. After a paid subscription, we both get 1 free month!"
                    : "招待コード DEMO1234 でぽらねこ旅に参加してね。有料登録後、2人とも1か月無料になります！",
                palette: palette,
                appName: id == "midnight_sky" ? "Poraneko Tabi" : "ぽらねこ旅",
                title: id == "midnight_sky" ? "Invite friends" : "友だちを招待",
                codeLabel: id == "midnight_sky" ? "Your invite code" : "あなたの招待コード"
            )
            let image = try XCTUnwrap(card.renderImage())
            XCTAssertEqual(image.size.width, 360, accuracy: 1)
            XCTAssertGreaterThan(image.size.height, 400)
            let data = try XCTUnwrap(image.pngData())
            try data.write(to: FileManager.default.temporaryDirectory.appendingPathComponent("invite_skin_\(id).png"))
            XCTAssertNotNil(InviteImageSharer.makeActivityController(image: image))
        }
    }
    @MainActor
    func testInviteCardShowsAppIconAndStoreSearchName() throws {
        let icon = try XCTUnwrap(UIImage(named: InviteShareCard.appIconAsset))
        XCTAssertEqual(icon.size.width, icon.size.height, accuracy: 1)
        XCTAssertEqual(InviteShareCard.appStoreName, "ぽらねこ旅")
        XCTAssertEqual(InviteShareCard.localizedAppName(for: .ja), "ぽらねこ旅")
        XCTAssertEqual(InviteShareCard.localizedAppName(for: .zhHans), "喵拍旅账")
        XCTAssertEqual(InviteShareCard.localizedAppName(for: .en), "Poraneko Tabi")
        for language in AppLanguageCode.allCases {
            XCTAssertTrue(InviteShareCard.searchText(for: language).contains("App Store"))
            XCTAssertTrue(InviteShareCard.searchText(for: language).contains(InviteShareCard.appStoreName))
        }
    }
}
