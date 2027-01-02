import SwiftUI
import UIKit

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
    case camps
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
enum HomePolaroidFrameStyle {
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

/// T-71 sample: home collage frames follow the chosen skin (four seasons, anime girl, anime boy).
/// Same PNG size, alpha silhouette and photo window as the original frames; only colors and motifs change.
/// Custom photo keeps the original frames.
@MainActor
private enum HomeSkinFrameArt {
    static func backdrop(_ theme: ThemeManager) -> HomeBackdrop? {
        if theme.isCustomPhoto { return nil }
        return HomeBackdrop.forTheme(theme.themeID, season: theme.effectiveSeason)
    }

    static func polaroidAsset(_ style: HomePolaroidFrameStyle, backdrop: HomeBackdrop?) -> String {
        guard let backdrop else { return style.assetName }
        let kind: String
        switch style {
        case .sakuraRibbon: kind = "home_ribbon_"
        case .skyPastel: kind = "home_sky_"
        }
        let name = kind + backdrop.rawValue
        return UIImage(named: name) != nil ? name : style.assetName
    }

    /// Washi tapes on the collage follow the skin too; spring and custom photo keep the original tapes.
    static func tape(_ role: String, backdrop: HomeBackdrop?) -> String {
        guard let backdrop, backdrop != .spring else { return "tape_" + role }
        let name = "tape_" + role + "_" + backdrop.rawValue
        return UIImage(named: name) != nil ? name : "tape_" + role
    }

    /// Home-only ticket art (vintage rail shape). Ticket photo screens keep the shared ticket_frame_* art.
    static func ticketAsset(backdrop: HomeBackdrop?) -> String? {
        guard let backdrop else { return nil }
        let name = "home_ticket_" + backdrop.rawValue
        return UIImage(named: name) != nil ? name : nil
    }
}

private struct HomeEntryBox: Identifiable {
    let id: UUID
}

private struct HomeGachaResult: Identifiable {
    let id = UUID()
    let spot: TravelSpot
    let tag: CatGachaEngine.Tag?
}

struct HomeView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    @Binding var showCapture: Bool
    @EnvironmentObject private var subscription: SubscriptionManager
    var onOpenSheet: (HomeSheet) -> Void = { _ in }
    var switchTab: (AppTab) -> Void

    @State private var homeGachaResult: HomeGachaResult?
    @State private var lastHomeGachaSpotID: String?
    @StateObject private var gachaLocator = CatGachaNearbyLocator()
    @State private var gachaDetailSpot: TravelSpot?
    @State private var gachaCheckInSpot: TravelSpot?
    @State private var gachaEntryBox: HomeEntryBox?

