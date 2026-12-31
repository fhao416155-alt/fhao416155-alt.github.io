import SwiftUI

struct CatCompanionView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    private var accessories: [MascotAccessory] { MascotCatalog.load() }
    @State private var selectedCode: String?

    /// Locked illustrations are hidden under solid black until the prefecture is unlocked.
    private static let lockedCover = Color.black

    private var unlockedCodes: Set<String> {
        Set(store.snapshot.companion.unlocks.map(\.prefectureCode))
    }

    /// Unlocked prefectures appear at the top; locked ones follow below, keeping original order within each group.
    private var sortedPrefectures: [Prefecture] {
        let codes = unlockedCodes
        let unlocked = PrefectureCatalog.all.filter { codes.contains($0.code) }
        let locked = PrefectureCatalog.all.filter { !codes.contains($0.code) }
        return unlocked + locked
    }

    /// Prefecture shown in the big top card: the tapped one, otherwise the latest visited
    /// prefecture, otherwise Kyoto.
    private var displayCode: String {
        if let selectedCode { return selectedCode }
        let latestPhoto = store.entries.first
        let latestVisit = store.snapshot.companion.locationUnlocks?.max(by: { $0.unlockedAt < $1.unlockedAt })
        if let latestVisit, unlockedCodes.contains(latestVisit.prefectureCode) {
            if let latestPhoto, let photoCode = latestPhoto.prefectureCode, unlockedCodes.contains(photoCode) {
                if latestVisit.unlockedAt >= latestPhoto.captureDate { return latestVisit.prefectureCode }
            } else {
                return latestVisit.prefectureCode
            }
        }
        if let latest = latestPhoto?.prefectureCode, unlockedCodes.contains(latest) { return latest }
        if let first = PrefectureCatalog.all.first(where: { unlockedCodes.contains($0.code) }) { return first.code }
        return "JP-26"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text(L10n.catTitle)
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textTitle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                catStage
                Text(L10n.catHint)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(theme.palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    ForEach(sortedPrefectures) { prefecture in
                        wardrobeCell(prefecture)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.cat")
    }

    private var catStage: some View {
        let code = displayCode
        let unlocked = unlockedCodes.contains(code)
        let accessory = accessories.first { $0.prefectureCode == code }
        let equipped = accessory != nil && accessory?.id == store.snapshot.companion.equippedAccessoryID
        return VStack(spacing: 10) {
            if let postcard = PrefectureCatCatalog.availableAsset(for: code) {
                Image(postcard)
                    .resizable()
                    .scaledToFill()
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(unlocked ? theme.palette.accentGold : theme.palette.cardBorder, lineWidth: unlocked ? 3 : 1.5)
                    )
                    .shadow(color: Color.black.opacity(0.16), radius: 12, y: 6)
                    .overlay {
                        if !unlocked {
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .fill(Self.lockedCover)
                        }
                    }
                    .overlay(alignment: .topTrailing) {
                        if !unlocked { lockBadge.padding(10) }
                    }
                    .frame(maxWidth: 300)
                    .padding(.horizontal, 14)
                    .accessibilityIdentifier("cat.postcard.\(code)")
                Text(PrefectureCatCatalog.title(for: code))
                    .accessibilityIdentifier("cat.header.\(code)")
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textTitle)
                    .multilineTextAlignment(.center)
                if unlocked, let accessory {
                    Button {
                        store.equipAccessory(equipped ? nil : accessory.id)
                    } label: {
                        Text(equipped ? L10n.catEquipped : L10n.catEquip)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(equipped ? theme.palette.textSecondary : .white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(
                                Capsule().fill(equipped ? theme.palette.cardBgSecondary : theme.palette.primaryButtonBottom)
                            )
                    }
                    .buttonStyle(.plain)
                }
            } else {
                CatMascotView(accessoryID: unlocked ? accessory?.id : nil)
                    .frame(width: 240, height: 240)
                Text(PrefectureCatalog.prefecture(code: code)?.localizedName ?? code)
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.palette.textTitle)
                if unlocked {
                    Text(equipped ? L10n.catEquipped : L10n.catEquip)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.palette.textSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .themedCard()
    }

    private var lockBadge: some View {
        Image(systemName: "lock.fill")
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(.white)
            .padding(6)
            .background(Circle().fill(Color.black.opacity(0.45)))
            .overlay(Circle().stroke(Color.white.opacity(0.55), lineWidth: 1))
    }

    private func wardrobeCell(_ prefecture: Prefecture) -> some View {
        let unlocked = unlockedCodes.contains(prefecture.code)
        let accessory = accessories.first { $0.prefectureCode == prefecture.code }
        let equipped = accessory != nil && accessory?.id == store.snapshot.companion.equippedAccessoryID
        let postcard = PrefectureCatCatalog.availableAsset(for: prefecture.code)
        let selected = displayCode == prefecture.code
        return Button {
            selectedCode = prefecture.code
            if unlocked, let accessory {
                store.equipAccessory(accessory.id)
            }
        } label: {
            VStack(spacing: 6) {
                if let postcard {
                    postcardThumb(postcard, unlocked: unlocked, equipped: equipped)
                } else {
                    // Fallback keeps the same square footprint so every cell has the same height.
                    Color.clear
                    .aspectRatio(1, contentMode: .fit)
                    .overlay {
                    ZStack {
                        if let asset = prefecture.souvenirAsset {
                            StickerGlyph(name: asset)
                                .frame(width: 58, height: 58)
                                .opacity(unlocked ? 1 : 0.35)
                        } else {
                            Text(prefecture.shortName.prefix(1))
                                .font(.system(size: 22, weight: .heavy, design: .rounded))
                                .foregroundStyle(unlocked ? theme.palette.textTitle : theme.palette.textSecondary)
                                .frame(width: 58, height: 58)
                                .background(Circle().fill(theme.palette.cardBgSecondary))
                        }
                    }
                    }
                    .background(theme.palette.cardBgSecondary.opacity(0.5))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                Text(prefecture.shortName)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                // Locked cells show no status word. Keep the line's height so every cell stays the same height.
                Text(unlocked ? (equipped ? L10n.catEquipped : L10n.catEquip) : " ")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(unlocked ? theme.palette.accentGreen : theme.palette.textSecondary)
                    .opacity(unlocked ? 1 : 0)
                    .accessibilityHidden(!unlocked)
            }
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background {
                if theme.palette.isDark {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(theme.isCustomPhoto ? theme.palette.frostCardFill : theme.palette.cardBg)
                } else {
                    CuteCardDecoration(kind: CuteDecorKind.current(theme), radius: 16, compact: true)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(
                        selected || equipped ? theme.palette.accentGold : theme.palette.cardBorder,
                        lineWidth: selected || equipped ? 2 : 1
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("cat.cell.\(prefecture.code)")
        .accessibilityValue(unlocked ? AppLanguage.pick(zh: "已解锁", en: "Unlocked", ja: "解除済み") : AppLanguage.pick(zh: "未解锁", en: "Locked", ja: "未解除"))
    }

    private func postcardThumb(_ name: String, unlocked: Bool, equipped: Bool) -> some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                Image(name)
                    .resizable()
                    .scaledToFill()
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                if !unlocked {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Self.lockedCover)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(
                        unlocked ? theme.palette.accentGold.opacity(equipped ? 1 : 0.75) : theme.palette.cardBorder.opacity(0.8),
                        lineWidth: unlocked ? 2 : 1
                    )
            )
            .overlay(alignment: .topTrailing) {
                if !unlocked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(4)
                        .background(Circle().fill(Color.black.opacity(0.45)))
                        .overlay(Circle().stroke(Color.white.opacity(0.55), lineWidth: 1))
                        .padding(4)
                }
            }
            .overlay(alignment: .topTrailing) {
                if equipped {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(theme.palette.accentGreen)
                        .background(Circle().fill(Color.white))
                        .padding(4)
                }
            }
    }
}
