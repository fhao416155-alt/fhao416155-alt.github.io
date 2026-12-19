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
                        VStack(spacing: 16) {
                            hero
                            if let entry = store.featuredEntry {
                                NavigationLink(value: HomeRoute.entry(entry.id)) {
                                    featuredCard(entry)
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("home.featured")
                            } else {
                                emptyCard
                            }
                            NavigationLink(value: HomeRoute.archive) {
                                Text(L10n.homeArchive)
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundStyle(theme.palette.textTitle)
                                    .frame(maxWidth: .infinity, alignment: .trailing)
                            }
                            .buttonStyle(.plain)
                            HStack(alignment: .top, spacing: 12) {
                                mapCard
                                VStack(spacing: 10) {
                                    NavigationLink(value: HomeRoute.tickets) {
                                        actionCard(
                                            symbol: "ticket.fill",
                                            tint: theme.palette.accentGold,
                                            title: L10n.homeTickets,
                                            subtitle: L10n.countMai(store.tickets.count)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                    NavigationLink(value: HomeRoute.wishlist) {
                                        actionCard(
                                            symbol: "heart.fill",
                                            tint: theme.palette.accentPink,
                                            title: L10n.homeWishlist,
                                            subtitle: L10n.countKen(store.wishlist.filter { !$0.isVisited }.count)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                    Button {
                                        onOpenSheet(.export)
                                    } label: {
                                        actionCard(
                                            symbol: "photo.on.rectangle.angled",
                                            tint: theme.palette.accentGreen,
                                            title: L10n.homeLongImage,
                                            subtitle: L10n.homeLongSub
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 4)
                        .padding(.bottom, 24)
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
            headerButton("paintpalette.fill") { onOpenSheet(.theme) }
                .accessibilityLabel(L10n.themeTitle)
                .accessibilityIdentifier("home.theme")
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

    private var hero: some View {
        let visited = store.visitedPrefectureCodes
        let latest = store.entries.first
        let name = latest?.prefectureCode.flatMap { PrefectureCatalog.prefecture(code: $0)?.shortName } ?? ""
        let souvenir = latest?.prefectureCode.flatMap { PrefectureCatalog.prefecture(code: $0)?.localizedSouvenir }
        return ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [theme.palette.heroBannerTop, theme.palette.heroBannerBottom],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(theme.palette.heroBannerBorder, lineWidth: 1.6)
                )
            HStack(spacing: 8) {
                CatMascotView(accessoryID: nil)
                    .frame(width: 108, height: 108)
                    .offset(y: 8)
                VStack(alignment: .leading, spacing: 8) {
                    Text(visited.isEmpty ? L10n.heroEmpty : L10n.heroProgress(prefecture: name, count: visited.count))
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundStyle(theme.palette.heroBannerTitle)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if let souvenir {
                        HStack(spacing: 6) {
                            Text(L10n.heroNew)
                                .font(.system(size: 10, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(theme.palette.primaryButtonBottom))
                            Text(L10n.heroSticker(souvenir))
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(theme.palette.heroBannerSub)
                                .lineLimit(1)
                        }
                    }
                    progressBar(value: CGFloat(visited.count) / 47)
                }
                .padding(.trailing, 14)
                .padding(.vertical, 14)
            }
        }
        .frame(height: 112)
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
        .frame(height: 8)
    }

    private func featuredCard(_ entry: JournalEntry) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack(alignment: .topLeading) {
                EntryPhoto(entry: entry)
                    .frame(height: 230)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                HStack(spacing: 4) {
                    Image(systemName: "mappin.circle.fill")
                    Text(L10n.homeTodayPhoto)
                }
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(theme.palette.textPrimary)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Capsule().fill(theme.palette.cardBg.opacity(0.92)))
                .padding(10)
                if let ticketID = entry.linkedTicketID,
                   let ticket = store.tickets.first(where: { $0.id == ticketID }) {
                    VStack(alignment: .trailing, spacing: 0) {
                        Spacer()
                        HStack {
                            Spacer()
                            VStack(alignment: .leading, spacing: 2) {
                                Text("TICKET")
                                    .font(.system(size: 9, weight: .heavy, design: .rounded))
                                Text(ticket.title)
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(theme.palette.textPrimary)
                            .padding(8)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(theme.palette.cardBgSecondary.opacity(0.94))
                                    .rotationEffect(.degrees(-6))
                            )
                        }
                    }
                    .padding(10)
                }
            }
            HStack {
                Label(entry.placeLine, systemImage: "mappin.and.ellipse")
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textPrimary)
                    .lineLimit(1)
                Spacer()
                HStack(spacing: 4) {
                    WeatherGlyph(symbol: entry.weather, size: 16)
                    Text(EXIFDate.dayString(entry.captureDate))
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(theme.palette.textSecondary)
                }
            }
            HStack {
                tagRow(entry.moodTags)
                Spacer(minLength: 8)
                StarRow(rating: entry.rating, tint: theme.palette.accentGold)
            }
        }
        .padding(12)
        .themedCard()
    }

    private func tagRow(_ tags: [String]) -> some View {
        let fills = [theme.palette.accentPink.opacity(0.25), theme.palette.accentGreen.opacity(0.25), theme.palette.accentGold.opacity(0.35)]
        let inks = [theme.palette.accentPink, theme.palette.accentGreen, theme.palette.textPrimary]
        return HStack(spacing: 6) {
            ForEach(Array(tags.prefix(3).enumerated()), id: \.offset) { index, tag in
                TagChip(text: L10n.mood(tag), fill: fills[index % fills.count], textColor: inks[index % inks.count])
            }
        }
    }

    private var emptyCard: some View {
        VStack(spacing: 8) {
            CatMascotView(accessoryID: nil)
                .frame(width: 120, height: 120)
            Text(L10n.homeEmptyTitle)
                .font(.system(size: 16, weight: .heavy, design: .rounded))
                .foregroundStyle(theme.palette.textPrimary)
            Text(L10n.homeEmptyBody)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(theme.palette.textSecondary)
                .multilineTextAlignment(.center)
            Button(action: { showCapture = true }) {
                Text(L10n.tabCapture)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(theme.palette.primaryButtonBottom))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .themedCard()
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
                    Spacer()
                    Text(L10n.countKen(store.visitedPrefectureCodes.count))
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.palette.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(theme.palette.accentGold.opacity(0.35)))
                }
                JapanMapCanvas(interactive: false)
                    .frame(height: 150)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                HStack(spacing: 10) {
                    legendDot(theme.palette.mapVisitedPrimary, L10n.homeVisited)
                    legendDot(theme.palette.mapUnvisited, L10n.homeNotYet)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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
        }
    }

    private func actionCard(symbol: String, tint: Color, title: String, subtitle: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 36, height: 36)
                .background(Circle().fill(tint.opacity(0.18)))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textPrimary)
                Text(subtitle)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .themedCard(radius: 18)
    }
}
