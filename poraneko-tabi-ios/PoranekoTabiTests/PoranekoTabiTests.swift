import CoreGraphics
import ImageIO
import UIKit
import XCTest
@testable import PoranekoTabi

final class ThemeFileTests: XCTestCase {
    @MainActor
    func testBuiltInLineup() {
        let document = ThemeFile.embeddedDocument
        XCTAssertEqual(document.defaultThemeId, "warm_jp")
        XCTAssertEqual(
            document.themes.map(\.id),
            ["sakura_sweet", "dreamy_lavender", "strawberry_milk", "anime_girl", "warm_jp", "matcha_forest", "midnight_sky", "anime_boy", "watercolor_washi"]
        )
        XCTAssertEqual(document.themes.filter { $0.group == .girl }.map(\.id), ThemeFile.girlOrder)
        // Retired watercolor washi remains in the catalog for users who saved it.
        XCTAssertEqual(document.themes.filter { $0.group == .boy }.map(\.id), ThemeFile.boyOrder + ["watercolor_washi"])
        XCTAssertFalse(document.themes.contains { $0.id == ThemeFile.customPhotoID })
        XCTAssertFalse(document.themes.contains { $0.id == "crayon_scrapbook" })

        let warm = document.themes.first { $0.id == "warm_jp" }
        XCTAssertEqual(warm?.isDefault, true)
        XCTAssertEqual(warm?.group, .boy)
        XCTAssertEqual(warm?.colors.bgTop, "#FFF3E2")
        XCTAssertEqual(warm?.colors.heroBannerTop, "#2C3C6E")
        XCTAssertEqual(document.version, "3.0")
        XCTAssertEqual(document.groups?.girl.nameJa, "ガーリー")
        XCTAssertEqual(document.groups?.boy.nameJa, "ボーイ")
        XCTAssertEqual(ThemeFile.assetName("themes/bg_sakura_sweet.png"), "bg_sakura_sweet")
        let sakuraRecord = document.themes.first { $0.id == "sakura_sweet" }
        XCTAssertEqual(sakuraRecord?.backgroundAsset, "bg_sakura_sweet")
        XCTAssertEqual(sakuraRecord?.mascotAsset, "cat_sakura_sweet")
        XCTAssertEqual(sakuraRecord?.avatarAsset, "avatar_sakura_sweet")
        XCTAssertEqual(document.customPhotoBackground?.backgroundImage, "themes/bg_custom_photo_demo.png")
        XCTAssertEqual(document.themes.first { $0.id == "sakura_sweet" }?.colors.heroBannerTop, "#B8436E")
        XCTAssertEqual(document.themes.first { $0.id == "matcha_forest" }?.colors.tabBarBg, "#264234")
        XCTAssertEqual(document.themes.first { $0.id == "dreamy_lavender" }?.nameJa, "ゆめかわラベンダー")
        XCTAssertEqual(document.themes.first { $0.id == "strawberry_milk" }?.nameZh, "草莓牛奶甜心风")
        XCTAssertEqual(document.themes.first { $0.id == "strawberry_milk" }?.pattern?.type, "polka_dots")
        XCTAssertEqual(document.themes.first { $0.id == "strawberry_milk" }?.pattern?.color, "#FBC9D4")
        XCTAssertEqual(document.themes.first { $0.id == "strawberry_milk" }?.pattern?.size ?? 0, 26, accuracy: 0.001)
        XCTAssertEqual(document.themes.first { $0.id == "midnight_sky" }?.isDark, true)
        XCTAssertEqual(document.themes.first { $0.id == "midnight_sky" }?.pattern?.type, "starfield")
        XCTAssertEqual(document.themes.first { $0.id == "midnight_sky" }?.colors.bgDecorDot, "rgba(150,170,255,0.16)")
        XCTAssertEqual(document.themes.first { $0.id == "midnight_sky" }?.colors.cardInnerRing, "rgba(255,255,255,0.06)")
        XCTAssertEqual(document.themes.first { $0.id == "midnight_sky" }?.colors.textPrimary, "#F3F5FC")
        XCTAssertEqual(document.customPhotoBackground?.background.blurRadius.defaultValue, 14)
        XCTAssertEqual(document.groups?.girl.order, ThemeFile.girlOrder)
        XCTAssertEqual(document.groups?.boy.order, ThemeFile.boyOrder)

        let midnight = ThemeLibrary.palette(id: "midnight_sky", document: document)
        XCTAssertTrue(midnight.prefersDarkChrome)
        XCTAssertEqual(midnight.pattern?.type, "starfield")
        XCTAssertEqual(midnight.group, .boy)
        let sakura = ThemeLibrary.palette(id: "sakura_sweet", document: document)
        XCTAssertFalse(sakura.prefersDarkChrome)
        XCTAssertNil(sakura.pattern)
        XCTAssertEqual(ThemeLibrary.palette(id: "strawberry_milk", document: document).pattern?.type, "polka_dots")

        let custom = ThemeLibrary.palette(id: ThemeFile.customPhotoID, document: document)
        XCTAssertTrue(custom.isCustomPhoto)
        XCTAssertEqual(custom.nameJa, "じぶんの写真背景")
        XCTAssertEqual(custom.nameZh, "自选照片背景")
        XCTAssertNil(custom.pattern)
        XCTAssertEqual(custom.backgroundAsset, "bg_custom_photo_demo")
        XCTAssertEqual(custom.mascotAsset, "cat_warm_jp")
        XCTAssertEqual(custom.avatarAsset, "avatar_warm_jp")
        XCTAssertFalse(custom.prefersDarkChrome)
        let warmSkin = ThemeLibrary.palette(id: "warm_jp", document: document)
        XCTAssertEqual(warmSkin.backgroundAsset, "bg_warm_jp")
        XCTAssertEqual(warmSkin.mascotAsset, "cat_warm_jp")
        XCTAssertEqual(warmSkin.avatarAsset, "avatar_warm_jp")

        let girls = ThemeLibrary.palettes(in: .girl, document: document).map(\.id)
        let boys = ThemeLibrary.palettes(in: .boy, document: document).map(\.id)
        XCTAssertEqual(girls, ThemeFile.girlOrder)
        XCTAssertEqual(boys, ThemeFile.boyOrder + ["watercolor_washi"])

        // The picker offers four seasons, two anime styles, and a custom photo.
        let pickerChoices = HomeSeason.allCases.map { $0.rawValue } + ThemePickerSheet.pickerAnimeThemeIDs + [ThemeFile.customPhotoID]
        XCTAssertEqual(pickerChoices, ["spring", "summer", "autumn", "winter", "anime_girl", "anime_boy", ThemeFile.customPhotoID])
        XCTAssertFalse(pickerChoices.contains("watercolor_washi"))
        XCTAssertEqual(ThemeManager.normalizedThemeID("watercolor_washi"), "watercolor_washi")
        XCTAssertEqual(ThemeLibrary.palette(id: "watercolor_washi", document: document).id, "watercolor_washi")
    }

