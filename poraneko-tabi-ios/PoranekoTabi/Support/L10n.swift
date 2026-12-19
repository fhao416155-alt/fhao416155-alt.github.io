import Foundation

enum L10n {
    static var homeTitle: String { tr("home.title", "ぽらねこ旅") }
    static var homeSubtitle: String { tr("home.subtitle", "きょうの思い出、ねこと残そう♪") }
    static var homeTodayPhoto: String { tr("home.todayPhoto", "きょうの1まい") }
    static var homeMap: String { tr("home.map", "にっぽん地図") }
    static var homeVisited: String { tr("home.visited", "行った") }
    static var homeNotYet: String { tr("home.notYet", "まだ") }
    static var homeTickets: String { tr("home.tickets", "チケット") }
    static var homeWishlist: String { tr("home.wishlist", "行きたい") }
    static var homeLongImage: String { tr("home.longImage", "思い出画像") }
    static var homeLongSub: String { tr("home.longSub", "ながい画像") }
    static var homeArchive: String { tr("home.archive", "すべての手帖") }
    static var homeEmptyTitle: String { tr("home.emptyTitle", "まだ思い出がありません") }
    static var homeEmptyBody: String { tr("home.emptyBody", "さつえいボタンで1まい目をのこそう♪") }
    static var homeFootprintTitle: String { tr("home.footprintTitle", "にっぽん足あと手帖") }
    static func homeFootprintCount(_ count: Int) -> String { String(format: tr("home.footprintCount", "%d/47 県達成"), count) }
    static var homeStampSnap: String { tr("home.stampSnap", "撮る") }
    static var homeStampNote: String { tr("home.stampNote", "残す") }
    static var homePlaceholderPhoto: String { tr("home.placeholderPhoto", "1まい貼ろう") }
    static var homeEmptyTicket: String { tr("home.emptyTicket", "きっぷを貼ろう") }
    static func homeTicketPocketSub(_ count: Int) -> String { String(format: tr("home.ticketPocketSub", "%d まい・ポケット"), count) }
    static func homeWishlistPocketSub(_ count: Int) -> String { String(format: tr("home.wishlistPocketSub", "%d か所"), count) }
    static var homeRecentTickets: String { tr("home.recentTickets", "さいきんのきっぷ") }
    static var homeViewTickets: String { tr("home.viewTickets", "きっぷ帳へ →") }
    static func homeVisitedPlace(_ name: String) -> String { String(format: tr("home.visitedPlace", "行った・%@"), name) }

    static var tabJournal: String { tr("tab.journal", "手帖") }
    static var tabMap: String { tr("tab.map", "地図") }
    static var tabCapture: String { tr("tab.capture", "さつえい") }
    static var tabTickets: String { tr("tab.tickets", "きっぷ") }
    static var tabCat: String { tr("tab.cat", "ねこずかん") }

    static var heroNew: String { tr("hero.new", "NEW") }
    static var heroEmpty: String { tr("hero.empty", "0/47 制覇！") }
    static func heroProgress(prefecture: String, count: Int) -> String {
        String(format: tr("hero.progress", "%1$@ %2$d/47 制覇！"), prefecture, count)
    }
    static func heroSticker(_ name: String) -> String {
        String(format: tr("hero.sticker", "「%1$@」ステッカー GET♪"), name)
    }

    static var mapTitle: String { tr("map.title", "にっぽん制覇マップ") }
    static var mapBanner: String { tr("map.banner", "47都道府県スタンプ旅") }
    static var mapBannerSub: String { tr("map.bannerSub", "ピンチで拡大・県タップで思い出を見る♪") }
    static var mapSouvenirs: String { tr("map.souvenirs", "あつめたご当地アイテム") }
    static var mapSeeAll: String { tr("map.seeAll", "ぜんぶ見る") }
    static func mapCount(_ count: Int) -> String { String(format: tr("map.count", "%d/47 県"), count) }

    static var catTitle: String { tr("cat.title", "ねこずかん") }
    static var catEquip: String { tr("cat.equip", "きせる") }
    static var catEquipped: String { tr("cat.equipped", "きせちゅう") }
    static var catLocked: String { tr("cat.locked", "まだ") }
    static var catHint: String { tr("cat.hint", "その県で写真を残すと、ご当地アイテムがもらえるよ") }

