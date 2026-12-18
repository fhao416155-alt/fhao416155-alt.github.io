import SwiftUI

struct JapanMapCanvas: View {
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var store: LocalStore
    var interactive: Bool = true
    var onSelect: ((String) -> Void)?

    @State private var shapes: [PrefectureShape] = []
    @State private var zoom: CGFloat = 1
    @State private var pan: CGSize = .zero
    @State private var gestureZoom: CGFloat?
    @State private var gesturePan: CGSize?

    var body: some View {
        GeometryReader { geo in
            let viewport = MapViewport(viewSize: geo.size, zoom: interactive ? zoom : 1, pan: interactive ? pan : .zero)
            ZStack {
                if shapes.isEmpty {
                    fallbackGrid
                } else {
                    Canvas { context, size in
                        let live = MapViewport(viewSize: size, zoom: interactive ? zoom : 1, pan: interactive ? pan : .zero)
                        let inset = SVGMapParser.okinawaInset.applying(live.transform)
                        let insetPath = Path(roundedRect: inset, cornerRadius: 14)
                        context.stroke(
                            insetPath,
                            with: .color(theme.palette.mapStroke),
                            style: StrokeStyle(lineWidth: 1.2, dash: [5, 4])
                        )
                        for shape in shapes {
                            let path = shape.path.applying(live.transform)
                            let visited = store.visitedPrefectureCodes.contains(shape.id)
                            let fill = visited ? theme.palette.mapVisitedPrimary.opacity(0.92) : theme.palette.mapUnvisited
                            context.fill(path, with: .color(fill))
                            context.stroke(path, with: .color(theme.palette.mapStroke), lineWidth: visited ? 1.3 : 0.7)
                        }
                    }
                    ForEach(shapes.filter { store.visitedPrefectureCodes.contains($0.id) }) { shape in
                        let center = viewport.viewPoint(
                            from: CGPoint(x: shape.boundingBox.midX, y: shape.boundingBox.midY)
                        )
                        StickerGlyph(name: stampAsset(for: shape.id))
                            .frame(width: 18 * (interactive ? zoom : 1), height: 18 * (interactive ? zoom : 1))
                            .position(center)
                            .allowsHitTesting(false)
                    }
                }
            }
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
                }
            }
    }

    private func stampAsset(for code: String) -> String {
        if PrefectureCatalog.prefecture(code: code)?.region == .kanto {
            return StickerCatalog.goldStamp
        }
        return StickerCatalog.pinkStamp
    }

    private var fallbackGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 6)
        return LazyVGrid(columns: columns, spacing: 4) {
            ForEach(PrefectureCatalog.all) { prefecture in
                let visited = store.visitedPrefectureCodes.contains(prefecture.code)
                Text(prefecture.shortName)
                    .font(.system(size: 9, weight: .bold, design: .rounded))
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
    }
}

struct JapanMapScreen: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    var openCat: () -> Void

    @State private var selectedCode: String?

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text(L10n.mapTitle)
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textTitle)
                Spacer()
                Text(L10n.mapCount(store.visitedPrefectureCodes.count))
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(theme.palette.primaryButtonBottom))
            }
            hero
            mapCard
            souvenirRow
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.map")
        .sheet(item: selectedBinding) { box in
            PrefectureDetailSheet(code: box.code)
        }
    }

    private var selectedBinding: Binding<PrefectureCodeBox?> {
        Binding(
            get: { selectedCode.map(PrefectureCodeBox.init) },
            set: { selectedCode = $0?.code }
        )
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
        .padding(8)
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
                                .fill(theme.isCustomPhoto ? Color.white.opacity(0.55) : theme.palette.cardBgSecondary)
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

    var body: some View {
        let prefecture = PrefectureCatalog.prefecture(code: code)
        let photos = store.entries.filter { $0.prefectureCode == code }
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let prefecture {
                        Text(prefecture.localizedName)
                            .font(.system(size: 28, weight: .heavy, design: .rounded))
                            .foregroundStyle(theme.palette.textTitle)
                        Text(prefecture.localizedSouvenir)
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(theme.palette.textSecondary)
                        if let asset = prefecture.souvenirAsset {
                            StickerGlyph(name: asset).frame(width: 96, height: 96)
                        }
                        Text(L10n.photoCount(photos.count))
                            .foregroundStyle(theme.palette.textSecondary)
                    }
                    ForEach(photos) { entry in
                        HStack {
                            EntryPhoto(entry: entry)
                                .frame(width: 72, height: 72)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            VStack(alignment: .leading) {
                                Text(entry.placeLine)
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                    .foregroundStyle(theme.palette.textPrimary)
                                Text(EXIFDate.dayString(entry.captureDate))
                                    .font(.system(size: 12, design: .rounded))
                                    .foregroundStyle(theme.palette.textSecondary)
                            }
                            Spacer()
                        }
                    }
                    if !store.wishlist.contains(where: { $0.prefectureCode == code }) {
                        Button(L10n.wishlistAdd) {
                            store.addWishlist(
                                WishlistItem(
                                    id: UUID(),
                                    prefectureCode: code,
                                    spotName: "",
                                    note: "",
                                    createdAt: Date(),
                                    isVisited: false,
                                    completedAt: nil,
                                    completedEntryID: nil,
                                    isDemo: false
                                )
                            )
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(theme.palette.primaryButtonBottom)
                    }
                }
                .padding(20)
            }
            .background(theme.palette.bgTop.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.commonClose) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
