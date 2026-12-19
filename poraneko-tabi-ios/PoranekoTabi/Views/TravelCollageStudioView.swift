import SwiftUI
import UIKit

enum CollageTemplate: String, CaseIterable, Identifiable {
    case nineGrid
    case filmStrip
    case scrapbook
    case cinemaTriptych
    case magazineCover
    case postcard
    case longStrip

    var id: String { rawValue }

    var title: String {
        switch self {
        case .nineGrid: return L10n.collageTplNineGrid
        case .filmStrip: return L10n.collageTplFilmStrip
        case .scrapbook: return L10n.collageTplScrapbook
        case .cinemaTriptych: return L10n.collageTplCinema
        case .magazineCover: return L10n.collageTplMagazine
        case .postcard: return L10n.collageTplPostcard
        case .longStrip: return L10n.collageTplLongStrip
        }
    }

    var symbol: String {
        switch self {
        case .nineGrid: return "square.grid.3x3.fill"
        case .filmStrip: return "film.stack"
        case .scrapbook: return "sparkles.rectangle.stack"
        case .cinemaTriptych: return "rectangle.split.1x2.fill"
        case .magazineCover: return "magazine.fill"
        case .postcard: return "envelope.open.fill"
        case .longStrip: return "rectangle.portrait.on.rectangle.portrait"
        }
    }
}

struct CollagePhotoItem: Identifiable, Equatable {
    let id: UUID
    var entryID: UUID?
    var image: UIImage
    var caption: String
    var dateText: String
    var shortDateText: String
    var placeName: String

    static func == (lhs: CollagePhotoItem, rhs: CollagePhotoItem) -> Bool {
        lhs.id == rhs.id &&
        lhs.entryID == rhs.entryID &&
        lhs.caption == rhs.caption &&
        lhs.dateText == rhs.dateText
    }
}

