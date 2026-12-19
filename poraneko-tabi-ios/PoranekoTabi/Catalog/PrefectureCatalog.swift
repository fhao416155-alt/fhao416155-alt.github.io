import Foundation

enum PrefectureCatalog {
    static let all: [Prefecture] = rows.map {
        Prefecture(
            code: $0.0,
            nameJA: $0.1,
            nameZH: $0.2,
            nameEN: $0.3,
            region: $0.4,
            latitude: $0.5,
            longitude: $0.6,
            souvenirJA: $0.7,
            souvenirZH: $0.8,
            souvenirEN: souvenirEnglish[$0.0] ?? $0.3,
            accessoryID: $0.9,
            souvenirAsset: $0.10
        )
    }

    static func prefecture(code: String) -> Prefecture? {
        all.first { $0.code == code }
    }

    static func accessoryID(for code: String) -> String? {
        prefecture(code: code)?.accessoryID
    }

    static func inRegion(_ region: JapanRegion) -> [Prefecture] {
        all.filter { $0.region == region }
    }

    /// English local-item names, keyed by prefecture code.
    private static let souvenirEnglish: [String: String] = [
        "JP-01": "Snow earmuffs",
        "JP-02": "Apples",
        "JP-03": "Wanko soba",
        "JP-04": "Zunda mochi",
        "JP-05": "Namahage",
        "JP-06": "Cherries",
        "JP-07": "Akabeko cow",
        "JP-08": "Natto",
        "JP-09": "Strawberries",
        "JP-10": "Daruma doll",
        "JP-11": "Soka rice crackers",
        "JP-12": "Peanuts",
        "JP-13": "Strawberry tower",
        "JP-14": "Shumai dumplings",
        "JP-15": "Sasa dango",
        "JP-16": "Trout sushi",
        "JP-17": "Gold leaf",
        "JP-18": "Dinosaurs",
        "JP-19": "Mt. Fuji bandana",
        "JP-20": "Oyaki dumplings",
        "JP-21": "Sarubobo doll",
        "JP-22": "Green tea",
        "JP-23": "Lucky cat",
        "JP-24": "Akafuku mochi",
        "JP-25": "Shigaraki raccoon",
        "JP-26": "Fox mask",
        "JP-27": "Takoyaki",
        "JP-28": "Kobe pudding",
        "JP-29": "Deer crackers",
        "JP-30": "Mandarins",
        "JP-31": "Nijusseiki pears",
        "JP-32": "Izumo soba",
        "JP-33": "Millet dumplings",
        "JP-34": "Maple leaf cakes",
        "JP-35": "Pufferfish",
        "JP-36": "Awa Odori dance",
        "JP-37": "Udon noodles",
        "JP-38": "Jako-ten fritters",
        "JP-39": "Bonito",
        "JP-40": "Mentaiko",
        "JP-41": "Arita porcelain",
        "JP-42": "Castella cake",
        "JP-43": "Kumamon bear",
        "JP-44": "Chicken tempura",
        "JP-45": "Mangoes",
        "JP-46": "Sweet potatoes",
        "JP-47": "Hibiscus",
    ]

