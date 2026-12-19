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

    var body: some View {
        NavigationStack {
            ZStack {
                AppCanvas()
                    .allowsHitTesting(false)
                VStack(spacing: 0) {
                    header
                        .padding(.horizontal, 18)
                        .padding(.top, 8)
                        .padding(.bottom, 8)
                        .zIndex(10)
                    ScrollView {
                        VStack(spacing: 14) {
                            passportStrip
                            if let entry = store.featuredEntry {
                                featuredDesk(entry)
                            } else {
                                emptyDesk
                            }
                            toolsRow
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 2)
                        .padding(.bottom, 28)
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

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            CatAvatarView(size: 52)
            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.homeTitle)
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textTitle)
                Text(L10n.homeSubtitle)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
            }
            Spacer()
            headerButton("bell.fill") { onOpenSheet(.notices) }
                .accessibilityLabel(L10n.noticesTitle)
                .accessibilityIdentifier("home.notices")
        }
    }

    private func headerButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(theme.palette.textTitle)
                .frame(width: 40, height: 40)
                .background(
                    Circle().fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg)
                )
                .overlay(Circle().stroke(theme.palette.cardBorder.opacity(0.7), lineWidth: 1))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(HeaderIconButtonStyle())
    }

    // MARK: - Build 12: 旅猫制霸护照条 (compact passport strip)

    private var passportStrip: some View {
        let visited = store.visitedPrefectureCodes
        let latest = store.entries.first
        let name = latest?.prefectureCode.flatMap { PrefectureCatalog.prefecture(code: $0)?.shortName } ?? ""
        let souvenir = latest?.prefectureCode.flatMap { PrefectureCatalog.prefecture(code: $0)?.localizedSouvenir }
        return Button {
            switchTab(.cat)
        } label: {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [theme.palette.heroBannerTop, theme.palette.heroBannerBottom],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(theme.palette.heroBannerBorder, lineWidth: 1.4)
                    )
                HStack(spacing: 6) {
                    CatMascotView(accessoryID: nil)
                        .frame(width: 70, height: 70)
                        .offset(y: 4)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(visited.isEmpty ? L10n.heroEmpty : L10n.heroProgress(prefecture: name, count: visited.count))
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundStyle(theme.palette.heroBannerTitle)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        HStack(spacing: 6) {
                            progressBar(value: CGFloat(visited.count) / 47)
                            if let souvenir {
                                HStack(spacing: 4) {
                                    Text(L10n.heroNew)
                                        .font(.system(size: 9, weight: .heavy, design: .rounded))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(theme.palette.primaryButtonBottom))
                                    Text(L10n.heroSticker(souvenir))
                                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                        .foregroundStyle(theme.palette.heroBannerSub)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.7)
                                }
                                .layoutPriority(1)
                            }
                        }
                    }
                    Spacer(minLength: 2)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundStyle(theme.palette.heroBannerTitle.opacity(0.85))
                        .padding(.trailing, 12)
                }
                .padding(.leading, 6)
            }
            .frame(height: 74)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.passport")
    }

    private func progressBar(value: CGFloat) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(theme.palette.heroBannerTitle.opacity(0.22))
                Capsule()
                    .fill(theme.palette.accentGold)
                    .frame(width: max(8, geo.size.width * min(1, value)))
            }
        }
        .frame(minWidth: 28)
        .frame(height: 7)
    }

    // MARK: - Build 12: 今日拍立得手帐桌 (left tilted polaroid + right journal memo)

    private let polaroidAspect: CGFloat = 1170.0 / 1440.0
    private let deskHeight: CGFloat = 272
    private let paperInk = Color(hex: "#4A382C")
    private let paperInkSoft = Color(hex: "#8A7362")

    private var deskIsDark: Bool { theme.palette.isDark }

    private var deskFill: LinearGradient {
        LinearGradient(
            colors: deskIsDark
                ? [Color(hex: "#2C3A6B").opacity(0.94), Color(hex: "#22305C").opacity(0.94)]
                : [Color(hex: "#FFF9EE").opacity(0.94), Color(hex: "#FBEEDC").opacity(0.94)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var memoPaper: Color { deskIsDark ? Color(hex: "#33427A") : Color(hex: "#FFFDF7") }
    private var memoInk: Color { deskIsDark ? Color(hex: "#F4F1FF") : paperInk }
    private var memoInkSoft: Color { deskIsDark ? Color(hex: "#C9D0EE") : paperInkSoft }

    private func deskBackground() -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(deskFill)
            // faint journal dot grid
            Canvas { ctx, size in
                let step: CGFloat = 14
                let dot = deskIsDark ? Color.white.opacity(0.07) : Color(hex: "#C9A77E").opacity(0.22)
                var y: CGFloat = 8
                while y < size.height {
                    var x: CGFloat = 8
                    while x < size.width {
                        ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2, height: 2)), with: .color(dot))
                        x += step
                    }
                    y += step
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(deskIsDark ? Color.white.opacity(0.14) : Color(hex: "#E8D3B4"), lineWidth: 1.2)
        }
        .shadow(color: Color.black.opacity(0.10), radius: 10, y: 5)
    }

    private func featuredDesk(_ entry: JournalEntry) -> some View {
        let behind = store.entries.first(where: { $0.id != entry.id })
        return HStack(alignment: .center, spacing: 6) {
            NavigationLink(value: HomeRoute.entry(entry.id)) {
                polaroidStack(front: entry, behind: behind)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.featured")
            .frame(maxWidth: .infinity)

            memoCard(entry)
                .frame(width: 132)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(height: deskHeight)
        .background(deskBackground())
    }

    /// Whole polaroid, never cropped: the saved card keeps its 1170:1440 ratio with scaledToFit.
    private func polaroidImage(_ entry: JournalEntry) -> some View {
        ZStack {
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
        }
        .aspectRatio(polaroidAspect, contentMode: .fit)
    }

    private func polaroidStack(front: JournalEntry, behind: JournalEntry?) -> some View {
        GeometryReader { geo in
            let maxH = geo.size.height - 14
            let maxW = geo.size.width - 14
            let h = min(maxH, maxW / polaroidAspect)
            let w = h * polaroidAspect
            ZStack {
                if let behind {
                    polaroidImage(behind)
                        .frame(width: w, height: h)
                        .overlay(Rectangle().stroke(Color.white.opacity(0.9), lineWidth: 1))
                        .shadow(color: Color.black.opacity(0.14), radius: 5, y: 3)
                        .rotationEffect(.degrees(4.5))
                        .offset(x: 12, y: 4)
                }
                polaroidImage(front)
                    .frame(width: w, height: h)
                    .shadow(color: Color.black.opacity(0.20), radius: 7, y: 4)
                    .overlay(alignment: .top) {
                        WashiTape(color: theme.palette.accentPink)
                            .frame(width: w * 0.46, height: 18)
                            .rotationEffect(.degrees(-4))
                            .offset(y: -8)
                    }
                    .rotationEffect(.degrees(-2.2))
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .contentShape(Rectangle())
    }

    private func memoCard(_ entry: JournalEntry) -> some View {
        let noteText = entry.spotNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? entry.foodNotes.trimmingCharacters(in: .whitespacesAndNewlines)
            : entry.spotNotes.trimmingCharacters(in: .whitespacesAndNewlines)
        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 4) {
                Image(systemName: "camera.fill")
                    .font(.system(size: 9, weight: .bold))
                Text(L10n.homeTodayPhoto)
                    .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(deskIsDark ? Color(hex: "#FFE39A") : Color(hex: "#B5602A"))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(theme.palette.accentGold.opacity(deskIsDark ? 0.22 : 0.32))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .stroke(style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                    .foregroundStyle((deskIsDark ? Color(hex: "#FFE39A") : Color(hex: "#C98A4B")).opacity(0.7))
            )
            .rotationEffect(.degrees(-2))

            Label {
                Text(entry.placeLine.isEmpty ? L10n.homeTitle : entry.placeLine)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
            } icon: {
                Image(systemName: "mappin.and.ellipse")
                    .foregroundStyle(theme.palette.accentPink)
            }
            .font(.system(size: 16, weight: .heavy, design: .rounded))
            .foregroundStyle(memoInk)

            HStack(spacing: 4) {
                WeatherGlyph(symbol: entry.weather, size: 14)
                Text(EXIFDate.dayString(entry.captureDate))
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(memoInkSoft)
                    .lineLimit(1)
            }

            StarRow(rating: entry.rating, tint: theme.palette.accentGold, size: 11)

            if !noteText.isEmpty {
                Text(noteText)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(memoInkSoft)
                    .lineLimit(2)
            } else if !entry.moodTags.isEmpty {
                tagRow(entry.moodTags)
            }

            Spacer(minLength: 2)

            NavigationLink(value: HomeRoute.archive) {
                HStack(spacing: 3) {
                    Text(L10n.homeArchive)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Image(systemName: "arrow.right")
                        .font(.system(size: 9, weight: .heavy))
                }
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(theme.palette.primaryButtonBottom))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.archive")
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(memoPaper)
                .shadow(color: Color.black.opacity(0.10), radius: 4, y: 2)
        )
        .overlay(alignment: .topTrailing) {
            Circle()
                .stroke(theme.palette.accentPink.opacity(0.55), style: StrokeStyle(lineWidth: 1.2, dash: [2.5, 2]))
                .frame(width: 30, height: 30)
                .overlay(
                    Image(systemName: "pawprint.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.palette.accentPink.opacity(0.6))
                        .rotationEffect(.degrees(18))
                )
                .offset(x: 6, y: -6)
        }
        .rotationEffect(.degrees(1.2))
    }

    private func tagRow(_ tags: [String]) -> some View {
        let fills = [theme.palette.accentPink.opacity(0.25), theme.palette.accentGreen.opacity(0.25), theme.palette.accentGold.opacity(0.35)]
        let inks = [theme.palette.accentPink, theme.palette.accentGreen, theme.palette.textPrimary]
        return HStack(spacing: 6) {
            ForEach(Array(tags.prefix(2).enumerated()), id: \.offset) { index, tag in
                TagChip(text: L10n.mood(tag), fill: fills[index % fills.count], textColor: inks[index % inks.count])
            }
        }
    }

    private var emptyDesk: some View {
        HStack(alignment: .center, spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Color(hex: "#FFFDF8"))
                    .shadow(color: Color.black.opacity(0.12), radius: 5, y: 3)
                VStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(Color(hex: "#F6EEE0"))
                        .overlay(
                            CatMascotView(accessoryID: nil)
                                .padding(8)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .stroke(Color(hex: "#C9A77E"), style: StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
                        )
                        .padding(.horizontal, 10)
                        .padding(.top, 10)
                    Text(L10n.homeEmptyTitle)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(paperInkSoft)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.horizontal, 6)
                        .padding(.bottom, 8)
                }
            }
            .aspectRatio(polaroidAspect, contentMode: .fit)
            .overlay(alignment: .top) {
                WashiTape(color: theme.palette.accentPink)
                    .frame(width: 70, height: 18)
                    .rotationEffect(.degrees(-4))
                    .offset(y: -8)
            }
            .rotationEffect(.degrees(-2.2))
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.homeTodayPhoto)
                    .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(deskIsDark ? Color(hex: "#FFE39A") : Color(hex: "#B5602A"))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 5).fill(theme.palette.accentGold.opacity(0.32)))
                Text(L10n.homeEmptyBody)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(memoInk)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 2)
                Button(action: { showCapture = true }) {
                    HStack(spacing: 4) {
                        Image(systemName: "camera.fill")
                        Text(L10n.tabCapture)
                            .lineLimit(1)
                    }
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(theme.palette.primaryButtonBottom))
                }
                .buttonStyle(.plain)
            }
            .padding(10)
            .frame(width: 132)
            .frame(maxHeight: .infinity, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(memoPaper)
                    .shadow(color: Color.black.opacity(0.10), radius: 4, y: 2)
            )
            .rotationEffect(.degrees(1.2))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(height: deskHeight)
        .background(deskBackground())
    }

    // MARK: - Bottom travel journal tools

    private var toolsRow: some View {
        HStack(alignment: .top, spacing: 12) {
            mapCard
            VStack(spacing: 9) {
                NavigationLink(value: HomeRoute.tickets) {
                    journalToolCard(
                        symbol: "ticket.fill",
                        tint: Color(hex: "#C98A3C"),
                        paper: deskIsDark ? Color(hex: "#4A3B2A") : Color(hex: "#FBEBCF"),
                        title: L10n.homeTickets,
                        subtitle: L10n.countMai(store.tickets.count)
                    )
                }
                .buttonStyle(.plain)
                NavigationLink(value: HomeRoute.wishlist) {
                    journalToolCard(
                        symbol: "heart.fill",
                        tint: Color(hex: "#E0607F"),
                        paper: deskIsDark ? Color(hex: "#4A3048") : Color(hex: "#FDE4EC"),
                        title: L10n.homeWishlist,
                        subtitle: L10n.countKen(store.wishlist.filter { !$0.isVisited }.count)
                    )
                }
                .buttonStyle(.plain)
                Button {
                    onOpenSheet(.export)
                } label: {
                    journalToolCard(
                        symbol: "photo.on.rectangle.angled",
                        tint: Color(hex: "#4E9A78"),
                        paper: deskIsDark ? Color(hex: "#27443F") : Color(hex: "#DFF2E6"),
                        title: L10n.homeLongImage,
                        subtitle: L10n.homeLongSub
                    )
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var mapCard: some View {
        Button {
            switchTab(.map)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label(L10n.homeMap, systemImage: "mappin.circle.fill")
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .foregroundStyle(theme.palette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer(minLength: 4)
                    Text(L10n.countKen(store.visitedPrefectureCodes.count))
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.palette.isDark ? Color(hex: "#3A2A10") : theme.palette.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(theme.palette.accentGold.opacity(0.55)))
                }
                JapanMapCanvas(interactive: false)
                    .frame(height: 142)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                HStack(spacing: 10) {
                    legendDot(theme.palette.mapVisitedPrimary, L10n.homeVisited)
                    legendDot(theme.palette.mapUnvisited, L10n.homeNotYet)
                }
                .padding(.top, 2)
                .padding(.bottom, 2)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .themedCard()
        }
        .buttonStyle(.plain)
    }

    private func legendDot(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(theme.palette.textSecondary)
                .lineLimit(1)
        }
    }

    private func journalToolCard(symbol: String, tint: Color, paper: Color, title: String, subtitle: String) -> some View {
        let ink = theme.palette.isDark ? Color.white : Color(hex: "#4A382C")
        let inkSoft = theme.palette.isDark ? Color.white.opacity(0.78) : Color(hex: "#7A6454")
        return HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(theme.palette.isDark ? Color.white : tint)
                .frame(width: 34, height: 34)
                .background(Circle().fill(theme.palette.isDark ? tint.opacity(0.55) : Color.white.opacity(0.75)))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundStyle(ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(subtitle)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(inkSoft)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .heavy))
                .foregroundStyle(inkSoft)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(paper)
                .shadow(color: Color.black.opacity(0.08), radius: 4, y: 2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(tint.opacity(0.35), lineWidth: 1.2)
        )
        // washi tape corner
        .overlay(alignment: .topLeading) {
            WashiTape(color: tint)
                .frame(width: 26, height: 9)
                .rotationEffect(.degrees(-38))
                .offset(x: -5, y: 3)
                .opacity(0.85)
        }
    }
}

/// Semi-transparent striped washi tape used on the home journal desk.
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