struct TravelCollageStudioView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    @Environment(\.dismiss) private var dismiss

    var initialEntryIDs: [UUID]? = nil

    @State private var selectedTemplate: CollageTemplate = .nineGrid
    @State private var photos: [CollagePhotoItem] = []
    @State private var activeTab: StudioTab = .photos

    @State private var customTitle: String = ""
    @State private var customSubtitle: String = ""
    @State private var cinemaLine1: String = ""
    @State private var cinemaLine2: String = ""
    @State private var cinemaLine3: String = ""
    @State private var postcardNote: String = ""
    @State private var useScrapbookLongStrip: Bool = false

    @State private var showJournalPicker = false
    @State private var showAlbumPicker = false
    @State private var shareImageItem: ShareImagePayload?
    @State private var statusBanner: String?
    @State private var statusIsError = false
    @State private var isSaving = false
    @State private var hasInitialized = false

    enum StudioTab: String, CaseIterable {
        case photos, text
    }

    private let maxPhotos = 9

    var body: some View {
        NavigationStack {
            ZStack {
                AppCanvas()

                VStack(spacing: 10) {
                    topBar
                        .padding(.horizontal, 16)
                        .padding(.top, 8)

                    if let statusBanner {
                        Text(statusBanner)
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(
                                Capsule().fill(statusIsError ? Color(hex: "#E55365") : Color(hex: "#2BB888"))
                            )
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    previewStage
                        .padding(.horizontal, 16)

                    templateSelectorStrip

                    bottomControlPanel
                        .padding(.horizontal, 14)
                        .padding(.bottom, 10)
                }
            }
            .navigationBarHidden(true)
            .onAppear {
                guard !hasInitialized else { return }
                hasInitialized = true
                setupInitialState()
            }
            .sheet(isPresented: $showJournalPicker) {
                JournalPhotoMultiPickerSheet(
                    selectedEntryIDs: Set(photos.compactMap(\.entryID)),
                    maxCount: maxPhotos
                ) { pickedIDs in
                    applyJournalSelection(pickedIDs)
                }
                .environmentObject(store)
                .environmentObject(theme)
            }
            .sheet(isPresented: $showAlbumPicker) {
                MultiLibraryPicker(maxSelection: max(1, maxPhotos - photos.count)) { images in
                    showAlbumPicker = false
                    appendLibraryImages(images)
                } onCancel: {
                    showAlbumPicker = false
                }
            }
            .sheet(item: $shareImageItem) { payload in
                CollageActivityShareView(image: payload.image)
            }
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack(spacing: 10) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(theme.palette.textTitle)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg))
                    .overlay(Circle().stroke(theme.palette.cardBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)

            Text(L10n.collageTitle)
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .foregroundStyle(theme.palette.textTitle)
                .lineLimit(1)

            Spacer(minLength: 4)

            Button {
                shareCurrentCollage()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 12, weight: .bold))
                    Text(L10n.collageShare)
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                }
                .foregroundStyle(theme.palette.textTitle)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(Capsule().fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg))
                .overlay(Capsule().stroke(theme.palette.cardBorder, lineWidth: 1.1))
            }
            .buttonStyle(.plain)
            .disabled(isSaving)

            Button {
                saveCurrentCollage()
            } label: {
                HStack(spacing: 4) {
                    if isSaving {
                        ProgressView()
                            .tint(.white)
                            .scaleEffect(0.75)
                    } else {
                        Image(systemName: "arrow.down.to.line")
                            .font(.system(size: 12, weight: .heavy))
                    }
                    Text(L10n.collageSave)
                        .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 13)
                .padding(.vertical, 7.5)
                .background(
                    Capsule().fill(
                        LinearGradient(
                            colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                )
                .shadow(color: theme.palette.primaryButtonBottom.opacity(0.28), radius: 5, y: 2)
            }
            .buttonStyle(.plain)
            .disabled(isSaving)
        }
    }

    // MARK: - Live Preview Stage

    private var previewStage: some View {
        Group {
            if selectedTemplate == .longStrip {
                ScrollView(.vertical, showsIndicators: false) {
                    longStripContent
                        .scaleEffect(0.78, anchor: .top)
                        .frame(width: 390 * 0.78, height: longStripPreviewHeight * 0.78, alignment: .top)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .shadow(color: Color.black.opacity(0.14), radius: 10, y: 4)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .frame(maxHeight: .infinity)
            } else {
                GeometryReader { geo in
                    let maxW = geo.size.width
                    let maxH = max(180, geo.size.height)
                    let aspect: CGFloat = 3.0 / 4.0
                    let targetW = min(maxW, maxH * aspect)
                    let targetH = targetW / aspect
                    let scale = targetW / 360.0

                    collageCanvas(for: selectedTemplate)
                        .frame(width: 360, height: 480)
                        .scaleEffect(scale)
                        .frame(width: targetW, height: targetH)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: Color.black.opacity(0.16), radius: 12, y: 5)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(maxHeight: .infinity)
            }
        }
    }

    private var longStripPreviewHeight: CGFloat {
        let count = max(1, photos.count)
        let cardHeight: CGFloat = 390 * (1440 / 1170)
        return max(844, 280 + CGFloat(count) * (cardHeight * 0.72 + 28) + 80)
    }

    // MARK: - Horizontal Template Strip

    private var templateSelectorStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(CollageTemplate.allCases) { tpl in
                    let active = selectedTemplate == tpl
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            selectedTemplate = tpl
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: tpl.symbol)
                                .font(.system(size: 12, weight: .bold))
                            Text(tpl.title)
                                .font(.system(size: 12, weight: .heavy, design: .rounded))
                                .lineLimit(1)
                        }
                        .foregroundStyle(active ? .white : theme.palette.textTitle)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            Capsule().fill(
                                active
                                    ? LinearGradient(
                                        colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                    : LinearGradient(
                                        colors: [
                                            theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg,
                                            theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg
                                        ],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                            )
                        )
                        .overlay(
                            Capsule().stroke(
                                active ? Color.clear : theme.palette.cardBorder,
                                lineWidth: 1.1
                            )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
        }
    }

    // MARK: - Bottom Control Panel

    private var bottomControlPanel: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                tabPill(title: L10n.collageTabPhotos, symbol: "photo.on.rectangle.angled", tab: .photos)
                tabPill(title: L10n.collageTabText, symbol: "textformat", tab: .text)
                Spacer()
                Text(L10n.collageSelectedCount(photos.count))
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
            }

            if activeTab == .photos {
                photoControlsSection
            } else {
                textControlsSection
            }
        }
        .padding(12)
        .themedCard(radius: 18)
    }

    private func tabPill(title: String, symbol: String, tab: StudioTab) -> some View {
        let active = activeTab == tab
        return Button {
            withAnimation(.easeInOut(duration: 0.15)) {
                activeTab = tab
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .bold))
                Text(title)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
            }
            .foregroundStyle(active ? .white : theme.palette.textTitle)
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(
                Capsule().fill(active ? theme.palette.primaryButtonBottom : theme.palette.bgTop.opacity(0.65))
            )
        }
        .buttonStyle(.plain)
    }

    private var photoControlsSection: some View {
        VStack(spacing: 9) {
            if photos.isEmpty {
                Text(L10n.collageEmptyPhotosHint)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(photos.enumerated()), id: \.element.id) { idx, item in
                            ZStack(alignment: .topTrailing) {
                                Image(uiImage: item.image)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 54, height: 54)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(idx == 0 ? theme.palette.primaryButtonBottom : Color.white.opacity(0.7), lineWidth: idx == 0 ? 2 : 1)
                                    )
                                    .onTapGesture {
                                        if idx > 0 {
                                            withAnimation(.easeInOut(duration: 0.2)) {
                                                let moved = photos.remove(at: idx)
                                                photos.insert(moved, at: 0)
                                            }
                                        }
                                    }

                                Button {
                                    withAnimation(.easeInOut(duration: 0.15)) {
                                        photos.removeAll { $0.id == item.id }
                                    }
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 16))
                                        .foregroundStyle(.white, Color(hex: "#E55365"))
                                }
                                .offset(x: 4, y: -4)
                                .buttonStyle(.plain)
                            }
                            .padding(.top, 4)
                            .padding(.trailing, 4)
                        }
                    }
                }
            }

            HStack(spacing: 8) {
                Button {
                    showJournalPicker = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "book.closed.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text(L10n.collagePickJournal)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(theme.palette.textTitle)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.palette.bgTop.opacity(0.8)))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(theme.palette.cardBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)

                Button {
                    showAlbumPicker = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "photo.badge.plus.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text(L10n.collagePickAlbum)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous).fill(
                            LinearGradient(
                                colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                    )
                }
                .buttonStyle(.plain)
                .disabled(photos.count >= maxPhotos)
                .opacity(photos.count >= maxPhotos ? 0.5 : 1)

                if !photos.isEmpty {
                    Button {
                        withAnimation { photos.removeAll() }
                    } label: {
                        Text(L10n.collageClear)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(Color(hex: "#D94E67"))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 9)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(hex: "#FFE9EE")))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var textControlsSection: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 8) {
                if selectedTemplate == .longStrip {
                    Picker("", selection: $useScrapbookLongStrip) {
                        Text(L10n.exportWarm).tag(false)
                        Text(L10n.exportScrap).tag(true)
                    }
                    .pickerStyle(.segmented)
                } else {
                    compactTextField(L10n.collageFieldTitle, text: $customTitle)
                    compactTextField(L10n.collageFieldSubtitle, text: $customSubtitle)

                    if selectedTemplate == .cinemaTriptych {
                        compactTextField(L10n.collageFieldCinema1, text: $cinemaLine1)
                        compactTextField(L10n.collageFieldCinema2, text: $cinemaLine2)
                        compactTextField(L10n.collageFieldCinema3, text: $cinemaLine3)
                    } else if selectedTemplate == .postcard {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(L10n.collageFieldPostcard)
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(theme.palette.textSecondary)
                            TextEditor(text: $postcardNote)
                                .font(.system(size: 12.5, design: .rounded))
                                .frame(height: 62)
                                .padding(4)
                                .scrollContentBackground(.hidden)
                                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.palette.bgTop.opacity(0.75)))
                                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(theme.palette.cardBorder, lineWidth: 1))
                        }
                    }
                }
            }
        }
        .frame(maxHeight: 132)
    }

    private func compactTextField(_ label: String, text: Binding<String>) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                .foregroundStyle(theme.palette.textSecondary)
                .frame(width: 78, alignment: .leading)
                .lineLimit(1)
            TextField(label, text: text)
                .font(.system(size: 12.5, weight: .medium, design: .rounded))
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.palette.bgTop.opacity(0.75)))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(theme.palette.cardBorder, lineWidth: 1))
        }
    }

    // MARK: - Data Setup & Helpers

    private func setupInitialState() {
        customTitle = L10n.collageDefaultTitle
        let ym = formattedYearMonth(Date())
        customSubtitle = "\(L10n.collageDefaultSubtitle) · \(ym)"
        cinemaLine1 = L10n.collageDefaultCinema1
        cinemaLine2 = L10n.collageDefaultCinema2
        cinemaLine3 = L10n.collageDefaultCinema3
        postcardNote = L10n.collageDefaultPostcard

        let sourceEntries: [JournalEntry]
        if let ids = initialEntryIDs, !ids.isEmpty {
            let idSet = Set(ids)
            sourceEntries = store.entries.filter { idSet.contains($0.id) }
        } else {
            sourceEntries = Array(store.entries.prefix(maxPhotos))
        }

        var loaded: [CollagePhotoItem] = []
        for entry in sourceEntries.prefix(maxPhotos) {
            if let img = store.image(for: entry) {
                loaded.append(makeItem(from: entry, image: img))
            }
        }
        photos = loaded

        if let first = loaded.first, !first.placeName.isEmpty {
            customTitle = first.placeName
        }
    }

    private func makeItem(from entry: JournalEntry, image: UIImage) -> CollagePhotoItem {
        CollagePhotoItem(
            id: UUID(),
            entryID: entry.id,
            image: image,
            caption: entry.placeLine.isEmpty ? EXIFDate.dayString(entry.captureDate) : entry.placeLine,
            dateText: formattedDotDate(entry.captureDate),
            shortDateText: formattedFilmDate(entry.captureDate),
            placeName: entry.placeLine
        )
    }

    private func applyJournalSelection(_ ids: [UUID]) {
        let libraryItems = photos.filter { $0.entryID == nil }
        var journalItems: [CollagePhotoItem] = []
        for id in ids {
            if let existing = photos.first(where: { $0.entryID == id }) {
                journalItems.append(existing)
            } else if let entry = store.entry(id: id), let img = store.image(for: entry) {
                journalItems.append(makeItem(from: entry, image: img))
            }
        }
        photos = Array((journalItems + libraryItems).prefix(maxPhotos))
    }

    private func appendLibraryImages(_ images: [UIImage]) {
        let now = Date()
        let remaining = max(0, maxPhotos - photos.count)
        for img in images.prefix(remaining) {
            photos.append(
                CollagePhotoItem(
                    id: UUID(),
                    entryID: nil,
                    image: img,
                    caption: formattedDotDate(now),
                    dateText: formattedDotDate(now),
                    shortDateText: formattedFilmDate(now),
                    placeName: ""
                )
            )
        }
    }

    private func formattedDotDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy.MM.dd"
        return f.string(from: date)
    }

    private func formattedFilmDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yy MM dd"
        return f.string(from: date)
    }

    private func formattedYearMonth(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy.MM"
        return f.string(from: date)
    }

    // MARK: - Rendering, Saving & Sharing

    @MainActor
    private func renderHighResImage() -> UIImage? {
        guard !photos.isEmpty else { return nil }
        if selectedTemplate == .longStrip {
            let renderer = ImageRenderer(content: longStripContent)
            renderer.scale = 3.0
            renderer.isOpaque = true
            return renderer.uiImage
        } else {
            let content = collageCanvas(for: selectedTemplate)
                .frame(width: 360, height: 480)
            let renderer = ImageRenderer(content: content)
            renderer.scale = 3.0
            renderer.isOpaque = true
            return renderer.uiImage
        }
    }

    private func saveCurrentCollage() {
        guard !photos.isEmpty else {
            showBanner(L10n.collageNeedPhoto, isError: true)
            return
        }
        isSaving = true
        guard let image = renderHighResImage() else {
            isSaving = false
            return
        }
        Task {
            let ok = await PhotoLibrarySaver.save(image)
            await MainActor.run {
                isSaving = false
                if ok {
                    showBanner(L10n.collageSaved, isError: false)
                } else {
                    showBanner(L10n.collageSaveDenied, isError: true)
                }
            }
        }
    }

    private func shareCurrentCollage() {
        guard !photos.isEmpty else {
            showBanner(L10n.collageNeedPhoto, isError: true)
            return
        }
        if let image = renderHighResImage() {
            shareImageItem = ShareImagePayload(image: image)
        }
    }

    private func showBanner(_ text: String, isError: Bool) {
        withAnimation {
            statusBanner = text
            statusIsError = isError
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
            withAnimation {
                if statusBanner == text {
                    statusBanner = nil
                }
            }
        }
    }

    // MARK: - Canvas Router

    @ViewBuilder
    private func collageCanvas(for template: CollageTemplate) -> some View {
        switch template {
        case .nineGrid:
            NineGridCollageCanvas(
                photos: photos,
                title: customTitle.isEmpty ? L10n.collageDefaultTitle : customTitle,
                subtitle: customSubtitle,
                watermark: L10n.collageWatermark
            )
        case .filmStrip:
            FilmStripCollageCanvas(photos: photos)
        case .scrapbook:
            ScrapbookCollageCanvas(
                photos: photos,
                title: customTitle.isEmpty ? L10n.collageDefaultTitle : customTitle
            )
        case .cinemaTriptych:
            CinemaTriptychCollageCanvas(
                photos: photos,
                title: customTitle.isEmpty ? L10n.collageDefaultTitle : customTitle,
                subtitle: customSubtitle,
                line1: cinemaLine1,
                line2: cinemaLine2,
                line3: cinemaLine3,
                watermark: L10n.collageWatermark
            )
        case .magazineCover:
            MagazineCoverCollageCanvas(
                photos: photos,
                title: customTitle.isEmpty ? L10n.collageDefaultTitle : customTitle,
                subtitle: customSubtitle,
                watermark: L10n.collageWatermark
            )
        case .postcard:
            PostcardCollageCanvas(
                photos: photos,
                note: postcardNote,
                headerLabel: L10n.collagePostcardHeader,
                watermark: L10n.collageWatermark
            )
        case .longStrip:
            longStripContent
        }
    }

    private var longStripContent: some View {
        let templateName = useScrapbookLongStrip ? "long_collage_scrapbook" : "long_collage_warm_gold"
        let template = UIImage(named: templateName)
        let defaultFrame = FrameCatalog.load().first
        let cards: [ExportCard] = photos.map { item in
            if let eid = item.entryID, let entry = store.entry(id: eid) {
                return ExportCard(
                    entry: entry,
                    image: item.image,
                    frame: FrameCatalog.load().first { $0.id == entry.frameID } ?? defaultFrame
                )
            } else {
                let synthetic = JournalEntry(
                    id: item.id,
                    createdAt: Date(),
                    updatedAt: Date(),
                    photoRelativePath: "",
                    compositedRelativePath: nil,
                    captureDate: Date(),
                    latitude: nil,
                    longitude: nil,
                    prefectureCode: nil,
                    city: "",
                    spotName: item.caption,
                    weather: .sunny,
                    companions: [],
                    moodTags: [],
                    foodNotes: "",
                    spotNotes: "",
                    costJPY: nil,
                    rating: 5,
                    stickers: [],
                    frameID: defaultFrame?.id ?? "frame_polaroid_cream",
                    isFavorite: false,
                    linkedTicketID: nil,
                    isDemo: false
                )
                return ExportCard(entry: synthetic, image: item.image, frame: defaultFrame)
            }
        }
        return LongImageStrip(
            cards: cards,
            template: template,
            palette: theme.palette,
            visited: store.visitedPrefectureCodes.count,
            title: customTitle.isEmpty ? L10n.homeTitle : customTitle,
            footer: L10n.exportFooter
        )
    }
}

