import SwiftUI

struct JapanMapCanvas: View {
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var language: AppLanguage
    var interactive: Bool = true
    var onSelect: ((String) -> Void)?

    @State private var shapes: [PrefectureShape] = []
    @State private var zoom: CGFloat = 1
    @State private var pan: CGSize = .zero
    @State private var gestureZoom: CGFloat?
    @State private var gesturePan: CGSize?

    /// Prefectures whose local item is collected (photo or location visit), shared with the item row.
    private var collectedCodes: Set<String> {
        store.collectedItemPrefectureCodes
    }

    var body: some View {
        GeometryReader { geo in
            let viewport = MapViewport(viewSize: geo.size, zoom: interactive ? zoom : 1, pan: interactive ? pan : .zero)
            ZStack {
                if shapes.isEmpty {
                    fallbackGrid
                } else {
                    // Use the same explicit viewport as the stamps, labels and hit testing.
                    PrefectureBaseMap(shapes: shapes, viewport: viewport, interactive: interactive)
                    // Collected local items, drawn as small stickers at each prefecture's label point.
                    ForEach(shapes.filter { collectedCodes.contains($0.id) && MapItemMarker.asset(for: $0.id) != nil }) { shape in
                        let center = viewport.viewPoint(from: MapItemMarker.anchor(for: shape))
                        let side = MapItemMarker.side(for: shape, viewport: viewport)
                        MapItemMarkerView(asset: MapItemMarker.asset(for: shape.id) ?? "", side: side)
                            .position(center)
                            .allowsHitTesting(false)
                            .accessibilityElement(children: .ignore)
                            .accessibilityIdentifier("map.item.\(shape.id)")
                    }
                    if interactive {
                        let _ = language.effective
                        PrefectureMapLabelLayer(shapes: shapes, viewport: viewport, itemCodes: collectedCodes)
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .overlay {
                if interactive {
                    Color.clear
                        .contentShape(Rectangle())
                        .gesture(dragGesture(in: geo.size))
                        .simultaneousGesture(magnification)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if interactive {
                    VStack(spacing: 8) {
                        zoomButton("+", delta: 0.35)
                        zoomButton("−", delta: -0.35)
                    }
                    .padding(10)
                }
            }
        }
        .task {
            if shapes.isEmpty {
                shapes = SVGMapParser.load()
            }
        }
    }

    private var magnification: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                if gestureZoom == nil { gestureZoom = zoom }
                zoom = min(5, max(1, (gestureZoom ?? 1) * value))
            }
            .onEnded { _ in
                gestureZoom = nil
            }
    }

    private func dragGesture(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let distance = hypot(value.translation.width, value.translation.height)
                guard distance > 8 else { return }
                if gesturePan == nil { gesturePan = pan }
                pan = CGSize(
                    width: (gesturePan?.width ?? 0) + value.translation.width,
                    height: (gesturePan?.height ?? 0) + value.translation.height
                )
            }
            .onEnded { value in
                let distance = hypot(value.translation.width, value.translation.height)
                gesturePan = nil
                guard distance < 8 else { return }
                let viewport = MapViewport(viewSize: size, zoom: zoom, pan: pan)
                let point = viewport.viewBoxPoint(from: value.location)
                if let hit = shapes.last(where: { $0.path.contains(point) }) {
                    onSelect?(hit.id)
                } else if SVGMapParser.okinawaInset.contains(point) {
                    onSelect?("JP-47")
                }
            }
    }

    private var fallbackGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 6)
        return LazyVGrid(columns: columns, spacing: 4) {
            ForEach(PrefectureCatalog.all) { prefecture in
                let visited = store.collectedItemPrefectureCodes.contains(prefecture.code)
                Text(prefecture.shortName)
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.horizontal, 1)
                    .foregroundStyle(visited ? Color.white : theme.palette.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 22)
                    .background(
                        RoundedRectangle(cornerRadius: 4)
                            .fill(visited ? theme.palette.mapVisitedPrimary : theme.palette.mapUnvisited)
                    )
                    .onTapGesture { onSelect?(prefecture.code) }
            }
        }
    }

    private func zoomButton(_ title: String, delta: CGFloat) -> some View {
        Button {
            zoom = min(5, max(1, zoom + delta))
        } label: {
            Text(title)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(theme.palette.textPrimary)
                .frame(width: 32, height: 32)
                .background(RoundedRectangle(cornerRadius: 8).fill(theme.palette.cardBg))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.palette.cardBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(delta > 0 ? "map.zoomIn" : "map.zoomOut")
    }
}

