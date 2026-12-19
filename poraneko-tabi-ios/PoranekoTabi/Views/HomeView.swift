import SwiftUI

enum HomeRoute: Hashable {
    case archive
    case tickets
    case wishlist
    case entry(UUID)
}

enum HomeSheet: String, Identifiable {
    case theme
    case notices
    case export
    case stampBook
    case reportCard
    var id: String { rawValue }
}

private struct HeaderIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1.0)
            .opacity(configuration.isPressed ? 0.78 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Vibrant Japanese anime shoujo Polaroid frame specs for the home collage desk.
private enum HomePolaroidFrameStyle {
    case sakuraRibbon
    case skyPastel

    var assetName: String {
        switch self {
        case .sakuraRibbon: return "home_frame_sakura_ribbon"
        case .skyPastel: return "home_frame_sky_pastel"
        }
    }

    /// Exact PNG aspect ratio (864 x 1152 = 3:4).
    var aspect: CGFloat { 864.0 / 1152.0 }

    /// Normalized transparent photo window rect measured from the PNG alpha mask.
    var holeX: CGFloat { 0.1192 }
    var holeY: CGFloat { 0.0998 }
    var holeW: CGFloat {
        switch self {
        case .sakuraRibbon: return 0.7743
        case .skyPastel: return 0.7627
        }
    }
    var holeH: CGFloat {
        switch self {
        case .sakuraRibbon: return 0.6293
        case .skyPastel: return 0.6536
        }
    }

    /// Vertical center of the built-in bottom Polaroid caption strip.
    var captionCenterY: CGFloat {
        switch self {
        case .sakuraRibbon: return 0.835
        case .skyPastel: return 0.855
        }
    }

    var placeholderColors: [Color] {
        switch self {
        case .sakuraRibbon: return [Color(hex: "#FFF0F6"), Color(hex: "#FFE3EE")]
        case .skyPastel: return [Color(hex: "#ECF8FF"), Color(hex: "#FFF0F7")]
        }
    }

    var accentColor: Color {
        switch self {
        case .sakuraRibbon: return Color(hex: "#FF5F96")
        case .skyPastel: return Color(hex: "#4FA8F5")
        }
    }
}

struct HomeView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    @Binding var showCapture: Bool
    var onOpenSheet: (HomeSheet) -> Void = { _ in }
    var switchTab: (AppTab) -> Void

    private var isDark: Bool { theme.palette.isDark }
    private var paperTopBg: Color { theme.palette.bgTop }
    private var paperCardBg: Color { theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg }
    private var paperInk: Color { theme.palette.textTitle }
    private var paperInkSoft: Color { theme.palette.textSecondary }
    private var paperBorder: Color { theme.isCustomPhoto ? theme.palette.frostCardBorder : theme.palette.cardBorder }
    private var accentTop: Color { theme.palette.primaryButtonTop }
    private var accentPrimary: Color { theme.palette.primaryButtonBottom }

    private var todayPrefix: String {
        let formatter = DateFormatter()
        formatter.locale = language.locale
        switch language.effective {
        case .zhHans:
            formatter.dateFormat = "M月d日 EEE"
        case .ja:
            formatter.dateFormat = "M月d日(EEE)"
        case .en:
            formatter.dateFormat = "MMM d, EEE"
        }
        return formatter.string(from: Date())
    }

    private func shortDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy.MM.dd"
        return formatter.string(from: date)
    }

    /// Up to 3 distinct entries for the collage desk: featured first, followed by the next two newest.
    private var collageEntries: [JournalEntry] {
        var result: [JournalEntry] = []
        if let featured = store.featuredEntry {
            result.append(featured)
        }
        for entry in store.entries where !result.contains(where: { $0.id == entry.id }) {
            result.append(entry)
            if result.count == 3 { break }
        }
        return result
    }

    var body: some View {
        NavigationStack {
            ZStack {
                NookaGridPaperBackground()
                    .ignoresSafeArea()
                    .allowsHitTesting(false)

                VStack(spacing: 0) {
                    header
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 10)
                        .background(
                            LinearGradient(
                                colors: [paperTopBg.opacity(0.86), paperTopBg.opacity(0.52), paperTopBg.opacity(0)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .ignoresSafeArea(edges: .top)
                        )
                        .zIndex(10)

                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 12) {
                            quickFeatureBar
                            stampBookQuickBanner
                            collageCanvas
                            footprintJournalCard
                            recentTicketsSection
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 4)
                        .padding(.bottom, 124)
                    }
                    .scrollContentBackground(.hidden)
                    .background(Color.clear)
                }
            }
            .navigationDestination(for: HomeRoute.self) { route in
                switch route {
                case .archive:
                    JournalArchiveView()
                case .tickets:
                    TicketFolderView()
                case .wishlist:
                    WishlistView()
                case .entry(let id):
                    EntryDetailView(entryID: id)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .toolbarBackground(.hidden, for: .navigationBar)
            .navigationBarHidden(true)
        }
        .ignoresSafeArea(edges: .bottom)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.home")
    }

    // MARK: - Top Journal Header

    private var header: some View {
        HStack(alignment: .center, spacing: 11) {
            CatAvatarView(size: 48)
                .overlay(
                    Circle()
                        .stroke(accentPrimary.opacity(0.65), lineWidth: 1.8)
                )
                .shadow(color: accentPrimary.opacity(0.22), radius: 5, y: 2)

            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.homeTitle)
                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                    .foregroundStyle(paperInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text("\(todayPrefix) · \(L10n.homeSubtitle)")
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(paperInkSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }

            Spacer(minLength: 4)

            headerButton("bell.fill") { onOpenSheet(.notices) }
                .accessibilityLabel(L10n.noticesTitle)
                .accessibilityIdentifier("home.notices")
        }
    }

    private func headerButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(isDark ? theme.palette.accentPink : accentPrimary)
                .frame(width: 40, height: 40)
                .background(
                    Circle()
                        .fill(paperCardBg.opacity(0.94))
                        .shadow(color: accentPrimary.opacity(0.18), radius: 5, y: 2)
                )
                .overlay(Circle().stroke(paperBorder, lineWidth: 1.3))
                .contentShape(Circle())
        }
        .buttonStyle(HeaderIconButtonStyle())
    }

    // MARK: - First-Screen Quick Feature Bar (Travel Collage & Travel Album)

    private var quickFeatureBar: some View {
        HStack(spacing: 10) {
            Button {
                onOpenSheet(.export)
            } label: {
                HStack(spacing: 9) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [accentTop, accentPrimary],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 34, height: 34)
                            .shadow(color: accentPrimary.opacity(0.32), radius: 4, y: 2)
                        Image(systemName: "sparkles.rectangle.stack.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 1.5) {
                        HStack(spacing: 3) {
                            Text(L10n.homeLongImage)
                                .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                                .foregroundStyle(paperInk)
                                .lineLimit(1)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 9.5, weight: .heavy))
                                .foregroundStyle(accentPrimary.opacity(0.85))
                        }
                        Text(L10n.homeQuickCollageSub)
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(paperInkSoft)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: isDark
                                    ? [paperCardBg.opacity(0.95), accentPrimary.opacity(0.18)]
                                    : [Color.white.opacity(0.96), accentPrimary.opacity(0.12)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .shadow(color: accentPrimary.opacity(0.14), radius: 7, y: 3)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(accentPrimary.opacity(isDark ? 0.45 : 0.34), lineWidth: 1.3)
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.quick.collage")

            NavigationLink(value: HomeRoute.archive) {
                HStack(spacing: 9) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: "#58B8FF"), Color(hex: "#3E8EF7")],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 34, height: 34)
                            .shadow(color: Color(hex: "#3E8EF7").opacity(0.28), radius: 4, y: 2)
                        Image(systemName: "photo.stack.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 1.5) {
                        HStack(spacing: 3) {
                            Text(L10n.homeQuickAlbumTitle)
                                .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                                .foregroundStyle(paperInk)
                                .lineLimit(1)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 9.5, weight: .heavy))
                                .foregroundStyle(Color(hex: "#3E8EF7").opacity(0.85))
                        }
                        Text(L10n.homeQuickAlbumSub(store.entries.count))
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(paperInkSoft)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: isDark
                                    ? [paperCardBg.opacity(0.95), Color(hex: "#3E8EF7").opacity(0.18)]
                                    : [Color.white.opacity(0.96), Color(hex: "#E6F4FF").opacity(0.92)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .shadow(color: Color(hex: "#3E8EF7").opacity(0.13), radius: 7, y: 3)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color(hex: "#6AB6FF").opacity(isDark ? 0.45 : 0.42), lineWidth: 1.3)
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.quick.album")
        }
    }

    // MARK: - Vibrant Anime Shoujo Nooka Collage Canvas

    private var stampBookQuickBanner: some View {
        Button {
            onOpenSheet(.stampBook)
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "#FFB347"), Color(hex: "#FF7B54")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 34, height: 34)
                        .shadow(color: Color(hex: "#FF7B54").opacity(0.28), radius: 4, y: 2)
                    Image(systemName: "seal.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 1.5) {
                    Text(L10n.spotsHomeEntryTitle)
                        .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(paperInk)
                        .lineLimit(1)
                    Text(L10n.spotsHomeEntrySub(store.totalCheckedInSpotsCount, SpotCatalog.all.count))
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(paperInkSoft)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundStyle(accentPrimary.opacity(0.85))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: isDark
                                ? [paperCardBg.opacity(0.95), Color(hex: "#FF9F43").opacity(0.16)]
                                : [Color.white.opacity(0.96), Color(hex: "#FFF1E0").opacity(0.9)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .shadow(color: accentPrimary.opacity(0.12), radius: 6, y: 3)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(paperBorder, lineWidth: 1.2)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.stampBook")
    }

    private var collageCanvas: some View {
        let entries = collageEntries
        let mainEntry = entries.indices.contains(0) ? entries[0] : nil
        let secondEntry = entries.indices.contains(1) ? entries[1] : nil
        let thirdEntry = entries.indices.contains(2) ? entries[2] : nil
        let latestTicket = store.tickets.first

        return Color.clear
            .aspectRatio(358.0 / 596.0, contentMode: .fit)
            .overlay {
                GeometryReader { geo in
                    let s = geo.size.width / 358.0

                    ZStack(alignment: .topLeading) {
                        // 1. Secondary Polaroid #2 (top-right, +3.5 deg, pastel sky strawberry frame)
                        collageSecondaryPolaroid(
                            entry: secondEntry,
                            style: .skyPastel,
                            width: 142 * s,
                            scale: s
                        )
                        .rotationEffect(.degrees(3.5))
                        .position(x: 283 * s, y: 120 * s)
                        .zIndex(2)

                        // Vibrant sky-blue washi tape on Polaroid #2
                        stickerAsset("tape_blue", width: 58 * s, height: 17 * s)
                            .rotationEffect(.degrees(-3))
                            .position(x: 283 * s, y: 25 * s)
                            .zIndex(3)

                        // 2. Secondary Polaroid #3 (mid-right, -3 deg, sakura ribbon frame)
                        collageSecondaryPolaroid(
                            entry: thirdEntry,
                            style: .sakuraRibbon,
                            width: 138 * s,
                            scale: s
                        )
                        .rotationEffect(.degrees(-3.0))
                        .position(x: 285 * s, y: 316 * s)
                        .zIndex(4)

                        // Vibrant mint-green washi tape on Polaroid #3 top-right corner
                        stickerAsset("tape_green", width: 52 * s, height: 15 * s)
                            .rotationEffect(.degrees(34))
                            .position(x: 342 * s, y: 232 * s)
                            .zIndex(5)

                        // 3. Main Polaroid "今天的一张" (left, -2.5 deg, sakura ribbon frame)
                        collageMainPolaroid(
                            entry: mainEntry,
                            style: .sakuraRibbon,
                            width: 200 * s,
                            scale: s
                        )
                        .rotationEffect(.degrees(-2.5))
                        .position(x: 104 * s, y: 166 * s)
                        .zIndex(6)

                        // Vibrant sakura-pink washi tape on Main Polaroid top-left corner
                        stickerAsset("tape_pink", width: 66 * s, height: 19 * s)
                            .rotationEffect(.degrees(-34))
                            .position(x: 22 * s, y: 46 * s)
                            .zIndex(7)

                        // Bright anime-shoujo "今天的一张" label tag above main Polaroid
                        todayTagBadge(scale: s)
                            .rotationEffect(.degrees(-2.2))
                            .position(x: 78 * s, y: 17 * s)
                            .zIndex(8)

                        // 4. Tilted Ticket Stub (bottom-left, -5.5 deg)
                        NavigationLink(value: HomeRoute.tickets) {
                            collageTicketView(ticket: latestTicket, width: 182 * s, scale: s)
                        }
                        .buttonStyle(.plain)
                        .rotationEffect(.degrees(-5.5))
                        .position(x: 98 * s, y: 396 * s)
                        .zIndex(5)

                        // 5. Vibrant Hand-drawn White-Border Stickers (zero caption or cat-foot overlap)
                        stickerAsset("sticker_sakura", width: 48 * s, height: 42 * s)
                            .rotationEffect(.degrees(-6))
                            .position(x: 198 * s, y: 24 * s)
                            .zIndex(9)

                        stickerAsset("sticker_fuji", width: 46 * s, height: 38 * s)
                            .rotationEffect(.degrees(4))
                            .position(x: 342 * s, y: 218 * s)
                            .zIndex(9)

                        stickerAsset("sticker_shinkansen", width: 72 * s, height: 40 * s)
                            .rotationEffect(.degrees(-8))
                            .position(x: 166 * s, y: 310 * s)
                            .zIndex(9)

                        stickerAsset("sticker_onigiri", width: 42 * s, height: 42 * s)
                            .rotationEffect(.degrees(5))
                            .position(x: 230 * s, y: 444 * s)
                            .zIndex(9)

                        stickerAsset("sticker_torii", width: 44 * s, height: 44 * s)
                            .rotationEffect(.degrees(-4))
                            .position(x: 28 * s, y: 502 * s)
                            .zIndex(9)

                        stickerAsset("sticker_taiyaki", width: 44 * s, height: 36 * s)
                            .rotationEffect(.degrees(6))
                            .position(x: 82 * s, y: 506 * s)
                            .zIndex(9)

                        stickerAsset("stamp_postmark_japan2026", width: 54 * s, height: 54 * s)
                            .opacity(0.8)
                            .rotationEffect(.degrees(-10))
                            .position(x: 188 * s, y: 498 * s)
                            .zIndex(3)

                        stickerAsset("sticker_cat_travel", width: 70 * s, height: 86 * s)
                            .rotationEffect(.degrees(2))
                            .position(x: 314 * s, y: 456 * s)
                            .zIndex(9)

                        // 6. Vibrant Sakura-Coral Circular Stamp Quick-Capture Button (28pt gap below cat's feet)
                        stampCaptureButton(scale: s)
                            .position(x: 312 * s, y: 558 * s)
                            .zIndex(12)
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                }
            }
    }

    private func todayTagBadge(scale s: CGFloat) -> some View {
        HStack(spacing: 4 * s) {
            Image(systemName: "sparkles")
                .font(.system(size: 10 * s, weight: .heavy))
                .foregroundStyle(Color(hex: "#FF5288"))
            Text(L10n.homeTodayPhoto)
                .font(.system(size: 11.5 * s, weight: .heavy, design: .rounded))
                .foregroundStyle(Color(hex: "#7A2D4F"))
                .lineLimit(1)
        }
        .padding(.horizontal, 11 * s)
        .padding(.vertical, 5 * s)
        .background(
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "#FFF6B8"), Color(hex: "#FFE0EC")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .shadow(color: Color(hex: "#FF7BA6").opacity(0.24), radius: 4, y: 2)
        )
        .overlay(
            Capsule()
                .stroke(Color(hex: "#FF8BB1"), style: StrokeStyle(lineWidth: 1.2, dash: [3.5, 2.2]))
        )
    }

    @ViewBuilder
    private func collageMainPolaroid(entry: JournalEntry?, style: HomePolaroidFrameStyle, width: CGFloat, scale s: CGFloat) -> some View {
        if let entry {
            NavigationLink(value: HomeRoute.entry(entry.id)) {
                animePolaroidCard(entry: entry, style: style, width: width, isLarge: true, scale: s)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.featured")
        } else {
            Button { showCapture = true } label: {
                animePolaroidCard(entry: nil, style: style, width: width, isLarge: true, scale: s)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.featured")
        }
    }

    @ViewBuilder
    private func collageSecondaryPolaroid(entry: JournalEntry?, style: HomePolaroidFrameStyle, width: CGFloat, scale s: CGFloat) -> some View {
        if let entry {
            NavigationLink(value: HomeRoute.entry(entry.id)) {
                animePolaroidCard(entry: entry, style: style, width: width, isLarge: false, scale: s)
            }
            .buttonStyle(.plain)
        } else {
            Button { showCapture = true } label: {
                animePolaroidCard(entry: nil, style: style, width: width, isLarge: false, scale: s)
            }
            .buttonStyle(.plain)
        }
    }

    /// Loads raw original photo first so it fills the illustrated anime frame window 100% edge-to-edge with zero white bars.
    private func bestRawPhoto(for entry: JournalEntry) -> UIImage? {
        if let raw = store.image(for: entry, composited: false) {
            return raw
        }
        if let flat = store.image(for: entry, composited: true) {
            return flat
        }
        return DemoData.bundledPhoto(for: entry)
    }

    /// Vibrant anime shoujo illustrated Polaroid card (used for both real photos and empty placeholders — zero plain white boxes).
    private func animePolaroidCard(
        entry: JournalEntry?,
        style: HomePolaroidFrameStyle,
        width: CGFloat,
        isLarge: Bool,
        scale s: CGFloat
    ) -> some View {
        let height = width / style.aspect
        let holeW = width * style.holeW
        let holeH = height * style.holeH
        let holeX = width * style.holeX
        let holeY = height * style.holeY

        return ZStack(alignment: .topLeading) {
            // 1. Photo or vibrant pastel placeholder filling the exact transparent window (100% scaledToFill, zero white bars!)
            Group {
                if let entry, let image = bestRawPhoto(for: entry) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: holeW, height: holeH)
                        .clipped()
                } else if let entry {
                    EntryPhoto(entry: entry)
                        .scaledToFill()
                        .frame(width: holeW, height: holeH)
                        .clipped()
                } else {
                    ZStack {
                        LinearGradient(
                            colors: style.placeholderColors,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        VStack(spacing: (isLarge ? 5 : 4) * s) {
                            if isLarge {
                                CatMascotView(accessoryID: nil)
                                    .frame(width: 72 * s, height: 72 * s)
                                Text(L10n.homeEmptyTitle)
                                    .font(.system(size: 11.5 * s, weight: .heavy, design: .rounded))
                                    .foregroundStyle(Color(hex: "#6E3550"))
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 6 * s)
                            } else {
                                Image(systemName: "camera.fill")
                                    .font(.system(size: 18 * s, weight: .bold))
                                    .foregroundStyle(style.accentColor)
                                Text(L10n.homePlaceholderPhoto)
                                    .font(.system(size: 9.5 * s, weight: .bold, design: .rounded))
                                    .foregroundStyle(Color(hex: "#7A435C"))
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 4 * s)
                            }
                        }
                    }
                    .frame(width: holeW, height: holeH)
                }
            }
            .offset(x: holeX, y: holeY)

            // 2. Illustrated anime shoujo Polaroid frame PNG overlaid cleanly over the photo window
            if UIImage(named: style.assetName) != nil {
                Image(style.assetName)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: width, height: height)
                    .allowsHitTesting(false)
            }

            // 3. Caption text positioned cleanly in the frame's built-in bottom Polaroid margin
            VStack(spacing: 1 * s) {
                if let entry {
                    Text(entry.placeLine.isEmpty ? L10n.homeTodayPhoto : entry.placeLine)
                        .font(.system(size: (isLarge ? 12.5 : 9.5) * s, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: "#5A2D42"))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                    Text(shortDate(entry.captureDate))
                        .font(.system(size: (isLarge ? 9.5 : 7.5) * s, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color(hex: "#9B677E"))
                        .lineLimit(1)
                } else {
                    Text(isLarge ? L10n.homeEmptyBody : L10n.tabCapture)
                        .font(.system(size: (isLarge ? 10 : 8.5) * s, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: "#8A4D68"))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }
            }
            .frame(width: width * 0.62)
            .position(x: width * 0.48, y: height * style.captionCenterY)
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 8 * s, style: .continuous))
        .shadow(color: Color(hex: "#E8719C").opacity(0.22), radius: (isLarge ? 10 : 7) * s, x: 1, y: (isLarge ? 5 : 3) * s)
    }

    private func collageTicketView(ticket: TicketStub?, width: CGFloat, scale s: CGFloat) -> some View {
        let style = ticket?.resolvedBorderStyle ?? .vintageRail
        return IllustratedTicketFrame(style: style) {
            if let ticket, let image = store.image(relativePath: ticket.photoRelativePath) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if let ticket {
                VStack(spacing: 4 * s) {
                    Text(ticket.title.isEmpty ? L10n.homeTickets : ticket.title)
                        .font(.system(size: 13.5 * s, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: "#5A2D42"))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Rectangle()
                        .fill(Color(hex: "#F2A5BE").opacity(0.8))
                        .frame(width: 78 * s, height: 1)
                    Text("\(L10n.homeTickets) · \(shortDate(ticket.date))")
                        .font(.system(size: 9.5 * s, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color(hex: "#9B677E"))
                        .lineLimit(1)
                }
                .padding(.horizontal, 8 * s)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(hex: "#FFF9F4"))
            } else {
                VStack(spacing: 4 * s) {
                    Image(systemName: "ticket.fill")
                        .font(.system(size: 16 * s, weight: .bold))
                        .foregroundStyle(Color(hex: "#FF7B9C"))
                    Text(L10n.homeEmptyTicket)
                        .font(.system(size: 10.5 * s, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: "#7A435C"))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .padding(.horizontal, 8 * s)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(hex: "#FFF8F5"))
            }
        } caption: {
            if let ticket, !ticket.subtitle.isEmpty {
                Text(ticket.subtitle)
                    .font(.system(size: 8.5 * s, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color(hex: "#7A435C"))
                    .lineLimit(1)
            } else {
                EmptyView()
            }
        }
        .frame(width: width)
    }

    private func stickerAsset(_ name: String, width: CGFloat, height: CGFloat) -> some View {
        Group {
            if UIImage(named: name) != nil {
                Image(name)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: width, height: height)
                    .shadow(color: Color(hex: "#D66892").opacity(0.18), radius: 3, y: 1.5)
            }
        }
        .allowsHitTesting(false)
    }

    private func stampCaptureButton(scale s: CGFloat) -> some View {
        Button {
            showCapture = true
        } label: {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [accentTop, accentPrimary],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .shadow(color: accentPrimary.opacity(0.38), radius: 8, y: 4)
                Circle()
                    .stroke(Color.white, lineWidth: 2.5)
                Circle()
                    .stroke(Color.white.opacity(0.72), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                    .padding(4.5 * s)
                VStack(spacing: 1 * s) {
                    Text(L10n.homeStampSnap)
                        .font(.system(size: 13 * s, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(L10n.homeStampNote)
                        .font(.system(size: 9.5 * s, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.95))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .padding(.horizontal, 4 * s)
            }
            .frame(width: 62 * s, height: 62 * s)
            .rotationEffect(.degrees(-6))
        }
        .buttonStyle(HeaderIconButtonStyle())
        .accessibilityLabel(L10n.tabCapture)
    }

    // MARK: - Japan 47 Prefectures Footprint Journal Card

    private var footprintJournalCard: some View {
        let visitedCodes = store.visitedPrefectureCodes
        let recentVisitedNames: [String] = {
            var seen: Set<String> = []
            var names: [String] = []
            for entry in store.entries {
                guard let code = entry.prefectureCode, !seen.contains(code),
                      let shortName = PrefectureCatalog.prefecture(code: code)?.shortName else { continue }
                seen.insert(code)
                names.append(shortName)
                if names.count == 3 { break }
            }
            return names
        }()
        let pendingWishlistCount = store.wishlist.filter { !$0.isVisited }.count
        let dotColors: [Color] = [
            Color(hex: "#FF5C8E"),
            Color(hex: "#FF9F43"),
            Color(hex: "#45C4B0")
        ]

        return VStack(alignment: .leading, spacing: 12) {
            // Card header: title + vibrant golden-coral count pill (never clips)
            HStack(alignment: .center, spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: "mappin.circle.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Color(hex: "#FF5588"))
                    Text(L10n.homeFootprintTitle)
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundStyle(paperInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }

                Spacer(minLength: 4)

                Button {
                    onOpenSheet(.reportCard)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "trophy.fill")
                            .font(.system(size: 10, weight: .bold))
                        Text(L10n.homeFootprintCount(visitedCodes.count))
                            .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .foregroundStyle(Color(hex: "#6B2E0E"))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(
                        Capsule().fill(
                            LinearGradient(
                                colors: [Color(hex: "#FFE169"), Color(hex: "#FFB347")],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                    )
                    .shadow(color: Color(hex: "#FFB347").opacity(0.3), radius: 4, y: 1.5)
                }
                .buttonStyle(.plain)
            }

            // Middle: Japan map on left, vibrant legend + candy pockets on right
            HStack(alignment: .top, spacing: 10) {
                Button {
                    switchTab(.map)
                } label: {
                    JapanMapCanvas(interactive: false)
                        .frame(height: 192)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 5) {
                        if recentVisitedNames.isEmpty {
                            legendDot(Color(hex: "#FF5C8E"), L10n.homeVisited)
                        } else {
                            ForEach(Array(recentVisitedNames.enumerated()), id: \.offset) { idx, name in
                                legendDot(dotColors[idx % dotColors.count], L10n.homeVisitedPlace(name))
                            }
                        }
                        legendDot(theme.palette.mapUnvisited, L10n.homeNotYet)
                    }
                    .padding(.bottom, 2)

                    // Candy-yellow Ticket pocket
                    NavigationLink(value: HomeRoute.tickets) {
                        pocketCard(
                            symbol: "ticket.fill",
                            iconColor: Color(hex: "#FF8C24"),
                            bgColor: isDark ? Color(hex: "#4A3C29") : Color(hex: "#FFF3CC"),
                            borderColor: Color(hex: "#FFCA62"),
                            tapeAsset: "tape_yellow",
                            title: L10n.homeTickets,
                            subtitle: L10n.homeTicketPocketSub(store.tickets.count)
                        )
                    }
                    .buttonStyle(.plain)

                    // Candy-sakura Wishlist pocket
                    NavigationLink(value: HomeRoute.wishlist) {
                        pocketCard(
                            symbol: "heart.fill",
                            iconColor: Color(hex: "#FF4E86"),
                            bgColor: isDark ? Color(hex: "#4A2E44") : Color(hex: "#FFE4F0"),
                            borderColor: Color(hex: "#FF9EC0"),
                            tapeAsset: "tape_pink",
                            title: L10n.homeWishlist,
                            subtitle: L10n.homeWishlistPocketSub(pendingWishlistCount)
                        )
                    }
                    .buttonStyle(.plain)
                }
                .frame(width: 132)
            }

            // Bottom action buttons: Long Image Export + Vibrant Sakura Archive button
            HStack(spacing: 10) {
                Button {
                    onOpenSheet(.export)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(Color(hex: "#2BB888"))
                        Text(L10n.homeLongImage)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(paperInk)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7.5)
                    .background(
                        Capsule()
                            .fill(isDark ? Color.white.opacity(0.08) : Color(hex: "#F2FCF8"))
                    )
                    .overlay(
                        Capsule()
                            .stroke(Color(hex: "#7AD9B9"), lineWidth: 1.2)
                    )
                }
                .buttonStyle(.plain)

                Spacer(minLength: 4)

                NavigationLink(value: HomeRoute.archive) {
                    HStack(spacing: 4) {
                        Text(L10n.homeArchive)
                            .lineLimit(1)
                        Image(systemName: "arrow.right")
                            .font(.system(size: 10.5, weight: .heavy))
                    }
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7.5)
                    .background(
                        Capsule().fill(
                            LinearGradient(
                                colors: [accentTop, accentPrimary],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                    )
                    .shadow(color: accentPrimary.opacity(0.32), radius: 5, y: 2)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 16)
        .padding(.bottom, 14)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(paperCardBg.opacity(0.95))
                .shadow(color: accentPrimary.opacity(0.14), radius: 12, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(paperBorder, lineWidth: 1.3)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(accentPrimary.opacity(isDark ? 0.42 : 0.48), style: StrokeStyle(lineWidth: 1.1, dash: [4, 3]))
                .padding(4)
        )
        .overlay(alignment: .top) {
            if UIImage(named: "tape_pink") != nil {
                Image("tape_pink")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 72, height: 22)
                    .rotationEffect(.degrees(-1.5))
                    .offset(y: -11)
                    .allowsHitTesting(false)
            }
        }
        .padding(.top, 8)
    }

    private func legendDot(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 9.5, height: 9.5)
                .overlay(Circle().stroke(Color.white.opacity(0.8), lineWidth: 0.8))
            Text(title)
                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                .foregroundStyle(paperInk)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    private func pocketCard(
        symbol: String,
        iconColor: Color,
        bgColor: Color,
        borderColor: Color,
        tapeAsset: String,
        title: String,
        subtitle: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(iconColor)
                Text(title)
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundStyle(paperInk)
                    .lineLimit(1)
            }
            Text(subtitle)
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .foregroundStyle(paperInkSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(bgColor)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(borderColor, lineWidth: 1.1)
        )
        .overlay(alignment: .topLeading) {
            if UIImage(named: tapeAsset) != nil {
                Image(tapeAsset)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 30, height: 10)
                    .rotationEffect(.degrees(-34))
                    .offset(x: -7, y: 1)
                    .allowsHitTesting(false)
            }
        }
    }

    // MARK: - Recent Tickets Strip

    private var recentTicketsSection: some View {
        let recent = Array(store.tickets.prefix(6))
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(L10n.homeRecentTickets)
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .foregroundStyle(paperInk)
                Spacer()
                NavigationLink(value: HomeRoute.tickets) {
                    Text(L10n.homeViewTickets)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(isDark ? theme.palette.accentPink : accentPrimary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 2)

            if recent.isEmpty {
                NavigationLink(value: HomeRoute.tickets) {
                    HStack(spacing: 10) {
                        Image(systemName: "ticket.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(accentPrimary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.homeEmptyTicket)
                                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                .foregroundStyle(paperInk)
                            Text(L10n.ticketCapture)
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(paperInkSoft)
                                .lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(accentPrimary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(paperCardBg.opacity(0.92))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(paperBorder, style: StrokeStyle(lineWidth: 1.3, dash: [5, 3]))
                    )
                }
                .buttonStyle(.plain)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(Array(recent.enumerated()), id: \.element.id) { idx, ticket in
                            NavigationLink(value: HomeRoute.tickets) {
                                collageTicketView(ticket: ticket, width: 164, scale: 0.92)
                                    .rotationEffect(.degrees(idx.isMultiple(of: 2) ? -2.0 : 2.2))
                                    .padding(.vertical, 8)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 4)
                }
            }
        }
        .padding(.top, 4)
    }
}

/// Theme-reactive Nooka grid-paper journal canvas (extends full screen including behind TabBar).
private struct NookaGridPaperBackground: View {
    @EnvironmentObject private var theme: ThemeManager

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if theme.isCustomPhoto {
                    if let image = theme.customBackgroundImage {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .blur(radius: theme.blurRadius)
                    } else if let name = theme.customPalette.backgroundAsset ?? theme.palette.backgroundAsset,
                              UIImage(named: name) != nil {
                        Image(name)
                            .resizable()
                            .scaledToFill()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .blur(radius: theme.blurRadius)
                    } else {
                        LinearGradient(
                            colors: [theme.palette.bgTop, theme.palette.bgBottom],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    }
                    theme.palette.frostVeil.opacity(max(0.28, theme.overlayOpacity))
                } else {
                    LinearGradient(
                        colors: [theme.palette.bgTop, theme.palette.bgBottom],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    if let name = theme.palette.backgroundAsset, UIImage(named: name) != nil {
                        Image(name)
                            .resizable()
                            .scaledToFill()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .opacity(theme.palette.isDark ? 0.62 : 0.56)
                        LinearGradient(
                            colors: [
                                theme.palette.bgTop.opacity(theme.palette.isDark ? 0.30 : 0.40),
                                theme.palette.bgBottom.opacity(theme.palette.isDark ? 0.22 : 0.28)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                }

                Canvas { ctx, size in
                    let step: CGFloat = 18
                    let lineColor: Color = theme.isCustomPhoto
                        ? Color.white.opacity(theme.palette.isDark ? 0.16 : 0.35)
                        : theme.palette.cardBorder.opacity(theme.palette.isDark ? 0.22 : 0.46)
                    var path = Path()
                    var x: CGFloat = step
                    while x < size.width {
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x, y: size.height))
                        x += step
                    }
                    var y: CGFloat = step
                    while y < size.height {
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: size.width, y: y))
                        y += step
                    }
                    ctx.stroke(path, with: .color(lineColor), lineWidth: 0.85)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// Semi-transparent striped washi tape kept for reuse across journal views.
struct WashiTape: View {
    var color: Color

    var body: some View {
        ZStack {
            Rectangle()
                .fill(color.opacity(0.45))
            Canvas { ctx, size in
                var x: CGFloat = -size.height
                while x < size.width + size.height {
                    var p = Path()
                    p.move(to: CGPoint(x: x, y: size.height))
                    p.addLine(to: CGPoint(x: x + size.height, y: 0))
                    ctx.stroke(p, with: .color(Color.white.opacity(0.42)), lineWidth: 2.2)
                    x += 7
                }
            }
            Rectangle()
                .stroke(Color.white.opacity(0.4), lineWidth: 0.6)
        }
        .clipShape(TapeShape())
        .shadow(color: Color.black.opacity(0.08), radius: 1.5, y: 1)
        .allowsHitTesting(false)
    }
}

/// Tape strip with slightly torn zigzag ends.
private struct TapeShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let z: CGFloat = 3
        p.move(to: CGPoint(x: rect.minX + z, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - z, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX - z, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + z, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
        p.closeSubpath()
        return p
    }
}