    static var ticketTitle: String { tr("ticket.title", "きっぷ・レシート帳") }
    static var ticketAdd: String { tr("ticket.add", "＋ 追加") }
    static var ticketAll: String { tr("ticket.all", "すべて") }
    static var ticketCapture: String { tr("ticket.capture", "紙のきっぷ・レシートを撮影してスクラップ") }
    static var ticketEmpty: String { tr("ticket.empty", "まだきっぷがありません") }
    static var ticketStamp: String { tr("ticket.stamp", "済 STAMP") }

    static var wishlistTitle: String { tr("wishlist.title", "行きたい場所") }
    static var wishlistAdd: String { tr("wishlist.add", "追加") }
    static var wishlistEmpty: String { tr("wishlist.empty", "行きたい場所をメモしておこう") }
    static var wishlistDone: String { tr("wishlist.done", "行けた！") }
    static var wishlistPending: String { tr("wishlist.pending", "まだ") }

    static var editorTitle: String { tr("editor.title", "手帖にのこす") }
    static var editorSave: String { tr("editor.save", "ほぞん") }
    static var editorPrefecture: String { tr("editor.prefecture", "都道府県") }
    static var editorSpot: String { tr("editor.spot", "スポット") }
    static var editorCity: String { tr("editor.city", "まち") }
    static var editorDate: String { tr("editor.date", "日付") }
    static var editorWeather: String { tr("editor.weather", "てんき") }
    static var editorCompanions: String { tr("editor.companions", "だれと") }
    static var editorCompanionPlaceholder: String { tr("editor.companionPlaceholder", "なまえ") }
    static var editorTags: String { tr("editor.tags", "タグ") }
    static var editorFood: String { tr("editor.food", "ごはんメモ") }
    static var editorNotes: String { tr("editor.notes", "スポットメモ") }
    static var editorCost: String { tr("editor.cost", "かかったお金（円）") }
    static var editorRating: String { tr("editor.rating", "きもち") }
    static var editorFavorite: String { tr("editor.favorite", "おきにいり") }
    static var editorNoGPS: String { tr("editor.noGPS", "位置情報がなかったので、県を選んでね") }
    static var editorChoose: String { tr("editor.choose", "県をえらぶ") }

    static var stickerTitle: String { tr("sticker.title", "かおかくしステッカー") }
    static var stickerSave: String { tr("sticker.save", "ほぞん") }
    static var stickerAuto: String { tr("sticker.auto", "AI自動") }
    static var stickerAutoSub: String { tr("sticker.autoSub", "通りすがりの顔をワンタップ隠し") }
    static var stickerPick: String { tr("sticker.pick", "スタンプをえらぶ") }
    static var stickerFace: String { tr("sticker.face", "かお隠し") }
    static var stickerWeather: String { tr("sticker.weather", "天気") }
    static var stickerSouvenir: String { tr("sticker.souvenir", "ご当地") }
    static var stickerDelete: String { tr("sticker.delete", "けす") }
    static var stickerUndo: String { tr("sticker.undo", "元に戻す") }
    static var stickerClear: String { tr("sticker.clear", "すべて消す") }
    static var stickerSize: String { tr("sticker.size", "サイズ") }
    static var stickerHint: String { tr("sticker.hint", "下のスタンプか写真をタップして貼れます") }
    static var stickerNone: String { tr("sticker.none", "顔が見つかりませんでした。下のスタンプをタップして貼れます") }
    static func stickerDetected(_ count: Int) -> String {
        String(format: tr("sticker.detected", "%d人の顔を隠しました。ドラッグで微調整できます"), count)
    }

    static var captureTitle: String { tr("capture.title", "チェキさつえい") }
    static var captureNext: String { tr("capture.next", "つぎへ") }
    static var captureFrames: String { tr("capture.frames", "フレームをえらぶ") }
    static func captureKinds(_ count: Int) -> String { String(format: tr("capture.kinds", "%dしゅるい"), count) }
    static var captureLibrary: String { tr("capture.library", "ライブラリ") }
    static var captureCamera: String { tr("capture.camera", "カメラ") }
    static var captureNeedPhoto: String { tr("capture.needPhoto", "写真を選ぶか、カメラで撮ってね") }
    static var captureNoCamera: String { tr("capture.noCamera", "この端末ではカメラを使えないよ") }

