import Foundation

enum L10n {
    static var homeTitle: String { tr("home.title", "ぽらねこ旅") }
    static var homeSubtitle: String { tr("home.subtitle", "きょうの思い出、ねこと残そう♪") }
    static var homeTodayPhoto: String { tr("home.todayPhoto", "今日の1枚") }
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
    static var tabSettings: String { tr("tab.settings", "設定") }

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
    static var catHint: String { tr("cat.hint", "その県に行くか、そこで写真を残すと、ご当地アイテムがもらえるよ") }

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
    static var editorWeather: String { tr("editor.weather", "天気") }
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
    static var spotsHankoStamped: String { tr("spots.hanko.stamped", "済") }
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

    // MARK: - Build 18: Season Filter, Spot Guide, Cat Gacha & Trip Planner

    static var spotsSeasonAll: String { tr("spots.season.all", "すべての季節") }
    static var spotsSeasonSpring: String { tr("spots.season.spring", "春") }
    static var spotsSeasonSummer: String { tr("spots.season.summer", "夏") }
    static var spotsSeasonAutumn: String { tr("spots.season.autumn", "秋") }
    static var spotsSeasonWinter: String { tr("spots.season.winter", "冬") }
    static var spotsSeasonAllYear: String { tr("spots.season.allYear", "通年") }

    static var spotDetailSeasonTitle: String { tr("spotDetail.seasonTitle", "おすすめ季節・時期") }
    static var spotDetailInSeasonNow: String { tr("spotDetail.inSeasonNow", "いまが見頃！") }
    static var spotDetailPhotoTipTitle: String { tr("spotDetail.photoTipTitle", "ベスト撮影タイム＆コツ") }
    static var spotDetailNearbyTitle: String { tr("spotDetail.nearbyTitle", "同じ県で立ち寄りたい場所") }
    static var spotDetailNavigate: String { tr("spotDetail.navigate", "ナビで行く") }
    static var spotDetailNavigateChoose: String { tr("spotDetail.navigateChoose", "使うマップをえらんでね") }
    static var spotDetailAppleMaps: String { tr("spotDetail.appleMaps", "Apple マップ") }
    static var spotDetailGoogleMaps: String { tr("spotDetail.googleMaps", "Google マップ") }
    static var spotDetailAddItinerary: String { tr("spotDetail.addItinerary", "旅プランに追加") }
    static var spotDetailInItinerary: String { tr("spotDetail.inItinerary", "プラン追加済み") }
    static func spotDetailAddedDayToast(_ day: Int) -> String { String(format: tr("spotDetail.addedDayToast", "%d日目のプランに追加したよ"), day) }
    static var spotDetailPickDayTitle: String { tr("spotDetail.pickDayTitle", "何日目に追加する？") }
    static var spotDetailCheckedBadge: String { tr("spotDetail.checkedBadge", "スタンプ済み") }

    static var spotsShortcutGachaTitle: String { tr("spots.shortcut.gachaTitle", "ねこおみくじ") }
    static var spotsShortcutGachaSub: String { tr("spots.shortcut.gachaSub", "今日どこ行く？") }
    static var spotsShortcutPlanTitle: String { tr("spots.shortcut.planTitle", "旅プラン帳") }
    static var spotsShortcutPlanSub: String { tr("spots.shortcut.planSub", "1〜3日コース") }