// MARK: - Helper Payloads & Sheets

private struct ShareImagePayload: Identifiable {
    let id = UUID()
    let image: UIImage
}

private struct CollageActivityShareView: UIViewControllerRepresentable {
    let image: UIImage

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [image], applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

private struct JournalPhotoMultiPickerSheet: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.dismiss) private var dismiss

    @State private var selectedOrder: [UUID]
    let maxCount: Int
    let onConfirm: ([UUID]) -> Void

    init(selectedEntryIDs: Set<UUID>, maxCount: Int, onConfirm: @escaping ([UUID]) -> Void) {
        _selectedOrder = State(initialValue: Array(selectedEntryIDs))
        self.maxCount = maxCount
        self.onConfirm = onConfirm
    }

    private let columns = [
        GridItem(.flexible(), spacing: 6),
        GridItem(.flexible(), spacing: 6),
        GridItem(.flexible(), spacing: 6)
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                AppCanvas()
                if store.entries.isEmpty {
                    Text(L10n.homeEmptyTitle)
                        .foregroundStyle(theme.palette.textSecondary)
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 6) {
                            ForEach(store.entries) { entry in
                                let orderIndex = selectedOrder.firstIndex(of: entry.id)
                                Button {
                                    toggle(entry.id)
                                } label: {
                                    ZStack(alignment: .topTrailing) {
                                        Color.clear
                                            .aspectRatio(1, contentMode: .fit)
                                            .overlay(
                                                EntryPhoto(entry: entry)
                                                    .scaledToFill()
                                            )
                                            .clipped()
                                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                    .stroke(orderIndex != nil ? theme.palette.primaryButtonBottom : Color.clear, lineWidth: 2.5)
                                            )

                                        if let idx = orderIndex {
                                            Text("\(idx + 1)")
                                                .font(.system(size: 11, weight: .heavy, design: .rounded))
                                                .foregroundStyle(.white)
                                                .frame(width: 22, height: 22)
                                                .background(Circle().fill(theme.palette.primaryButtonBottom))
                                                .padding(5)
                                        } else {
                                            Circle()
                                                .fill(Color.black.opacity(0.28))
                                                .overlay(Circle().stroke(Color.white, lineWidth: 1.5))
                                                .frame(width: 22, height: 22)
                                                .padding(5)
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(14)
                    }
                }
            }
            .navigationTitle(L10n.collageJournalPickerTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.commonCancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.commonDone) {
                        onConfirm(selectedOrder)
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
    }

    private func toggle(_ id: UUID) {
        if let idx = selectedOrder.firstIndex(of: id) {
            selectedOrder.remove(at: idx)
        } else if selectedOrder.count < maxCount {
            selectedOrder.append(id)
        }
    }
}

// MARK: - Shared Photo Fill Helper (Zero White Gaps Guaranteed)

private struct FullBleedPhoto: View {
    var image: UIImage?
    var fallbackColors: [Color] = [Color(hex: "#FFE8F0"), Color(hex: "#FFF4E8")]

    var body: some View {
        GeometryReader { geo in
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
            } else {
                LinearGradient(colors: fallbackColors, startPoint: .topLeading, endPoint: .bottomTrailing)
                    .overlay(
                        Image(systemName: "photo.fill")
                            .font(.system(size: min(geo.size.width, geo.size.height) * 0.24))
                            .foregroundStyle(Color(hex: "#F2A8C0").opacity(0.75))
                    )
            }
        }
    }
}