    func testBundledFileMatchesBuiltInTokens() throws {
        let bundle = Bundle.main
        let url = try XCTUnwrap(bundle.url(forResource: "themes", withExtension: "json"))
        let parsed = try ThemeFile.decode(Data(contentsOf: url))
        XCTAssertEqual(parsed, ThemeFile.embeddedDocument)
    }

    func testMissingGroupIsInferredAndPartialFileKeepsTheOtherThemes() throws {
        let sakura = try XCTUnwrap(ThemeFile.embeddedDocument.themes.first { $0.id == "sakura_sweet" })
        let encoded = try JSONEncoder().encode(sakura)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        object.removeValue(forKey: "group")
        object["nameJa"] = "artist"
        let payload: [String: Any] = [
            "version": "9",
            "defaultThemeId": "sakura_sweet",
            "themes": [object]
        ]
        let data = try JSONSerialization.data(withJSONObject: payload)
        let parsed = try ThemeFile.decode(data)
        XCTAssertEqual(parsed.themes[0].group, .girl)
        let merged = ThemeFile.merge(base: ThemeFile.embeddedDocument, override: parsed)
        XCTAssertEqual(merged.themes.count, ThemeFile.embeddedDocument.themes.count)
        XCTAssertEqual(merged.themes.first { $0.id == "sakura_sweet" }?.nameJa, "artist")
        XCTAssertEqual(merged.themes.first { $0.id == "midnight_sky" }?.group, .boy)
        XCTAssertEqual(merged.defaultThemeId, "sakura_sweet")
    }

