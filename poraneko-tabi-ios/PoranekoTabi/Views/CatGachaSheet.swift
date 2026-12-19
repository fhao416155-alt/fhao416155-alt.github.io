import SwiftUI
import UIKit

// MARK: - Cat Gacha ("小猫抽签 · 今天去哪玩")

struct CatGachaSheet: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    @Environment(\.dismiss) private var dismiss

    var initialSpot: TravelSpot?
    var initialTag: CatGachaEngine.Tag?
    var onSpotDrawn: ((TravelSpot) -> Void)?
    var onOpenDetail: (TravelSpot) -> Void

    private enum DrawPhase: Equatable {
        case idle
        case shaking
        case stickOut
        case revealed
    }

    @State private var currentSeasonOnly = true
    @State private var selectedRegion: SpotRegionGroup? = nil
    @State private var drawnSpot: TravelSpot?
    @State private var drawnSpotTag: CatGachaEngine.Tag?
    @State private var cheerIndex: Int

    // 3-beat Omikuji Shake Animation State (ONLY wooden box & stick animate; cat stays 100% still!)
    @State private var phase: DrawPhase
    @State private var animationToken: Int = 0
    @State private var shakeAngle: Double = 0
    @State private var shakeOffsetX: CGFloat = 0
    @State private var shakeOffsetY: CGFloat = 0
    @State private var stickProgress: CGFloat = 0
    @State private var sparkleBurst: Bool = false
    @State private var glowExpand: Bool = false
    @State private var cardRevealScale: CGFloat
    @State private var cardRevealOpacity: Double

    @StateObject private var locator = CatGachaNearbyLocator()

    init(
        initialSpot: TravelSpot? = nil,
        initialTag: CatGachaEngine.Tag? = nil,
        onSpotDrawn: ((TravelSpot) -> Void)? = nil,
        onOpenDetail: @escaping (TravelSpot) -> Void
    ) {
        self.initialSpot = initialSpot
        self.initialTag = initialTag
        self.onSpotDrawn = onSpotDrawn
        self.onOpenDetail = onOpenDetail
        _drawnSpot = State(initialValue: initialSpot)
        _drawnSpotTag = State(initialValue: initialTag)
        _phase = State(initialValue: initialSpot == nil ? .idle : .revealed)
        _cardRevealScale = State(initialValue: initialSpot == nil ? 0.92 : 1.0)
        _cardRevealOpacity = State(initialValue: initialSpot == nil ? 0 : 1)
        _cheerIndex = State(initialValue: Int.random(in: 0..<3))
    }

    private var isAnimating: Bool {
        phase == .shaking || phase == .stickOut
    }

    private var candidatePool: [TravelSpot] {
        CatGachaEngine.defaultPool(
            currentSeasonOnly: currentSeasonOnly,
            selectedRegion: selectedRegion
        )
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
                VStack(spacing: 12) {
                    filterRow
                    Spacer(minLength: 4)
                    centerStage
                    Spacer(minLength: 4)
                    bottomButtons
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 16)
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
                    guard !isAnimating else { return }
                    currentSeasonOnly = true
                    resetToIdleOnFilterChange()
                }
                scopePill(
                    title: L10n.gachaScopeAllYear,
                    active: !currentSeasonOnly
                ) {
                    guard !isAnimating else { return }
                    currentSeasonOnly = false
                    resetToIdleOnFilterChange()
                }
            }
            .padding(3)
            .background(
                Capsule()
                    .fill(theme.palette.cardBg)
                    .overlay(
                        Capsule().stroke(theme.palette.cardBorder, lineWidth: 1)
                    )
            )

            Spacer(minLength: 4)

            // Region filter menu
            Menu {
                Button {
                    selectedRegion = nil
                    resetToIdleOnFilterChange()
                } label: {
                    if selectedRegion == nil {
                        Label(L10n.gachaRegionAll, systemImage: "checkmark")
                    } else {
                        Text(L10n.gachaRegionAll)
                    }
                }
                ForEach(SpotRegionGroup.allCases) { group in
                    Button {
                        selectedRegion = group
                        resetToIdleOnFilterChange()
                    } label: {
                        if selectedRegion == group {
                            Label(group.localizedTitle, systemImage: "checkmark")
                        } else {
                            Text(group.localizedTitle)
                        }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "map")
                        .font(.system(size: 11.5, weight: .bold))
                    Text(selectedRegion?.localizedTitle ?? L10n.gachaRegionAll)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9.5, weight: .bold))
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
            .disabled(isAnimating)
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
        .disabled(isAnimating)
    }

    // MARK: - Center Stage (Dual-Layer Still Cat + Independent Shaking Box -> Stick Out -> Revealed Card)

    @ViewBuilder
    private var centerStage: some View {
        if candidatePool.isEmpty {
            VStack(spacing: 16) {
                Image("cat_base")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 170, height: 170)
                    .opacity(0.85)

                Text(L10n.gachaEmptyPool)
                    .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(20)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(theme.palette.cardBg)
                    )
            }
        } else if phase == .revealed, let spot = drawnSpot {
            revealedStage(spot)
        } else {
            shakerInteractiveStage
        }
    }

    // MARK: - Beat 0 / 1 / 2: Still Calico Cat + Independently Shaking Wooden Omikuji Box

    private var shakerInteractiveStage: some View {
        VStack(spacing: 14) {
            // Interactive status prompt pill
            statusPromptPill

            // Dual-layer tappable stage: Back layer cat stays 100% STILL; Front layer box shakes independently!
            Button {
                startShakeDraw()
            } label: {
                ZStack {
                    // Warm ambient aura
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: phase == .stickOut
                                    ? [Color(hex: "#FFD97D").opacity(0.42), theme.palette.accentPink.opacity(0.18), .clear]
                                    : [theme.palette.accentPink.opacity(0.24), Color(hex: "#FFE7B8").opacity(0.18), .clear],
                                center: .center,
                                startRadius: 16,
                                endRadius: 138
                            )
                        )
                        .frame(width: 276, height: 276)
                        .scaleEffect(glowExpand ? 1.16 : 1.0)

                    // Golden expanding ring on stick reveal (centered on the wooden box)
                    if phase == .stickOut {
                        Circle()
                            .stroke(Color(hex: "#F5B841").opacity(glowExpand ? 0.0 : 0.65), lineWidth: 3)
                            .frame(width: 140, height: 140)
                            .scaleEffect(glowExpand ? 1.55 : 0.85)
                            .offset(x: 42, y: 24)
                    }

                    // Sparkles & sakura petals around the wooden shaker box
                    sparkleAccentLayer
                        .offset(x: 34, y: 12)

                    // LAYER 1 (BACK): Calico Cat sitting calmly — NEVER shakes, rotates, or moves!
                    Image("cat_base")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 244, height: 244)
                        .shadow(color: Color.black.opacity(0.1), radius: 10, y: 6)
                        .offset(x: -26, y: 6)
                        .zIndex(1)

                    // LAYER 2 (FRONT): Independent wooden omikuji box + hidden bamboo stick
                    ZStack {
                        // Emerging Japanese bamboo fortune stick (behind opaque wooden box, shoots UP out of top hole)
                        ZStack {
                            Circle()
                                .fill(Color(hex: "#FFD86B").opacity(0.6))
                                .frame(width: 44, height: 44)
                                .blur(radius: 10)
                                .offset(y: -44)
                                .opacity(Double(stickProgress))

                            Image("omikuji_stick")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 30, height: 112)
                                .shadow(color: Color(hex: "#C75B12").opacity(0.28), radius: 6, y: 2)
                        }
                        .rotationEffect(.degrees(Double(stickProgress) * 7))
                        .offset(x: stickProgress * 5, y: 10 - stickProgress * 76)
                        .scaleEffect(0.65 + stickProgress * 0.38)
                        .opacity(stickProgress > 0.02 ? Double(min(1, stickProgress * 1.5)) : 0)
                        .zIndex(1)

                        // Independent wooden hexagonal omikuji box (ONLY this shakes!)
                        Image("omikuji_shaker_box")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 108, height: 108)
                            .shadow(color: Color.black.opacity(0.18), radius: 9, y: 5)
                            .rotationEffect(.degrees(shakeAngle), anchor: .bottom)
                            .offset(x: shakeOffsetX, y: shakeOffsetY)
                            .zIndex(2)

                        // Cute rattle marks flanking ONLY the wooden box when shaking
                        if phase == .shaking {
                            HStack {
                                Text("彡")
                                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                                    .foregroundStyle(Color(hex: "#E58B3A").opacity(0.82))
                                    .rotationEffect(.degrees(-26))
                                    .offset(x: -10, y: -4)
                                Spacer()
                                Text("彡")
                                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                                    .foregroundStyle(Color(hex: "#E58B3A").opacity(0.82))
                                    .scaleEffect(x: -1, y: 1)
                                    .rotationEffect(.degrees(26))
                                    .offset(x: 10, y: -4)
                            }
                            .frame(width: 132)
                            .transition(.opacity)
                            .zIndex(3)
                        }
                    }
                    .offset(x: 42, y: 34)
                    .zIndex(2)
                }
                .frame(height: 292)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isAnimating)

            // Subtitle hint below stage
            Text(L10n.homeGachaTapHint)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(theme.palette.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
        }
    }

    private var statusPromptPill: some View {
        let text: String
        let icon: String
        switch phase {
        case .idle:
            text = L10n.gachaTapToShake
            icon = "hand.tap.fill"
        case .shaking:
            text = L10n.gachaShaking
            icon = "sparkles"
        case .stickOut:
            text = L10n.gachaStickOut
            icon = "star.fill"
        case .revealed:
            text = L10n.gachaShrineBadge
            icon = "sparkles"
        }

        return HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(phase == .stickOut ? Color(hex: "#D97706") : theme.palette.primaryButtonBottom)
            Text(text)
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(theme.palette.textTitle)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            Capsule()
                .fill(theme.palette.cardBg.opacity(0.96))
                .overlay(
                    Capsule().stroke(
                        phase == .stickOut ? Color(hex: "#F5B841").opacity(0.75) : theme.palette.cardBorder,
                        lineWidth: 1.2
                    )
                )
                .shadow(color: Color.black.opacity(0.06), radius: 6, y: 3)
        )
    }

    private var sparkleAccentLayer: some View {
        let items: [(symbol: String, color: Color, x: CGFloat, y: CGFloat, size: CGFloat)] = [
            ("✦", Color(hex: "#F5B841"), -72, -62, 16),
            ("🌸", Color(hex: "#FF8FAB"), 76, -56, 15),
            ("✧", Color(hex: "#FF9F43"), -82, 16, 14),
            ("✦", Color(hex: "#F5B841"), 82, 20, 15),
            ("🌸", Color(hex: "#FF8FAB"), -42, -90, 13),
            ("✧", Color(hex: "#F5B841"), 48, -86, 14),
        ]

        return ZStack {
            ForEach(0..<items.count, id: \.self) { idx in
                let item = items[idx]
                Text(item.symbol)
                    .font(.system(size: item.size, weight: .bold))
                    .foregroundStyle(item.color)
                    .offset(
                        x: sparkleBurst ? item.x : item.x * 0.3,
                        y: sparkleBurst ? item.y : item.y * 0.3
                    )
                    .scaleEffect(sparkleBurst ? 1.05 : 0.3)
                    .opacity(sparkleBurst ? 0.92 : 0)
            }
        }
    }

    // MARK: - Beat 3: Revealed Fortune Spot Card Stage

    private func revealedStage(_ spot: TravelSpot) -> some View {
        VStack(spacing: 10) {
            // Compact tappable cat + wooden shaker fortune badge header
            Button {
                startShakeDraw()
            } label: {
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [theme.palette.accentPink.opacity(0.26), theme.palette.cardBg.opacity(0.1)],
                                    center: .center,
                                    startRadius: 6,
                                    endRadius: 36
                                )
                            )
                            .frame(width: 66, height: 66)

                        Image("cat_base")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 68, height: 68)
                            .offset(x: -6, y: 2)
                            .shadow(color: Color.black.opacity(0.08), radius: 3, y: 1.5)

                        Image("omikuji_shaker_box")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 28, height: 28)
                            .offset(x: 15, y: 12)
                            .shadow(color: Color.black.opacity(0.12), radius: 2, y: 1)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 5) {
                            Image("omikuji_stick")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 11, height: 22)
                                .rotationEffect(.degrees(18))

                            Text(L10n.gachaShrineBadge)
                                .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                                .foregroundStyle(theme.palette.textTitle)
                        }

                        Text(L10n.gachaTapToShake)
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(theme.palette.textSecondary)
                    }

                    Spacer(minLength: 4)

                    Image("omikuji_shaker_box")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 34, height: 34)
                        .rotationEffect(.degrees(-8))
                        .shadow(color: Color.black.opacity(0.08), radius: 3, y: 2)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(theme.palette.cardBg.opacity(0.9))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(theme.palette.cardBorder.opacity(0.85), lineWidth: 1)
                        )
                )
            }
            .buttonStyle(.plain)

            drawnSpotCard(spot)
                .scaleEffect(cardRevealScale)
                .opacity(cardRevealOpacity)
        }
    }

    private func drawnSpotCard(_ spot: TravelSpot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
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
                .font(.system(size: 21, weight: .heavy, design: .rounded))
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

    /// 抽中结果的贴心小标签（优先用当次抽签时算出的标签，兜底实时重算）。
    private var drawnTag: CatGachaEngine.Tag? {
        if let drawnSpotTag { return drawnSpotTag }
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
                startShakeDraw()
            } label: {
                HStack(spacing: 8) {
                    Image("omikuji_shaker_box")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 22, height: 22)
                    Text(primaryButtonTitle)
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
                .opacity(isAnimating || candidatePool.isEmpty ? 0.65 : 1.0)
            }
            .buttonStyle(.plain)
            .disabled(isAnimating || candidatePool.isEmpty)

            if phase == .revealed, let spot = drawnSpot {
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

    private var primaryButtonTitle: String {
        switch phase {
        case .idle:
            return L10n.gachaShakeBtn
        case .shaking:
            return L10n.gachaShaking
        case .stickOut:
            return L10n.gachaStickOut
        case .revealed:
            return L10n.gachaShakeAgainBtn
        }
    }

    // MARK: - Shared Nearby Unvisited Context

    private var gachaContext: CatGachaEngine.Context {
        CatGachaEngine.makeContext(
            store: store,
            devicePrefectureCode: locator.devicePrefectureCode,
            regionFiltered: selectedRegion != nil
        )
    }

    // MARK: - 3-Beat Independent Box Shake Animation Choreography (Cat Never Moves!)

    private func resetToIdleOnFilterChange() {
        animationToken += 1
        shakeAngle = 0
        shakeOffsetX = 0
        shakeOffsetY = 0
        stickProgress = 0
        sparkleBurst = false
        glowExpand = false
        withAnimation(.easeInOut(duration: 0.22)) {
            phase = .idle
            cardRevealOpacity = 0
            cardRevealScale = 0.92
        }
    }

    private func startShakeDraw() {
        guard !isAnimating else { return }
        let pool = candidatePool
        guard !pool.isEmpty else {
            drawnSpot = nil
            drawnSpotTag = nil
            return
        }

        // Pre-select spot using shared weighted nearby-unvisited engine
        let ctx = gachaContext
        let nextSpot = CatGachaEngine.draw(from: pool, previousID: drawnSpot?.id, context: ctx) ?? pool.first
        let nextTag = nextSpot.flatMap { CatGachaEngine.tag(for: $0, context: ctx) }

        animationToken += 1
        let token = animationToken

        // Reset ONLY box & stick animation states cleanly
        shakeAngle = 0
        shakeOffsetX = 0
        shakeOffsetY = 0
        stickProgress = 0
        glowExpand = false
        sparkleBurst = false
        cardRevealScale = 0.90
        cardRevealOpacity = 0

        let impactMed = UIImpactFeedbackGenerator(style: .medium)
        let impactLight = UIImpactFeedbackGenerator(style: .light)
        let notify = UINotificationFeedbackGenerator()
        impactMed.prepare()
        impactLight.prepare()
        notify.prepare()

        // Beat 1: ONLY the wooden omikuji box shakes left-right + up-down x3 (~0.75s)
        withAnimation(.easeOut(duration: 0.14)) {
            phase = .shaking
        }

        impactMed.impactOccurred()
        withAnimation(.easeInOut(duration: 0.13)) {
            shakeAngle = -18
            shakeOffsetX = -8
            shakeOffsetY = -10
            sparkleBurst = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            guard animationToken == token else { return }
            withAnimation(.easeInOut(duration: 0.14)) {
                shakeAngle = 19
                shakeOffsetX = 9
                shakeOffsetY = 3
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.29) {
            guard animationToken == token else { return }
            impactMed.impactOccurred()
            withAnimation(.easeInOut(duration: 0.14)) {
                shakeAngle = -16
                shakeOffsetX = -7
                shakeOffsetY = -11
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.44) {
            guard animationToken == token else { return }
            withAnimation(.easeInOut(duration: 0.14)) {
                shakeAngle = 15
                shakeOffsetX = 7
                shakeOffsetY = 2
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.59) {
            guard animationToken == token else { return }
            impactLight.impactOccurred()
            withAnimation(.easeInOut(duration: 0.12)) {
                shakeAngle = -7
                shakeOffsetX = -3
                shakeOffsetY = -4
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.72) {
            guard animationToken == token else { return }
            withAnimation(.spring(response: 0.22, dampingFraction: 0.7)) {
                shakeAngle = 0
                shakeOffsetX = 0
                shakeOffsetY = 0
            }
        }

        // Beat 2: Bamboo fortune stick shoots cleanly out of the wooden box's top hole (~0.45s)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.76) {
            guard animationToken == token else { return }
            phase = .stickOut
            notify.notificationOccurred(.success)
            withAnimation(.spring(response: 0.36, dampingFraction: 0.55)) {
                shakeAngle = 0
                stickProgress = 1.0
            }
            withAnimation(.easeOut(duration: 0.44)) {
                glowExpand = true
            }
        }

        // Beat 3: Expand smoothly into the Japan spot fortune journal card
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.24) {
            guard animationToken == token else { return }
            drawnSpot = nextSpot
            drawnSpotTag = nextTag
            if let spot = nextSpot {
                onSpotDrawn?(spot)
            }
            cheerIndex = Int.random(in: 0..<3)
            withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
                phase = .revealed
                cardRevealScale = 1.0
                cardRevealOpacity = 1.0
            }
        }
    }
}