private func photoAt(_ photos: [CollagePhotoItem], index: Int) -> UIImage? {
    guard !photos.isEmpty else { return nil }
    return photos[index % photos.count].image
}

private func itemAt(_ photos: [CollagePhotoItem], index: Int) -> CollagePhotoItem? {
    guard !photos.isEmpty else { return nil }
    return photos[index % photos.count]
}

// MARK: - Template 1: Classic Nine-Grid (360 x 480)

private struct NineGridCollageCanvas: View {
    let photos: [CollagePhotoItem]
    let title: String
    let subtitle: String
    let watermark: String

    private let slotToPhoto: [Int: Int] = [0: 0, 1: 1, 2: 2, 3: 3, 5: 4, 6: 5, 7: 6, 8: 7]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "#FFF9F6"), Color(hex: "#FFF1E9")],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(spacing: 0) {
                VStack(spacing: 7) {
                    ForEach(0..<3, id: \.self) { row in
                        HStack(spacing: 7) {
                            ForEach(0..<3, id: \.self) { col in
                                let cellIndex = row * 3 + col
                                if cellIndex == 4 {
                                    centerBadgeCell
                                } else {
                                    let pIdx = slotToPhoto[cellIndex] ?? 0
                                    FullBleedPhoto(image: photoAt(photos, index: pIdx))
                                        .frame(width: 106, height: 106)
                                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                        .shadow(color: Color.black.opacity(0.06), radius: 3, y: 1)
                                }
                            }
                        }
                    }
                }
                .padding(.top, 16)

                Spacer(minLength: 10)

                VStack(spacing: 5) {
                    Text(title)
                        .font(.system(size: 19, weight: .bold, design: .serif))
                        .foregroundStyle(Color(hex: "#C05B6F"))
                        .tracking(2.5)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)

                    Text(subtitle.uppercased())
                        .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color(hex: "#C78E99"))
                        .tracking(1.6)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        Image("sticker_sakura")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 13, height: 13)
                        Text(watermark)
                            .font(.system(size: 8.5, weight: .medium, design: .rounded))
                            .foregroundStyle(Color(hex: "#B88A92"))
                        Image("sticker_sakura")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 13, height: 13)
                    }
                    .padding(.top, 4)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 18)
            }
        }
    }

    private var centerBadgeCell: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "#FFF8FA"), Color(hex: "#FFEBF2")],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(Color(hex: "#F6B4C8"), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                .padding(4)

            VStack(spacing: 2) {
                Image("sticker_cat_travel")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 54)
                Text(title)
                    .font(.system(size: 9.5, weight: .bold, design: .serif))
                    .foregroundStyle(Color(hex: "#C05B6F"))
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .padding(.horizontal, 6)
                Text(String(photos.first?.dateText.prefix(7) ?? "2026.12"))
                    .font(.system(size: 7.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color(hex: "#D28E9D"))
            }
        }
        .frame(width: 106, height: 106)
    }
}