private struct TransformedMapPath: Shape {
    let source: Path
    let transform: CGAffineTransform

    func path(in rect: CGRect) -> Path {
        source.applying(transform)
    }
}

private struct PrefectureBaseMap: View {
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var language: AppLanguage
    let shapes: [PrefectureShape]
    let viewport: MapViewport
    let interactive: Bool

    var body: some View {
        let _ = language.effective
        let inset = SVGMapParser.okinawaInset.applying(viewport.transform)
        let corner = min(14, max(4, inset.width * 0.12))
        let insetPath = TransformedMapPath(source: Path(roundedRect: inset, cornerRadius: corner), transform: .identity)
        ZStack(alignment: .topLeading) {
            insetPath.fill(theme.palette.cardBgSecondary.opacity(0.28))
            insetPath.stroke(
                theme.palette.mapStroke,
                style: StrokeStyle(lineWidth: interactive ? 1.2 : 0.9, dash: interactive ? [5, 4] : [3, 2.5])
            )
            if interactive && viewport.zoom < PrefectureMapLabels.threshold - 0.001 {
                let okinawaLabel = PrefectureCatalog.prefecture(code: "JP-47")?.shortName
                    ?? AppLanguage.pick(zh: "冲绳", en: "Okinawa", ja: "沖縄")
                let fontSize = min(14, max(10, inset.width * 0.13))
                Text(okinawaLabel)
                    .font(.system(size: fontSize, weight: .bold, design: .rounded))
                    .foregroundColor(theme.palette.textSecondary)
                    .fixedSize()
                    .offset(
                        x: inset.minX + max(6, inset.width * 0.08),
                        y: inset.minY + max(5, inset.height * 0.07)
                    )
                    .frame(width: viewport.viewSize.width, height: viewport.viewSize.height, alignment: .topLeading)
            }
            ForEach(shapes) { shape in
                let path = TransformedMapPath(source: shape.path, transform: viewport.transform)
                let visited = store.collectedItemPrefectureCodes.contains(shape.id)
                let fill = visited ? theme.palette.mapVisitedPrimary.opacity(0.92) : theme.palette.mapUnvisited
                let baseLine: CGFloat = shape.id == "JP-47" ? 1.0 : 0.7
                path.fill(fill)
                path.stroke(theme.palette.mapStroke, lineWidth: visited ? 1.35 : baseLine)
            }
        }
        .frame(width: viewport.viewSize.width, height: viewport.viewSize.height, alignment: .topLeading)
        .accessibilityHidden(true)
    }
}