    static var gachaTitle: String { tr("gacha.title", "ねこおみくじ・今日どこ行く？") }
    static var gachaSubtitle: String { tr("gacha.subtitle", "ねこをタップして旅先を1つ引いてみよう") }
    static var gachaScopeCurrentSeason: String { tr("gacha.scopeCurrentSeason", "いまの季節") }
    static var gachaScopeAllYear: String { tr("gacha.scopeAllYear", "すべての季節") }
    static var gachaRegionAll: String { tr("gacha.regionAll", "全エリア") }
    static var gachaDrawBtn: String { tr("gacha.drawBtn", "ねこに引いてもらう") }
    static var gachaRedrawBtn: String { tr("gacha.redrawBtn", "もう1回引く") }
    static var gachaViewDetail: String { tr("gacha.viewDetail", "ガイドを見る") }
    static var gachaCatCheers: [String] {
        [
            tr("gacha.catCheer1", "にゃ〜！光がきれいな場所だよ、カメラ持って行こう♪"),
            tr("gacha.catCheer2", "にゃん♪ とっておきの映えスポットを引いたよ！"),
            tr("gacha.catCheer3", "行きたいリストに入れて、旅プランに並べようね！")
        ]
    }
    static var gachaEmptyPool: String { tr("gacha.emptyPool", "この条件のスポットがないよ。季節やエリアを変えてみてね") }
    static var gachaTagNearbyUnvisited: String { tr("gacha.tagNearbyUnvisited", "📍 近場の未開拓") }
    static var gachaTagFarUnvisited: String { tr("gacha.tagFarUnvisited", "✨ まだ行ったことのない場所") }

    static var planTitle: String { tr("plan.title", "手帖の旅プラン") }
    static var planDefaultTripTitle: String { tr("plan.defaultTripTitle", "わたしの日本旅プラン") }
    static var planTripTitlePlaceholder: String { tr("plan.tripTitlePlaceholder", "旅のタイトルを入力…") }
    static func planDayLabel(_ day: Int) -> String { String(format: tr("plan.dayLabel", "%d日目"), day) }
    static var planAddDay: String { tr("plan.addDay", "+ 日を追加") }
    static var planImportWishlist: String { tr("plan.importWishlist", "行きたいから追加") }
    static var planAddSpot: String { tr("plan.addSpot", "スポット追加") }
    static var planExportCard: String { tr("plan.exportCard", "プラン画像を保存") }
    static var planEmptyDay: String { tr("plan.emptyDay", "この日はまだ予定がないよ") }
    static var planMoveUp: String { tr("plan.moveUp", "上へ") }
    static var planMoveDown: String { tr("plan.moveDown", "下へ") }
    static var planMoveToDay: String { tr("plan.moveToDay", "別の日に移動") }
    static var planEditNote: String { tr("plan.editNote", "メモを書く") }
    static var planNotePlaceholder: String { tr("plan.notePlaceholder", "例：朝9時着・抹茶ソフトも食べる…") }
    static var planDeleteStop: String { tr("plan.deleteStop", "削除") }
    static var planImportTitle: String { tr("plan.importTitle", "行きたいリストから選択") }
    static var planImportEmpty: String { tr("plan.importEmpty", "行きたいリストが空だよ。") }
    static func planImportConfirm(_ count: Int, _ day: Int) -> String { String(format: tr("plan.importConfirm", "%d件を%d日目に追加"), count, day) }
    static var planAddSpotTitle: String { tr("plan.addSpotTitle", "スポットを追加") }
    static var planCustomTab: String { tr("plan.customTab", "自由入力") }
    static var planCatalogTab: String { tr("plan.catalogTab", "スポットから選ぶ") }
    static var planCustomName: String { tr("plan.customName", "スポット名") }
    static var planSearchSpot: String { tr("plan.searchSpot", "スポット・都道府県を検索…") }
    static var planExportTitle: String { tr("plan.exportTitle", "旅プランカード") }
    static var planExportSave: String { tr("plan.exportSave", "写真に保存") }
    static var planExportShare: String { tr("plan.exportShare", "友だちに送る") }
    static var planExportSaved: String { tr("plan.exportSaved", "写真に保存したよ！") }
    static var planExportFailed: String { tr("plan.exportFailed", "保存できませんでした。") }
    static var planExportWatermark: String { tr("plan.exportWatermark", "ぽらねこ旅・旅プラン帳") }
    static var planWishlistBannerTitle: String { tr("plan.wishlistBannerTitle", "行きたい場所を1〜3日プランに並べる") }
    static var planWishlistBannerSub: String { tr("plan.wishlistBannerSub", "順番を整理して可愛いプラン画像に書き出せるよ") }