    func testColorParserAcceptsHexAndRGBA() {
        let hex = ThemeColorParser.parse("#FFF3E2")
        XCTAssertEqual(hex.red, 255.0 / 255, accuracy: 0.001)
        XCTAssertEqual(hex.green, 243.0 / 255, accuracy: 0.001)
        XCTAssertEqual(hex.blue, 226.0 / 255, accuracy: 0.001)
        XCTAssertEqual(hex.alpha, 1, accuracy: 0.001)

        let decor = ThemeColorParser.parse("rgba(150,170,255,0.16)")
        XCTAssertEqual(decor.red, 150.0 / 255, accuracy: 0.001)
        XCTAssertEqual(decor.green, 170.0 / 255, accuracy: 0.001)
        XCTAssertEqual(decor.blue, 255.0 / 255, accuracy: 0.001)
        XCTAssertEqual(decor.alpha, 0.16, accuracy: 0.001)

        let ring = ThemeColorParser.parse("rgba(255,255,255,0.06)")
        XCTAssertEqual(ring.red, 1, accuracy: 0.001)
        XCTAssertEqual(ring.alpha, 0.06, accuracy: 0.001)

        let card = ThemeColorParser.parse("rgba(28,34,60,0.72)")
        XCTAssertEqual(card.red, 28.0 / 255, accuracy: 0.001)
        XCTAssertEqual(card.alpha, 0.72, accuracy: 0.001)
    }
}

final class EXIFParserTests: XCTestCase {
    func testDateAndGPS() throws {
        let properties: [String: Any] = [
            "{Exif}": ["DateTimeOriginal": "2026:12:18 10:30:45.12"],
            "{GPS}": [
                "Latitude": 35.0116,
                "LatitudeRef": "N",
                "Longitude": [139, 45, 0],
                "LongitudeRef": "E"
            ]
        ]
        let metadata = EXIFParser.parse(properties: properties)
        let date = try XCTUnwrap(metadata.dateTimeOriginal)
        XCTAssertEqual(EXIFDate.dayString(date), "2026.12.18")
        XCTAssertEqual(metadata.latitude ?? -1, 35.0116, accuracy: 0.0001)
        XCTAssertEqual(metadata.longitude ?? -1, 139.75, accuracy: 0.0001)
        XCTAssertEqual(EXIFParser.signedCoordinate(value: 26.2, reference: "S") ?? 0, -26.2, accuracy: 0.0001)
        XCTAssertEqual(EXIFParser.signedCoordinate(value: 127.0, reference: "W") ?? 0, -127, accuracy: 0.0001)
    }
}

final class VisionCoordinateTests: XCTestCase {
    func testBottomLeftBecomesTopLeft() {
        let top = VisionCoordinateConverter.topLeftNormalized(
            fromVisionBottomLeft: CGRect(x: 0.1, y: 0.2, width: 0.3, height: 0.4)
        )
        XCTAssertEqual(top.origin.x, 0.1, accuracy: 0.0001)
        XCTAssertEqual(top.origin.y, 0.4, accuracy: 0.0001)
        XCTAssertEqual(top.width, 0.3, accuracy: 0.0001)
    }

