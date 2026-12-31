import XCTest
@testable import PoranekoTabi

final class FamousGachaTests: XCTestCase {
    func testTwoHundredDrawsOnlyReturnFamousAttractions() throws {
        let famous = FamousGachaCatalog.all
        XCTAssertFalse(famous.isEmpty)
        let pool = CatGachaEngine.defaultPool(currentSeasonOnly: true, selectedRegion: nil)
        let context = CatGachaEngine.Context(
            basePrefectureCode: "JP-13",
            regionFiltered: false,
            visitedSpotIDs: [],
            litPrefectureCodes: []
        )
        var previous: String?
        for index in 0..<200 {
            let spot = try XCTUnwrap(CatGachaEngine.draw(from: pool, previousID: previous, context: context))
            XCTAssertTrue(famous.contains(spot), "Unexpected attraction: \(spot.nameJA)")
            XCTAssertEqual(spot.category, .classic)
            XCTAssertFalse(spot.nameJA.contains("駅"), spot.nameJA)
            XCTAssertFalse(spot.nameZH.contains("车站"), spot.nameZH)
            XCTAssertFalse(spot.nameEN.localizedCaseInsensitiveContains("station"), spot.nameEN)
            if let previous { XCTAssertNotEqual(previous, spot.id) }
            previous = spot.id
            if index == 0 { print("FAMOUS_GACHA first draw: \(spot.nameJA)") }
        }
    }

    func testFamousAttractionsCoverEveryPrefectureAndRegion() throws {
        let famous = FamousGachaCatalog.all
        XCTAssertEqual(famous.count, 141)
        XCTAssertEqual(Set(famous.map(\.id)).count, famous.count)
        let grouped = Dictionary(grouping: famous, by: \.prefectureCode)
        XCTAssertEqual(Set(grouped.keys), Set(PrefectureCatalog.all.map(\.code)))
        for prefecture in PrefectureCatalog.all {
            let count = grouped[prefecture.code]?.count ?? 0
            XCTAssertTrue((1...3).contains(count), prefecture.nameJA)
        }
        let japanese = Set(famous.map(\.nameJA))
        for name in ["清水寺", "伏見稲荷大社", "金閣寺", "富士山", "河口湖", "浅草寺",
                     "東京タワー", "東京スカイツリー", "道頓堀", "大阪城", "奈良公園",
                     "東大寺", "厳島神社", "姫路城", "日光東照宮", "鎌倉大仏", "箱根",
                     "小樽運河", "沖縄美ら海水族館", "別府地獄めぐり", "由布院温泉"] {
            XCTAssertTrue(japanese.contains(name), name)
        }
        for spot in famous {
            XCTAssertFalse(spot.nameJA.isEmpty)
            XCTAssertFalse(spot.nameZH.isEmpty)
            XCTAssertFalse(spot.nameEN.isEmpty)
            XCTAssertFalse(spot.nameJA.contains("駅"))
        }

        let context = CatGachaEngine.Context(
            basePrefectureCode: nil,
            regionFiltered: true,
            visitedSpotIDs: [],
            litPrefectureCodes: []
        )
        for region in SpotRegionGroup.allCases {
            for seasonal in [true, false] {
                let pool = CatGachaEngine.defaultPool(currentSeasonOnly: seasonal, selectedRegion: region)
                let spot = try XCTUnwrap(CatGachaEngine.draw(from: pool, previousID: nil, context: context))
                XCTAssertEqual(spot.regionGroup, region)
                XCTAssertTrue(famous.contains(spot))
            }
        }

        // Old stations and the original catalog must never leak into fortune draws.
        let stations = SpotCatalog.all.filter { $0.nameJA.contains("駅") }
        XCTAssertFalse(stations.isEmpty)
        XCTAssertNil(CatGachaEngine.draw(from: stations, previousID: nil, context: context))
        let mixed = try XCTUnwrap(CatGachaEngine.draw(from: SpotCatalog.all, previousID: nil, context: context))
        XCTAssertTrue(famous.contains(mixed))
    }
}