    static var captureTabFrame: String { tr("capture.tab.frame", "フレーム") }
    static var captureTabBeauty: String { tr("capture.tab.beauty", "美肌・小顔") }
    static var captureTabStyle: String { tr("capture.tab.style", "スタイル") }
    static var beautyToggle: String { tr("beauty.toggle", "美顔") }
    static var beautyReset: String { tr("beauty.reset", "リセット") }
    static var beautySmooth: String { tr("beauty.smooth", "なめらか") }
    static var beautyWhiten: String { tr("beauty.whiten", "美白") }
    static var beautyBrighten: String { tr("beauty.brighten", "明るさ") }
    static var beautySlimFace: String { tr("beauty.slimFace", "小顔") }
    static var beautyBigEyes: String { tr("beauty.bigEyes", "デカ目") }
    static var beautyNoFaceHint: String { tr("beauty.noFaceHint", "顔が見つからないため、小顔・デカ目は風景を変えません") }
    static var beautyCompareOriginal: String { tr("beauty.compareOriginal", "元画像と比較") }
    static var beautyShowingOriginal: String { tr("beauty.showingOriginal", "元画像") }
    static var beautyShowingEdited: String { tr("beauty.showingEdited", "加工後") }
    static var captureLiveHint: String { tr("capture.liveHint", "カメラの画面で美肌やフレームをえらんで、下の丸ボタンでさつえい") }
    static var captureCameraDenied: String { tr("capture.cameraDenied", "カメラが許可されていません。設定で許可するか、ライブラリから写真をえらんでね") }
    static var capturePickFromLibrary: String { tr("capture.pickFromLibrary", "ライブラリからえらぶ") }
    static var captureOpenSettings: String { tr("capture.openSettings", "設定をひらく") }
    static var captureRetake: String { tr("capture.retake", "とりなおす") }
    static var captureSwitchCamera: String { tr("capture.switchCamera", "カメラを切り替える") }
    static var prefectureAddPhoto: String { tr("prefecture.addPhoto", "写真を追加") }
    static var prefectureNoPhotos: String { tr("prefecture.noPhotos", "まだ写真がないよ。「追加」でライブラリから写真をえらんでね") }
    static var prefectureAddFailed: String { tr("prefecture.addFailed", "写真を保存できなかったよ。もう一度ためしてね") }
    static var styleTitle: String { tr("style.title", "写真のスタイル（端末内で変換）") }
    static var styleOriginal: String { tr("style.original", "オリジナル") }
    static var styleHandDrawnAnime: String { tr("style.handDrawnAnime", "手描きアニメ") }
    static var styleWarmStoryAnime: String { tr("style.warmStoryAnime", "陽だまりアニメ") }
    static var styleSoftWatercolor: String { tr("style.softWatercolor", "やさしい水彩") }
    static var stylePastelPictureBook: String { tr("style.pastelPictureBook", "ふわもこ絵本") }
    static var stylePencilSketch: String { tr("style.pencilSketch", "えんぴつスケッチ") }

    static var exportTitle: String { tr("export.title", "思い出のながい画像") }
    static var exportSave: String { tr("export.save", "写真に保存") }
    static var exportShare: String { tr("export.share", "シェア") }
    static var exportSaved: String { tr("export.saved", "保存したよ") }
    static var exportEmpty: String { tr("export.empty", "手帖を1まい以上選んでね") }
    static var exportWarm: String { tr("export.warm", "ぽかぽか") }
    static var exportScrap: String { tr("export.scrap", "手帳") }
    static var exportFooter: String { tr("export.footer", "ぽらねこ旅") }