struct JapanMapScreen: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    var openCat: () -> Void

    @State private var selectedCode: String?
    @State private var showStampBook = false

    var body: some View {
        VStack(spacing: 12) {
            if language.effective == .en {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        mapTitleLabel
                            .fixedSize(horizontal: true, vertical: false)
                        Spacer(minLength: 4)
                        mapStampButton
                            .fixedSize(horizontal: true, vertical: false)
                        mapCountBadge
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        mapTitleLabel
                        HStack(spacing: 8) {
                            mapStampButton
                            Spacer(minLength: 4)
                            mapCountBadge
                        }
                    }
                }
            } else {
                HStack(spacing: 8) {
                    ViewThatFits(in: .horizontal) {
                        compactMapTitle(size: 22)
                            .fixedSize(horizontal: true, vertical: false)
                        compactMapTitle(size: 20)
                            .fixedSize(horizontal: true, vertical: false)
                        compactMapTitle(size: 18)
                            .fixedSize(horizontal: true, vertical: false)
                        compactMapTitle(size: 16)
                            .fixedSize(horizontal: true, vertical: false)
                        compactMapTitle(size: 15)
                    }
                    Spacer(minLength: 4)
                    Button {
                        showStampBook = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "seal.fill")
                                .font(.system(size: 11.5, weight: .bold))
                            Text(L10n.spotsBookTitle)
                                .font(.system(size: 12, weight: .heavy, design: .rounded))
                                .lineLimit(1)
                        }
                        .foregroundStyle(theme.palette.textTitle)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(
                            Capsule().fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg)
                        )
                        .overlay(Capsule().stroke(theme.palette.primaryButtonBottom.opacity(0.55), lineWidth: 1.2))
                    }
                    .buttonStyle(.plain)
                    .fixedSize(horizontal: true, vertical: false)
                    .accessibilityIdentifier("map.stampBook")

                    Text(L10n.mapCount(store.collectedItemPrefectureCodes.count))
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(theme.palette.primaryButtonBottom))
                        .fixedSize(horizontal: true, vertical: false)
                }
            }
            hero
            mapCard
            souvenirRow
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.map")
        .sheet(item: selectedBinding) { box in
            PrefectureDetailSheet(code: box.code)
                .environmentObject(store)
                .environmentObject(theme)
                .environmentObject(language)
        }
        .sheet(isPresented: $showStampBook) {
            SpotStampBookView()
                .environmentObject(store)
                .environmentObject(theme)
                .environmentObject(language)
        }
    }

    private var selectedBinding: Binding<PrefectureCodeBox?> {
        Binding(
            get: { selectedCode.map(PrefectureCodeBox.init) },
            set: { selectedCode = $0?.code }
        )
    }

    private var mapTitleLabel: some View {
        Text(L10n.mapTitle)
            .font(.system(size: 22, weight: .heavy, design: .rounded))
            .foregroundStyle(theme.palette.isDark ? theme.palette.textTitle : CuteDecorKind.current(theme).ink)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .modifier(CutePageTitle(enabled: !theme.palette.isDark))
    }

    private func compactMapTitle(size: CGFloat) -> some View {
        let kind = CuteDecorKind.current(theme)
        return Text(L10n.mapTitle)
            .font(.system(size: size, weight: .heavy, design: .rounded))
            .foregroundStyle(theme.palette.isDark ? theme.palette.textTitle : kind.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .padding(.horizontal, theme.palette.isDark ? 0 : 16)
            .padding(.vertical, theme.palette.isDark ? 0 : 5)
            .background {
                if !theme.palette.isDark {
                    CuteCardDecoration(kind: kind, radius: 12, compact: true)
                        .shadow(color: Color.black.opacity(0.08), radius: 3, y: 1)
                }
            }
    }

    private var mapStampButton: some View {
        Button {
            showStampBook = true
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "seal.fill")
                    .font(.system(size: 11.5, weight: .bold))
                Text(L10n.spotsBookTitle)
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .lineLimit(1)
            }
            .foregroundStyle(theme.palette.textTitle)
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(
                Capsule().fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg)
            )
            .overlay(Capsule().stroke(theme.palette.primaryButtonBottom.opacity(0.55), lineWidth: 1.2))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("map.stampBook")

    }

    private var mapCountBadge: some View {
        Text(L10n.mapCount(store.collectedItemPrefectureCodes.count))
            .font(.system(size: 12.5, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(Capsule().fill(theme.palette.primaryButtonBottom))
    }

    private var hero: some View {
        HStack(spacing: 8) {
            CatMascotView(accessoryID: store.snapshot.companion.equippedAccessoryID)
                .frame(width: 74, height: 74)
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.mapBanner)
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.heroBannerTitle)
                Text(L10n.mapBannerSub)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(theme.palette.heroBannerSub)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [theme.palette.heroBannerTop, theme.palette.heroBannerBottom],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(theme.palette.heroBannerBorder, lineWidth: 1.4))
        )
    }

    private var mapCard: some View {
        JapanMapCanvas { code in
            selectedCode = code
        }
        .padding(2)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .themedCard()
    }

    private var souvenirRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L10n.mapSouvenirs)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textPrimary)
                Spacer()
                Button(L10n.mapSeeAll, action: openCat)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.palette.textTitle)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(collected) { item in
                        VStack(spacing: 4) {
                            StickerGlyph(name: item.asset)
                                .frame(width: 48, height: 48)
                            Text(item.name)
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(theme.palette.textSecondary)
                        }
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBgSecondary)
                        )
                    }
                }
            }
        }
        .padding(12)
        .themedCard()
    }

    private var collected: [CollectedSouvenir] {
        store.snapshot.companion.unlocks.compactMap { unlock in
            guard let prefecture = PrefectureCatalog.prefecture(code: unlock.prefectureCode) else { return nil }
            let asset = prefecture.souvenirAsset ?? StickerCatalog.pinkStamp
            return CollectedSouvenir(id: unlock.prefectureCode, asset: asset, name: prefecture.shortName)
        }
    }
}

private struct CollectedSouvenir: Identifiable {
    var id: String
    var asset: String
    var name: String
}

struct PrefectureCodeBox: Identifiable {
    var code: String
    var id: String { code }
}