// MARK: - Template 2: Retro 35mm Film Strip (360 x 480)

private struct FilmStripCollageCanvas: View {
    let photos: [CollagePhotoItem]

    var body: some View {
        ZStack {
            Color(hex: "#FFF6F2")
            CollageGridLines(spacing: 16, color: Color(hex: "#F5DFE2").opacity(0.65))

            ZStack {
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: "#1B1B1D"), Color(hex: "#232225"), Color(hex: "#18181A")],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 242, height: 480)
                    .shadow(color: Color.black.opacity(0.28), radius: 10, x: 0, y: 2)

                HStack {
                    sprocketColumn
                        .padding(.leading, 7)
                    Spacer()
                    sprocketColumn
                        .padding(.trailing, 7)
                }
                .frame(width: 242, height: 480)

                VStack(spacing: 16) {
                    ForEach(0..<3, id: \.self) { idx in
                        HStack(spacing: 0) {
                            Text("PORANEKO 400 · \(12 + idx)A")
                                .font(.system(size: 5.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(Color(hex: "#DF9C4D").opacity(0.88))
                                .rotationEffect(.degrees(-90))
                                .fixedSize()
                                .frame(width: 12)

                            ZStack(alignment: .bottomTrailing) {
                                FullBleedPhoto(image: photoAt(photos, index: idx))
                                    .frame(width: 166, height: 124)
                                    .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                                            .stroke(Color.white.opacity(0.14), lineWidth: 0.7)
                                    )

                                if idx == 2 {
                                    let stamp = itemAt(photos, index: 2)?.shortDateText ?? "26 12 19"
                                    Text(stamp)
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundStyle(Color(hex: "#FF632B"))
                                        .shadow(color: Color(hex: "#FF3B00").opacity(0.85), radius: 3)
                                        .padding(.trailing, 7)
                                        .padding(.bottom, 5)
                                }
                            }

                            Text("SAFETY FILM · 5063")
                                .font(.system(size: 5.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(Color(hex: "#DF9C4D").opacity(0.88))
                                .rotationEffect(.degrees(90))
                                .fixedSize()
                                .frame(width: 12)
                        }
                    }
                }
                .frame(width: 242, height: 480)
            }
        }
    }

