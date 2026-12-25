import SwiftUI
import UIKit

struct ThemePickerSheet: View {
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var store: LocalStore
    @Environment(\.dismiss) private var dismiss
    @State private var showingLibrary = false
    @State private var selectedJournalEntryID: UUID?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(L10n.themeTitle)
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundStyle(theme.palette.textTitle)
                    // Boss 2026-12-20: exactly 7 choices - spring, summer, autumn, winter,
                    // anime girl, anime boy, and custom photo. The older skins are not offered.
                    ForEach(HomeSeason.allCases, id: \.self) { season in
                        seasonRow(season)
                    }
                    ForEach(["anime_girl", "anime_boy"], id: \.self) { id in
                        if let palette = theme.builtinPalettes.first(where: { $0.id == id }) {
                            themeRow(palette, selected: theme.themeID == id) {
                                theme.selectTheme(id)
                            }
                        }
                    }
                    sectionLabel(L10n.themeCustom)
                    customRow
                    if theme.isCustomPhoto {
                        customControls
                    }
                }
                .padding(18)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("theme.picker")
            .background(AppCanvas().ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.commonClose) { dismiss() }
                        .accessibilityIdentifier("theme.close")
                }
            }
        }
        .sheet(isPresented: $showingLibrary) {
            LibraryPicker { data in
                showingLibrary = false
                if let imported = PhotoImportService.makeImportedPhoto(data: data) {
                    selectedJournalEntryID = nil
                    theme.setCustomBackground(imported.image)
                } else if let image = UIImage(data: data) {
                    selectedJournalEntryID = nil
                    theme.setCustomBackground(image)
                }
            } onCancel: {
                showingLibrary = false
            }
            .ignoresSafeArea()
        }
    }

    /// Cute Japanese/Chinese/English subtitle shown instead of the raw internal theme id.
    static func cuteSubtitle(for id: String) -> String {
        switch id {
        case "sakura_sweet": return AppLanguage.pick(zh: "樱花纷飞＆和服猫", en: "Falling cherry blossoms & kimono cat", ja: "桜ふぶき＆着物ねこ")
        case "dreamy_lavender": return AppLanguage.pick(zh: "薰衣草星月围巾小猫", en: "Lavender starry scarf cat", ja: "ラベンダー星月マフラーねこ")
        case "strawberry_milk": return AppLanguage.pick(zh: "草莓蕾丝＆围裙猫", en: "Strawberry lace & apron cat", ja: "いちごレース＆エプロンねこ")
        case "warm_jp": return AppLanguage.pick(zh: "和纸灯笼＆旅行猫", en: "Washi lanterns & travel cat", ja: "和紙ちょうちん＆たびねこ")
        case "matcha_forest": return AppLanguage.pick(zh: "森林露营＆散步猫", en: "Forest camping & strolling cat", ja: "森キャンプ＆おさんぽねこ")
        case "midnight_sky": return AppLanguage.pick(zh: "夜空斗篷提灯小猫", en: "Night-sky cloak lantern cat", ja: "夜空マント＆ランタンねこ")
        case "anime_girl": return AppLanguage.pick(zh: "彩虹蝴蝶结＆飘落樱花爱心星星", en: "Rainbow, bows & floating petals, hearts and stars", ja: "虹とリボン＆舞う桜・ハート・星")
        case "anime_boy": return AppLanguage.pick(zh: "鸟居远山＆星光枫叶", en: "Torii, mountains & starlight maple leaves", ja: "鳥居と遠山＆星明かりともみじ")
        case "season_spring": return AppLanguage.pick(zh: "飘落樱花花瓣", en: "Drifting cherry blossom petals", ja: "桜の花びらが舞う")
        case "season_summer": return AppLanguage.pick(zh: "飘落绿色树叶", en: "Drifting green leaves", ja: "緑の葉が舞う")
        case "season_autumn": return AppLanguage.pick(zh: "飘落红色枫叶", en: "Drifting autumn leaves", ja: "紅葉が舞う")
        case "season_winter": return AppLanguage.pick(zh: "飘落雪花", en: "Falling snowflakes", ja: "雪が舞う")
        case "custom_photo": return AppLanguage.pick(zh: "用喜欢的照片做背景", en: "Use a favorite photo as the background", ja: "お気に入りの1枚を背景に")
        default: return ""
        }
    }

    private func themeRow(_ palette: ThemePalette, selected: Bool, customImage: UIImage? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack(alignment: .bottomLeading) {
                previewBackdrop(palette, customImage: customImage)
                    .allowsHitTesting(false)
                LinearGradient(
                    colors: [palette.cardBg.opacity(0.05), palette.cardBg.opacity(0.92)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)
                HStack(alignment: .bottom, spacing: 10) {
                    if let mascot = palette.mascotAsset, UIImage(named: mascot) != nil {
                        Image(mascot)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 78, height: 78)
                            .allowsHitTesting(false)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(palette.localizedName)
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundStyle(palette.textPrimary)
                        Text(Self.cuteSubtitle(for: palette.id))
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                    }
                    Spacer()
                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(palette.accentGreen)
                            .padding(.bottom, 8)
                    }
                }
                .padding(12)
            }
            .frame(height: 148)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(selected ? palette.accentGold : palette.cardBorder, lineWidth: selected ? 2.5 : 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("theme.\(palette.id)")
    }

    @ViewBuilder
    private func previewBackdrop(_ palette: ThemePalette, customImage: UIImage? = nil) -> some View {
        if let customImage {
            Image(uiImage: customImage)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: 148)
                .clipped()
                .allowsHitTesting(false)
        } else if let name = palette.backgroundAsset, UIImage(named: name) != nil {
            Image(name)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: 148)
                .clipped()
                .allowsHitTesting(false)
        } else {
            LinearGradient(colors: [palette.bgTop, palette.bgBottom], startPoint: .top, endPoint: .bottom)
                .allowsHitTesting(false)
        }
    }

    static func seasonName(_ season: HomeSeason) -> String {
        switch season {
        case .spring: return AppLanguage.pick(zh: "春", en: "Spring", ja: "春")
        case .summer: return AppLanguage.pick(zh: "夏", en: "Summer", ja: "夏")
        case .autumn: return AppLanguage.pick(zh: "秋", en: "Autumn", ja: "秋")
        case .winter: return AppLanguage.pick(zh: "冬", en: "Winter", ja: "冬")
        }
    }

    private func seasonRow(_ season: HomeSeason) -> some View {
        var palette = theme.builtinPalettes.first(where: { $0.id == ThemeFile.defaultThemeID }) ?? theme.palette
        palette.id = "season_" + season.rawValue
        let name = Self.seasonName(season)
        palette.nameJa = name
        palette.nameZh = name
        palette.nameEn = name
        palette.backgroundAsset = season.backgroundAsset
        let selected = theme.themeID == ThemeFile.defaultThemeID && theme.effectiveSeason == season
        return themeRow(palette, selected: selected) {
            theme.selectSeason(season)
        }
    }

    private func themeSection(_ title: String, _ palettes: [ThemePalette]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel(title)
            ForEach(palettes, id: \.id) { palette in
                themeRow(palette, selected: theme.themeID == palette.id) {
                    theme.selectTheme(palette.id)
                }
            }
        }
    }

    private func sectionLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 13, weight: .heavy, design: .rounded))
            .foregroundStyle(theme.palette.textSecondary)
            .padding(.top, 4)
    }

    private var customRow: some View {
        themeRow(theme.customPalette, selected: theme.isCustomPhoto, customImage: theme.customBackgroundImage) {
            theme.selectTheme(ThemeFile.customPhotoID)
        }
    }

    private var customControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.themeHint)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(theme.palette.textSecondary)
            if let image = theme.customBackgroundImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 120)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .blur(radius: theme.blurRadius / 2)
                    .overlay(theme.palette.frostVeil.opacity(theme.overlayOpacity))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .allowsHitTesting(false)
            }
            Button {
                showingLibrary = true
            } label: {
                Label(L10n.themeLibrary, systemImage: "photo.on.rectangle.angled")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [theme.palette.primaryButtonTop, theme.palette.primaryButtonBottom],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .shadow(color: theme.palette.primaryButtonShadow.opacity(0.28), radius: 4, y: 2)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("theme.chooseLibrary")

            if !store.entries.isEmpty {
                Text(L10n.themeJournal)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.palette.textPrimary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(store.entries) { entry in
                            let isPicked = selectedJournalEntryID == entry.id
                            Button {
                                if let image = store.image(for: entry) ?? DemoData.bundledPhoto(for: entry) {
                                    selectedJournalEntryID = entry.id
                                    theme.useJournalPhoto(image)
                                }
                            } label: {
                                EntryPhoto(entry: entry)
                                    .frame(width: 72, height: 72)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(isPicked ? theme.palette.accentGold : theme.palette.cardBorder, lineWidth: isPicked ? 2.5 : 1)
                                    )
                                    .overlay(alignment: .topTrailing) {
                                        if isPicked {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.system(size: 16))
                                                .foregroundStyle(theme.palette.accentGreen)
                                                .background(Circle().fill(Color.white).padding(2))
                                                .padding(4)
                                        }
                                    }
                                    .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            slider(L10n.themeBlur, value: Binding(
                get: { theme.blurRadius },
                set: { theme.blurRadius = $0 }
            ), range: theme.blurRange)
            slider(L10n.themeVeil, value: Binding(
                get: { theme.overlayOpacity },
                set: { theme.overlayOpacity = $0 }
            ), range: theme.veilRange)
        }
        .padding(12)
        .themedCard()
    }

    private func slider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading) {
            Text(title)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(theme.palette.textSecondary)
            Slider(value: value, in: range)
                .tint(theme.palette.primaryButtonBottom)
        }
    }
}

