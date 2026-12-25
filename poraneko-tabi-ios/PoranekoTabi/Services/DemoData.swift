import Foundation
import UIKit

enum DemoData {
    /// Bundled artist photos for the demo memories (swap the imageset contents to change them).
    static let photoAssets: [UUID: String] = [
        UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAA01")!: "demo_kyoto",
        UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAA02")!: "demo_osaka",
        UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAA03")!: "demo_tokyo"
    ]

    static func bundledPhoto(for entry: JournalEntry) -> UIImage? {
        guard entry.isDemo, let name = photoAssets[entry.id] else { return nil }
        // Screenshot-only: swap the landscape demo photos for a portrait sample
        // so the detail page can be checked for a cut-off top. Normal launches never pass this.
        if ProcessInfo.processInfo.arguments.contains("-UITEST_PORTRAIT_DEMO"),
           let url = Bundle.main.url(forResource: "uitest_portrait", withExtension: "jpg"),
           let image = UIImage(contentsOfFile: url.path) {
            return image
        }
        return UIImage(named: name)
    }

    static func snapshot(now: Date = Date()) -> StoreSnapshot {
        let kyotoID = UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAA01") ?? UUID()
        let osakaID = UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAA02") ?? UUID()
        let tokyoID = UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAA03") ?? UUID()
        let ticketIDs = (1...12).map { index in
            UUID(uuidString: String(format: "BBBBBBBB-BBBB-BBBB-BBBB-%012d", index)) ?? UUID()
        }

        let kyoto = JournalEntry(
            id: kyotoID,
            createdAt: date(2026, 12, 18),
            updatedAt: date(2026, 12, 18),
            photoRelativePath: "",
            compositedRelativePath: nil,
            captureDate: date(2026, 12, 18),
            latitude: 35.0116,
            longitude: 135.7681,
            prefectureCode: "JP-26",
            city: "京都市",
            spotName: "嵐山",
            weather: .sunny,
            companions: ["はな", "みお"],
            moodTags: [MoodTag.sakura.rawValue, MoodTag.matcha.rawValue, MoodTag.walk.rawValue],
            foodNotes: "抹茶パフェ",
            spotNotes: "嵯峨野の竹やぶまで歩いた",
            costJPY: 1800,
            rating: 5,
            stickers: [
                StickerPlacement(
                    assetName: "face_strawberry",
                    normalizedCenterX: 0.16,
                    normalizedCenterY: 0.62,
                    scale: 1.05,
                    isAuto: true
                )
            ],
            frameID: "frame_polaroid_cream",
            isFavorite: true,
            linkedTicketID: ticketIDs[0],
            isDemo: true
        )
        let osaka = JournalEntry(
            id: osakaID,
            createdAt: date(2026, 12, 17),
            updatedAt: date(2026, 12, 17),
            photoRelativePath: "",
            compositedRelativePath: nil,
            captureDate: date(2026, 12, 17),
            latitude: 34.6937,
            longitude: 135.5023,
            prefectureCode: "JP-27",
            city: "大阪市",
            spotName: "道頓堀",
            weather: .cloudy,
            companions: ["はな"],
            moodTags: [MoodTag.food.rawValue],
            foodNotes: "たこ焼き",
            spotNotes: "ネオンがきれいだった",
            costJPY: 2400,
            rating: 4,
            stickers: [],
            frameID: "frame_ticket_kraft",
            isFavorite: false,
            linkedTicketID: nil,
            isDemo: true
        )
        let tokyo = JournalEntry(
            id: tokyoID,
            createdAt: date(2026, 11, 28),
            updatedAt: date(2026, 11, 28),
            photoRelativePath: "",
            compositedRelativePath: nil,
            captureDate: date(2026, 11, 28),
            latitude: 35.6586,
            longitude: 139.7454,
            prefectureCode: "JP-13",
            city: "港区",
            spotName: "東京タワー",
            weather: .sakura,
            companions: [],
            moodTags: [MoodTag.night.rawValue],
            foodNotes: "",
            spotNotes: "展望台の夜景",
            costJPY: 1200,
            rating: 5,
            stickers: [],
            frameID: "frame_sakura_washi",
            isFavorite: true,
            linkedTicketID: ticketIDs[3],
            isDemo: true
        )

        let tickets: [TicketStub] = [
            ticket(ticketIDs[0], "京都 ↔ 嵐山", "嵯峨野トロッコ", .train, date(2026, 12, 18), "JP-26", 880, "souvenir_kyoto_foxmask", kyotoID),
            ticket(ticketIDs[1], "伏見稲荷・千本鳥居", "きつね御朱印", .shrine, date(2026, 12, 18), "JP-26", nil, "face_flower", kyotoID),
            ticket(ticketIDs[2], "宇治まっちゃパフェ", "メモ付き", .cafe, date(2026, 12, 17), "JP-26", 980, "souvenir_osaka_takoyaki", nil),
            ticket(ticketIDs[3], "東京タワー展望台", "夜景チケット", .other, date(2026, 11, 28), "JP-13", 1200, "souvenir_tokyo_tower", tokyoID),
            ticket(ticketIDs[4], "大阪メトロ一日券", "なんば", .train, date(2026, 12, 17), "JP-27", 800, "souvenir_osaka_takoyaki", osakaID),
            ticket(ticketIDs[5], "清水寺", "拝観料", .shrine, date(2026, 12, 18), "JP-26", 400, "face_flower", nil),
            ticket(ticketIDs[6], "嵐山カフェ", "桜ラテ", .cafe, date(2026, 12, 18), "JP-26", 760, "face_strawberry", nil),
            ticket(ticketIDs[7], "新幹線 のぞみ", "東京 → 京都", .train, date(2026, 12, 16), "JP-13", 13870, "souvenir_tokyo_tower", nil),
            ticket(ticketIDs[8], "奈良公園", "しかせんべい", .shrine, date(2026, 10, 2), "JP-29", 300, "face_paw", nil),
            ticket(ticketIDs[9], "鎌倉高校前", "江ノ電", .train, date(2026, 9, 12), "JP-14", 320, "face_star", nil),
            ticket(ticketIDs[10], "金閣寺", "拝観", .shrine, date(2026, 12, 18), "JP-26", 500, "souvenir_kyoto_foxmask", nil),
            ticket(ticketIDs[11], "お抹茶処", "薄茶", .cafe, date(2026, 12, 18), "JP-26", 800, "face_flower", nil)
        ]

        let wishlist: [WishlistItem] = [
            wish("JP-01", "小樽運河", "雪の日に歩きたい"),
            wish("JP-47", "美ら海", "ハイビスカスの季節"),
            wish("JP-29", "奈良公園", "しかに会う"),
            wish("JP-34", "宮島", "厳島神社"),
            wish("JP-14", "鎌倉", "江ノ電と海")
        ]

        var snapshot = StoreSnapshot(
            schemaVersion: 1,
            entries: [kyoto, osaka, tokyo],
            tickets: tickets,
            wishlist: wishlist,
            companion: CatCompanionState(unlocks: [], equippedAccessoryID: "acc_kyoto_foxmask")
        )
        StorePersistence.syncDerived(&snapshot, now: now)
        snapshot.companion.equippedAccessoryID = "acc_kyoto_foxmask"
        return snapshot
    }

    private static func ticket(
        _ id: UUID,
        _ title: String,
        _ subtitle: String,
        _ category: TicketCategory,
        _ date: Date,
        _ code: String,
        _ amount: Int?,
        _ icon: String,
        _ entryID: UUID?
    ) -> TicketStub {
        TicketStub(
            id: id,
            title: title,
            subtitle: subtitle,
            category: category,
            date: date,
            prefectureCode: code,
            amountJPY: amount,
            note: "",
            photoRelativePath: nil,
            linkedEntryID: entryID,
            iconAssetName: icon,
            isDemo: true
        )
    }

    private static func wish(_ code: String, _ spot: String, _ note: String) -> WishlistItem {
        WishlistItem(
            id: UUID(),
            prefectureCode: code,
            spotName: spot,
            note: note,
            createdAt: date(2026, 12, 1),
            isVisited: false,
            completedAt: nil,
            completedEntryID: nil,
            isDemo: true
        )
    }

    static func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = 9
        components.minute = 41
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone.current
        return calendar.date(from: components) ?? Date()
    }
}
