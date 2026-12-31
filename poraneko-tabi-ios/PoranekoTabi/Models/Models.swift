import Foundation

enum WeatherSymbol: String, Codable, CaseIterable, Identifiable {
    case sunny, cloudy, rainy, snowy, sakura
    var id: String { rawValue }
    var assetName: String { "weather_\(rawValue)" }
}

enum MoodTag: String, Codable, CaseIterable, Identifiable {
    case sakura, matcha, walk, cafe, shrine, night, food, sea, mountain, souvenir
    var id: String { rawValue }
}

enum TicketCategory: String, Codable, CaseIterable, Identifiable {
    case train, shrine, cafe, other
    var id: String { rawValue }
}

enum TicketBorderStyle: String, Codable, CaseIterable, Identifiable, Hashable {
    case vintageRail
    case shrineStamp
    case cafeScrap
    case cleanStub

    var id: String { rawValue }
}

struct StickerPlacement: Identifiable, Codable, Hashable {
    var id: UUID
    var assetName: String
    var normalizedCenterX: Double
    var normalizedCenterY: Double
    var scale: Double
    var rotationRadians: Double
    var isAuto: Bool
    var faceX: Double?
    var faceY: Double?
    var faceW: Double?
    var faceH: Double?

    init(
        id: UUID = UUID(),
        assetName: String,
        normalizedCenterX: Double,
        normalizedCenterY: Double,
        scale: Double = 1,
        rotationRadians: Double = 0,
        isAuto: Bool = false,
        faceX: Double? = nil,
        faceY: Double? = nil,
        faceW: Double? = nil,
        faceH: Double? = nil
    ) {
        self.id = id
        self.assetName = assetName
        self.normalizedCenterX = normalizedCenterX
        self.normalizedCenterY = normalizedCenterY
        self.scale = scale
        self.rotationRadians = rotationRadians
        self.isAuto = isAuto
        self.faceX = faceX
        self.faceY = faceY
        self.faceW = faceW
        self.faceH = faceH
    }
}

struct JournalEntry: Identifiable, Codable, Hashable {
    var id: UUID
    var createdAt: Date
    var updatedAt: Date
    var photoRelativePath: String
    var compositedRelativePath: String?
    var captureDate: Date
    var latitude: Double?
    var longitude: Double?
    var prefectureCode: String?
    var city: String
    var spotName: String
    var weather: WeatherSymbol
    var companions: [String]
    var moodTags: [String]
    var foodNotes: String
    var spotNotes: String
    var costJPY: Int?
    var rating: Int
    var stickers: [StickerPlacement]
    var frameID: String
    var isFavorite: Bool
    var linkedTicketID: UUID?
    var isDemo: Bool

    var placeLine: String {
        let prefecture = prefectureCode.flatMap { PrefectureCatalog.prefecture(code: $0)?.shortName } ?? ""
        if prefecture.isEmpty { return spotName }
        if spotName.isEmpty { return prefecture }
        return "\(prefecture)\(AppLanguage.placeSeparator)\(spotName)"
    }
}

struct TicketStub: Identifiable, Codable, Hashable {
    var id: UUID
    var title: String
    var subtitle: String
    var category: TicketCategory
    var date: Date
    var prefectureCode: String?
    var amountJPY: Int?
    var note: String
    var photoRelativePath: String?
    var linkedEntryID: UUID?
    var iconAssetName: String?
    var isDemo: Bool
    var borderStyle: TicketBorderStyle?

    var resolvedBorderStyle: TicketBorderStyle {
        borderStyle ?? .vintageRail
    }

    init(
        id: UUID,
        title: String,
        subtitle: String,
        category: TicketCategory,
        date: Date,
        prefectureCode: String?,
        amountJPY: Int?,
        note: String,
        photoRelativePath: String?,
        linkedEntryID: UUID?,
        iconAssetName: String?,
        isDemo: Bool,
        borderStyle: TicketBorderStyle? = .vintageRail
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.category = category
        self.date = date
        self.prefectureCode = prefectureCode
        self.amountJPY = amountJPY
        self.note = note
        self.photoRelativePath = photoRelativePath
        self.linkedEntryID = linkedEntryID
        self.iconAssetName = iconAssetName
        self.isDemo = isDemo
        self.borderStyle = borderStyle
    }
}

struct WishlistItem: Identifiable, Codable, Hashable {
    var id: UUID
    var prefectureCode: String
    var spotName: String
    var note: String
    var createdAt: Date
    var isVisited: Bool
    var completedAt: Date?
    var completedEntryID: UUID?
    var isDemo: Bool
}

struct CatUnlock: Codable, Hashable, Identifiable {
    var prefectureCode: String
    var unlockedAt: Date
    var id: String { prefectureCode }
}

struct CatCompanionState: Codable, Hashable {
    var unlocks: [CatUnlock]
    var equippedAccessoryID: String?
    // Optional for compatibility with collections saved before location-based unlocking.
    var locationUnlocks: [CatUnlock]? = nil

