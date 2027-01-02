import Combine
import UIKit
import WidgetKit

@MainActor
final class LocalStore: ObservableObject {
    @Published private(set) var snapshot: StoreSnapshot
    @Published var demoMode: Bool {
        didSet {
            defaults.set(demoMode, forKey: demoKey)
            applyDemoMode()
        }
    }

    let directory: URL
    private let defaults: UserDefaults
    private let demoKey = "poraneko.demoMode"
    private var isApplyingDemo = false
    private var languageObserver: NSObjectProtocol?

    init(directory: URL? = nil, defaults: UserDefaults = .standard, loadDemo: Bool = false) {
        let folder = directory ?? AppGroup.storeDirectory()
        self.directory = folder
        self.defaults = defaults
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: folder.appendingPathComponent("photos"), withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: folder.appendingPathComponent("tickets"), withIntermediateDirectories: true)
        if let loaded = try? StorePersistence.load(from: folder) {
            snapshot = loaded
        } else if loadDemo {
            snapshot = DemoData.snapshot()
        } else {
            snapshot = .empty
        }
        demoMode = defaults.bool(forKey: demoKey)
        if UITestLaunch.requestsDemoData {
            defaults.set(true, forKey: demoKey)
            demoMode = true
        }
        if demoMode {
            isApplyingDemo = true
            ensureDemoContent()
            try? StorePersistence.save(snapshot, to: folder)
            isApplyingDemo = false
        }
        if UITestLaunch.requestsDemoData {
            applyMapItemScreenshotSeed()
        }
        refreshWidgetSnapshot()
        // The widget text follows the in-app language, so rewrite its snapshot when the language changes.
        languageObserver = NotificationCenter.default.addObserver(
            forName: AppLanguage.didChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshWidgetSnapshot()
            }
        }
    }

    deinit {
        if let languageObserver {
            NotificationCenter.default.removeObserver(languageObserver)
        }
    }

    static func preview() -> LocalStore {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("poraneko-preview-\(UUID().uuidString)", isDirectory: true)
        let defaults = UserDefaults(suiteName: "preview.\(UUID().uuidString)") ?? .standard
        return LocalStore(directory: directory, defaults: defaults, loadDemo: true)
    }

    var entries: [JournalEntry] {
        snapshot.entries.sorted { $0.captureDate > $1.captureDate }
    }

    var tickets: [TicketStub] {
        snapshot.tickets.sorted { $0.date > $1.date }
    }

    var wishlist: [WishlistItem] {
        snapshot.wishlist.sorted { $0.createdAt > $1.createdAt }
    }

    var visitedPrefectureCodes: Set<String> {
        Set(snapshot.entries.compactMap(\.prefectureCode))
    }

    /// Prefectures whose ご当地アイテム is collected: photo entries plus location visits.
    /// Same source as the collected item row on the map.
    var collectedItemPrefectureCodes: Set<String> {
        Set(snapshot.companion.unlocks.map(\.prefectureCode))
    }

    var featuredEntry: JournalEntry? {
        entries.first(where: \.isFavorite) ?? entries.first
    }

    func entry(id: UUID) -> JournalEntry? {
        snapshot.entries.first { $0.id == id }
    }

    func image(for entry: JournalEntry, composited: Bool = true) -> UIImage? {
        let path = composited ? (entry.compositedRelativePath ?? entry.photoRelativePath) : entry.photoRelativePath
        return image(relativePath: path)
    }

    func image(relativePath: String?) -> UIImage? {
        guard let relativePath, !relativePath.isEmpty else { return nil }
        let url = directory.appendingPathComponent(relativePath)
        return UIImage(contentsOfFile: url.path)
    }

    enum ContentAccessError: Error { case locked }

    func addEntry(_ entry: JournalEntry, original: UIImage, composited: UIImage) throws {
        if !isApplyingDemo && !SubscriptionManager.shared.canCreateContent { throw ContentAccessError.locked }
        var stored = entry
        stored.photoRelativePath = "photos/\(entry.id.uuidString).jpg"
        stored.compositedRelativePath = "photos/\(entry.id.uuidString)-flat.jpg"
        stored.updatedAt = Date()
        try writeJPEG(original, relativePath: stored.photoRelativePath)
        try writeJPEG(composited, relativePath: stored.compositedRelativePath ?? stored.photoRelativePath)
        snapshot.entries.removeAll { $0.id == stored.id }
        snapshot.entries.append(stored)
        commit()
    }

    func updateEntry(_ entry: JournalEntry, original: UIImage? = nil, composited: UIImage? = nil) throws {
        guard let index = snapshot.entries.firstIndex(where: { $0.id == entry.id }) else { return }
        var stored = entry
        stored.updatedAt = Date()
        if let original {
            if stored.photoRelativePath.isEmpty {
                stored.photoRelativePath = "photos/\(entry.id.uuidString).jpg"
            }
            try writeJPEG(original, relativePath: stored.photoRelativePath)
        }
        if let composited {
            let path = stored.compositedRelativePath ?? "photos/\(entry.id.uuidString)-flat.jpg"
            stored.compositedRelativePath = path
            try writeJPEG(composited, relativePath: path)
        }
        snapshot.entries[index] = stored
        commit()
    }

    func deleteEntry(id: UUID) {
        guard let entry = entry(id: id) else { return }
        removeFile(entry.photoRelativePath)
        if let flat = entry.compositedRelativePath {
            removeFile(flat)
        }
        snapshot.entries.removeAll { $0.id == id }
        for (spotID, checkIn) in snapshot.spotCheckIns where checkIn.entryID == id {
            var updated = checkIn
            updated.entryID = nil
            snapshot.spotCheckIns[spotID] = updated
        }
        commit()
    }

    func addTicket(_ ticket: TicketStub, photo: UIImage?) throws {
        if !isApplyingDemo && !SubscriptionManager.shared.canCreateContent { throw ContentAccessError.locked }
        var stored = ticket
        if let photo {
            let path = "tickets/\(ticket.id.uuidString).jpg"
            try writeJPEG(photo, relativePath: path)
            stored.photoRelativePath = path
        }
        snapshot.tickets.removeAll { $0.id == stored.id }
        snapshot.tickets.append(stored)
        commit()
    }

    func updateTicket(_ ticket: TicketStub, photo: UIImage? = nil) throws {
        var stored = ticket
        if let photo {
            let path = stored.photoRelativePath ?? "tickets/\(ticket.id.uuidString).jpg"
            try writeJPEG(photo, relativePath: path)
            stored.photoRelativePath = path
        }
        if let index = snapshot.tickets.firstIndex(where: { $0.id == ticket.id }) {
            snapshot.tickets[index] = stored
        } else {
            snapshot.tickets.append(stored)
        }
        commit()
    }

    func deleteTicket(id: UUID) {
        if let ticket = snapshot.tickets.first(where: { $0.id == id }), let path = ticket.photoRelativePath {
            removeFile(path)
        }
        snapshot.tickets.removeAll { $0.id == id }
        commit()
    }

    func addWishlist(_ item: WishlistItem) {
        guard isApplyingDemo || SubscriptionManager.shared.canCreateContent else {
            SubscriptionManager.shared.showPaywall = true
            return
        }
        snapshot.wishlist.removeAll { $0.id == item.id }
        snapshot.wishlist.append(item)
        commit()
    }

    func deleteWishlist(id: UUID) {
        snapshot.wishlist.removeAll { $0.id == id }
        commit()
    }

    func unlockCollection(forVisitedPrefecture code: String, now: Date = Date()) {
        guard PrefectureCatalog.prefecture(code: code) != nil else { return }
        var visits = snapshot.companion.locationUnlocks ?? []
        let latest = visits.max(by: { $0.unlockedAt < $1.unlockedAt })
        let alreadyUnlocked = snapshot.companion.unlocks.contains { $0.prefectureCode == code }
        if latest?.prefectureCode == code && alreadyUnlocked { return }
        visits.removeAll { $0.prefectureCode == code }
        visits.append(CatUnlock(prefectureCode: code, unlockedAt: now))
        snapshot.companion.locationUnlocks = visits
        commit()
    }

    /// Screenshot-only: adds Hokkaido as a location-visit item so the map shows a large prefecture item.
    /// Removed again on demo launches without the argument, so other screenshots stay unchanged.
    private func applyMapItemScreenshotSeed() {
        let args = ProcessInfo.processInfo.arguments
        let allSeeded = args.contains("-UITEST_MAP_ITEMS_ALL")
        let seeded = args.contains("-UITEST_MAP_ITEM_HOKKAIDO") || allSeeded
        var visits = snapshot.companion.locationUnlocks ?? []
        let before = visits.map(\.prefectureCode)
        if allSeeded {
            for prefecture in PrefectureCatalog.all where !visits.contains(where: { $0.prefectureCode == prefecture.code }) {
                visits.append(CatUnlock(prefectureCode: prefecture.code, unlockedAt: Date()))
            }
        } else {
            // Drop items left by an earlier all-items screenshot launch.
            let demoCodes: Set<String> = ["JP-01", "JP-13", "JP-26", "JP-27"]
            visits.removeAll { !demoCodes.contains($0.prefectureCode) }
        }
        let has = visits.contains { $0.prefectureCode == "JP-01" }
        if seeded && !has {
            visits.append(CatUnlock(prefectureCode: "JP-01", unlockedAt: Date()))
        } else if !seeded && has {
            visits.removeAll { $0.prefectureCode == "JP-01" }
        }
        if visits.map(\.prefectureCode) == before { return }
        snapshot.companion.locationUnlocks = visits
        StorePersistence.syncDerived(&snapshot)
        try? StorePersistence.save(snapshot, to: directory)
    }

    func equipAccessory(_ accessoryID: String?) {
        snapshot.companion.equippedAccessoryID = accessoryID
        commit(sync: false)
    }

    // MARK: - Japan 47-Prefecture Spot Stamp Book

    var spotCheckIns: [String: SpotCheckIn] {
        snapshot.spotCheckIns
    }

    func checkIn(for spotID: String) -> SpotCheckIn? {
        snapshot.spotCheckIns[spotID]
    }

    func isSpotCheckedIn(_ spotID: String) -> Bool {
        snapshot.spotCheckIns[spotID] != nil
    }

    func checkedInCount(forPrefecture code: String) -> Int {
        SpotCatalog.spots(forPrefecture: code).filter { snapshot.spotCheckIns[$0.id] != nil }.count
    }

    var totalCheckedInSpotsCount: Int {
        SpotCatalog.all.filter { snapshot.spotCheckIns[$0.id] != nil }.count
    }

    func checkInSpot(_ spotID: String, entryID: UUID? = nil) {
        let now = Date()
        if var existing = snapshot.spotCheckIns[spotID] {
            if let entryID {
                existing.entryID = entryID
            }
            existing.checkedAt = now
            snapshot.spotCheckIns[spotID] = existing
        } else {
            snapshot.spotCheckIns[spotID] = SpotCheckIn(
                spotID: spotID,
                entryID: entryID,
                checkedAt: now
            )
        }
        commit()
    }

    func removeSpotCheckIn(_ spotID: String) {
        guard snapshot.spotCheckIns.removeValue(forKey: spotID) != nil else { return }
        commit()
    }

    func wishlistItem(for spot: TravelSpot) -> WishlistItem? {
        let names = FamousGachaCatalog.wishlistNames(for: spot)
        return snapshot.wishlist.first {
            $0.prefectureCode == spot.prefectureCode && names.contains($0.spotName.lowercased())
        }
    }

    func isSpotInWishlist(_ spot: TravelSpot) -> Bool {
        wishlistItem(for: spot) != nil
    }

    func toggleSpotWishlist(_ spot: TravelSpot) {
        if let existing = wishlistItem(for: spot) {
            deleteWishlist(id: existing.id)
        } else {
            let item = WishlistItem(
                id: UUID(),
                prefectureCode: spot.prefectureCode,
                spotName: spot.localizedName,
                note: spot.localizedTip,
                createdAt: Date(),
                isVisited: visitedPrefectureCodes.contains(spot.prefectureCode),
                completedAt: nil,
                completedEntryID: nil,
                isDemo: false
            )
            addWishlist(item)
        }
    }

    // MARK: - Travel Itinerary (1-5 Days Journal Planner)

    var itinerary: TravelItinerary {
        snapshot.itinerary
    }

    func updateItineraryTitle(_ title: String) {
        snapshot.itinerary.title = title
        commit(sync: false)
    }

    func addItineraryDay() {
        guard snapshot.itinerary.days.count < 5 else { return }
        let nextIndex = (snapshot.itinerary.days.map(\.dayIndex).max() ?? 0) + 1
        snapshot.itinerary.days.append(ItineraryDay(dayIndex: nextIndex, stops: []))
        commit(sync: false)
    }

    func removeLastItineraryDay() {
        guard snapshot.itinerary.days.count > 1 else { return }
        snapshot.itinerary.days.removeLast()
        commit(sync: false)
    }

    func isSpotInItinerary(_ spotID: String) -> Bool {
        snapshot.itinerary.days.contains { day in
            day.stops.contains { $0.spotID == spotID }
        }
    }

    func addItineraryStop(_ stop: ItineraryStop, toDayIndex dayIndex: Int) {
        ensureItineraryDays()
        guard let idx = snapshot.itinerary.days.firstIndex(where: { $0.dayIndex == dayIndex }) else { return }
        snapshot.itinerary.days[idx].stops.append(stop)
        commit(sync: false)
    }

    func addSpotToItinerary(_ spot: TravelSpot, dayIndex: Int) {
        let stop = ItineraryStop(
            spotID: spot.id,
            prefectureCode: spot.prefectureCode,
            title: spot.localizedName,
            note: "",
            bestTimeHint: spot.localizedBestTime
        )
        addItineraryStop(stop, toDayIndex: dayIndex)
    }

    func importWishlistItemsToItinerary(_ items: [WishlistItem], dayIndex: Int) {
        ensureItineraryDays()
        guard let idx = snapshot.itinerary.days.firstIndex(where: { $0.dayIndex == dayIndex }) else { return }
        for item in items {
            let matchedSpot = SpotCatalog.spots(forPrefecture: item.prefectureCode).first { spot in
                let names = [spot.nameZH, spot.nameJA, spot.nameEN].map { $0.lowercased() }
                return names.contains(item.spotName.lowercased())
            }
            let resolvedSpot = matchedSpot ?? FamousGachaCatalog.all.first { spot in
                let names = [spot.nameZH, spot.nameJA, spot.nameEN].map { $0.lowercased() }
                return spot.prefectureCode == item.prefectureCode && names.contains(item.spotName.lowercased())
            }
            let title = item.spotName.isEmpty
                ? (PrefectureCatalog.prefecture(code: item.prefectureCode)?.localizedName ?? item.prefectureCode)
                : item.spotName
            let stop = ItineraryStop(
                spotID: resolvedSpot?.id,
                prefectureCode: item.prefectureCode,
                title: title,
                note: item.note,
                bestTimeHint: resolvedSpot?.localizedBestTime ?? ""
            )
            snapshot.itinerary.days[idx].stops.append(stop)
        }
        commit(sync: false)
    }

    func moveItineraryStop(stopID: UUID, fromDayIndex: Int, toDayIndex: Int) {
        guard fromDayIndex != toDayIndex,
              let fromIdx = snapshot.itinerary.days.firstIndex(where: { $0.dayIndex == fromDayIndex }),
              let toIdx = snapshot.itinerary.days.firstIndex(where: { $0.dayIndex == toDayIndex }),
              let stopIdx = snapshot.itinerary.days[fromIdx].stops.firstIndex(where: { $0.id == stopID }) else { return }
        let stop = snapshot.itinerary.days[fromIdx].stops.remove(at: stopIdx)
        snapshot.itinerary.days[toIdx].stops.append(stop)
        commit(sync: false)
    }

    func reorderItineraryStop(stopID: UUID, inDayIndex: Int, direction: Int) {
        guard let dayIdx = snapshot.itinerary.days.firstIndex(where: { $0.dayIndex == inDayIndex }),
              let stopIdx = snapshot.itinerary.days[dayIdx].stops.firstIndex(where: { $0.id == stopID }) else { return }
        let targetIdx = stopIdx + direction
        guard snapshot.itinerary.days[dayIdx].stops.indices.contains(targetIdx) else { return }
        snapshot.itinerary.days[dayIdx].stops.swapAt(stopIdx, targetIdx)
        commit(sync: false)
    }

    func updateItineraryStopNote(stopID: UUID, inDayIndex: Int, note: String) {
        guard let dayIdx = snapshot.itinerary.days.firstIndex(where: { $0.dayIndex == inDayIndex }),
              let stopIdx = snapshot.itinerary.days[dayIdx].stops.firstIndex(where: { $0.id == stopID }) else { return }
        snapshot.itinerary.days[dayIdx].stops[stopIdx].note = note
        commit(sync: false)
    }

    func removeItineraryStop(stopID: UUID, fromDayIndex: Int) {
        guard let dayIdx = snapshot.itinerary.days.firstIndex(where: { $0.dayIndex == fromDayIndex }) else { return }
        snapshot.itinerary.days[dayIdx].stops.removeAll { $0.id == stopID }
        commit(sync: false)
    }

    private func ensureItineraryDays() {
        if snapshot.itinerary.days.isEmpty {
            snapshot.itinerary = .defaultItinerary()
        }
    }

    private func applyDemoMode() {
        guard !isApplyingDemo else { return }
        isApplyingDemo = true
        defer { isApplyingDemo = false }
        if demoMode {
            ensureDemoContent()
        } else {
            snapshot.entries.removeAll { $0.isDemo }
            snapshot.tickets.removeAll { $0.isDemo }
            snapshot.wishlist.removeAll { $0.isDemo }
        }
        commit()
    }

    private func ensureDemoContent() {
        if snapshot.entries.contains(where: \.isDemo) {
            // Screenshot-only: earlier launches may already have saved the landscape demo photos.
            if ProcessInfo.processInfo.arguments.contains("-UITEST_PORTRAIT_DEMO") {
                for index in snapshot.entries.indices where snapshot.entries[index].isDemo {
                    attachDemoPhoto(&snapshot.entries[index], replaceExisting: true)
                }
            }
            return
        }
        let demo = DemoData.snapshot()
        var demoEntries = demo.entries
        for index in demoEntries.indices {
            attachDemoPhoto(&demoEntries[index])
        }
        snapshot.entries.append(contentsOf: demoEntries)
        snapshot.tickets.append(contentsOf: demo.tickets)
        snapshot.wishlist.append(contentsOf: demo.wishlist)
        if snapshot.companion.equippedAccessoryID == nil {
            snapshot.companion.equippedAccessoryID = demo.companion.equippedAccessoryID
        }
        StorePersistence.syncDerived(&snapshot)
    }

    /// Writes the bundled artist demo photo for a demo entry into the photos folder.
    private func attachDemoPhoto(_ entry: inout JournalEntry, replaceExisting: Bool = false) {
        guard entry.isDemo, replaceExisting || entry.photoRelativePath.isEmpty,
              let photo = DemoData.bundledPhoto(for: entry) else { return }
        let path = "photos/\(entry.id.uuidString).jpg"
        do {
            try writeJPEG(photo, relativePath: path)
            entry.photoRelativePath = path
            if !entry.stickers.isEmpty {
                let flat = "photos/\(entry.id.uuidString)-flat.jpg"
                try writeJPEG(StickerCompositor.composite(image: photo, stickers: entry.stickers), relativePath: flat)
                entry.compositedRelativePath = flat
            }
        } catch {
            // Leave the path empty; EntryPhoto falls back to the bundled image directly.
        }
    }

    private func commit(sync: Bool = true) {
        if sync {
            StorePersistence.syncDerived(&snapshot)
        }
        try? StorePersistence.save(snapshot, to: directory)
        refreshWidgetSnapshot()
    }

    private func refreshWidgetSnapshot() {
        let visited = visitedPrefectureCodes.count
        let chosen = snapshot.entries.filter(\.isFavorite)
        let pool = chosen.isEmpty ? entries : chosen.sorted { $0.captureDate > $1.captureDate }
        let snapshotModel: WidgetSnapshot
        if pool.isEmpty {
            snapshotModel = WidgetSnapshot(
                hasMemory: false,
                location: AppLanguage.pick(zh: "喵拍旅账", en: "Poraneko Tabi", ja: "ぽらねこ旅"),
                dateText: "",
                progressText: "\(visited)/47",
                subtitle: AppLanguage.pick(zh: "今天的回忆", en: "Today's memories", ja: "きょうの思い出"),
                hasPhoto: false
            )
        } else {
            let day = Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0
            let entry = pool[day % pool.count]
            let image = image(for: entry, composited: true)
            var hasPhoto = false
            if let image {
                let small = PhotoImportService.downscaled(image, maxDimension: 900)
                if let data = small.jpegData(compressionQuality: 0.85) {
                    let url = SnapshotStore.widgetPhotoURL(directory: directory)
                    try? data.write(to: url, options: .atomic)
                    hasPhoto = true
                }
            }
            snapshotModel = WidgetSnapshot(
                hasMemory: true,
                location: entry.placeLine,
                dateText: EXIFDate.dayString(entry.captureDate),
                progressText: "\(visited)/47",
                subtitle: entry.spotNotes.isEmpty ? entry.foodNotes : entry.spotNotes,
                hasPhoto: hasPhoto
            )
        }
        try? SnapshotStore.write(snapshotModel, directory: directory)
        syncWidgetMemories()
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func syncWidgetMemories() {
        let thumbsDir = WidgetMemoryStore.thumbsDirectory(in: directory)
        try? FileManager.default.createDirectory(at: thumbsDir, withIntermediateDirectories: true)

        let fm = FileManager.default
        var activeThumbFiles = Set<String>()
        var memoryItems: [WidgetMemoryItem] = []

        // Sync up to 120 photo entries (prioritizing newest while preserving On-This-Day variety)
        let candidateEntries = Array(entries.prefix(120))
        for entry in candidateEntries {
            let thumbFile = "\(entry.id.uuidString).jpg"
            let relativeThumb = "\(WidgetMemoryStore.thumbsFolderName)/\(thumbFile)"
            let thumbURL = thumbsDir.appendingPathComponent(thumbFile)

            var needsWrite = !fm.fileExists(atPath: thumbURL.path)
            if !needsWrite,
               let attrs = try? fm.attributesOfItem(atPath: thumbURL.path),
               let modDate = attrs[.modificationDate] as? Date,
               modDate < entry.updatedAt {
                needsWrite = true
            }

            if needsWrite {
                guard let sourceImage = image(for: entry, composited: true) else { continue }
                let downscaled = PhotoImportService.downscaled(sourceImage, maxDimension: 600)
                guard let jpegData = downscaled.jpegData(compressionQuality: 0.78) else { continue }
                try? jpegData.write(to: thumbURL, options: .atomic)
            }

            guard fm.fileExists(atPath: thumbURL.path) else { continue }
            activeThumbFiles.insert(thumbFile)

            let pref = entry.prefectureCode.flatMap { PrefectureCatalog.prefecture(code: $0) }
            let rawNote = entry.spotNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? entry.foodNotes.trimmingCharacters(in: .whitespacesAndNewlines)
                : entry.spotNotes.trimmingCharacters(in: .whitespacesAndNewlines)
            let clippedNote = rawNote.count > 72 ? String(rawNote.prefix(72)) + "…" : rawNote

            let title = entry.spotName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? entry.city.trimmingCharacters(in: .whitespacesAndNewlines)
                : entry.spotName.trimmingCharacters(in: .whitespacesAndNewlines)

            memoryItems.append(
                WidgetMemoryItem(
                    id: entry.id.uuidString,
                    title: title,
                    prefectureCode: entry.prefectureCode,
                    prefectureNameZH: pref?.nameZH ?? "",
                    prefectureNameJA: pref?.nameJA ?? "",
                    prefectureNameEN: pref?.nameEN ?? "",
                    createdAt: entry.captureDate,
                    note: clippedNote,
                    thumbnailFilename: relativeThumb
                )
            )
        }

        // Clean up thumbnails for deleted entries
        if let existing = try? fm.contentsOfDirectory(at: thumbsDir, includingPropertiesForKeys: nil) {
            for fileURL in existing where !activeThumbFiles.contains(fileURL.lastPathComponent) {
                try? fm.removeItem(at: fileURL)
            }
        }

        let memoryIndex = WidgetMemoryIndex(
            updatedAt: Date(),
            visitedPrefectureCount: visitedPrefectureCodes.count,
            totalEntriesCount: entries.count,
            items: memoryItems
        )
        try? WidgetMemoryStore.writeIndex(memoryIndex, directory: directory)
    }

    private func writeJPEG(_ image: UIImage, relativePath: String) throws {
        let url = directory.appendingPathComponent(relativePath)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let data = image.jpegData(compressionQuality: 0.9) else { return }
        try data.write(to: url, options: .atomic)
    }

    private func removeFile(_ relativePath: String) {
        guard !relativePath.isEmpty else { return }
        try? FileManager.default.removeItem(at: directory.appendingPathComponent(relativePath))
    }
}