struct NoticesSheet: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    @EnvironmentObject private var subscription: SubscriptionManager
    @Environment(\.dismiss) private var dismiss
    var openTheme: () -> Void

    private func languageRow(_ choice: AppLanguageChoice, title: String) -> some View {
        Button {
            language.select(choice)
        } label: {
            HStack {
                Text(title)
                    .foregroundStyle(theme.palette.textPrimary)
                Spacer()
                if language.choice == choice {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(theme.palette.accentGreen)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("language.\(choice.rawValue)")
        .accessibilityAddTraits(language.choice == choice ? .isSelected : [])
    }

    var body: some View {
        NavigationStack {
            List {
                Section(L10n.languageTitle) {
                    languageRow(.system, title: L10n.languageSystem)
                    ForEach([AppLanguageCode.zhHans, .en, .ja], id: \.self) { code in
                        languageRow(AppLanguageChoice(rawValue: code.rawValue) ?? .system, title: code.nativeName)
                    }
                }
                .accessibilityIdentifier("settings.language")
                .listRowBackground(theme.palette.cardBg)

                SubscriptionSettingsSection()

                Button(action: openTheme) {
                    Label(L10n.themeTitle, systemImage: "paintpalette.fill")
                        .foregroundStyle(theme.palette.textPrimary)
                }
                .listRowBackground(theme.palette.cardBg)
                Section(L10n.noticesTitle) {
                    if store.snapshot.companion.unlocks.isEmpty {
                        Text(L10n.noticesEmpty)
                            .foregroundStyle(theme.palette.textSecondary)
                    }
                    ForEach(store.snapshot.companion.unlocks) { unlock in
                        if let prefecture = PrefectureCatalog.prefecture(code: unlock.prefectureCode) {
                            VStack(alignment: .leading) {
                                Text(prefecture.localizedName)
                                    .foregroundStyle(theme.palette.textPrimary)
                                Text(L10n.heroSticker(prefecture.localizedSouvenir))
                                    .font(.caption)
                                    .foregroundStyle(theme.palette.textSecondary)
                            }
                        }
                    }
                }
                .listRowBackground(theme.palette.cardBg)
                Section {
                    Toggle(L10n.noticesDemo, isOn: $store.demoMode)
                        .foregroundStyle(theme.palette.textPrimary)
                        .tint(theme.palette.accentGreen)
                    Text(L10n.noticesAbout)
                        .font(.footnote)
                        .foregroundStyle(theme.palette.textSecondary)
                }
                .listRowBackground(theme.palette.cardBg)
            }
            .scrollContentBackground(.hidden)
            .background(AppCanvas().ignoresSafeArea())
            .tint(theme.palette.primaryButtonBottom)
            .navigationTitle(L10n.noticesTitle)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarBackground(Color(red: 0.98, green: 0.96, blue: 0.92), for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.commonClose) { dismiss() }
                }
            }
            // The notices page is already a sheet, so the root cannot present the paywall on top of it.
            .sheet(isPresented: $subscription.showPaywall) {
                PaywallView()
                    .environmentObject(subscription)
                    .environmentObject(theme)
                    .environmentObject(language)
            }
        }
    }
}