    static let empty = CatCompanionState(unlocks: [], equippedAccessoryID: nil)
}

struct SpotCheckIn: Codable, Hashable, Identifiable {
    var spotID: String
    var entryID: UUID?
    var checkedAt: Date

    var id: String { spotID }
}

struct ItineraryStop: Identifiable, Codable, Hashable {
    var id: UUID
    var spotID: String?
    var prefectureCode: String?
    var title: String
    var note: String
    var bestTimeHint: String

    init(
        id: UUID = UUID(),
        spotID: String? = nil,
        prefectureCode: String? = nil,
        title: String,
        note: String = "",
        bestTimeHint: String = ""
    ) {
        self.id = id
        self.spotID = spotID
        self.prefectureCode = prefectureCode
        self.title = title
        self.note = note
        self.bestTimeHint = bestTimeHint
    }
}

struct ItineraryDay: Identifiable, Codable, Hashable {
    var id: UUID
    var dayIndex: Int
    var stops: [ItineraryStop]

    init(id: UUID = UUID(), dayIndex: Int, stops: [ItineraryStop] = []) {
        self.id = id
        self.dayIndex = dayIndex
        self.stops = stops
    }
}

struct TravelItinerary: Codable, Equatable {
    var title: String
    var days: [ItineraryDay]

    static func defaultItinerary() -> TravelItinerary {
        TravelItinerary(
            title: "",
            days: [
                ItineraryDay(dayIndex: 1, stops: []),
                ItineraryDay(dayIndex: 2, stops: []),
                ItineraryDay(dayIndex: 3, stops: [])
            ]
        )
    }
}

struct StoreSnapshot: Codable, Equatable {
    var schemaVersion: Int
    var entries: [JournalEntry]
    var tickets: [TicketStub]
    var wishlist: [WishlistItem]
    var companion: CatCompanionState
    var spotCheckIns: [String: SpotCheckIn]
    var itinerary: TravelItinerary

    init(
        schemaVersion: Int,
        entries: [JournalEntry],
        tickets: [TicketStub],
        wishlist: [WishlistItem],
        companion: CatCompanionState,
        spotCheckIns: [String: SpotCheckIn] = [:],
        itinerary: TravelItinerary = .defaultItinerary()
    ) {
        self.schemaVersion = schemaVersion
        self.entries = entries
        self.tickets = tickets
        self.wishlist = wishlist
        self.companion = companion
        self.spotCheckIns = spotCheckIns
        self.itinerary = itinerary
    }

    enum CodingKeys: String, CodingKey {
        case schemaVersion, entries, tickets, wishlist, companion, spotCheckIns, itinerary
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        entries = try container.decodeIfPresent([JournalEntry].self, forKey: .entries) ?? []
        tickets = try container.decodeIfPresent([TicketStub].self, forKey: .tickets) ?? []
        wishlist = try container.decodeIfPresent([WishlistItem].self, forKey: .wishlist) ?? []
        companion = try container.decodeIfPresent(CatCompanionState.self, forKey: .companion) ?? .empty
        spotCheckIns = try container.decodeIfPresent([String: SpotCheckIn].self, forKey: .spotCheckIns) ?? [:]
        let decodedItinerary = try container.decodeIfPresent(TravelItinerary.self, forKey: .itinerary) ?? .defaultItinerary()
        itinerary = decodedItinerary.days.isEmpty ? .defaultItinerary() : decodedItinerary
    }

    static let empty = StoreSnapshot(
        schemaVersion: 1,
        entries: [],
        tickets: [],
        wishlist: [],
        companion: .empty,
        spotCheckIns: [:],
        itinerary: .defaultItinerary()
    )
}

enum JapanRegion: String, CaseIterable, Codable, Identifiable {
    case hokkaido, tohoku, kanto, chubu, kansai, chugoku, shikoku, kyushu, okinawa
    var id: String { rawValue }
}

struct Prefecture: Identifiable, Hashable {
    let code: String
    let nameJA: String
    let nameZH: String
    let nameEN: String
    let region: JapanRegion
    let latitude: Double
    let longitude: Double
    let souvenirJA: String
    let souvenirZH: String
    let souvenirEN: String
    let accessoryID: String?
    let souvenirAsset: String?

    var id: String { code }

    var localizedName: String {
        AppLanguage.pick(zh: nameZH, en: nameEN, ja: nameJA)
    }

    var localizedSouvenir: String {
        AppLanguage.pick(zh: souvenirZH, en: souvenirEN, ja: souvenirJA)
    }

    /// Short name for tight spots (map grid, badges). Japanese/Chinese drop 県/府/县; English uses the English name.
    var shortName: String {
        switch AppLanguage.current {
        case .ja:
            return PrefectureMatcher.shortJapaneseName(nameJA)
        case .zhHans:
            var value = nameZH
            if value.hasSuffix("县") || value.hasSuffix("府") || value.hasSuffix("市") || value.hasSuffix("都") {
                value = String(value.dropLast())
            }
            return value
        case .en:
            return nameEN
        }
    }
}