    private var sprocketColumn: some View {
        VStack(spacing: 11) {
            ForEach(0..<19, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .fill(Color(hex: "#FFF6F2"))
                    .frame(width: 11, height: 14)
            }
        }
    }
}

// MARK: - Template 3: Japanese Shoujo Scrapbook Collage (360 x 480)

private struct ScrapbookCollageCanvas: View {
    let photos: [CollagePhotoItem]
    let title: String

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "#FFF6F9"), Color(hex: "#FFECF3")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            CollageGridLines(spacing: 14, color: Color(hex: "#F6CBD9").opacity(0.55))

            shoujoPolaroid(
                image: photoAt(photos, index: 0),
                caption: itemAt(photos, index: 0)?.caption ?? "",
                date: itemAt(photos, index: 0)?.dateText ?? "",
                isSakura: true,
                width: 144
            )
            .rotationEffect(.degrees(-3.5))
            .position(x: 92, y: 138)

            shoujoPolaroid(
                image: photoAt(photos, index: 1),
                caption: itemAt(photos, index: 1)?.caption ?? "",
                date: itemAt(photos, index: 1)?.dateText ?? "",
                isSakura: false,
                width: 144
            )
            .rotationEffect(.degrees(3.2))
            .position(x: 270, y: 146)

            shoujoPolaroid(
                image: photoAt(photos, index: 2),
                caption: itemAt(photos, index: 2)?.caption ?? "",
                date: itemAt(photos, index: 2)?.dateText ?? "",
                isSakura: true,
                width: 140
            )
            .rotationEffect(.degrees(2.4))
            .position(x: 90, y: 368)

            shoujoPolaroid(
                image: photoAt(photos, index: 3),
                caption: itemAt(photos, index: 3)?.caption ?? "",
                date: itemAt(photos, index: 3)?.dateText ?? "",
                isSakura: false,
                width: 140
            )
            .rotationEffect(.degrees(-2.6))
            .position(x: 270, y: 374)

            Image("tape_blue")
                .resizable()
                .scaledToFit()
                .frame(width: 56)
                .rotationEffect(.degrees(-34))
                .position(x: 34, y: 48)

            Image("tape_yellow")
                .resizable()
                .scaledToFit()
                .frame(width: 56)
                .rotationEffect(.degrees(32))
                .position(x: 326, y: 56)

            scrapbookTicketStub
                .rotationEffect(.degrees(-4))
                .position(x: 184, y: 266)

            Image("sticker_sakura")
                .resizable().scaledToFit()
                .frame(width: 34)
                .position(x: 182, y: 86)

            Image("sticker_shinkansen")
                .resizable().scaledToFit()
                .frame(width: 56)
                .rotationEffect(.degrees(-6))
                .position(x: 184, y: 128)

            Image("stamp_postmark_japan2026")
                .resizable().scaledToFit()
                .frame(width: 40)
                .opacity(0.86)
                .position(x: 182, y: 178)

            Image("sticker_fuji")
                .resizable().scaledToFit()
                .frame(width: 42)
                .position(x: 112, y: 234)

            Image("sticker_torii")
                .resizable().scaledToFit()
                .frame(width: 36)
                .position(x: 256, y: 240)

            Image("sticker_cat_travel")
                .resizable().scaledToFit()
                .frame(height: 64)
                .shadow(color: Color.black.opacity(0.12), radius: 3, y: 2)
                .position(x: 182, y: 374)

            Image("sticker_onigiri")
                .resizable().scaledToFit()
                .frame(width: 32)
                .position(x: 172, y: 434)

            Image("sticker_taiyaki")
                .resizable().scaledToFit()
                .frame(width: 34)
                .position(x: 210, y: 438)

            ZStack {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: "#FF78A4"), Color(hex: "#FF5C8D")],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: 196, height: 26)
                    .shadow(color: Color(hex: "#FF5C8D").opacity(0.28), radius: 4, y: 2)
                Text(title)
                    .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .padding(.horizontal, 12)
            }
            .position(x: 180, y: 28)
        }
    }

    private func shoujoPolaroid(image: UIImage?, caption: String, date: String, isSakura: Bool, width: CGFloat) -> some View {
        let height = width / (864.0 / 1152.0)
        let holeX: CGFloat = 0.1192 * width
        let holeY: CGFloat = 0.0998 * height
        let holeW: CGFloat = (isSakura ? 0.7743 : 0.7627) * width
        let holeH: CGFloat = (isSakura ? 0.6293 : 0.6536) * height
        let captionY: CGFloat = (isSakura ? 0.835 : 0.855) * height

        return ZStack(alignment: .topLeading) {
            FullBleedPhoto(image: image)
                .frame(width: holeW + 2, height: holeH + 2)
                .clipped()
                .offset(x: holeX - 1, y: holeY - 1)

            Image(isSakura ? "home_frame_sakura_ribbon" : "home_frame_sky_pastel")
                .resizable()
                .scaledToFit()
                .frame(width: width, height: height)

            VStack(spacing: 1) {
                if !caption.isEmpty {
                    Text(caption)
                        .font(.system(size: 7.5, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: "#7A4858"))
                        .lineLimit(1)
                }
                if !date.isEmpty {
                    Text(date)
                        .font(.system(size: 6, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color(hex: "#B58393"))
                        .lineLimit(1)
                }
            }
            .frame(width: holeW)
            .position(x: width / 2, y: captionY)
        }
        .frame(width: width, height: height)
        .shadow(color: Color(hex: "#D67A98").opacity(0.24), radius: 5, y: 3)
    }

    private var scrapbookTicketStub: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(hex: "#FFF9EE"))
                .frame(width: 118, height: 64)
                .shadow(color: Color.black.opacity(0.14), radius: 5, y: 3)
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .stroke(Color(hex: "#DFC39B"), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                .frame(width: 108, height: 54)
            VStack(spacing: 3) {
                Text(title)
                    .font(.system(size: 9.5, weight: .heavy, design: .serif))
                    .foregroundStyle(Color(hex: "#6B523B"))
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                Text(photos.first?.dateText ?? "2026.12")
                    .font(.system(size: 7.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Color(hex: "#9B8068"))
            }
        }
    }
}