    static var themeTitle: String { tr("theme.title", "着せ替え") }
    static var themeGirls: String { tr("theme.girls", "ガーリー") }
    static var themeBoys: String { tr("theme.boys", "ボーイ") }
    static var themeCustom: String { tr("theme.custom", "じぶんの写真背景") }
    static var themeLibrary: String { tr("theme.library", "ライブラリから選ぶ") }
    static var themeJournal: String { tr("theme.journal", "手帖の写真") }
    static var themeBlur: String { tr("theme.blur", "ぼかし") }
    static var themeVeil: String { tr("theme.veil", "明るさ") }
    static var themeHint: String { tr("theme.hint", "写真の上にうすいベールをのせて、文字を読みやすくするよ") }

    static var noticesTitle: String { tr("notices.title", "お知らせ") }
    static var noticesEmpty: String { tr("notices.empty", "新しいご当地アイテムはまだないよ") }
    static var noticesDemo: String { tr("notices.demo", "サンプルの思い出を見る") }
    static var noticesAbout: String { tr("notices.about", "写真もシールも、このiPhoneの中だけ。サーバーにもAI課金にも送らないよ。") }

    static var archiveTitle: String { tr("archive.title", "手帖") }
    static var detailEdit: String { tr("detail.edit", "編集") }
    static var detailDelete: String { tr("detail.delete", "削除") }
    static var detailDeleteConfirm: String { tr("detail.deleteConfirm", "この思い出を消す？") }

    static var commonCancel: String { tr("common.cancel", "キャンセル") }
    static var commonDelete: String { tr("common.delete", "削除") }
    static var commonClose: String { tr("common.close", "とじる") }
    static var commonAdd: String { tr("common.add", "追加") }
    static var commonSave: String { tr("common.save", "ほぞん") }
    static func countKen(_ count: Int) -> String { String(format: tr("common.ken", "%dけん"), count) }
    static func countMai(_ count: Int) -> String { String(format: tr("common.mai", "%dまい"), count) }
    static func photoCount(_ count: Int) -> String { String(format: tr("common.photos", "%dまい"), count) }

    static func region(_ region: JapanRegion) -> String {
        tr("region.\(region.rawValue)", regionFallback(region))
    }

    static func mood(_ id: String) -> String {
        guard MoodTag(rawValue: id) != nil else { return id }
        return tr("tag.\(id)", moodFallback(id))
    }

    static func weather(_ symbol: WeatherSymbol) -> String {
        tr("weather.\(symbol.rawValue)", weatherFallback(symbol))
    }

    static func ticketCategory(_ category: TicketCategory) -> String {
        tr("ticket.category.\(category.rawValue)", categoryFallback(category))
    }

    static var languageTitle: String { tr("language.title", "言語") }
    static var languageSystem: String { tr("language.system", "システムに合わせる") }

    static var ticketAutoCrop: String { tr("ticket.autoCrop", "チケット自動切り抜き") }
    static var ticketEditInfo: String { tr("ticket.editInfo", "きっぷ情報を編集") }
    static var ticketReadingText: String { tr("ticket.readingText", "券面の文字を読み取り中…") }
    static var commonDone: String { tr("common.done", "完了") }
    static var ticketRotate: String { tr("ticket.rotate", "回転") }
    static var ticketCropping: String { tr("ticket.cropping", "チケットの枠を検出中…") }
    static var ticketCropNotFound: String { tr("ticket.cropNotFound", "チケットの枠が見つからなかったため元の写真を残しました") }
    static var ticketCropApplied: String { tr("ticket.cropApplied", "枠を検出してまっすぐ切り抜きました") }
    static var ticketStampLabel: String { tr("ticket.stampLabel", "記念") }
    static var ticketDetailTitle: String { tr("ticket.detailTitle", "チケット詳細") }
    static var ticketEdit: String { tr("ticket.edit", "編集") }
    static var ticketCamera: String { tr("ticket.camera", "チケットを撮る") }
    static var ticketActionCamera: String { tr("ticket.action.camera", "きっぷを撮影") }
    static var ticketActionLibrary: String { tr("ticket.action.library", "アルバムから選ぶ") }
    static var ticketCameraTitle: String { tr("ticket.cameraTitle", "きっぷ撮影") }
    static var ticketAlignHint: String { tr("ticket.alignHint", "きっぷやレシートを枠に合わせてね") }
    static var ticketBorderSection: String { tr("ticket.borderSection", "きっぷ枠スタイル") }
    static var ticketSaveToFolder: String { tr("ticket.saveToFolder", "きっぷ帳に貼る") }
    static var ticketTitlePlaceholder: String { tr("ticket.titlePlaceholder", "きっぷ名（例：江ノ電 1日乗車券）") }
    static var ticketNotePlaceholder: String { tr("ticket.notePlaceholder", "ひとことメモ（任意）") }
    static func ticketBorderStyle(_ style: TicketBorderStyle) -> String {
        switch style {
        case .vintageRail: return tr("ticket.border.vintageRail", "レトロ電鉄きっぷ")
        case .shrineStamp: return tr("ticket.border.shrineStamp", "神社和風")
        case .cafeScrap: return tr("ticket.border.cafeScrap", "カフェ手帳")
        case .cleanStub: return tr("ticket.border.cleanStub", "シンプル半券")
        }
    }