    // MARK: - Travel Report Card (Build 19)
    static var reportNavTitle: String { tr("report.navTitle", "わたしの日本旅成績表") }
    static var reportEntryShort: String { tr("report.entryShort", "成績表") }
    static var reportGeneratePill: String { tr("report.generatePill", "成績表を作る") }
    static var reportCardTitle: String { tr("report.cardTitle", "わたしの日本旅成績表") }
    static var reportCardSubtitle: String { tr("report.cardSubtitle", "ぽらねこ旅・旅のあしあと") }
    static var reportStyleSakura: String { tr("report.styleSakura", "さくら手帳") }
    static var reportStyleSky: String { tr("report.styleSky", "晴空サマー") }
    static var reportStyleTheme: String { tr("report.styleTheme", "今のテーマ") }
    static var reportPrefecturesProgress: String { tr("report.prefecturesProgress", "めぐった都道府県") }
    static func reportPrefecturesFraction(_ count: Int) -> String { String(format: tr("report.prefecturesFraction", "%d / 47 都道府県"), count) }
    static var reportStatPolaroids: String { tr("report.statPolaroids", "ポラロイド") }
    static var reportStatTickets: String { tr("report.statTickets", "チケット") }
    static var reportStatSpots: String { tr("report.statSpots", "スタンプ") }
    static var reportStatWishlist: String { tr("report.statWishlist", "行きたい") }
    static var reportFavoriteSeason: String { tr("report.favoriteSeason", "よく旅する季節") }
    static var reportTopPrefectures: String { tr("report.topPrefectures", "よく訪れた県 TOP 3") }
    static var reportTopEmpty: String { tr("report.topEmpty", "最初の旅を待ってるよ") }
    static func reportTimesUnit(_ count: Int) -> String { String(format: tr("report.timesUnit", "%d回"), count) }
    static var reportPhotoWallTitle: String { tr("report.photoWallTitle", "お気に入りポラロイド") }
    static var reportEmptyTitle: String { tr("report.emptyTitle", "はじめての旅人エディション") }
    static var reportEmptySubtitle: String { tr("report.emptySubtitle", "最初の日本旅ポラロイドを撮ると、ここに思い出がならぶよ") }
    static var reportSaveButton: String { tr("report.saveButton", "写真に保存") }
    static var reportShareButton: String { tr("report.shareButton", "友だちに送る") }
    static var reportSavedToast: String { tr("report.savedToast", "旅の成績表を写真に保存したよ！") }
    static var reportSaveFailed: String { tr("report.saveFailed", "保存できませんでした。写真への許可を確認してね") }
    static var reportWatermark: String { tr("report.watermark", "ぽらねこ旅 · すべての出発を残す") }
    static var reportDone: String { tr("report.done", "完了") }
    static var reportRank0Title: String { tr("report.rank0Title", "たびだち子猫") }
    static var reportRank0Sub: String { tr("report.rank0Sub", "リュックを背負って、さあ出発！") }
    static var reportRank1Title: String { tr("report.rank1Title", "さくら見習い猫") }
    static var reportRank1Sub: String { tr("report.rank1Sub", "日本の景色あつめ、はじめの一歩") }
    static var reportRank2Title: String { tr("report.rank2Title", "電車ぶらり猫") }
    static var reportRank2Sub: String { tr("report.rank2Sub", "電車にゆられて街も海もぶらり") }
    static var reportRank3Title: String { tr("report.rank3Title", "日本ツウ旅猫") }
    static var reportRank3Sub: String { tr("report.rank3Sub", "北から南まで詳しいベテラン旅猫") }
    static var reportRank4Title: String { tr("report.rank4Title", "列島じゅうだん猫") }
    static var reportRank4Sub: String { tr("report.rank4Sub", "47都道府県制覇まであと少し！") }
    static var reportRank5Title: String { tr("report.rank5Title", "47都道府県制覇ねこ") }
    static var reportRank5Sub: String { tr("report.rank5Sub", "全県コンプリート！伝説の旅マスター") }

