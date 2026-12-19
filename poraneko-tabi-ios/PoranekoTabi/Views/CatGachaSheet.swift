import SwiftUI
import UIKit

// MARK: - Cat Gacha ("小猫盲盒 · 今天去哪玩")

struct CatGachaSheet: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    @Environment(\.dismiss) private var dismiss

    var onOpenDetail: (TravelSpot) -> Void

    @State private var currentSeasonOnly = true
    @State private var selectedRegion: SpotRegionGroup? = nil
    @State private var drawnSpot: TravelSpot? = nil
    @State private var cheerIndex = 0
    @State private var catBounce = false
    @State private var cardFlipScale: CGFloat = 1.0
    @StateObject private var locator = CatGachaNearbyLocator()
    @State private var didInitialDraw = false

    private var candidatePool: [TravelSpot] {
        SpotCatalog.all.filter { spot in
            if let region = selectedRegion, spot.regionGroup != region {
                return false
            }
            if currentSeasonOnly {
                return spot.isCurrentlyInBestSeason || spot.seasons.contains(SpotSeason.current)
            }
            return true
        }
    }

    private var cheerText: String {
        let list = L10n.gachaCatCheers
        guard !list.isEmpty else { return "" }
        return list[cheerIndex % list.count]
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppCanvas()
                VStack(spacing: 14) {
                    filterRow
                    Spacer(minLength: 4)
                    centerStage
                    Spacer(minLength: 4)
                    bottomButtons
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 18)
            }
            .navigationTitle(L10n.gachaTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.spotsDone) { dismiss() }
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.palette.textTitle)
                }
            }
            .onAppear {
                locator.startIfAlreadyAuthorized()
                if locator.isResolved {
                    performInitialDrawIfNeeded()
                } else {
                    // 定位判断最多等一会儿，超时就按兜底规则先抽。
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                        performInitialDrawIfNeeded()
                    }
                }
            }
            .onChange(of: locator.isResolved) { resolved in
                if resolved {
                    performInitialDrawIfNeeded()
                }
            }
        }
    }

    // MARK: - Minimal Top Filters

    private var filterRow: some View {
        HStack(spacing: 8) {
            // Season scope pill toggle
            HStack(spacing: 4) {
                scopePill(
                    title: "\(SpotSeason.current.emoji) \(L10n.gachaScopeCurrentSeason)",
                    active: currentSeasonOnly
                ) {
                    currentSeasonOnly = true
                    drawRandomSpot(withHaptic: false)
                }
                scopePill(
                    title: L10n.gachaScopeAllYear,
                    active: !currentSeasonOnly
                ) {
                    currentSeasonOnly = false
                    drawRandomSpot(withHaptic: false)
                }
            }
            .padding(3)
            .background(
                Capsule().fill(theme.palette.cardBgSecondary.opacity(0.9))
            )

            Spacer(minLength: 4)

            // Compact Region Menu
            Menu {
                Button(L10n.gachaRegionAll) {
                    selectedRegion = nil
                    drawRandomSpot(withHaptic: false)
                }
                ForEach(SpotRegionGroup.allCases) { group in
                    Button(group.localizedTitle) {
                        selectedRegion = group
                        drawRandomSpot(withHaptic: false)
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "map.fill")
                        .font(.system(size: 11, weight: .bold))
                    Text(selectedRegion?.localizedTitle ?? L10n.gachaRegionAll)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundStyle(theme.palette.textPrimary)
                .padding(.horizontal, 11)
                .padding(.vertical, 7.5)
                .background(
                    Capsule()
                        .fill(theme.palette.cardBg)
                        .overlay(
                            Capsule().stroke(theme.palette.cardBorder, lineWidth: 1)
                        )
                )
            }
        }
    }

    private func scopePill(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .foregroundStyle(active ? .white : theme.palette.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Capsule().fill(active ? theme.palette.primaryButtonBottom : Color.clear)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Center Stage (Cat + Drawn Spot Journal Card)

    private var centerStage: some View {
        VStack(spacing: 14) {
            // Tappable Travel Cat Mascot
            Button {
                drawRandomSpot(withHaptic: true)
            } label: {
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [theme.palette.accentPink.opacity(0.28), theme.palette.cardBg.opacity(0.1)],
                                center: .center,
                                startRadius: 10,
                                endRadius: 56
                            )
                        )
                        .frame(width: 108, height: 108)

                    Image("sticker_cat_travel")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 88, height: 88)
                        .shadow(color: Color.black.opacity(0.12), radius: 6, y: 3)
                }
                .scaleEffect(catBounce ? 1.12 : 1.0)
                .rotationEffect(.degrees(catBounce ? -6 : 0))
            }
            .buttonStyle(.plain)

            if let spot = drawnSpot {
                drawnSpotCard(spot)
                    .scaleEffect(cardFlipScale)
            } else {
                Text(L10n.gachaEmptyPool)
                    .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(24)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(theme.palette.cardBg)
                    )
            }
        }
    }

    private func drawnSpotCard(_ spot: TravelSpot) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            // Decorative header strip
            HStack(spacing: 6) {
                if let pref = spot.prefecture {
                    Text("📍 \(pref.localizedName) · \(spot.regionGroup.localizedTitle)")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.palette.primaryButtonBottom)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                if spot.isCurrentlyInBestSeason {
                    Text("✨ \(L10n.spotDetailInSeasonNow)")
                        .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color(hex: "#9A5400"))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color(hex: "#FFE78A")))
                }
            }

            Text(spot.localizedName)
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .foregroundStyle(theme.palette.textTitle)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            if let drawnTag {
                HStack(spacing: 6) {
                    tagCapsule(drawnTag)
                    Spacer(minLength: 0)
                }
            }

            HStack(spacing: 6) {
                ForEach(spot.seasons) { season in
                    Text(season.pillTitle)
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundStyle(season.tintColor)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3.5)
                        .background(Capsule().fill(season.softBackground))
                }
                Text(spot.localizedBestTime)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Text(spot.localizedPhotoTip)
                .font(.system(size: 13.5, weight: .medium, design: .rounded))
                .foregroundStyle(theme.palette.textPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            // Cute cat encouragement bubble
            HStack(alignment: .top, spacing: 7) {
                Text("🐾")
                    .font(.system(size: 12))
                Text(cheerText)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(theme.palette.cardBgSecondary.opacity(0.8))
            )
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(theme.palette.cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(theme.palette.heroBannerBorder, lineWidth: 1.5)
                )
                .shadow(color: Color.black.opacity(0.08), radius: 12, y: 5)
        )
        .overlay(alignment: .top) {
            Image("tape_pink")
                .resizable()
                .scaledToFit()
                .frame(width: 78, height: 22)
                .offset(y: -11)
        }
        .padding(.top, 8)
    }

    /// 抽中结果的贴心小标签（只在能判断周边参考县、且景点没去过时显示）。
    private var drawnTag: CatGachaEngine.Tag? {
        guard let spot = drawnSpot else { return nil }
        return CatGachaEngine.tag(for: spot, context: gachaContext)
    }

    private func tagCapsule(_ tag: CatGachaEngine.Tag) -> some View {
        let isNearby = tag == .nearbyUnvisited
        return Text(isNearby ? L10n.gachaTagNearbyUnvisited : L10n.gachaTagFarUnvisited)
            .font(.system(size: 10.5, weight: .heavy, design: .rounded))
            .foregroundStyle(isNearby ? theme.palette.primaryButtonBottom : theme.palette.textPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                Capsule()
                    .fill(isNearby ? theme.palette.accentPink.opacity(0.22) : theme.palette.cardBgSecondary)
                    .overlay(
                        Capsule().stroke(
                            isNearby ? theme.palette.primaryButtonBottom.opacity(0.35) : theme.palette.cardBorder,
                            lineWidth: 1
                        )
                    )
            )
            .layoutPriority(1)
    }

    // MARK: - Bottom Button Group

    private var bottomButtons: some View {
        VStack(spacing: 10) {
            Button {
                drawRandomSpot(withHaptic: true)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "dice.fill")
                        .font(.system(size: 15, weight: .bold))
                    Text(drawnSpot == nil ? L10n.gachaDrawBtn : L10n.gachaRedrawBtn)
                        .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .shadow(color: theme.palette.primaryButtonBottom.opacity(0.28), radius: 8, y: 4)
                )
            }
            .buttonStyle(.plain)

            if let spot = drawnSpot {
                let inWishlist = store.isSpotInWishlist(spot)
                HStack(spacing: 10) {
                    Button {
                        store.toggleSpotWishlist(spot)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: inWishlist ? "heart.fill" : "heart")
                                .font(.system(size: 13, weight: .bold))
                            Text(inWishlist ? L10n.spotsBtnInWishlist : L10n.spotsBtnAddWishlist)
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .lineLimit(1)
                                .minimumScaleFactor(0.82)
                        }
                        .foregroundStyle(inWishlist ? theme.palette.primaryButtonBottom : theme.palette.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(inWishlist ? theme.palette.accentPink.opacity(0.2) : theme.palette.cardBg)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(
                                            inWishlist ? theme.palette.primaryButtonBottom.opacity(0.45) : theme.palette.cardBorder,
                                            lineWidth: 1.1
                                        )
                                )
                        )
                    }
                    .buttonStyle(.plain)

                    Button {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            onOpenDetail(spot)
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "book.pages.fill")
                                .font(.system(size: 13, weight: .bold))
                            Text(L10n.gachaViewDetail)
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .lineLimit(1)
                                .minimumScaleFactor(0.82)
                        }
                        .foregroundStyle(theme.palette.textTitle)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(theme.palette.cardBg)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(theme.palette.cardBorder, lineWidth: 1.1)
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// 周边参考县：本机定位（已授权且在日本境内）→ 最近一条手帐所在县 → 无。
    private var basePrefectureCode: String? {
        if let device = locator.devicePrefectureCode {
            return device
        }
        return store.entries.first(where: { $0.prefectureCode != nil })?.prefectureCode
    }

    private var visitedSpotIDs: Set<String> {
        var visited = Set(store.spotCheckIns.keys)
        let entries = store.entries
        for spot in SpotCatalog.all where !visited.contains(spot.id) {
            let names = Set([spot.nameZH, spot.nameJA, spot.nameEN].map { $0.lowercased() })
            let hitEntry = entries.contains { entry in
                guard entry.prefectureCode == spot.prefectureCode else { return false }
                let name = entry.spotName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                guard !name.isEmpty else { return false }
                return names.contains(name) || names.contains(where: { $0.count >= 2 && name.contains($0) })
            }
            if hitEntry {
                visited.insert(spot.id)
                continue
            }
            if let item = store.wishlistItem(for: spot), item.isVisited {
                visited.insert(spot.id)
            }
        }
        return visited
    }

    private var gachaContext: CatGachaEngine.Context {
        var lit = store.visitedPrefectureCodes
        for spot in SpotCatalog.all where store.isSpotCheckedIn(spot.id) {
            lit.insert(spot.prefectureCode)
        }
        return CatGachaEngine.Context(
            basePrefectureCode: basePrefectureCode,
            regionFiltered: selectedRegion != nil,
            visitedSpotIDs: visitedSpotIDs,
            litPrefectureCodes: lit
        )
    }

    private func performInitialDrawIfNeeded() {
        guard !didInitialDraw else { return }
        didInitialDraw = true
        drawRandomSpot(withHaptic: false)
    }

    private func drawRandomSpot(withHaptic: Bool) {
        let pool = candidatePool
        guard !pool.isEmpty else {
            drawnSpot = nil
            return
        }
        if withHaptic {
            let gen = UIImpactFeedbackGenerator(style: .medium)
            gen.impactOccurred()
        }
        didInitialDraw = true
        let next = CatGachaEngine.draw(from: pool, previousID: drawnSpot?.id, context: gachaContext) ?? pool.first
        withAnimation(.spring(response: 0.24, dampingFraction: 0.5)) {
            catBounce = true
            cardFlipScale = 0.94
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            drawnSpot = next
            cheerIndex = Int.random(in: 0..<3)
            withAnimation(.spring(response: 0.34, dampingFraction: 0.68)) {
                catBounce = false
                cardFlipScale = 1.0
            }
        }
    }
}