    // MARK: - Home First-Screen Quick Feature Bar
    static var homeQuickCollageSub: String { tr("home.quickCollageSub", "9マス・フィルム・手帳") }
    static var homeQuickAlbumTitle: String { tr("home.quickAlbumTitle", "旅アルバム") }
    static func homeQuickAlbumSub(_ count: Int) -> String { String(format: tr("home.quickAlbumSub", "月別表示・全%d枚"), count) }

    // MARK: - Travel Collage Studio
    static var collageTitle: String { tr("collage.title", "旅コラージュ") }
    static var collageTplNineGrid: String { tr("collage.tpl.nineGrid", "9マス") }
    static var collageTplFilmStrip: String { tr("collage.tpl.filmStrip", "フィルム") }
    static var collageTplScrapbook: String { tr("collage.tpl.scrapbook", "手帳コラージュ") }
    static var collageTplCinema: String { tr("collage.tpl.cinema", "映画3コマ") }
    static var collageTplMagazine: String { tr("collage.tpl.magazine", "雑誌表紙") }
    static var collageTplPostcard: String { tr("collage.tpl.postcard", "ポストカード") }
    static var collageTplLongStrip: String { tr("collage.tpl.longStrip", "思い出長画像") }
    static var collageTabPhotos: String { tr("collage.tab.photos", "写真を選ぶ") }
    static var collageTabText: String { tr("collage.tab.text", "文字を編集") }
    static var collagePickJournal: String { tr("collage.pickJournal", "手帳から選ぶ") }
    static var collagePickAlbum: String { tr("collage.pickAlbum", "アルバムから追加") }
    static var collageClear: String { tr("collage.clear", "クリア") }
    static func collageSelectedCount(_ count: Int) -> String { String(format: tr("collage.selectedCount", "%d/9 枚選択中"), count) }
    static var collageSave: String { tr("collage.save", "保存") }
    static var collageShare: String { tr("collage.share", "共有") }
    static var collageSaved: String { tr("collage.saved", "高画質コラージュを写真に保存しました") }
    static var collageSaveDenied: String { tr("collage.saveDenied", "設定で写真へのアクセスを許可してください") }
    static var collageNeedPhoto: String { tr("collage.needPhoto", "写真を1枚以上選んでください") }
    static var collageFieldTitle: String { tr("collage.field.title", "タイトル") }
    static var collageFieldSubtitle: String { tr("collage.field.subtitle", "サブタイトル / 日付") }
    static var collageFieldCinema1: String { tr("collage.field.cinema1", "1コマ目の字幕") }
    static var collageFieldCinema2: String { tr("collage.field.cinema2", "2コマ目の字幕") }
    static var collageFieldCinema3: String { tr("collage.field.cinema3", "3コマ目の字幕") }
    static var collageFieldPostcard: String { tr("collage.field.postcard", "メッセージ") }
    static var collageDefaultTitle: String { tr("collage.default.title", "日本旅・思い出帖") }
    static var collageDefaultSubtitle: String { tr("collage.default.subtitle", "JAPAN TRAVEL") }
    static var collageDefaultCinema1: String { tr("collage.default.cinema1", "晴れた景色をポケットに、次の駅へ") }
    static var collageDefaultCinema2: String { tr("collage.default.cinema2", "ゆっくり走る電車、窓辺を通り抜ける潮風") }
    static var collageDefaultCinema3: String { tr("collage.default.cinema3", "夕暮れの街角、あたたかい灯りがともる") }
    static var collageDefaultPostcard: String { tr("collage.default.postcard", "未来の自分へ：\n今日の風はやさしくて、\n景色もごはんもちょうどよかった。") }
    static var collageWatermark: String { tr("collage.watermark", "ぽらねこ旅 · すべての出発を残す") }
    static var collagePostcardHeader: String { tr("collage.postcardHeader", "POST CARD · 絵はがき") }
    static var collageJournalPickerTitle: String { tr("collage.journalPickerTitle", "手帳の記録から選ぶ") }
    static var collageEmptyPhotosHint: String { tr("collage.emptyPhotosHint", "下のボタンから手帳やアルバムの写真を追加") }
    static var collageMoveFront: String { tr("collage.moveFront", "先頭へ") }