// MARK: - Template 4: Cinema Triptych (360 x 480)

private struct CinemaTriptychCollageCanvas: View {
    let photos: [CollagePhotoItem]
    let title: String
    let subtitle: String
    let line1: String
    let line2: String
    let line3: String
    let watermark: String

    var body: some View {
        let lines = [line1, line2, line3]
        ZStack {
            Color(hex: "#121214")

            VStack(spacing: 0) {
                VStack(spacing: 2) {
                    Text(title)
                        .font(.system(size: 13.5, weight: .medium, design: .serif))
                        .foregroundStyle(Color(hex: "#F5EFE6"))
                        .tracking(2.5)
                        .lineLimit(1)
                    Text(subtitle.uppercased())
                        .font(.system(size: 6.5, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.45))
                        .tracking(1.6)
                        .lineLimit(1)
                }
                .padding(.top, 12)
                .padding(.bottom, 10)

                VStack(spacing: 0) {
                    ForEach(0..<3, id: \.self) { idx in
                        FullBleedPhoto(
                            image: photoAt(photos, index: idx),
                            fallbackColors: [Color(hex: "#2A2B30"), Color(hex: "#1C1D21")]
                        )
                        .frame(width: 360, height: 114)
                        .clipped()

                        Text(lines[idx])
                            .font(.system(size: 9.5, weight: .regular, design: .serif))
                            .foregroundStyle(Color(hex: "#EFE7DC").opacity(0.92))
                            .tracking(0.8)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .padding(.horizontal, 14)
                            .frame(height: 24)
                    }
                }

                Spacer(minLength: 2)

                Text(watermark)
                    .font(.system(size: 7, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.38))
                    .tracking(1.2)
                    .padding(.bottom, 7)
            }
        }
    }
}

// MARK: - Template 5: Travel Magazine Cover (360 x 480)

private struct MagazineCoverCollageCanvas: View {
    let photos: [CollagePhotoItem]
    let title: String
    let subtitle: String
    let watermark: String

    private var locationTags: [String] {
        var unique: [String] = []
        for p in photos where !p.placeName.isEmpty {
            let clean = p.placeName
            if !unique.contains(clean) { unique.append(clean) }
            if unique.count == 3 { break }
        }
        if unique.isEmpty {
            return ["KYOTO", "FUJI", "KAMAKURA"]
        }
        return unique
    }

