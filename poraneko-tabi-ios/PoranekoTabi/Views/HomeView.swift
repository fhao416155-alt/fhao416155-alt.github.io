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

struct HomeView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    @Binding var showCapture: Bool
    var onOpenSheet: (HomeSheet) -> Void = { _ in }
    var switchTab: (AppTab) -> Void

    private let polaroidAspect: CGFloat = 1170.0 / 1440.0

    private var isDark: Bool { theme.palette.isDark }
    private var paperBg: Color { isDark ? Color(hex: "#1C243D") : Color(hex: "#FCF7EC") }
    private var paperCardBg: Color { isDark ? Color(hex: "#253052") : Color(hex: "#FFFDF7") }
    private var paperInk: Color { isDark ? Color(hex: "#F5EFE6") : Color(hex: "#4A3528") }
    private var paperInkSoft: Color { isDark ? Color(hex: "#C5CBE2") : Color(hex: "#8A7360") }
    private var paperBorder: Color { isDark ? Color.white.opacity(0.16) : Color(hex: "#E6D8C0") }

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

    /// Up to 3 distinct entries for the Nooka collage desk: featured first, followed by the next two newest.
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
                NookaGridPaperBackground(isDark: isDark)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)

                VStack(spacing: 0) {
                    header
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 10)
                        .background(
                            LinearGradient(
                                colors: [paperBg, paperBg.opacity(0.94), paperBg.opacity(0)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .ignoresSafeArea(edges: .top)
                        )
                        .zIndex(10)

                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 14) {
                            collageCanvas
                            footprintJournalCard
                            recentTicketsSection
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 4)
                        .padding(.bottom, 36)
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
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.home")
    }

    // MARK: - Top Journal Header

    private var header: some View {
        HStack(alignment: .center, spacing: 11) {
            CatAvatarView(size: 48)
                .overlay(
                    Circle()
                        .stroke(paperBorder, lineWidth: 1.2)
                )
                .shadow(color: Color.black.opacity(0.06), radius: 3, y: 1.5)

            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.homeTitle)
                    .font(.system(size: 24, weight: .bold, design: .serif))
                    .foregroundStyle(paperInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text("\(todayPrefix) · \(L10n.homeSubtitle)")
                    .font(.system(size: 11.5, weight: .medium, design: .rounded))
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
                .foregroundStyle(paperInk)
                .frame(width: 40, height: 40)
                .background(
                    Circle()
                        .fill(paperCardBg.opacity(0.95))
                        .shadow(color: Color.black.opacity(0.06), radius: 4, y: 2)
                )
                .overlay(Circle().stroke(paperBorder, lineWidth: 1.1))
                .contentShape(Circle())
        }
        .buttonStyle(HeaderIconButtonStyle())
    }

    // MARK: - Nooka Collage Canvas

    private var collageCanvas: some View {
        let entries = collageEntries
        let mainEntry = entries.indices.contains(0) ? entries[0] : nil
        let secondEntry = entries.indices.contains(1) ? entries[1] : nil
        let thirdEntry = entries.indices.contains(2) ? entries[2] : nil
        let latestTicket = store.tickets.first

        return Color.clear
            .aspectRatio(358.0 / 576.0, contentMode: .fit)
            .overlay {
                GeometryReader { geo in
                    let s = geo.size.width / 358.0

                    ZStack(alignment: .topLeading) {
                        // 1. Secondary Polaroid #2 (top-right, +3.5 deg)
                        collageSecondaryPolaroid(entry: secondEntry, width: 144 * s, height: 177 * s, scale: s)
                            .rotationEffect(.degrees(3.5))
                            .position(x: 282 * s, y: 114 * s)
                            .zIndex(2)

                        // Blue washi tape on top of Polaroid #2
                        stickerAsset("tape_blue", width: 58 * s, height: 17 * s)
                            .rotationEffect(.degrees(-3))
                            .position(x: 283 * s, y: 25 * s)
                            .zIndex(3)

                        // 2. Secondary Polaroid #3 (mid-right, -3 deg)
                        collageSecondaryPolaroid(entry: thirdEntry, width: 140 * s, height: 172 * s, scale: s)
                            .rotationEffect(.degrees(-3.0))
                            .position(x: 284 * s, y: 302 * s)
                            .zIndex(4)

                        // Green washi tape on Polaroid #3 top-right corner
                        stickerAsset("tape_green", width: 52 * s, height: 15 * s)
                            .rotationEffect(.degrees(34))
                            .position(x: 342 * s, y: 226 * s)
                            .zIndex(5)

                        // 3. Main Polaroid "今天的一张" (left, -2.5 deg)
                        collageMainPolaroid(entry: mainEntry, width: 202 * s, height: 249 * s, scale: s)
                            .rotationEffect(.degrees(-2.5))
                            .position(x: 105 * s, y: 158 * s)
                            .zIndex(6)

                        // Pink washi tape on Main Polaroid top-left corner
                        stickerAsset("tape_pink", width: 66 * s, height: 19 * s)
                            .rotationEffect(.degrees(-34))
                            .position(x: 22 * s, y: 52 * s)
                            .zIndex(7)

                        // "今天的一张" paper label tag above main Polaroid
                        todayTagBadge(scale: s)
                            .rotationEffect(.degrees(-2.2))
                            .position(x: 78 * s, y: 18 * s)
                            .zIndex(8)

                        // 4. Tilted Ticket Stub (bottom-left, -5.5 deg)
                        NavigationLink(value: HomeRoute.tickets) {
                            collageTicketView(ticket: latestTicket, width: 182 * s, scale: s)
                        }
                        .buttonStyle(.plain)
                        .rotationEffect(.degrees(-5.5))
                        .position(x: 99 * s, y: 378 * s)
                        .zIndex(5)

                        // 5. Hand-drawn White-Border Stickers (tuned so zero text or cat-foot overlap)
                        // Sakura branch in top-center open gap (completely clear of Polaroid captions)
                        stickerAsset("sticker_sakura", width: 48 * s, height: 42 * s)
                            .rotationEffect(.degrees(-6))
                            .position(x: 195 * s, y: 24 * s)
                            .zIndex(9)

                        // Mt. Fuji tucked at outer right seam (clear of Polaroid #2 bottom caption)
                        stickerAsset("sticker_fuji", width: 46 * s, height: 38 * s)
                            .rotationEffect(.degrees(4))
                            .position(x: 342 * s, y: 208 * s)
                            .zIndex(9)

                        // Shinkansen along seam between Main Polaroid & Ticket Stub
                        stickerAsset("sticker_shinkansen", width: 72 * s, height: 40 * s)
                            .rotationEffect(.degrees(-8))
                            .position(x: 168 * s, y: 294 * s)
                            .zIndex(9)

                        // Onigiri below Polaroid #3
                        stickerAsset("sticker_onigiri", width: 42 * s, height: 42 * s)
                            .rotationEffect(.degrees(5))
                            .position(x: 232 * s, y: 424 * s)
                            .zIndex(9)

                        // Red Torii below Ticket Stub left
                        stickerAsset("sticker_torii", width: 44 * s, height: 44 * s)
                            .rotationEffect(.degrees(-4))
                            .position(x: 28 * s, y: 482 * s)
                            .zIndex(9)

                        // Taiyaki beside Torii
                        stickerAsset("sticker_taiyaki", width: 44 * s, height: 36 * s)
                            .rotationEffect(.degrees(6))
                            .position(x: 82 * s, y: 486 * s)
                            .zIndex(9)

                        // Postmark stamp in open lower-middle grid
                        stickerAsset("stamp_postmark_japan2026", width: 54 * s, height: 54 * s)
                            .opacity(0.76)
                            .rotationEffect(.degrees(-10))
                            .position(x: 190 * s, y: 478 * s)
                            .zIndex(3)

                        // Travel Calico Cat sticker (positioned higher so feet end well above stamp button)
                        stickerAsset("sticker_cat_travel", width: 70 * s, height: 86 * s)
                            .rotationEffect(.degrees(2))
                            .position(x: 314 * s, y: 432 * s)
                            .zIndex(9)

                        // 6. Circular Stamp Quick-Capture Button (clean 24pt gap below cat's feet)
                        stampCaptureButton(scale: s)
                            .position(x: 312 * s, y: 536 * s)
                            .zIndex(12)
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                }
            }
    }

    private func todayTagBadge(scale s: CGFloat) -> some View {
        HStack(spacing: 4 * s) {
            Image(systemName: "sparkles")
                .font(.system(size: 9 * s, weight: .bold))
                .foregroundStyle(Color(hex: "#C5833B"))
            Text(L10n.homeTodayPhoto)
                .font(.system(size: 11 * s, weight: .heavy, design: .rounded))
                .foregroundStyle(Color(hex: "#6B4F39"))
                .lineLimit(1)
        }
        .padding(.horizontal, 10 * s)
        .padding(.vertical, 5 * s)
        .background(
            RoundedRectangle(cornerRadius: 6 * s, style: .continuous)
                .fill(isDark ? Color(hex: "#F5E6C8") : Color(hex: "#FFF8E4"))
                .shadow(color: Color.black.opacity(0.08), radius: 3, y: 1.5)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6 * s, style: .continuous)
                .stroke(Color(hex: "#D5B88B"), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
        )
    }

    @ViewBuilder
    private func collageMainPolaroid(entry: JournalEntry?, width: CGFloat, height: CGFloat, scale s: CGFloat) -> some View {
        if let entry {
            NavigationLink(value: HomeRoute.entry(entry.id)) {
                polaroidCardView(entry: entry, width: width, height: height, isLarge: true, scale: s)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.featured")
        } else {
            Button { showCapture = true } label: {
                emptyPolaroidPlaceholder(width: width, height: height, isLarge: true, scale: s)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.featured")
        }
    }

    @ViewBuilder
    private func collageSecondaryPolaroid(entry: JournalEntry?, width: CGFloat, height: CGFloat, scale s: CGFloat) -> some View {
        if let entry {
            NavigationLink(value: HomeRoute.entry(entry.id)) {
                polaroidCardView(entry: entry, width: width, height: height, isLarge: false, scale: s)
            }
            .buttonStyle(.plain)
        } else {
            Button { showCapture = true } label: {
                emptyPolaroidPlaceholder(width: width, height: height, isLarge: false, scale: s)
            }
            .buttonStyle(.plain)
        }
    }

    /// Whole polaroid card, never cropped: keeps the exact 1170:1440 aspect ratio via scaledToFit.
    private func polaroidCardView(entry: JournalEntry, width: CGFloat, height: CGFloat, isLarge: Bool, scale s: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            Color(hex: "#FFFDF8")
            if let image = store.image(for: entry) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            } else if let demo = DemoData.bundledPhoto(for: entry) {
                Image(uiImage: demo)
                    .resizable()
                    .scaledToFit()
            } else {
                EntryPhoto(entry: entry)
            }

            // Subtle handwritten-feel caption strip on the bottom margin of the Polaroid
            VStack(spacing: 1 * s) {
                Text(entry.placeLine.isEmpty ? L10n.homeTodayPhoto : entry.placeLine)
                    .font(.system(size: (isLarge ? 12.5 : 10) * s, weight: .semibold, design: .serif))
                    .foregroundStyle(Color(hex: "#4A3628"))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(shortDate(entry.captureDate))
                    .font(.system(size: (isLarge ? 9.5 : 8) * s, weight: .medium, design: .rounded))
                    .foregroundStyle(Color(hex: "#8E7764"))
                    .lineLimit(1)
            }
            .padding(.horizontal, (isLarge ? 10 : 7) * s)
            .padding(.vertical, (isLarge ? 3.5 : 2.5) * s)
            .background(
                Capsule()
                    .fill(Color(hex: "#FCF6E9").opacity(0.9))
            )
            .padding(.bottom, (isLarge ? 11 : 7) * s)
            .padding(.horizontal, 8 * s)
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 4 * s, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 4 * s, style: .continuous)
                .stroke(Color.white.opacity(0.9), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.16), radius: (isLarge ? 9 : 6) * s, x: 1, y: (isLarge ? 5 : 3) * s)
    }

    private func emptyPolaroidPlaceholder(width: CGFloat, height: CGFloat, isLarge: Bool, scale s: CGFloat) -> some View {
        VStack(spacing: (isLarge ? 8 : 5) * s) {
            ZStack {
                RoundedRectangle(cornerRadius: 6 * s, style: .continuous)
                    .fill(Color(hex: "#F8F0DF"))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6 * s, style: .continuous)
                            .stroke(Color(hex: "#D7C3A3"), style: StrokeStyle(lineWidth: 1.2, dash: [4, 3]))
                    )
                if isLarge {
                    VStack(spacing: 4 * s) {
                        CatMascotView(accessoryID: nil)
                            .frame(width: 82 * s, height: 82 * s)
                        Text(L10n.homeEmptyTitle)
                            .font(.system(size: 12 * s, weight: .bold, design: .rounded))
                            .foregroundStyle(Color(hex: "#6B523E"))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 8 * s)
                    }
                } else {
                    VStack(spacing: 4 * s) {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 18 * s, weight: .semibold))
                            .foregroundStyle(Color(hex: "#C59B6D"))
                        Text(L10n.homePlaceholderPhoto)
                            .font(.system(size: 10 * s, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color(hex: "#8A7360"))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 6 * s)
                    }
                }
            }
            .padding(.top, (isLarge ? 10 : 7) * s)
            .padding(.horizontal, (isLarge ? 10 : 7) * s)

            Text(isLarge ? L10n.homeEmptyBody : L10n.tabCapture)
                .font(.system(size: (isLarge ? 10.5 : 9) * s, weight: .medium, design: .rounded))
                .foregroundStyle(Color(hex: "#8A7360"))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, 8 * s)
                .padding(.bottom, (isLarge ? 10 : 7) * s)
        }
        .frame(width: width, height: height)
        .background(Color(hex: "#FFFDF7"))
        .clipShape(RoundedRectangle(cornerRadius: 6 * s, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 6 * s, style: .continuous)
                .stroke(Color(hex: "#E5D5B9"), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.10), radius: 6 * s, y: 3 * s)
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
                        .font(.system(size: 13.5 * s, weight: .bold, design: .serif))
                        .foregroundStyle(Color(hex: "#4B372A"))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Rectangle()
                        .fill(Color(hex: "#CBB89B").opacity(0.7))
                        .frame(width: 78 * s, height: 1)
                    Text("\(L10n.homeTickets) · \(shortDate(ticket.date))")
                        .font(.system(size: 9.5 * s, weight: .medium, design: .rounded))
                        .foregroundStyle(Color(hex: "#8C7561"))
                        .lineLimit(1)
                }
                .padding(.horizontal, 8 * s)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(hex: "#FBF5E8"))
            } else {
                VStack(spacing: 4 * s) {
                    Image(systemName: "ticket.fill")
                        .font(.system(size: 15 * s, weight: .semibold))
                        .foregroundStyle(Color(hex: "#C89552"))
                    Text(L10n.homeEmptyTicket)
                        .font(.system(size: 10.5 * s, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color(hex: "#7D6653"))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .padding(.horizontal, 8 * s)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(hex: "#FBF5E8"))
            }
        } caption: {
            if let ticket, !ticket.subtitle.isEmpty {
                Text(ticket.subtitle)
                    .font(.system(size: 8.5 * s, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color(hex: "#7D6653"))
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
                    .shadow(color: Color.black.opacity(0.14), radius: 3, y: 1.5)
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
                    .fill(Color(hex: "#FFF8EA"))
                    .shadow(color: Color.black.opacity(0.14), radius: 6, y: 3)
                Circle()
                    .stroke(Color(hex: "#C9853F"), lineWidth: 2.2)
                Circle()
                    .stroke(Color(hex: "#D9A467").opacity(0.65), lineWidth: 1)
                    .padding(4 * s)
                VStack(spacing: 1 * s) {
                    Text(L10n.homeStampSnap)
                        .font(.system(size: 13 * s, weight: .bold, design: .serif))
                        .foregroundStyle(Color(hex: "#7A4B24"))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(L10n.homeStampNote)
                        .font(.system(size: 9.5 * s, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color(hex: "#9E6C3E"))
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
            Color(hex: "#E47392"),
            Color(hex: "#E9A449"),
            Color(hex: "#70B17E")
        ]

        return VStack(alignment: .leading, spacing: 12) {
            // Card header: title + golden count pill (never clips)
            HStack(alignment: .center, spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: "mappin.circle.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Color(hex: "#E0698B"))
                    Text(L10n.homeFootprintTitle)
                        .font(.system(size: 18, weight: .bold, design: .serif))
                        .foregroundStyle(paperInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }

                Spacer(minLength: 4)

                Text(L10n.homeFootprintCount(visitedCodes.count))
                    .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color(hex: "#5C4321"))
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color(hex: "#F4D37E")))
            }

            // Middle: Japan map on left, legend + washi-taped pockets on right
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
                    // Legend
                    VStack(alignment: .leading, spacing: 5) {
                        if recentVisitedNames.isEmpty {
                            legendDot(theme.palette.mapVisitedPrimary, L10n.homeVisited)
                        } else {
                            ForEach(Array(recentVisitedNames.enumerated()), id: \.offset) { idx, name in
                                legendDot(dotColors[idx % dotColors.count], L10n.homeVisitedPlace(name))
                            }
                        }
                        legendDot(theme.palette.mapUnvisited, L10n.homeNotYet)
                    }
                    .padding(.bottom, 2)

                    // Ticket pocket
                    NavigationLink(value: HomeRoute.tickets) {
                        pocketCard(
                            symbol: "ticket.fill",
                            iconColor: Color(hex: "#C8873A"),
                            bgColor: isDark ? Color(hex: "#4A3C29") : Color(hex: "#FBEED7"),
                            borderColor: Color(hex: "#E5C99A"),
                            tapeAsset: "tape_yellow",
                            title: L10n.homeTickets,
                            subtitle: L10n.homeTicketPocketSub(store.tickets.count)
                        )
                    }
                    .buttonStyle(.plain)

                    // Wishlist pocket
                    NavigationLink(value: HomeRoute.wishlist) {
                        pocketCard(
                            symbol: "heart.fill",
                            iconColor: Color(hex: "#DF6286"),
                            bgColor: isDark ? Color(hex: "#4A2E44") : Color(hex: "#FCE4EC"),
                            borderColor: Color(hex: "#F0B9CB"),
                            tapeAsset: "tape_pink",
                            title: L10n.homeWishlist,
                            subtitle: L10n.homeWishlistPocketSub(pendingWishlistCount)
                        )
                    }
                    .buttonStyle(.plain)
                }
                .frame(width: 132)
            }

            // Bottom action buttons: Long Image Export + Full Journal Archive
            HStack(spacing: 10) {
                Button {
                    onOpenSheet(.export)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(Color(hex: "#3E8E6E"))
                        Text(L10n.homeLongImage)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(paperInk)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        Capsule()
                            .fill(isDark ? Color.white.opacity(0.08) : Color(hex: "#FFFDF8"))
                    )
                    .overlay(
                        Capsule()
                            .stroke(paperBorder, lineWidth: 1.1)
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
                    .background(Capsule().fill(Color(hex: "#C57C2E")))
                    .shadow(color: Color(hex: "#C57C2E").opacity(0.25), radius: 4, y: 2)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 16)
        .padding(.bottom, 14)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(paperCardBg)
                .shadow(color: Color.black.opacity(0.08), radius: 10, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(paperBorder, lineWidth: 1.2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(paperBorder.opacity(0.9), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .padding(4)
        )
        .overlay(alignment: .top) {
            if UIImage(named: "tape_kraft") != nil {
                Image("tape_kraft")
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
                .frame(width: 9, height: 9)
                .overlay(Circle().stroke(Color.black.opacity(0.12), lineWidth: 0.5))
            Text(title)
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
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
                .stroke(borderColor.opacity(0.85), lineWidth: 1)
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
                    .font(.system(size: 17, weight: .bold, design: .serif))
                    .foregroundStyle(paperInk)
                Spacer()
                NavigationLink(value: HomeRoute.tickets) {
                    Text(L10n.homeViewTickets)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(paperInkSoft)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 2)

            if recent.isEmpty {
                NavigationLink(value: HomeRoute.tickets) {
                    HStack(spacing: 10) {
                        Image(systemName: "ticket.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Color(hex: "#C8873A"))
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
                            .foregroundStyle(paperInkSoft)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(paperCardBg.opacity(0.85))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(paperBorder, style: StrokeStyle(lineWidth: 1.2, dash: [5, 3]))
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

/// Warm cream grid-paper journal canvas (Nooka collage notebook style).
private struct NookaGridPaperBackground: View {
    var isDark: Bool

    var body: some View {
        ZStack {
            (isDark ? Color(hex: "#1C243D") : Color(hex: "#FCF7EC"))
            Canvas { ctx, size in
                let step: CGFloat = 18
                let lineColor = isDark
                    ? Color.white.opacity(0.06)
                    : Color(hex: "#E6DAC6").opacity(0.62)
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
                ctx.stroke(path, with: .color(lineColor), lineWidth: 0.8)
            }
        }
    }
}

/// Semi-transparent striped washi tape kept for reuse across journal views.
struct WashiTape: View {
    var color: Color

    var body: some View {
        ZStack {
            Rectangle()
                .fill(color.opacity(0.42))
            Canvas { ctx, size in
                var x: CGFloat = -size.height
                while x < size.width + size.height {
                    var p = Path()
                    p.move(to: CGPoint(x: x, y: size.height))
                    p.addLine(to: CGPoint(x: x + size.height, y: 0))
                    ctx.stroke(p, with: .color(Color.white.opacity(0.38)), lineWidth: 2.2)
                    x += 7
                }
            }
            Rectangle()
                .stroke(Color.white.opacity(0.35), lineWidth: 0.6)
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