    // MARK: - Upgraded Archive Album
    static var archiveSearchPlaceholder: String { tr("archive.searchPlaceholder", "場所・都道府県・メモを検索") }
    static var archiveModeGrid: String { tr("archive.modeGrid", "写真ウォール") }
    static var archiveModeList: String { tr("archive.modeList", "リスト") }
    static var archiveFilterAll: String { tr("archive.filterAll", "すべて") }
    static func archiveMonthCount(_ count: Int) -> String { String(format: tr("archive.monthCount", "%d 枚"), count) }
    static var archiveMakeCollage: String { tr("archive.makeCollage", "コラージュ") }
    static var archiveCancelSelect: String { tr("archive.cancelSelect", "キャンセル") }
    static var archiveSelectHint: String { tr("archive.selectHint", "コラージュする写真を選択（最大9枚）") }
    static func archiveGoCollageCount(_ count: Int) -> String { String(format: tr("archive.goCollageCount", "選んだ%d枚で作る"), count) }
    static var archiveGoCollageFiltered: String { tr("archive.goCollageFiltered", "この写真で作る") }
    static var archiveNoMatches: String { tr("archive.noMatches", "条件に合う写真が見つかりません") }

    // MARK: - Japan 47-Prefecture Spot Stamp Book
    static var spotsBookTitle: String { tr("spots.bookTitle", "名所スタンプ帳") }
    static var spotsBookSubtitle: String { tr("spots.bookSubtitle", "47都道府県・定番＆地元推しスポット") }
    static var spotsHomeEntryTitle: String { tr("spots.homeEntryTitle", "日本47都道府県スタンプ帳") }
    static func spotsHomeEntrySub(_ done: Int, _ total: Int) -> String { String(format: tr("spots.homeEntrySub", "達成 %d / %d ヶ所・映えスポット巡り"), done, total) }
    static func spotsProgressSummary(_ done: Int, _ total: Int) -> String { String(format: tr("spots.progressSummary", "スタンプ %d / %d ヶ所・47都道府県収録"), done, total) }
    static var spotsPrefectureSectionTitle: String { tr("spots.prefectureSectionTitle", "この都道府県のスポット") }
    static func spotsPrefectureProgress(_ done: Int, _ total: Int) -> String { String(format: tr("spots.prefectureProgress", "達成 %d / %d"), done, total) }
    static var spotsSearchPlaceholder: String { tr("spots.searchPlaceholder", "スポット名・県名・見どころを検索") }
    static var spotsRegionAll: String { tr("spots.region.all", "すべて") }
    static var spotsRegionKyushuOkinawa: String { tr("spots.region.kyushuOkinawa", "九州・沖縄") }
    static var spotsFilterAll: String { tr("spots.filter.all", "すべて") }
    static var spotsFilterClassic: String { tr("spots.filter.classic", "定番スポット") }
    static var spotsFilterLocal: String { tr("spots.filter.local", "地元推し・映え") }
    static var spotsFilterChecked: String { tr("spots.filter.checked", "スタンプ済") }
    static var spotsBadgeClassic: String { tr("spots.badge.classic", "定番") }
    static var spotsBadgeLocal: String { tr("spots.badge.local", "地元推し") }
    static var spotsBadgeStamped: String { tr("spots.badge.stamped", "済") }
    static var spotsBtnAddWishlist: String { tr("spots.btn.addWishlist", "行きたい") }
    static var spotsBtnInWishlist: String { tr("spots.btn.inWishlist", "行きたい済 ✓") }
    static var spotsBtnCheckIn: String { tr("spots.btn.checkIn", "スタンプ＆写真") }
    static var spotsBtnCheckedManage: String { tr("spots.btn.checkedManage", "写真変更") }
    static var spotsSheetTitle: String { tr("spots.sheet.title", "スポットをスタンプ") }
    static var spotsSheetShootOrPick: String { tr("spots.sheet.shootOrPick", "撮る・アルバムから選ぶ") }
    static var spotsSheetShootOrPickSub: String { tr("spots.sheet.shootOrPickSub", "場所を自動入力して手帳に保存＆スタンプ") }
    static var spotsSheetPickExisting: String { tr("spots.sheet.pickExisting", "手帳の写真から選ぶ") }
    static var spotsSheetPickExistingSub: String { tr("spots.sheet.pickExistingSub", "保存済みの手帳写真をこの名所に紐づけ") }
    static var spotsSheetStampOnly: String { tr("spots.sheet.stampOnly", "まずはスタンプだけ押す") }
    static var spotsSheetStampOnlySub: String { tr("spots.sheet.stampOnlySub", "行った記録だけ先にねこスタンプ、写真は後から") }
    static var spotsSheetViewEntry: String { tr("spots.sheet.viewEntry", "紐づけた手帳を見る") }
    static var spotsSheetRemoveCheckIn: String { tr("spots.sheet.removeCheckIn", "スタンプを取り消す") }
    static var spotsPickerTitle: String { tr("spots.picker.title", "手帳の写真を選ぶ") }
    static var spotsPickerThisPrefecture: String { tr("spots.picker.thisPrefecture", "この都道府県の写真") }
    static var spotsPickerOtherPhotos: String { tr("spots.picker.otherPhotos", "その他の手帳写真") }
    static var spotsPickerEmpty: String { tr("spots.picker.empty", "まだ手帳写真がありません。撮るかスタンプだけ押せます") }
    static var spotsEmptyMatches: String { tr("spots.emptyMatches", "条件に合うスポットが見つかりません") }
    static var spotsDone: String { tr("spots.done", "閉じる") }