    /// code, ja, zh, en, region, lat, lon, souvenir ja, souvenir zh, accessory, souvenir asset
    private static let rows: [(String, String, String, String, JapanRegion, Double, Double, String, String, String?, String?)] = [
        ("JP-01", "北海道", "北海道", "Hokkaido", .hokkaido, 43.0642, 141.3469, "ゆき耳あて", "雪绒耳罩", "acc_hokkaido_snow", "souvenir_hokkaido_snow"),
        ("JP-02", "青森県", "青森县", "Aomori", .tohoku, 40.8244, 140.7400, "りんご", "苹果", nil, nil),
        ("JP-03", "岩手県", "岩手县", "Iwate", .tohoku, 39.7036, 141.1527, "わんこそば", "碗子荞麦面", nil, nil),
        ("JP-04", "宮城県", "宫城县", "Miyagi", .tohoku, 38.2688, 140.8721, "ずんだ餅", "枝豆麻薯", nil, nil),
        ("JP-05", "秋田県", "秋田县", "Akita", .tohoku, 39.7186, 140.1024, "なまはげ", "生剥鬼", nil, nil),
        ("JP-06", "山形県", "山形县", "Yamagata", .tohoku, 38.2404, 140.3633, "さくらんぼ", "樱桃", nil, nil),
        ("JP-07", "福島県", "福岛县", "Fukushima", .tohoku, 37.7503, 140.4676, "赤べこ", "赤牛", nil, nil),
        ("JP-08", "茨城県", "茨城县", "Ibaraki", .kanto, 36.3418, 140.4468, "納豆", "纳豆", nil, nil),
        ("JP-09", "栃木県", "栃木县", "Tochigi", .kanto, 36.5658, 139.8836, "いちご", "草莓", nil, nil),
        ("JP-10", "群馬県", "群马县", "Gunma", .kanto, 36.3911, 139.0608, "だるま", "达摩", nil, nil),
        ("JP-11", "埼玉県", "埼玉县", "Saitama", .kanto, 35.8569, 139.6489, "草加せんべい", "草加仙贝", nil, nil),
        ("JP-12", "千葉県", "千叶县", "Chiba", .kanto, 35.6046, 140.1233, "落花生", "花生", nil, nil),
        ("JP-13", "東京都", "东京都", "Tokyo", .kanto, 35.6895, 139.6917, "いちごタワー", "草莓塔", "acc_tokyo_tower", "souvenir_tokyo_tower"),
        ("JP-14", "神奈川県", "神奈川县", "Kanagawa", .kanto, 35.4478, 139.6425, "しゅうまい", "烧卖", nil, nil),
        ("JP-15", "新潟県", "新潟县", "Niigata", .chubu, 37.9026, 139.0236, "笹だんご", "笹团子", nil, nil),
        ("JP-16", "富山県", "富山县", "Toyama", .chubu, 36.6953, 137.2113, "ますのすし", "鳟鱼寿司", nil, nil),
        ("JP-17", "石川県", "石川县", "Ishikawa", .chubu, 36.5947, 136.6256, "金箔", "金箔", nil, nil),
        ("JP-18", "福井県", "福井县", "Fukui", .chubu, 36.0652, 136.2216, "恐竜", "恐龙", nil, nil),
        ("JP-19", "山梨県", "山梨县", "Yamanashi", .chubu, 35.6642, 138.5684, "富士山バンダナ", "富士山头巾", "acc_fuji_bandana", "souvenir_fuji_bandana"),
        ("JP-20", "長野県", "长野县", "Nagano", .chubu, 36.6513, 138.1810, "おやき", "烤馅饼", nil, nil),
        ("JP-21", "岐阜県", "岐阜县", "Gifu", .chubu, 35.3912, 136.7223, "さるぼぼ", "猿宝宝", nil, nil),
        ("JP-22", "静岡県", "静冈县", "Shizuoka", .chubu, 34.9769, 138.3831, "お茶", "茶叶", nil, nil),
        ("JP-23", "愛知県", "爱知县", "Aichi", .chubu, 35.1802, 136.9066, "招き猫", "招财猫", nil, nil),
        ("JP-24", "三重県", "三重县", "Mie", .kansai, 34.7303, 136.5086, "赤福", "赤福", nil, nil),
        ("JP-25", "滋賀県", "滋贺县", "Shiga", .kansai, 35.0045, 135.8686, "信楽たぬき", "信乐狸", nil, nil),
        ("JP-26", "京都府", "京都府", "Kyoto", .kansai, 35.0116, 135.7681, "きつねめん", "狐狸面具", "acc_kyoto_foxmask", "souvenir_kyoto_foxmask"),
        ("JP-27", "大阪府", "大阪府", "Osaka", .kansai, 34.6937, 135.5023, "たこ焼き", "章鱼烧", "acc_osaka_takoyaki", "souvenir_osaka_takoyaki"),
        ("JP-28", "兵庫県", "兵库县", "Hyogo", .kansai, 34.6913, 135.1830, "神戸プリン", "神户布丁", nil, nil),
        ("JP-29", "奈良県", "奈良县", "Nara", .kansai, 34.6851, 135.8048, "しかせんべい", "鹿仙贝", nil, nil),
        ("JP-30", "和歌山県", "和歌山县", "Wakayama", .kansai, 34.2261, 135.1675, "みかん", "蜜柑", nil, nil),
        ("JP-31", "鳥取県", "鸟取县", "Tottori", .chugoku, 35.5039, 134.2383, "二十世紀なし", "二十世纪梨", nil, nil),
        ("JP-32", "島根県", "岛根县", "Shimane", .chugoku, 35.4723, 133.0505, "出雲そば", "出云荞麦面", nil, nil),
        ("JP-33", "岡山県", "冈山县", "Okayama", .chugoku, 34.6618, 133.9344, "きびだんご", "黄米团子", nil, nil),
        ("JP-34", "広島県", "广岛县", "Hiroshima", .chugoku, 34.3853, 132.4553, "もみじ饅頭", "枫叶馒头", nil, nil),
        ("JP-35", "山口県", "山口县", "Yamaguchi", .chugoku, 34.1858, 131.4714, "ふぐ", "河豚", nil, nil),
        ("JP-36", "徳島県", "德岛县", "Tokushima", .shikoku, 34.0658, 134.5593, "阿波おどり", "阿波舞", nil, nil),
        ("JP-37", "香川県", "香川县", "Kagawa", .shikoku, 34.3401, 134.0434, "うどん", "乌冬面", nil, nil),
        ("JP-38", "愛媛県", "爱媛县", "Ehime", .shikoku, 33.8416, 132.7657, "じゃこ天", "杂鱼天妇罗", nil, nil),
        ("JP-39", "高知県", "高知县", "Kochi", .shikoku, 33.5597, 133.5311, "かつお", "鲣鱼", nil, nil),
        ("JP-40", "福岡県", "福冈县", "Fukuoka", .kyushu, 33.5902, 130.4017, "明太子", "明太子", nil, nil),
        ("JP-41", "佐賀県", "佐贺县", "Saga", .kyushu, 33.2494, 130.2988, "有田焼", "有田烧", nil, nil),
        ("JP-42", "長崎県", "长崎县", "Nagasaki", .kyushu, 32.7448, 129.8737, "カステラ", "卡斯提拉", nil, nil),
        ("JP-43", "熊本県", "熊本县", "Kumamoto", .kyushu, 32.7898, 130.7417, "くまモン", "熊本熊", nil, nil),
        ("JP-44", "大分県", "大分县", "Oita", .kyushu, 33.2382, 131.6126, "とり天", "鸡肉天妇罗", nil, nil),
        ("JP-45", "宮崎県", "宫崎县", "Miyazaki", .kyushu, 31.9111, 131.4239, "マンゴー", "芒果", nil, nil),
        ("JP-46", "鹿児島県", "鹿儿岛县", "Kagoshima", .kyushu, 31.5602, 130.5581, "さつまいも", "红薯", nil, nil),
        ("JP-47", "沖縄県", "冲绳县", "Okinawa", .okinawa, 26.2124, 127.6809, "ハイビスカス", "扶桑花", "acc_okinawa_hibiscus", "souvenir_okinawa_hibiscus")
    ]
}