    func testAspectFitAndOrientation() {
        let box = VisionCoordinateConverter.aspectFitLetterbox(
            imageSize: CGSize(width: 200, height: 100),
            viewSize: CGSize(width: 100, height: 100)
        )
        XCTAssertEqual(box.origin.y, 25, accuracy: 0.01)
        XCTAssertEqual(box.size.height, 50, accuracy: 0.01)
        let swapped = VisionCoordinateConverter.orientedPixelSize(width: 100, height: 200, orientation: .right)
        XCTAssertEqual(swapped, CGSize(width: 200, height: 100))
        let upright = VisionCoordinateConverter.orientedPixelSize(width: 100, height: 200, orientation: .up)
        XCTAssertEqual(upright, CGSize(width: 100, height: 200))
    }
}

final class PrefectureMatcherTests: XCTestCase {
    func testCatalogAndNames() {
        XCTAssertEqual(PrefectureCatalog.all.count, 47)
        XCTAssertEqual(Set(PrefectureCatalog.all.map(\.code)).count, 47)
        XCTAssertEqual(PrefectureMatcher.match(administrativeArea: "京都府"), "JP-26")
        XCTAssertEqual(PrefectureMatcher.match(administrativeArea: "京都"), "JP-26")
        XCTAssertEqual(PrefectureMatcher.shortJapaneseName("京都府"), "京都")
        XCTAssertEqual(PrefectureMatcher.match(administrativeArea: "東京都"), "JP-13")
        XCTAssertEqual(PrefectureMatcher.match(administrativeArea: "Osaka Prefecture"), "JP-27")
        XCTAssertEqual(PrefectureMatcher.match(administrativeArea: "Hokkaido"), "JP-01")
        XCTAssertEqual(PrefectureMatcher.nearest(latitude: 35.0116, longitude: 135.7681)?.code, "JP-26")
    }
}

final class MapAndFrameTests: XCTestCase {
    func testArtistMap() throws {
        let bundle = Bundle.main
        let shapes = SVGMapParser.load(bundle: bundle)
        XCTAssertEqual(shapes.count, 47)
        let hokkaido = try XCTUnwrap(shapes.first { $0.id == "JP-01" })
        let tokyo = try XCTUnwrap(shapes.first { $0.id == "JP-13" })
        XCTAssertLessThan(hokkaido.boundingBox.midY, tokyo.boundingBox.midY)
        let okinawa = try XCTUnwrap(shapes.first { $0.id == "JP-47" })
        XCTAssertLessThan(okinawa.boundingBox.midX, 280)
    }

    func testTriangleContainsPoint() {
        let svg = """
        <svg viewBox="0 0 1000 1100">
        <path id="JP-01" data-name-ja="北海道" d="M10 10 L30 10 L20 40 Z"/>
        </svg>
        """
        let shapes = SVGMapParser.parse(svg: svg)
        XCTAssertEqual(shapes.count, 1)
        XCTAssertTrue(shapes[0].path.contains(CGPoint(x: 20, y: 20)))
        XCTAssertFalse(shapes[0].path.contains(CGPoint(x: 0, y: 0)))
    }

    func testFrames() throws {
        let frames = FrameCatalog.load(bundle: .main)
        XCTAssertEqual(frames.count, 4)
        let cream = try XCTUnwrap(frames.first { $0.id == "frame_polaroid_cream" })
        XCTAssertEqual(cream.photoRectNormalized.x, 0.0718, accuracy: 0.0001)
        XCTAssertEqual(cream.photoRectNormalized.h, 0.6958, accuracy: 0.0001)
        XCTAssertEqual(cream.assetName, "frame_polaroid_cream")
    }
}