    /// Looks the key up in the `.lproj` of the language in effect (in-app choice first, otherwise the system).
    private static func tr(_ key: String, _ fallback: String) -> String {
        AppLanguage.localizedBundle.localizedString(forKey: key, value: fallback, table: nil)
    }

    private static func regionFallback(_ region: JapanRegion) -> String {
        switch region {
        case .hokkaido: return "北海道"
        case .tohoku: return "東北"
        case .kanto: return "関東"
        case .chubu: return "中部"
        case .kansai: return "関西"
        case .chugoku: return "中国"
        case .shikoku: return "四国"
        case .kyushu: return "九州"
        case .okinawa: return "沖縄"
        }
    }

    private static func moodFallback(_ id: String) -> String {
        switch id {
        case "sakura": return "さくら"
        case "matcha": return "抹茶スイーツ"
        case "walk": return "おさんぽ"
        case "cafe": return "カフェ"
        case "shrine": return "神社"
        case "night": return "夜景"
        case "food": return "ごはん"
        case "sea": return "海"
        case "mountain": return "山"
        case "souvenir": return "おみやげ"
        default: return id
        }
    }

    private static func weatherFallback(_ symbol: WeatherSymbol) -> String {
        switch symbol {
        case .sunny: return "はれ"
        case .cloudy: return "くもり"
        case .rainy: return "あめ"
        case .snowy: return "ゆき"
        case .sakura: return "さくら"
        }
    }

    private static func categoryFallback(_ category: TicketCategory) -> String {
        switch category {
        case .train: return "でんしゃ"
        case .shrine: return "神社・お寺"
        case .cafe: return "カフェ"
        case .other: return "そのほか"
        }
    }
}