    // MARK: - Build 20: Home Cat Gacha Card & Stamp Book Layout
    static var homeGachaTitle: String { tr("home.gacha.title", "ねこおみくじ · 今日どこ行く？") }
    static var homeGachaSubtitle: String { tr("home.gacha.subtitle", "旅先に迷ったら、ねこにおみくじを引いてもらおう") }
    static var homeGachaCta: String { tr("home.gacha.cta", "引く") }
    static var spotsShortcutReportSub: String { tr("spots.shortcut.reportSub", "旅のまとめ画像") }

    // MARK: - Build 22: Cat Omikuji Shake Animation
    static var gachaTapToShake: String { tr("gacha.tapToShake", "おみくじ筒をタップして振ろう") }
    static var gachaShaking: String { tr("gacha.shaking", "シャカシャカ振っています…") }
    static var gachaStickOut: String { tr("gacha.stickOut", "おみくじが出たよ！") }
    static var gachaShakeBtn: String { tr("gacha.shakeBtn", "筒を振って引く") }
    static var gachaShakeAgainBtn: String { tr("gacha.shakeAgainBtn", "もう一回振る") }
    static var gachaShrineBadge: String { tr("gacha.shrineBadge", "今日の旅みくじ") }

    // MARK: - Build 23: Home Inline Cat Omikuji Stage
    static var homeGachaTapHint: String { tr("home.gacha.tapHint", "ねこや筒をタップして振ろう") }
    static var homeGachaShakingCta: String { tr("home.gacha.shakingCta", "振り中…") }