struct PrefectureDetailSheet: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.dismiss) private var dismiss
    var code: String

    @State private var showLibrary = false
    @State private var isSavingPhoto = false
    @State private var saveFailed = false

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        let prefecture = PrefectureCatalog.prefecture(code: code)
        let photos = store.entries.filter { $0.prefectureCode == code }
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let prefecture {
                        headerCard(prefecture, photoCount: photos.count)
                    }

                    PrefectureSpotsSection(prefectureCode: code)

                    addButton

                    if saveFailed {
                        Text(L10n.prefectureAddFailed)
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(theme.palette.textSecondary)
                    }

                    if photos.isEmpty {
                        Text(L10n.prefectureNoPhotos)
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(theme.palette.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .themedCard()
                    } else {
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(photos) { entry in
                                VStack(alignment: .leading, spacing: 4) {
                                    Color.clear
                                        .aspectRatio(1, contentMode: .fit)
                                        .overlay { EntryPhoto(entry: entry) }
                                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .stroke(theme.palette.cardBorder, lineWidth: 1)
                                        )
                                    Text(entry.spotName.isEmpty ? entry.placeLine : entry.spotName)
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                        .foregroundStyle(theme.palette.textPrimary)
                                        .lineLimit(1)
                                    Text(EXIFDate.dayString(entry.captureDate))
                                        .font(.system(size: 11, design: .rounded))
                                        .foregroundStyle(theme.palette.textSecondary)
                                        .lineLimit(1)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // Sheet shows the same themed background image as every other page.
            .background {
                ZStack {
                    theme.palette.bgTop
                    AppCanvas()
                }
                .ignoresSafeArea()
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.commonClose) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .modifier(PrefectureSheetBackground(color: theme.palette.bgTop))
        .sheet(isPresented: $showLibrary) {
            LibraryPicker { data in
                showLibrary = false
                addPhoto(data: data)
            } onCancel: {
                showLibrary = false
            }
            .ignoresSafeArea()
        }
    }

    private func headerCard(_ prefecture: Prefecture, photoCount: Int) -> some View {
        HStack(spacing: 14) {
            if let asset = prefecture.souvenirAsset {
                StickerGlyph(name: asset)
                    .frame(width: 84, height: 84)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(prefecture.localizedName)
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textTitle)
                Text(prefecture.localizedSouvenir)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
                Text(L10n.photoCount(photoCount))
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(theme.palette.primaryButtonBottom))
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .themedCard()
    }

    private var addButton: some View {
        Button {
            saveFailed = false
            showLibrary = true
        } label: {
            HStack(spacing: 8) {
                if isSavingPhoto {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "photo.badge.plus")
                        .font(.system(size: 16, weight: .bold))
                }
                Text(L10n.wishlistAdd)
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(
                Capsule().fill(
                    LinearGradient(
                        colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            )
        }
        .buttonStyle(.plain)
        .disabled(isSavingPhoto)
        .accessibilityLabel(L10n.prefectureAddPhoto)
        .accessibilityIdentifier("prefecture.addPhoto")
    }

    /// Saves a library photo into this prefecture. The prefecture is the one whose page is open,
    /// regardless of the photo's own location; the automatic location matching used elsewhere is unchanged.
    private func addPhoto(data: Data) {
        guard let photo = PhotoImportService.makeImportedPhoto(data: data) else {
            saveFailed = true
            return
        }
        isSavingPhoto = true
        let image = PhotoImportService.downscaled(PhotoImportService.upright(photo.image), maxDimension: 2400)
        let entry = JournalEntry(
            id: UUID(),
            createdAt: Date(),
            updatedAt: Date(),
            photoRelativePath: "",
            compositedRelativePath: nil,
            captureDate: photo.metadata.dateTimeOriginal ?? Date(),
            latitude: photo.metadata.latitude,
            longitude: photo.metadata.longitude,
            prefectureCode: code,
            city: "",
            spotName: "",
            weather: .sunny,
            companions: [],
            moodTags: [],
            foodNotes: "",
            spotNotes: "",
            costJPY: nil,
            rating: 0,
            stickers: [],
            frameID: "frame_polaroid_cream",
            isFavorite: false,
            linkedTicketID: nil,
            isDemo: false
        )
        do {
            try store.addEntry(entry, original: image, composited: image)
            saveFailed = false
        } catch {
            saveFailed = true
        }
        isSavingPhoto = false
    }
}

/// Opaque sheet background across the full sheet width (iOS 16.4+).
/// Without it the system sheet background is see-through and only the content drew the paper colour.
private struct PrefectureSheetBackground: ViewModifier {
    var color: Color

    func body(content: Content) -> some View {
        if #available(iOS 16.4, *) {
            content.presentationBackground(color)
        } else {
            content
        }
    }
}
