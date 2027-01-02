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
        "JP-01": "Yubari melon",
        "JP-02": "Apples",
        "JP-03": "Wanko soba",
        "JP-04": "Zunda mochi",
        "JP-05": "Kiritanpo",
        "JP-06": "Cherries",
        "JP-07": "Akabeko cow",
        "JP-08": "Natto",
        "JP-09": "Strawberries",
        "JP-10": "Daruma doll",
        "JP-11": "Soka rice crackers",
        "JP-12": "Peanuts",
        "JP-13": "Tokyo Banana",
        "JP-14": "Shumai dumplings",
        "JP-15": "Sasa dango",
        "JP-16": "Trout sushi",
        "JP-17": "Gold leaf",
        "JP-18": "Echizen crab",
        "JP-19": "Grapes",
        "JP-20": "Oyaki dumplings",
        "JP-21": "Sarubobo doll",
        "JP-22": "Green tea",
        "JP-23": "Hitsumabushi",
        "JP-24": "Akafuku mochi",
        "JP-25": "Shigaraki raccoon",
        "JP-26": "Nama yatsuhashi",
        "JP-27": "Takoyaki",
        "JP-28": "Kobe pudding",
        "JP-29": "Deer crackers",
        "JP-30": "Mandarins",
        "JP-31": "Nijusseiki pears",
        "JP-32": "Izumo soba",
        "JP-33": "Millet dumplings",
        "JP-34": "Maple leaf cakes",
        "JP-35": "Pufferfish",
        "JP-36": "Sudachi",
        "JP-37": "Udon noodles",
        "JP-38": "Jako-ten fritters",
        "JP-39": "Bonito",
        "JP-40": "Mentaiko",
        "JP-41": "Arita porcelain",
        "JP-42": "Castella cake",
        "JP-43": "Ikinari dango",
        "JP-44": "Chicken tempura",
        "JP-45": "Mangoes",
        "JP-46": "Sweet potatoes",
        "JP-47": "Chinsuko",
    ]

    /// code, ja, zh, en, region, lat, lon, souvenir ja, souvenir zh, accessory, souvenir asset
    private static let rows: [(String, String, String, String, JapanRegion, Double, Double, String, String, String?, String?)] = [
        ("JP-01", "北海道", "北海道", "Hokkaido", .hokkaido, 43.0642, 141.3469, "夕張メロン", "夕张蜜瓜", "acc_hokkaido_snow", "souvenir_jp01_yubari_melon"),
        ("JP-02", "青森県", "青森县", "Aomori", .tohoku, 40.8244, 140.7400, "りんご", "苹果", nil, "souvenir_jp02_apple"),
        ("JP-03", "岩手県", "岩手县", "Iwate", .tohoku, 39.7036, 141.1527, "わんこそば", "碗子荞麦面", nil, "souvenir_jp03_wanko_soba"),
        ("JP-04", "宮城県", "宫城县", "Miyagi", .tohoku, 38.2688, 140.8721, "ずんだ餅", "枝豆麻薯", nil, "souvenir_jp04_zunda_mochi"),
        ("JP-05", "秋田県", "秋田县", "Akita", .tohoku, 39.7186, 140.1024, "きりたんぽ", "米棒锅", nil, "souvenir_jp05_kiritanpo"),
        ("JP-06", "山形県", "山形县", "Yamagata", .tohoku, 38.2404, 140.3633, "さくらんぼ", "樱桃", nil, "souvenir_jp06_cherry"),
        ("JP-07", "福島県", "福岛县", "Fukushima", .tohoku, 37.7503, 140.4676, "赤べこ", "赤牛", nil, "souvenir_jp07_akabeko"),
        ("JP-08", "茨城県", "茨城县", "Ibaraki", .kanto, 36.3418, 140.4468, "納豆", "纳豆", nil, "souvenir_jp08_natto"),
        ("JP-09", "栃木県", "栃木县", "Tochigi", .kanto, 36.5658, 139.8836, "いちご", "草莓", nil, "souvenir_jp09_strawberry"),
        ("JP-10", "群馬県", "群马县", "Gunma", .kanto, 36.3911, 139.0608, "だるま", "达摩", nil, "souvenir_jp10_daruma"),
        ("JP-11", "埼玉県", "埼玉县", "Saitama", .kanto, 35.8569, 139.6489, "草加せんべい", "草加仙贝", nil, "souvenir_jp11_soka_senbei"),
        ("JP-12", "千葉県", "千叶县", "Chiba", .kanto, 35.6046, 140.1233, "落花生", "花生", nil, "souvenir_jp12_peanut"),
        ("JP-13", "東京都", "东京都", "Tokyo", .kanto, 35.6895, 139.6917, "東京ばな奈", "东京香蕉", "acc_tokyo_tower", "souvenir_jp13_tokyo_banana"),
        ("JP-14", "神奈川県", "神奈川县", "Kanagawa", .kanto, 35.4478, 139.6425, "しゅうまい", "烧卖", nil, "souvenir_jp14_shumai"),
        ("JP-15", "新潟県", "新潟县", "Niigata", .chubu, 37.9026, 139.0236, "笹だんご", "竹叶团子", nil, "souvenir_jp15_sasa_dango"),
        ("JP-16", "富山県", "富山县", "Toyama", .chubu, 36.6953, 137.2113, "ますのすし", "鳟鱼寿司", nil, "souvenir_jp16_masu_sushi"),
        ("JP-17", "石川県", "石川县", "Ishikawa", .chubu, 36.5947, 136.6256, "金箔", "金箔", nil, "souvenir_jp17_gold_leaf"),
        ("JP-18", "福井県", "福井县", "Fukui", .chubu, 36.0652, 136.2216, "越前がに", "越前蟹", nil, "souvenir_jp18_echizen_crab"),
        ("JP-19", "山梨県", "山梨县", "Yamanashi", .chubu, 35.6642, 138.5684, "ぶどう", "葡萄", "acc_fuji_bandana", "souvenir_jp19_grape"),
        ("JP-20", "長野県", "长野县", "Nagano", .chubu, 36.6513, 138.1810, "おやき", "烤馅饼", nil, "souvenir_jp20_oyaki"),
        ("JP-21", "岐阜県", "岐阜县", "Gifu", .chubu, 35.3912, 136.7223, "さるぼぼ", "猿宝宝", nil, "souvenir_jp21_sarubobo"),
        ("JP-22", "静岡県", "静冈县", "Shizuoka", .chubu, 34.9769, 138.3831, "お茶", "茶叶", nil, "souvenir_jp22_green_tea"),
        ("JP-23", "愛知県", "爱知县", "Aichi", .chubu, 35.1802, 136.9066, "ひつまぶし", "鳗鱼饭三吃", nil, "souvenir_jp23_hitsumabushi"),
        ("JP-24", "三重県", "三重县", "Mie", .kansai, 34.7303, 136.5086, "赤福", "赤福", nil, "souvenir_jp24_akafuku"),
        ("JP-25", "滋賀県", "滋贺县", "Shiga", .kansai, 35.0045, 135.8686, "信楽たぬき", "信乐狸", nil, "souvenir_jp25_shigaraki_tanuki"),
        ("JP-26", "京都府", "京都府", "Kyoto", .kansai, 35.0116, 135.7681, "生八ツ橋", "生八桥", "acc_kyoto_foxmask", "souvenir_jp26_yatsuhashi"),
        ("JP-27", "大阪府", "大阪府", "Osaka", .kansai, 34.6937, 135.5023, "たこ焼き", "章鱼烧", "acc_osaka_takoyaki", "souvenir_osaka_takoyaki"),
        ("JP-28", "兵庫県", "兵库县", "Hyogo", .kansai, 34.6913, 135.1830, "神戸プリン", "神户布丁", nil, "souvenir_jp28_kobe_pudding"),
        ("JP-29", "奈良県", "奈良县", "Nara", .kansai, 34.6851, 135.8048, "しかせんべい", "鹿仙贝", nil, "souvenir_jp29_shika_senbei"),
        ("JP-30", "和歌山県", "和歌山县", "Wakayama", .kansai, 34.2261, 135.1675, "みかん", "蜜柑", nil, "souvenir_jp30_mikan"),
        ("JP-31", "鳥取県", "鸟取县", "Tottori", .chugoku, 35.5039, 134.2383, "二十世紀なし", "二十世纪梨", nil, "souvenir_jp31_nijusseiki_pear"),
        ("JP-32", "島根県", "岛根县", "Shimane", .chugoku, 35.4723, 133.0505, "出雲そば", "出云荞麦面", nil, "souvenir_jp32_izumo_soba"),
        ("JP-33", "岡山県", "冈山县", "Okayama", .chugoku, 34.6618, 133.9344, "きびだんご", "黄米团子", nil, "souvenir_jp33_kibi_dango"),
        ("JP-34", "広島県", "广岛县", "Hiroshima", .chugoku, 34.3853, 132.4553, "もみじ饅頭", "枫叶馒头", nil, "souvenir_jp34_momiji_manju"),
        ("JP-35", "山口県", "山口县", "Yamaguchi", .chugoku, 34.1858, 131.4714, "ふぐ", "河豚", nil, "souvenir_jp35_fugu"),
        ("JP-36", "徳島県", "德岛县", "Tokushima", .shikoku, 34.0658, 134.5593, "すだち", "酸橘", nil, "souvenir_jp36_sudachi"),
        ("JP-37", "香川県", "香川县", "Kagawa", .shikoku, 34.3401, 134.0434, "うどん", "乌冬面", nil, "souvenir_jp37_udon"),
        ("JP-38", "愛媛県", "爱媛县", "Ehime", .shikoku, 33.8416, 132.7657, "じゃこ天", "杂鱼天妇罗", nil, "souvenir_jp38_jakoten"),
        ("JP-39", "高知県", "高知县", "Kochi", .shikoku, 33.5597, 133.5311, "かつお", "鲣鱼", nil, "souvenir_jp39_bonito"),
        ("JP-40", "福岡県", "福冈县", "Fukuoka", .kyushu, 33.5902, 130.4017, "明太子", "明太子", nil, "souvenir_jp40_mentaiko"),
        ("JP-41", "佐賀県", "佐贺县", "Saga", .kyushu, 33.2494, 130.2988, "有田焼", "有田烧", nil, "souvenir_jp41_arita_porcelain"),
        ("JP-42", "長崎県", "长崎县", "Nagasaki", .kyushu, 32.7448, 129.8737, "カステラ", "卡斯提拉", nil, "souvenir_jp42_castella"),
        ("JP-43", "熊本県", "熊本县", "Kumamoto", .kyushu, 32.7898, 130.7417, "いきなり団子", "红薯团子", nil, "souvenir_jp43_ikinari_dango"),
        ("JP-44", "大分県", "大分县", "Oita", .kyushu, 33.2382, 131.6126, "とり天", "鸡肉天妇罗", nil, "souvenir_jp44_toriten"),
        ("JP-45", "宮崎県", "宫崎县", "Miyazaki", .kyushu, 31.9111, 131.4239, "マンゴー", "芒果", nil, "souvenir_jp45_mango"),
        ("JP-46", "鹿児島県", "鹿儿岛县", "Kagoshima", .kyushu, 31.5602, 130.5581, "さつまいも", "红薯", nil, "souvenir_jp46_sweet_potato"),
        ("JP-47", "沖縄県", "冲绳县", "Okinawa", .okinawa, 26.2124, 127.6809, "ちんすこう", "金楚糕", "acc_okinawa_hibiscus", "souvenir_jp47_chinsuko")
    ]
}