@MainActor
final class StorePersistenceTests: XCTestCase {
    func testJournalUnlocksWishlistAndReloads() throws {
        let subscription = SubscriptionManager.shared
        let restoreSubscription = subscription.access.makeStateRestorerForTesting()
        let sharedDefaults = UserDefaults.standard
        let savedAccess = sharedDefaults.object(forKey: SubscriptionAccess.accessKey)
        let savedDebug = sharedDefaults.object(forKey: SubscriptionAccess.debugKey)
        let savedPaywall = subscription.showPaywall
        defer {
            restoreSubscription()
            if let savedAccess {
                sharedDefaults.set(savedAccess, forKey: SubscriptionAccess.accessKey)
            } else {
                sharedDefaults.removeObject(forKey: SubscriptionAccess.accessKey)
            }
            if let savedDebug {
                sharedDefaults.set(savedDebug, forKey: SubscriptionAccess.debugKey)
            } else {
                sharedDefaults.removeObject(forKey: SubscriptionAccess.debugKey)
            }
            subscription.showPaywall = savedPaywall
            subscription.refreshPublished()
        }
        subscription.access.setDebugExpire(false)
        subscription.access.apply(StoreEntitlementInfo(
            entitled: true, state: "subscribed",
            expiresAt: Date().addingTimeInterval(30 * 86400).timeIntervalSince1970,
            graceUntil: 0, isTrial: false, willRenew: true, signedTransaction: nil
        ))
        subscription.refreshPublished()
        XCTAssertTrue(subscription.canCreateContent)
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("poraneko-test-\(UUID().uuidString)", isDirectory: true)
        let defaults = UserDefaults(suiteName: "poraneko.test.\(UUID().uuidString)") ?? .standard
        let store = LocalStore(directory: directory, defaults: defaults, loadDemo: false)
        let now = Date(timeIntervalSince1970: 1_766_000_000)
        let entry = JournalEntry(
            id: UUID(),
            createdAt: now,
            updatedAt: now,
            photoRelativePath: "",
            compositedRelativePath: nil,
            captureDate: now,
            latitude: 35.01,
            longitude: 135.76,
            prefectureCode: "JP-26",
            city: "京都",
            spotName: "清水寺",
            weather: .sunny,
            companions: ["ねこ"],
            moodTags: ["sakura"],
            foodNotes: "",
            spotNotes: "紅葉",
            costJPY: 800,
            rating: 5,
            stickers: [],
            frameID: "frame_polaroid_cream",
            isFavorite: true,
            linkedTicketID: nil,
            isDemo: false
        )
        store.addWishlist(
            WishlistItem(
                id: UUID(),
                prefectureCode: "JP-26",
                spotName: "嵐山",
                note: "",
                createdAt: now,
                isVisited: false,
                completedAt: nil,
                completedEntryID: nil,
                isDemo: false
            )
        )
        let image = UIGraphicsImageRenderer(size: CGSize(width: 12, height: 12)).image { context in
            UIColor.systemPink.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 12, height: 12))
        }
        subscription.access.apply(StoreEntitlementInfo(
            entitled: false, state: "expired",
            expiresAt: Date().addingTimeInterval(-60).timeIntervalSince1970,
            graceUntil: 0, isTrial: false, willRenew: false, signedTransaction: nil
        ))
        XCTAssertThrowsError(try store.addEntry(entry, original: image, composited: image)) { error in
            guard case LocalStore.ContentAccessError.locked = error else {
                return XCTFail("Expected ContentAccessError.locked, got \(error)")
            }
        }
        subscription.access.apply(StoreEntitlementInfo(
            entitled: true, state: "subscribed",
            expiresAt: Date().addingTimeInterval(30 * 86400).timeIntervalSince1970,
            graceUntil: 0, isTrial: false, willRenew: true, signedTransaction: nil
        ))
        try store.addEntry(entry, original: image, composited: image)
        let loaded = try StorePersistence.load(from: directory)
        XCTAssertEqual(loaded.entries.count, 1)
        XCTAssertEqual(loaded.entries[0].placeLine, AppLanguage.pick(
                zh: "京都・清水寺", en: "Kyoto · 清水寺", ja: "京都・清水寺"
            ))
        XCTAssertTrue(loaded.companion.unlocks.contains { $0.prefectureCode == "JP-26" })
        XCTAssertEqual(loaded.companion.equippedAccessoryID, "acc_kyoto_foxmask")
        XCTAssertEqual(loaded.wishlist.first?.isVisited, true)
        let snapshot = try XCTUnwrap(SnapshotStore.read(directory: directory))
        XCTAssertTrue(snapshot.hasMemory)
        XCTAssertEqual(snapshot.progressText, "1/47")
        XCTAssertTrue(snapshot.hasPhoto)
    }
}