    private var isDark: Bool { theme.palette.isDark }
    private var paperTopBg: Color { theme.palette.bgTop }
    private var paperCardBg: Color { theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg }
    private var paperInk: Color { theme.palette.textTitle }
    /// Built-in illustrated skins (four seasons, anime girl, anime summer) share the dark-on-white header treatment.
    private var usesReadableHeader: Bool { HomeSkinFrameArt.backdrop(theme) != nil }
    private var paperInkSoft: Color { theme.palette.textSecondary }
    private var isNewAnimeSkin: Bool {
        guard let b = HomeSkinFrameArt.backdrop(theme) else { return false }
        return b != .animeBoy
    }
    private var shortcutInk: Color { isNewAnimeSkin ? Color(hex: "#0B1F3A") : paperInk }
    private var shortcutInkSoft: Color { isNewAnimeSkin ? Color(hex: "#203852") : paperInkSoft }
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
                                colors: isNewAnimeSkin
                                    ? [Color.white.opacity(0.12), Color.white.opacity(0.04), Color.white.opacity(0)]
                                    : [paperTopBg.opacity(0.86), paperTopBg.opacity(0.52), paperTopBg.opacity(0)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .ignoresSafeArea(edges: .top)
                        )
                        .zIndex(10)

                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 14) {
                            quickFeatureBar
                            stampBookQuickBanner
                            campsiteQuickBanner
                            collageCanvas
                            catGachaHomeCard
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
            .onAppear {
                gachaLocator.startIfAlreadyAuthorized()
            }
            .sheet(item: $homeGachaResult) { result in
                CatGachaSheet(
                    initialSpot: result.spot,
                    initialTag: result.tag,
                    onSpotDrawn: { drawn in
                        lastHomeGachaSpotID = drawn.id
                    }
                ) { spot in
                    gachaDetailSpot = spot
                }
                .environmentObject(store)
                .environmentObject(theme)
                .environmentObject(language)
            }
            .sheet(item: $gachaDetailSpot) { spot in
                SpotDetailSheet(
                    spot: spot,
                    onOpenCheckIn: { target in
                        gachaCheckInSpot = target
                    },
                    onOpenLinkedEntry: { id in
                        gachaEntryBox = HomeEntryBox(id: id)
                    }
                )
                .environmentObject(store)
                .environmentObject(theme)
                .environmentObject(language)
            }
            .sheet(item: $gachaCheckInSpot) { spot in
                SpotCheckInSheet(spot: spot) { entryID in
                    gachaCheckInSpot = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        gachaEntryBox = HomeEntryBox(id: entryID)
                    }
                }
                .environmentObject(store)
                .environmentObject(theme)
                .environmentObject(language)
            }
            .sheet(item: $gachaEntryBox) { box in
                NavigationStack {
                    EntryDetailView(entryID: box.id)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button(L10n.spotsDone) { gachaEntryBox = nil }
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                            }
                        }
                }
                .environmentObject(store)
                .environmentObject(theme)
                .environmentObject(language)
            }
        }
        .ignoresSafeArea(edges: .bottom)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.home")
    }

    // MARK: - Top Journal Header

    /// Home header badge and title plate share this height so the two frames line up.
    private let headerPlateHeight: CGFloat = 58

    private var header: some View {
        let kind = CuteDecorKind.current(theme)
        return HStack(alignment: .center, spacing: 10) {
            Image("home_avatar_badge_\(kind.assetKey)")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: headerPlateHeight, height: headerPlateHeight)
                .shadow(color: Color.black.opacity(0.10), radius: 3, y: 1)
                .accessibilityHidden(true)

            ViewThatFits(in: .horizontal) {
                headerText(titleSize: 24, subtitleSize: 11.5, kind: kind, fit: true)
                headerText(titleSize: 23, subtitleSize: 10.5, kind: kind, fit: true)
                headerText(titleSize: 22, subtitleSize: 9.8, kind: kind, fit: true)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(L10n.homeTitle)
                            .font(.system(size: 21, weight: .heavy, design: .rounded))
                            .foregroundStyle(kind.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Spacer(minLength: 2)
                        Text(todayPrefix)
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(kind.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    Text(L10n.homeSubtitle)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(kind.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, minHeight: headerPlateHeight, maxHeight: headerPlateHeight, alignment: .leading)
            .background {
                CuteCardDecoration(kind: kind, radius: 14, compact: true)
            }
        }
    }

    private func headerText(titleSize: CGFloat, subtitleSize: CGFloat, kind: CuteDecorKind, fit: Bool) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(L10n.homeTitle)
                .font(.system(size: titleSize, weight: .heavy, design: .rounded))
                .foregroundStyle(kind.ink)
                .lineLimit(1)
                .fixedSize(horizontal: fit, vertical: false)

            Text("\(todayPrefix) · \(L10n.homeSubtitle)")
                .font(.system(size: subtitleSize, weight: .semibold, design: .rounded))
                .foregroundStyle(kind.ink)
                .lineLimit(1)
                .fixedSize(horizontal: fit, vertical: false)
        }
        .fixedSize(horizontal: fit, vertical: false)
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
                                .foregroundStyle(shortcutInk)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .layoutPriority(1)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 9.5, weight: .heavy))
                                .foregroundStyle(accentPrimary.opacity(0.85))
                        }
                        Text(L10n.homeQuickCollageSub)
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(shortcutInkSoft)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background {
                    if isDark {

                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: isDark
                                    ? [paperCardBg.opacity(0.95), accentPrimary.opacity(0.18)]
                                    : isNewAnimeSkin ? [Color.white.opacity(0.96), Color.white.opacity(0.92)] : [Color.white.opacity(0.96), accentPrimary.opacity(0.12)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .shadow(color: accentPrimary.opacity(0.14), radius: 7, y: 3)

                    } else {
                        CuteCardDecoration(kind: CuteDecorKind.current(theme), radius: 16, compact: true)
                            .shadow(color: accentPrimary.opacity(0.12), radius: 6, y: 3)
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(accentPrimary.opacity(isDark ? 0.45 : 0), lineWidth: 1.3)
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
                                .foregroundStyle(shortcutInk)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .layoutPriority(1)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 9.5, weight: .heavy))
                                .foregroundStyle(Color(hex: "#3E8EF7").opacity(0.85))
                        }
                        Text(L10n.homeQuickAlbumSub(store.entries.count))
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(shortcutInkSoft)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background {
                    if isDark {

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

                    } else {
                        CuteCardDecoration(kind: CuteDecorKind.current(theme), radius: 16, compact: true)
                            .shadow(color: accentPrimary.opacity(0.12), radius: 6, y: 3)
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color(hex: "#6AB6FF").opacity(isDark ? 0.45 : 0), lineWidth: 1.3)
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
                        .foregroundStyle(shortcutInk)
                        .lineLimit(1)
                    Text(L10n.spotsHomeEntrySub(store.totalCheckedInSpotsCount, SpotCatalog.all.count))
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(shortcutInkSoft)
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
            .background {
                if isDark {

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

                } else {
                    CuteCardDecoration(kind: CuteDecorKind.current(theme), radius: 16, compact: true)
                        .shadow(color: accentPrimary.opacity(0.12), radius: 6, y: 3)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(paperBorder.opacity(isDark ? 1 : 0), lineWidth: 1.2)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.stampBook")
    }

    /// T-72: entry to the Japan campsite search.
    private var campsiteQuickBanner: some View {
        Button {
            onOpenSheet(.camps)
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "#7CC496"), Color(hex: "#4E9F6D")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 34, height: 34)
                        .shadow(color: Color(hex: "#4E9F6D").opacity(0.28), radius: 4, y: 2)
                    Image(systemName: "tent.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 1.5) {
                    Text(L10n.campsHomeEntryTitle)
                        .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(shortcutInk)
                        .lineLimit(1)
                    Text(L10n.campsHomeEntrySub)
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(shortcutInkSoft)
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
            .background {
                if isDark {

                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: isDark
                                ? [paperCardBg.opacity(0.95), Color(hex: "#4E9F6D").opacity(0.16)]
                                : [Color.white.opacity(0.96), Color(hex: "#E6F4EA").opacity(0.9)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .shadow(color: accentPrimary.opacity(0.12), radius: 6, y: 3)

                } else {
                    CuteCardDecoration(kind: CuteDecorKind.current(theme), radius: 16, compact: true)
                        .shadow(color: accentPrimary.opacity(0.12), radius: 6, y: 3)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(paperBorder.opacity(isDark ? 1 : 0), lineWidth: 1.2)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.camps")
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
                        stickerAsset(HomeSkinFrameArt.tape("blue", backdrop: HomeSkinFrameArt.backdrop(theme)), width: 58 * s, height: 17 * s)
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
                        stickerAsset(HomeSkinFrameArt.tape("green", backdrop: HomeSkinFrameArt.backdrop(theme)), width: 52 * s, height: 15 * s)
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
                        stickerAsset(HomeSkinFrameArt.tape("pink", backdrop: HomeSkinFrameArt.backdrop(theme)), width: 66 * s, height: 19 * s)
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
            Button { if subscription.requireCreateAccess() { showCapture = true } } label: {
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
            Button { if subscription.requireCreateAccess() { showCapture = true } } label: {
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
            let frameAsset = HomeSkinFrameArt.polaroidAsset(style, backdrop: HomeSkinFrameArt.backdrop(theme))
            if UIImage(named: frameAsset) != nil {
                Image(frameAsset)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: width, height: height)
                    .allowsHitTesting(false)
            }

            // T-96: patterned caption paper over the plain caption strip (skin frames only;
            // the original custom-photo frames already have decorated captions).
            if HomeSkinFrameArt.backdrop(theme) != nil {
                CuteCaptionPaper(kind: CuteDecorKind.current(theme), style: style, width: width, height: height)
            }

            // 3. Caption text positioned cleanly in the frame's built-in bottom Polaroid margin
            VStack(spacing: 1 * s) {
                if let entry {
                    Text(entry.placeLine.isEmpty ? L10n.homeTodayPhoto : entry.placeLine)
                        .font(.system(size: (isLarge ? 12.5 : 9.5) * s, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: HomeSkinFrameArt.backdrop(theme) != nil ? "#0B1F3A" : "#5A2D42"))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                    Text(shortDate(entry.captureDate))
                        .font(.system(size: (isLarge ? 9.5 : 7.5) * s, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color(hex: HomeSkinFrameArt.backdrop(theme) != nil ? "#203852" : "#9B677E"))
                        .lineLimit(1)
                } else {
                    Text(isLarge ? L10n.homeEmptyBody : L10n.tabCapture)
                        .font(.system(size: (isLarge ? 10 : 8.5) * s, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: HomeSkinFrameArt.backdrop(theme) != nil ? "#0B1F3A" : "#8A4D68"))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }
            }
            .frame(width: width * 0.62)
            .position(x: width * 0.48, y: height * style.captionCenterY)
        }
        .frame(width: width, height: height)
        .contentShape(Rectangle())
        .clipShape(RoundedRectangle(cornerRadius: 8 * s, style: .continuous))
        .shadow(color: Color(hex: "#E8719C").opacity(0.22), radius: (isLarge ? 10 : 7) * s, x: 1, y: (isLarge ? 5 : 3) * s)
    }

    private func collageTicketView(ticket: TicketStub?, width: CGFloat, scale s: CGFloat) -> some View {
        let style = ticket?.resolvedBorderStyle ?? .vintageRail
        // T-71 sample: home-only seasonal / anime art for the vintage-rail ticket; shared ticket art is untouched.
        let homeArt: String? = style == .vintageRail
            ? (theme.isCustomPhoto ? "home_ticket_custom" : HomeSkinFrameArt.ticketAsset(backdrop: HomeSkinFrameArt.backdrop(theme)))
            : nil
        return IllustratedTicketFrame(style: style, frameAssetOverride: homeArt) {
            if let ticket, let image = store.image(relativePath: ticket.photoRelativePath) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if let ticket {
                VStack(spacing: 4 * s) {
                    Text(ticket.title.isEmpty ? L10n.homeTickets : ticket.title)
                        .font(.system(size: 13.5 * s, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: isNewAnimeSkin ? "#0B1F3A" : "#5A2D42"))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Rectangle()
                        .fill(Color(hex: "#F2A5BE").opacity(0.8))
                        .frame(width: 78 * s, height: 1)
                    Text("\(L10n.homeTickets) · \(shortDate(ticket.date))")
                        .font(.system(size: 9.5 * s, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color(hex: isNewAnimeSkin ? "#203852" : "#9B677E"))
                        .lineLimit(1)
                }
                .padding(.horizontal, 8 * s)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    // T-96: the empty ticket window was a plain cream panel.
                    if !isDark {
                        CuteCardDecoration(kind: CuteDecorKind.current(theme), radius: 3, compact: true)
                    } else {
                        Color(hex: "#FFF9F4")
                    }
                }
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
                .background {
                    if !isDark {
                        CuteCardDecoration(kind: CuteDecorKind.current(theme), radius: 3, compact: true)
                    } else {
                        Color(hex: "#FFF8F5")
                    }
                }
            }
        } caption: {
            if let ticket, !ticket.subtitle.isEmpty {
                Text(ticket.subtitle)
                    .font(.system(size: 8.5 * s, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color(hex: homeArt != nil ? "#142C48" : "#7A435C"))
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
        .allowsHitTesting(false)
    }

    private func stampCaptureButton(scale s: CGFloat) -> some View {
        Button {
            if subscription.requireCreateAccess() { showCapture = true }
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

    // MARK: - Inline Home Cat Omikuji Stage ("首页小猫抽签台 · 独立晃筒出签")

    private var catGachaHomeCard: some View {
        HomeCatOmikujiStageCard(
            isDark: isDark,
            paperCardBg: paperCardBg,
            paperInk: paperInk,
            paperInkSoft: paperInkSoft,
            paperBorder: paperBorder,
            accentPrimary: accentPrimary,
            buttonTop: theme.palette.primaryButtonTop,
            buttonBottom: theme.palette.primaryButtonBottom,
            accentPink: theme.palette.accentPink
        ) {
            presentHomeGachaResult()
        }
        .accessibilityIdentifier("home.catGacha")
    }

    private func presentHomeGachaResult() {
        let pool = CatGachaEngine.defaultPool(currentSeasonOnly: true, selectedRegion: nil)
        let ctx = CatGachaEngine.makeContext(
            store: store,
            devicePrefectureCode: gachaLocator.devicePrefectureCode,
            regionFiltered: false
        )
        guard let spot = CatGachaEngine.draw(from: pool, previousID: lastHomeGachaSpotID, context: ctx) ?? pool.first else {
            return
        }
        lastHomeGachaSpotID = spot.id
        let tag = CatGachaEngine.tag(for: spot, context: ctx)
        homeGachaResult = HomeGachaResult(spot: spot, tag: tag)
    }
}

/// 首页现场小猫抽签台：后层三花小猫稳稳静止不动，前层独立木头签筒自晃出竹签，直出结果签文。
private struct HomeCatOmikujiStageCard: View {
    let isDark: Bool
    let paperCardBg: Color
    let paperInk: Color
    let paperInkSoft: Color
    let paperBorder: Color
    let accentPrimary: Color
    let buttonTop: Color
    let buttonBottom: Color
    let accentPink: Color
    let onStickDrawn: () -> Void

    private enum StagePhase: Equatable {
        case idle
        case shaking
        case stickOut
    }

    @State private var phase: StagePhase = .idle
    @State private var animationToken: Int = 0
    @State private var shakeAngle: Double = 0
    @State private var shakeOffsetX: CGFloat = 0
    @State private var shakeOffsetY: CGFloat = 0
    @State private var stickProgress: CGFloat = 0
    @State private var sparkleBurst: Bool = false
    @State private var glowExpand: Bool = false

    private var isAnimating: Bool {
        phase != .idle
    }

    /// Build 24 排版：左侧小猫舞台放大倍数与占位宽度
    private let stageScale: CGFloat = 1.26
    private let stageLayoutWidth: CGFloat = 158

    private var statusHintText: String {
        switch phase {
        case .idle:
            return L10n.homeGachaTapHint
        case .shaking:
            return L10n.gachaShaking
        case .stickOut:
            return L10n.gachaStickOut
        }
    }

    private var ctaTitle: String {
        switch phase {
        case .idle:
            return L10n.gachaShakeBtn
        case .shaking:
            return L10n.homeGachaShakingCta
        case .stickOut:
            return L10n.gachaStickOut
        }
    }

    var body: some View {
        Button {
            startHomeShake()
        } label: {
            HStack(alignment: .center, spacing: 10) {
                // LEFT: Dual-layer shrine stage (Still Cat in back + Independent Shaking Wooden Box in front)
                ZStack {
                    // Warm ambient halo
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: phase == .stickOut
                                    ? [Color(hex: "#FFD97D").opacity(0.45), accentPink.opacity(0.18), .clear]
                                    : (isDark
                                        ? [accentPrimary.opacity(0.28), accentPink.opacity(0.12), .clear]
                                        : [Color(hex: "#FFF1E2").opacity(0.95), Color(hex: "#FFE3CC").opacity(0.45), .clear]),
                                center: .center,
                                startRadius: 8,
                                endRadius: 56
                            )
                        )
                        .frame(width: 108, height: 108)
                        .scaleEffect(glowExpand ? 1.16 : 1.0)

                    // Golden expanding ring around wooden box on stick-out
                    if phase == .stickOut {
                        Circle()
                            .stroke(Color(hex: "#F5B841").opacity(glowExpand ? 0.0 : 0.72), lineWidth: 2.2)
                            .frame(width: 68, height: 68)
                            .scaleEffect(glowExpand ? 1.55 : 0.85)
                            .offset(x: 24, y: 12)
                    }

                    // Sparkles & sakura petals bursting around ONLY the wooden box
                    homeSparkleLayer
                        .offset(x: 24, y: 8)

                    // LAYER 1 (BACK): Calico Cat sitting calmly — 100% STILL, never shakes or moves!
                    Image("cat_base")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 122, height: 122)
                        .shadow(color: Color.black.opacity(0.08), radius: 5, y: 3)
                        .offset(x: -16, y: 3)
                        .zIndex(1)

                    // LAYER 2 (FRONT): Independent wooden omikuji shaker box + hidden bamboo fortune stick
                    ZStack {
                        // Emerging red-tipped bamboo stick (hidden behind opaque wooden box, shoots UP out of top hole)
                        ZStack {
                            Circle()
                                .fill(Color(hex: "#FFD86B").opacity(0.62))
                                .frame(width: 28, height: 28)
                                .blur(radius: 6)
                                .offset(y: -26)
                                .opacity(Double(stickProgress))

                            Image("omikuji_stick")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 18, height: 64)
                                .shadow(color: Color(hex: "#C75B12").opacity(0.28), radius: 3, y: 1)
                        }
                        .rotationEffect(.degrees(Double(stickProgress) * 7))
                        .offset(x: stickProgress * 3, y: 6 - stickProgress * 42)
                        .scaleEffect(0.65 + stickProgress * 0.35)
                        .opacity(stickProgress > 0.02 ? Double(min(1, stickProgress * 1.5)) : 0)
                        .zIndex(1)

                        // Independent wooden hexagonal shaker box (ONLY this shakes!)
                        Image("omikuji_shaker_box")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 58, height: 58)
                            .shadow(color: Color.black.opacity(0.16), radius: 5, y: 3)
                            .rotationEffect(.degrees(shakeAngle), anchor: .bottom)
                            .offset(x: shakeOffsetX, y: shakeOffsetY)
                            .zIndex(2)

                        // Cute rattle marks flanking ONLY the wooden box when shaking
                        if phase == .shaking {
                            HStack {
                                Text("彡")
                                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                                    .foregroundStyle(Color(hex: "#E58B3A").opacity(0.85))
                                    .rotationEffect(.degrees(-26))
                                    .offset(x: -5, y: -2)
                                Spacer()
                                Text("彡")
                                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                                    .foregroundStyle(Color(hex: "#E58B3A").opacity(0.85))
                                    .scaleEffect(x: -1, y: 1)
                                    .rotationEffect(.degrees(26))
                                    .offset(x: 5, y: -2)
                            }
                            .frame(width: 74)
                            .transition(.opacity)
                            .zIndex(3)
                        }
                    }
                    .offset(x: 24, y: 16)
                    .zIndex(2)
                }
                .frame(width: 126, height: 118)
                // Build 24: 小猫+签筒整体放大 ~26%（小猫静止、签筒独立晃动的双层关系不变），舞台占位加宽把右侧文字推向右边
                .scaleEffect(stageScale)
                .frame(width: stageLayoutWidth, height: 118)
                .offset(y: -2)

                // RIGHT: Title, live status hint & bright capsule CTA
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.homeGachaTitle)
                        .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(paperInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)

                    Text(statusHintText)
                        .font(.system(size: 11.5, weight: phase == .idle ? .medium : .bold, design: .rounded))
                        .foregroundStyle(
                            phase == .stickOut
                                ? Color(hex: "#C26B00")
                                : (phase == .shaking ? buttonBottom : paperInkSoft)
                        )
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 5) {
                        Image(systemName: phase == .stickOut ? "star.fill" : "sparkles")
                            .font(.system(size: 11, weight: .bold))
                        Text(ctaTitle)
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    // Build 24: 按钮铺满右侧文字列宽度，消掉按钮右侧的大块空白
                    .frame(maxWidth: .infinity)
                    .background(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [buttonTop, buttonBottom],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .shadow(color: buttonBottom.opacity(0.28), radius: 6, y: 3)
                    )
                    .opacity(isAnimating ? 0.85 : 1.0)
                    .padding(.top, 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: isDark
                                ? [paperCardBg.opacity(0.97), paperCardBg.opacity(0.93)]
                                : [Color(hex: "#FFFDF9").opacity(0.97), Color(hex: "#FFF6EB").opacity(0.95)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .shadow(color: Color.black.opacity(isDark ? 0.22 : 0.09), radius: 12, y: 5)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(
                        isDark ? paperBorder.opacity(0.9) : Color(hex: "#EADBC8").opacity(0.95),
                        lineWidth: 1.4
                    )
            )
            .overlay(alignment: .topLeading) {
                Image("tape_pink")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 64, height: 18)
                    .rotationEffect(.degrees(-4))
                    .offset(x: 24, y: -9)
            }
            .padding(.top, 10)
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isAnimating)
    }

    private var homeSparkleLayer: some View {
        let items: [(symbol: String, color: Color, x: CGFloat, y: CGFloat, size: CGFloat)] = [
            ("✦", Color(hex: "#F5B841"), -36, -34, 12),
            ("🌸", Color(hex: "#FF8FAB"), 38, -32, 11),
            ("✧", Color(hex: "#FF9F43"), -42, 8, 11),
            ("✦", Color(hex: "#F5B841"), 42, 12, 12),
            ("🌸", Color(hex: "#FF8FAB"), 0, -48, 11),
        ]

        return ZStack {
            ForEach(0..<items.count, id: \.self) { idx in
                let item = items[idx]
                Text(item.symbol)
                    .font(.system(size: item.size, weight: .bold))
                    .foregroundStyle(item.color)
                    .offset(
                        x: sparkleBurst ? item.x : item.x * 0.25,
                        y: sparkleBurst ? item.y : item.y * 0.25
                    )
                    .scaleEffect(sparkleBurst ? 1.05 : 0.25)
                    .opacity(sparkleBurst ? 0.92 : 0)
            }
        }
    }

    private func startHomeShake() {
        guard !isAnimating else { return }

        animationToken += 1
        let token = animationToken

        shakeAngle = 0
        shakeOffsetX = 0
        shakeOffsetY = 0
        stickProgress = 0
        sparkleBurst = false
        glowExpand = false

        let impactMed = UIImpactFeedbackGenerator(style: .medium)
        let impactLight = UIImpactFeedbackGenerator(style: .light)
        let notify = UINotificationFeedbackGenerator()
        impactMed.prepare()
        impactLight.prepare()
        notify.prepare()

        // Beat 1 (~0.74s): ONLY the wooden shaker box shakes left-right + bounces up-down x3 (cat stays 100% still!)
        withAnimation(.easeOut(duration: 0.12)) {
            phase = .shaking
        }

        impactMed.impactOccurred()
        withAnimation(.easeInOut(duration: 0.13)) {
            shakeAngle = -19
            shakeOffsetX = -5
            shakeOffsetY = -6
            sparkleBurst = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            guard animationToken == token else { return }
            withAnimation(.easeInOut(duration: 0.14)) {
                shakeAngle = 20
                shakeOffsetX = 6
                shakeOffsetY = 2
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.29) {
            guard animationToken == token else { return }
            impactMed.impactOccurred()
            withAnimation(.easeInOut(duration: 0.14)) {
                shakeAngle = -17
                shakeOffsetX = -5
                shakeOffsetY = -7
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.44) {
            guard animationToken == token else { return }
            withAnimation(.easeInOut(duration: 0.14)) {
                shakeAngle = 15
                shakeOffsetX = 5
                shakeOffsetY = 2
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.59) {
            guard animationToken == token else { return }
            impactLight.impactOccurred()
            withAnimation(.easeInOut(duration: 0.12)) {
                shakeAngle = -6
                shakeOffsetX = -2
                shakeOffsetY = -2
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.71) {
            guard animationToken == token else { return }
            withAnimation(.spring(response: 0.2, dampingFraction: 0.72)) {
                shakeAngle = 0
                shakeOffsetX = 0
                shakeOffsetY = 0
            }
        }

        // Beat 2 (~0.45s): Red-tipped bamboo stick shoots cleanly out of the box top hole
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) {
            guard animationToken == token else { return }
            phase = .stickOut
            notify.notificationOccurred(.success)
            withAnimation(.spring(response: 0.34, dampingFraction: 0.56)) {
                shakeAngle = 0
                stickProgress = 1.0
            }
            withAnimation(.easeOut(duration: 0.42)) {
                glowExpand = true
            }
        }

        // Beat 3: Open CatGachaSheet directly on the revealed fortune card, then gracefully reset the home box
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.22) {
            guard animationToken == token else { return }
            onStickDrawn()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.38) {
                guard animationToken == token else { return }
                withAnimation(.easeInOut(duration: 0.25)) {
                    phase = .idle
                    stickProgress = 0
                    sparkleBurst = false
                    glowExpand = false
                    shakeAngle = 0
                    shakeOffsetX = 0
                    shakeOffsetY = 0
                }
            }
        }
    }
}

/// Theme-reactive Nooka journal canvas (grid lines removed) (extends full screen including behind TabBar).
private struct NookaGridPaperBackground: View {
    @EnvironmentObject private var theme: ThemeManager

    var body: some View {
        ScreenPinnedBackground { size in
            ZStack {
                if theme.isCustomPhoto {
                    if let image = theme.customBackgroundImage {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: size.width, height: size.height, alignment: .bottom)
                            .blur(radius: theme.blurRadius)
                    } else if let name = theme.customPalette.backgroundAsset ?? theme.palette.backgroundAsset,
                              UIImage(named: name) != nil {
                        Image(name)
                            .resizable()
                            .scaledToFill()
                            .frame(width: size.width, height: size.height, alignment: .bottom)
                            .blur(radius: theme.blurRadius)
                    } else {
                        LinearGradient(
                            colors: [theme.palette.bgTop, theme.palette.bgBottom],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    }
                    theme.palette.frostVeil.opacity(max(0.28, theme.overlayOpacity))
                } else if let backdrop = HomeBackdrop.forTheme(theme.themeID, season: theme.effectiveSeason) {
                    // Default background: four seasons by month. anime_girl / anime_boy skins: their own
                    // animated style background. Other skins and custom photos keep their own background.
                    HomeBackdropBackground(backdrop: backdrop, showsTopReadabilityFade: false)
                    HomeBackdropAnimationLayer(backdrop: backdrop)
                    if backdrop == .autumn || backdrop == .winter {
                        VStack(spacing: 0) {
                            TopReadabilityFade(backdrop: backdrop)
                            Spacer(minLength: 0)
                        }
                        .allowsHitTesting(false)
                    }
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
                            .frame(width: size.width, height: size.height, alignment: .bottom)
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
            }
            .frame(width: size.width, height: size.height)
            .clipped()
        }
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