    var body: some View {
        ZStack {
            FullBleedPhoto(image: photoAt(photos, index: 0))
                .frame(width: 360, height: 480)
                .clipped()

            VStack(spacing: 0) {
                LinearGradient(
                    colors: [Color.black.opacity(0.45), Color.black.opacity(0.08), Color.clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 150)
                Spacer()
                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.22), Color.black.opacity(0.55)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 190)
            }

            VStack(spacing: 0) {
                VStack(spacing: 6) {
                    Text(title)
                        .font(.system(size: 29, weight: .bold, design: .serif))
                        .foregroundStyle(.white)
                        .tracking(3)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .shadow(color: Color.black.opacity(0.35), radius: 6, y: 2)

                    Rectangle()
                        .fill(Color.white.opacity(0.65))
                        .frame(width: 190, height: 0.8)

                    Text(subtitle.uppercased())
                        .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.9))
                        .tracking(2.2)
                        .lineLimit(1)
                }
                .padding(.top, 28)
                .padding(.horizontal, 18)

                Spacer()

                HStack(alignment: .bottom, spacing: 8) {
                    miniPolaroid
                        .rotationEffect(.degrees(-5))

                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(locationTags, id: \.self) { tag in
                            Text(tag)
                                .font(.system(size: 9, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Color.white.opacity(0.24)))
                                .overlay(Capsule().stroke(Color.white.opacity(0.65), lineWidth: 0.8))
                        }

                        Text(watermark)
                            .font(.system(size: 7.5, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.85))
                            .lineLimit(1)
                            .padding(.top, 4)
                    }
                    .padding(.bottom, 6)

                    Spacer(minLength: 2)

                    Image("sticker_cat_travel")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 102)
                        .shadow(color: Color.black.opacity(0.35), radius: 6, y: 3)
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 16)
            }
        }
    }

    private var miniPolaroid: some View {
        let w: CGFloat = 104
        let h: CGFloat = w / (864.0 / 1152.0)
        return ZStack(alignment: .topLeading) {
            FullBleedPhoto(image: photoAt(photos, index: 1))
                .frame(width: w * 0.7743 + 2, height: h * 0.6293 + 2)
                .clipped()
                .offset(x: w * 0.1192 - 1, y: h * 0.0998 - 1)

            Image("home_frame_sakura_ribbon")
                .resizable()
                .scaledToFit()
                .frame(width: w, height: h)

            if let cap = itemAt(photos, index: 1)?.caption, !cap.isEmpty {
                Text(cap)
                    .font(.system(size: 6.5, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(hex: "#7A4858"))
                    .lineLimit(1)
                    .frame(width: w * 0.76)
                    .position(x: w / 2, y: h * 0.84)
            }
        }
        .frame(width: w, height: h)
        .shadow(color: Color.black.opacity(0.32), radius: 6, y: 3)
    }
}

// MARK: - Template 6: Travel Postcard (360 x 480)

private struct PostcardCollageCanvas: View {
    let photos: [CollagePhotoItem]
    let note: String
    let headerLabel: String
    let watermark: String

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "#FFF3F6"), Color(hex: "#FFE7EE")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(spacing: 0) {
                ZStack {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(Color(hex: "#F7B7CA"), style: StrokeStyle(lineWidth: 2.2, dash: [4, 3]))
                    FullBleedPhoto(image: photoAt(photos, index: 0))
                        .padding(5)
                }
                .frame(width: 298, height: 266)
                .padding(.top, 18)

                HStack {
                    Spacer()
                    Text(headerLabel)
                        .font(.system(size: 8.5, weight: .semibold, design: .serif))
                        .foregroundStyle(Color(hex: "#C7A3AE"))
                        .tracking(1.8)
                }
                .padding(.horizontal, 20)
                .padding(.top, 9)

                HStack(alignment: .bottom, spacing: 8) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(note)
                            .font(.system(size: 11.5, weight: .regular, design: .serif))
                            .foregroundStyle(Color(hex: "#6B525A"))
                            .lineSpacing(5)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: 170, alignment: .leading)

                        Spacer(minLength: 4)

                        Text(watermark)
                            .font(.system(size: 7.5, weight: .medium, design: .rounded))
                            .foregroundStyle(Color(hex: "#BA9DA6"))
                    }
                    .padding(.top, 6)

                    Spacer(minLength: 0)

                    ZStack(alignment: .bottomLeading) {
                        VStack(spacing: 2) {
                            Image("sticker_cat_travel")
                                .resizable()
                                .scaledToFit()
                                .frame(height: 54)
                            Text("日本旅 84")
                                .font(.system(size: 6.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(Color(hex: "#9E6A78"))
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(Color(hex: "#FFF9FB"))
                        .overlay(
                            Rectangle()
                                .stroke(Color(hex: "#F2B6C8"), style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                        )
                        .padding(.leading, 26)

                        Image("stamp_postmark_japan2026")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 52, height: 52)
                            .rotationEffect(.degrees(-12))
                            .opacity(0.84)
                            .offset(x: -4, y: 6)
                    }
                    .padding(.bottom, 6)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
            }
            .frame(width: 330, height: 450)
            .background(Color(hex: "#FFFEFC"))
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .shadow(color: Color(hex: "#B57388").opacity(0.22), radius: 12, y: 5)
        }
    }
}

// MARK: - Subtle Grid Background Helper

private struct CollageGridLines: View {
    let spacing: CGFloat
    let color: Color

    var body: some View {
        Canvas { context, size in
            var path = Path()
            var x: CGFloat = 0
            while x <= size.width {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
                x += spacing
            }
            var y: CGFloat = 0
            while y <= size.height {
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
                y += spacing
            }
            context.stroke(path, with: .color(color), lineWidth: 0.7)
        }
    }
}
