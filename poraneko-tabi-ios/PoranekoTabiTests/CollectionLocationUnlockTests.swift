import Foundation
import XCTest
@testable import PoranekoTabi

final class CollectionLocationUnlockTests: XCTestCase {
    @MainActor
    func testVisitsPersistAlongsidePhotoUnlocks() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("location-\(UUID().uuidString)")
        let suite = "location.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer {
            try? FileManager.default.removeItem(at: directory)
            defaults.removePersistentDomain(forName: suite)
        }
        let store = LocalStore(directory: directory, defaults: defaults, loadDemo: false)
        XCTAssertTrue(store.snapshot.companion.unlocks.isEmpty)

        // Data saved by the previous version must still decode.
        let legacy = Data(#"{"unlocks":[],"equippedAccessoryID":null}"#.utf8)
        XCTAssertNil(try JSONDecoder().decode(CatCompanionState.self, from: legacy).locationUnlocks)

        store.unlockCollection(forVisitedPrefecture: "unknown")
        XCTAssertTrue(store.snapshot.companion.unlocks.isEmpty)

        store.unlockCollection(forVisitedPrefecture: "JP-13")
        store.unlockCollection(forVisitedPrefecture: "JP-27")
        store.unlockCollection(forVisitedPrefecture: "JP-27")
        XCTAssertEqual(Set(store.snapshot.companion.unlocks.map(\.prefectureCode)), ["JP-13", "JP-27"])
        XCTAssertEqual(store.snapshot.companion.locationUnlocks?.count, 2)
        XCTAssertTrue(store.entries.isEmpty)
        XCTAssertEqual(store.snapshot.companion.equippedAccessoryID, PrefectureCatalog.accessoryID(for: "JP-13"))

        var saved = try StorePersistence.load(from: directory)
        let now = Date()
        saved.entries = [
            JournalEntry(id: UUID(), createdAt: now, updatedAt: now, photoRelativePath: "",
                         compositedRelativePath: nil, captureDate: now, latitude: nil, longitude: nil,
                         prefectureCode: "JP-26", city: "", spotName: "", weather: .sunny,
                         companions: [], moodTags: [], foodNotes: "", spotNotes: "", costJPY: nil,
                         rating: nil, stickers: [], frameID: "frame_polaroid_cream",
                         isFavorite: false, linkedTicketID: nil, isDemo: false)
        ]
        StorePersistence.syncDerived(&saved)
        XCTAssertEqual(Set(saved.companion.unlocks.map(\.prefectureCode)), ["JP-13", "JP-26", "JP-27"])
        saved.entries = []
        StorePersistence.syncDerived(&saved)
        XCTAssertEqual(Set(saved.companion.unlocks.map(\.prefectureCode)), ["JP-13", "JP-27"])
        try StorePersistence.save(saved, to: directory)

        let reloaded = LocalStore(directory: directory, defaults: defaults, loadDemo: false)
        XCTAssertEqual(Set(reloaded.snapshot.companion.unlocks.map(\.prefectureCode)), ["JP-13", "JP-27"])
    }
}
