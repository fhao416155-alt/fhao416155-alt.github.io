import Foundation

enum StorePersistence {
    static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    static func save(_ snapshot: StoreSnapshot, to directory: URL) throws {
        let url = directory.appendingPathComponent(AppGroup.storeFilename)
        let data = try encoder().encode(snapshot)
        try data.write(to: url, options: .atomic)
    }

    static func load(from directory: URL) throws -> StoreSnapshot {
        let url = directory.appendingPathComponent(AppGroup.storeFilename)
        let data = try Data(contentsOf: url)
        return try decoder().decode(StoreSnapshot.self, from: data)
    }

    /// Keeps wardrobe unlocks and wishlist completion aligned with saved journal entries.
    static func syncDerived(_ snapshot: inout StoreSnapshot, now: Date = Date()) {
        let codes = Set(snapshot.entries.compactMap(\.prefectureCode))
        let locationUnlocks = snapshot.companion.locationUnlocks ?? []
        let unlockCodes = codes.union(locationUnlocks.map(\.prefectureCode))
        var unlocks = snapshot.companion.unlocks.filter { unlockCodes.contains($0.prefectureCode) }
        for code in unlockCodes.sorted() where !unlocks.contains(where: { $0.prefectureCode == code }) {
            let visitedAt = locationUnlocks.first(where: { $0.prefectureCode == code })?.unlockedAt ?? now
            unlocks.append(CatUnlock(prefectureCode: code, unlockedAt: visitedAt))
        }
        snapshot.companion.unlocks = unlocks.sorted { $0.prefectureCode < $1.prefectureCode }

        let unlockedAccessories = unlocks.compactMap { PrefectureCatalog.accessoryID(for: $0.prefectureCode) }
        if let equipped = snapshot.companion.equippedAccessoryID, unlockedAccessories.contains(equipped) {
            snapshot.companion.equippedAccessoryID = equipped
        } else {
            snapshot.companion.equippedAccessoryID = unlockedAccessories.first
        }

        for index in snapshot.wishlist.indices {
            let visited = codes.contains(snapshot.wishlist[index].prefectureCode)
            snapshot.wishlist[index].isVisited = visited
            if visited {
                if snapshot.wishlist[index].completedAt == nil {
                    snapshot.wishlist[index].completedAt = now
                }
                if snapshot.wishlist[index].completedEntryID == nil {
                    snapshot.wishlist[index].completedEntryID = snapshot.entries.first {
                        $0.prefectureCode == snapshot.wishlist[index].prefectureCode
                    }?.id
                }
            } else {
                snapshot.wishlist[index].completedAt = nil
                snapshot.wishlist[index].completedEntryID = nil
            }
        }
    }
}