    // MARK: - Subscription / invite (same rules as 喵喵爱记账)
    static var pwSubSection: String { tr("pw.subSection", "サブスク") }
    static var subBadgeNone: String { tr("sub.badge.none", "プレミアム · 旅の記録を続ける") }
    static var subBadgeExpired: String { tr("sub.badge.expired", "サブスク終了 · タップして更新") }
    static var subBadgeRetry: String { tr("sub.badge.retry", "お支払いに問題 · タップして確認") }
    static var subBadgeTrial: String { tr("sub.badge.trial", "無料トライアル中") }
    static var subBadgeActive: String { tr("sub.badge.active", "プレミアム会員") }
    static var pwTitleNone: String { tr("pw.title.none", "プレミアム · 旅の記録を続ける") }
    static var pwTitleExpired: String { tr("pw.title.expired", "サブスクが終了しました") }
    static var pwTitleRetry: String { tr("pw.title.retry", "お支払いが完了しませんでした") }
    static var pwTitleSub: String { tr("pw.title.sub", "プレミアム会員です") }
    static var pwSubNone: String { tr("pw.sub.none", "プレミアムなら写真・手帖・きっぷを追加し続けられます。いつでも解約できます。") }
    static var pwSubExpired: String { tr("pw.sub.expired", "サブスクが終了しました。保存済みの思い出は見られます。続けるには再登録してください。") }
    static var pwSubRetry: String { tr("pw.sub.retry", "お支払い方法を更新すると続きが使えます。") }
    static var pwSubTrial: String { tr("pw.sub.trial", "無料トライアル：残り %@。終了前に解約すれば課金されません。") }
    static var pwSubActive: String { tr("pw.sub.active", "サブスクは有効です。設定から管理・解約できます。") }
    static var pwBullet1: String { tr("pw.b1", "写真・手帖・きっぷを追加し続けられる") }
    static var pwBullet2: String { tr("pw.b2", "いつでも解約できる") }
    static var pwBullet3: String { tr("pw.b3", "データはこの iPhone の中だけ") }
    static var pwCtaTrial: String { tr("pw.cta.trial", "%d 日間の無料トライアルを始める") }
    static var pwCtaSub: String { tr("pw.cta.sub", "%@/月で登録") }
    static var pwCtaSubFallback: String { tr("pw.cta.subFallback", "月額で登録") }
    static var pwPriceMain: String { tr("pw.price.main", "%@/月") }
    static var pwTrialNote: String { tr("pw.trial.note", "最初の %d 日間は無料") }
    static var pwAutorenewNote: String { tr("pw.autorenew.note", "自動更新") }
    static var pwPriceRetry: String { tr("pw.price.retry", "価格を取得できません。タップして再試行") }
    static var pwFineTrial: String { tr("pw.fine.trial", "%d 日間無料、その後 %@/月で自動更新。終了の 24 時間前までに解約すれば課金されません。料金は Apple ID に請求されます。登録すると利用規約に同意したことになります。") }
    static var pwFineSub: String { tr("pw.fine.sub", "%@/月、自動更新。終了の 24 時間前までに解約できます。料金は Apple ID に請求されます。") }
    static var pwTerms: String { tr("pw.terms", "利用規約") }
    static var pwPrivacy: String { tr("pw.privacy", "プライバシー") }
    static var pwLater: String { tr("pw.later", "あとで") }
    static var pwBusy: String { tr("pw.busy", "処理中…") }
    static var pwManage: String { tr("pw.manage", "サブスクの管理 / 解約") }
    static var pwRestore: String { tr("pw.restore", "購入を復元") }
    static var pwRestoreOk: String { tr("pw.restore.ok", "サブスクを復元しました") }
    static var pwRestoreNone: String { tr("pw.restore.none", "復元できるサブスクが見つかりません") }
    static var pwRestoreErr: String { tr("pw.restore.err", "復元できませんでした。あとでもう一度どうぞ") }
    static var pwErr: String { tr("pw.err", "うまくいきませんでした。あとでもう一度どうぞ") }
    static var pwNoProduct: String { tr("pw.noProduct", "商品情報を取得できません。ネット接続を確認するか、あとでもう一度どうぞ") }
    static var pwLockedToast: String { tr("pw.locked.toast", "サブスクが終了しました。登録すると新しく残せます") }
    static var pwLeftDays: String { tr("pw.left.days", "%d 日") }
    static var pwLeftHours: String { tr("pw.left.hours", "%d 時間") }
    static var pwLeftSoon: String { tr("pw.left.soon", "まもなく") }
    static var invTitle: String { tr("inv.title", "友だちを招待 · おたがい1か月無料") }
    static var invLocked: String { tr("inv.locked", "初回の有料課金のあとで使えます。無料トライアル中は使えません。") }
    static var invSoon: String { tr("inv.soon", "招待コードは準備中です。近日公開します。") }
    static var invOffline: String { tr("inv.offline", "いま招待サーバーに接続できません。あとでもう一度どうぞ。") }
    static var invLoading: String { tr("inv.loading", "読み込み中…") }
    static var invMyCode: String { tr("inv.myCode", "あなたの招待コード") }
    static var invCopy: String { tr("inv.copy", "コピー") }
    static var invCount: String { tr("inv.count", "招待特典 %d / %d") }
    static var invEnterPh: String { tr("inv.enter.ph", "招待コード") }
    static var invEnterBtn: String { tr("inv.enter.btn", "送信") }
    static var invClaim: String { tr("inv.claim", "無料月を受け取る（残り %d）") }
    static var invClaimSoon: String { tr("inv.claim.soon", "無料月の受け取りは近日公開（残り %d）") }
    static var invErrInvalid: String { tr("inv.err.invalid", "コードが正しくありません") }
    static var invErrOwn: String { tr("inv.err.own", "自分のコードは使えません") }
    static var invErrFull: String { tr("inv.err.full", "このコードは上限に達しています") }
    static var invErrWindow: String { tr("inv.err.window", "入力期限が過ぎました") }
    static var invErrUsed: String { tr("inv.err.used", "すでにコードを入力済みです") }
    static var invErrLocked: String { tr("inv.err.locked", "登録（有料課金）のあとで使えます") }
    static var invErrPending: String { tr("inv.err.pending", "前の無料月が始まってから、次を受け取れます") }
    static var invErrNothing: String { tr("inv.err.nothing", "受け取れる無料月がありません") }
    static var invErrNet: String { tr("inv.err.net", "うまくいきませんでした。あとでもう一度どうぞ") }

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
        case .sunny: return "晴れ"
        case .cloudy: return "曇り"
        case .rainy: return "雨"
        case .snowy: return "雪"
        case .sakura: return "桜"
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