final class PhotoBeautyEngineTests: XCTestCase {
    private func makeTestImage(width: Int = 160, height: Int = 120) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { ctx in
            UIColor(red: 0.65, green: 0.52, blue: 0.45, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
            UIColor(red: 0.20, green: 0.35, blue: 0.55, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 20, y: 20, width: 60, height: 50))
        }
    }

    func testOffSettingsAndOriginalStyleReturnsUnchanged() {
        let original = makeTestImage()
        let out = PhotoBeautyEngine.process(original: original, settings: .off, style: .original)
        XCTAssertEqual(out.size, original.size)
        XCTAssertEqual(out.pngData(), original.pngData())
    }

    func testSlimFaceAndBigEyesDoNotModifyLandscapeWithoutFaces() {
        let landscape = makeTestImage(width: 180, height: 120)
        var settings = BeautySettings.off
        settings.isEnabled = true
        settings.slimFace = 1.0
        settings.bigEyes = 1.0
        let out = PhotoBeautyEngine.process(original: landscape, settings: settings, style: .original, cachedFaces: [])
        XCTAssertEqual(out.size, landscape.size)
        XCTAssertEqual(out.pngData(), landscape.pngData(), "No-face image must remain untouched when only slimFace/bigEyes are enabled")
    }

    func testSkinBeautyProducesValidOutput() {
        let original = makeTestImage()
        let settings = BeautySettings(isEnabled: true, smooth: 0.6, whiten: 0.5, brighten: 0.4, slimFace: 0, bigEyes: 0)
        let out = PhotoBeautyEngine.process(original: original, settings: settings, style: .original, cachedFaces: [])
        XCTAssertEqual(out.size, original.size)
        XCTAssertNotEqual(out.pngData(), original.pngData())
    }

    func testAllStylesRunOnDeviceAndPreserveAspectSize() {
        XCTAssertTrue(PhotoBeautyEngine.isAnimeModelAvailable(), "AnimeStyleV2 CoreML model should be bundled and loadable")
        let original = makeTestImage(width: 200, height: 150)
        for style in PhotoStylePreset.allCases where style != .original {
            let out = PhotoBeautyEngine.process(original: original, settings: .off, style: style)
            XCTAssertEqual(Int(out.size.width), 200, "Style \(style) should preserve width")
            XCTAssertEqual(Int(out.size.height), 150, "Style \(style) should preserve height")
            XCTAssertNotEqual(out.pngData(), original.pngData(), "Style \(style) should transform image")
        }
    }

    func testPortraitEXIFDateAndGPSPreservedAfterBeautyAndStyle() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "uitest_portrait", withExtension: "jpg"))
        let data = try Data(contentsOf: url)
        let imported = try XCTUnwrap(PhotoImportService.makeImportedPhoto(data: data))

        var draft = ImportDraft(photo: imported)
        let originalDate = draft.captureDate
        let originalLat = try XCTUnwrap(draft.latitude)
        let originalLon = try XCTUnwrap(draft.longitude)
        XCTAssertEqual(EXIFDate.dayString(originalDate), "2026.12.18")
        XCTAssertEqual(originalLat, 35.6762, accuracy: 0.01)
        XCTAssertEqual(originalLon, 139.6503, accuracy: 0.01)

        // Apply beauty + face shape + style and assign only draft.image (mirroring CaptureFlowView)
        let faces = PhotoBeautyEngine.detectLandmarks(in: imported.image)
        XCTAssertFalse(faces.isEmpty, "Portrait test photo should have a detectable face")
        draft.image = PhotoBeautyEngine.process(
            original: imported.image,
            settings: .naturalDefault,
            style: .warmStoryAnime,
            cachedFaces: faces,
            previewMaxSide: 640
        )

        XCTAssertEqual(draft.captureDate, originalDate)
        XCTAssertEqual(draft.latitude, originalLat)
        XCTAssertEqual(draft.longitude, originalLon)
    }
}