    // MARK: - T-72 campsite search
    static var campsHomeEntryTitle: String { tr("camps.homeEntryTitle", "キャンプ場をさがす") }
    static var campsHomeEntrySub: String { tr("camps.homeEntrySub", "県から・近くから日本のキャンプ場を検索") }
    static var campsTitle: String { tr("camps.title", "キャンプ場をさがす") }
    static var campsTabPref: String { tr("camps.tabPref", "県から") }
    static var campsTabNearby: String { tr("camps.tabNearby", "近くから") }
    static var campsPickPref: String { tr("camps.pickPref", "都道府県をえらぶ") }
    static var campsSearchPlaceholder: String { tr("camps.searchPlaceholder", "キャンプ場の名前で検索") }
    static func campsCount(_ n: Int) -> String { String(format: tr("camps.count", "%d か所"), n) }
    static var campsNone: String { tr("camps.none", "キャンプ場が見つかりませんでした") }
    static var campsChangePref: String { tr("camps.changePref", "県をかえる") }
    static var campsLocating: String { tr("camps.locating", "位置を確認中…") }
    static var campsDenied: String { tr("camps.denied", "位置情報が許可されていません。") }
    static var campsFailed: String { tr("camps.failed", "位置を取得できませんでした。") }
    static var campsOpenSettings: String { tr("camps.openSettings", "設定をひらく") }
    static var campsRetry: String { tr("camps.retry", "もう一度") }
    static var campsBook: String { tr("camps.book", "予約する") }
    static var campsWebsite: String { tr("camps.website", "公式サイト") }
    static var campsPhone: String { tr("camps.phone", "電話") }
    static var campsMap: String { tr("camps.map", "地図で見る") }
    static var campsBookOwnSite: String { tr("camps.bookOwnSite", "キャンプ場の予約ページを開きます。") }
    static var campsBookSearch: String { tr("camps.bookSearch", "キャンプ場の予約ページを開きます。") }
    static func campsPhotoCredit(_ author: String, _ license: String) -> String { String(format: tr("camps.photoCredit", "写真：%1$@ / %2$@（Wikimedia Commons）"), author, license) }
    static var campsNoPhoto: String { tr("camps.noPhoto", "写真はまだありません") }
    static var campsDataSource: String { tr("camps.dataSource", "キャンプ場情報：OpenStreetMap") }
    static func campsDistanceKm(_ km: String) -> String { String(format: tr("camps.distanceKm", "%@ km"), km) }
    static func campsDistanceM(_ m: Int) -> String { String(format: tr("camps.distanceM", "%d m"), m) }
    static var campsRV: String { tr("camps.rv", "オートキャンプ") }
    static var campsMapYouAreHere: String { tr("camps.mapYouAreHere", "現在地") }
    static var campsMapLocationOff: String { tr("camps.mapLocationOff", "位置情報がオフのため、現在地は表示されません") }
    static var campsMapLocationFailed: String { tr("camps.mapLocationFailed", "現在地を取得できませんでした") }
    static var campsMapHint: String { tr("camps.mapHint", "ピンチで拡大・縮小、ドラッグで移動。マークをタップ") }
    static func campsMapCluster(_ n: Int) -> String { String(format: tr("camps.mapCluster", "%d か所のキャンプ場"), n) }
    static var campsMapAttribution: String { tr("camps.mapAttribution", "© OpenStreetMap contributors") }
    static var campsDetailTitle: String { tr("camps.detailTitle", "キャンプ場") }
}
