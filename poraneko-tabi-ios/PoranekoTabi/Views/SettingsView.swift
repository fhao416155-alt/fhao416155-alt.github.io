import SwiftUI

struct SettingsPageHeaderLabel: View {
    let title: String
    @EnvironmentObject private var theme: ThemeManager

    var body: some View {
        Text(title)
            .font(.system(size: 13, weight: .bold, design: .rounded))
            .foregroundStyle(SettingsSkinStyle.current(theme)?.ink ?? Color(red: 0.36, green: 0.23, blue: 0.15))
            .textCase(nil)
            .modifier(SettingsSectionTagBackground())
    }
}

/// Section labels on the settings page sit on a small washi-tape tag (light skins).
private struct SettingsSectionTagBackground: ViewModifier {
    @EnvironmentObject private var theme: ThemeManager

    func body(content: Content) -> some View {
        if !SettingsScrapbook.enabled(theme) {
            content
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    Capsule().fill(SettingsSkinStyle.current(theme)?.card ?? Color(red: 0.98, green: 0.96, blue: 0.92).opacity(0.96))
                )
        } else {
            content
                .padding(.horizontal, 17)
                .padding(.vertical, 6)
                .background {
                    SettingsSectionTape(kind: CuteDecorKind.current(theme))
                }
        }
    }
}

/// Settings page opened from the 設定 button at the right end of the bottom bar.
struct SettingsView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var subscription: SubscriptionManager
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    @Environment(\.rootProvidesSettingsBackground) private var rootProvidesSettingsBackground
    @State private var showTheme = false
    @State private var showInvite = false

    private var additionalStyle: SettingsSkinStyle? { SettingsSkinStyle.current(theme) }

    private func languageName(_ choice: AppLanguageChoice) -> String {
        choice.fixedCode?.nativeName ?? L10n.languageSystem
    }

    private var languageCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Text(L10n.languageTitle)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle((additionalStyle?.ink ?? theme.palette.textPrimary))
                    .fixedSize(horizontal: true, vertical: false)
                    .accessibilityIdentifier("settings.language")

                Spacer(minLength: 4)

                Menu {
                    ForEach(AppLanguageChoice.allCases) { choice in
                        Button {
                            language.select(choice)
                        } label: {
                            if language.choice == choice {
                                Label(languageName(choice), systemImage: "checkmark")
                            } else {
                                Text(languageName(choice))
                            }
                        }
                        .accessibilityIdentifier("language.\(choice.rawValue)")
                        .accessibilityAddTraits(language.choice == choice ? .isSelected : [])
                    }
                } label: {
                    HStack(spacing: 10) {
                        Text(languageName(language.choice))
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle((additionalStyle?.ink ?? theme.palette.textPrimary))
                    .padding(.horizontal, 12)
                    .frame(minWidth: 142, maxWidth: 210, minHeight: 44)
                    .background {
                        if SettingsScrapbook.enabled(theme) {
                            let kind = CuteDecorKind.current(theme)
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(Color(red: 1, green: 0.985, blue: 0.95))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .fill(kind.line.opacity(0.17))
                                }
                                .shadow(color: kind.ink.opacity(0.12), radius: 1, y: 1)
                        } else {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(additionalStyle?.secondaryCard ?? theme.palette.cardBgSecondary)
                        }
                    }
                    .overlay {
                        if SettingsScrapbook.enabled(theme) {
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .strokeBorder(CuteDecorKind.current(theme).ink.opacity(0.55),
                                              style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                        } else {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke((additionalStyle?.ink ?? theme.palette.textPrimary).opacity(0.65), lineWidth: 1.2)
                        }
                    }
                    .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityLabel(L10n.languageTitle)
                .accessibilityValue(languageName(language.choice))
                .accessibilityIdentifier("settings.language.menu")
            }

            Text(AppLanguage.pick(
                zh: "相机、麦克风等系统权限提示的语言，跟随 iPhone 的语言设置。",
                en: "The language of system permission prompts, such as those for the camera and microphone, follows your iPhone’s language settings.",
                ja: "カメラやマイクなど、システム権限の確認メッセージの言語は iPhone の言語設定に従います。"
            ))
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle((additionalStyle?.ink ?? theme.palette.textPrimary).opacity(0.9))
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .lineSpacing(2)
                .accessibilityIdentifier("settings.language.note")
        }
        .padding(.vertical, 6)
        .modifier(SettingsContentInset(top: 3, bottom: 1))
    }

    var body: some View {
        ZStack {
            if let additionalStyle {
                if !rootProvidesSettingsBackground {
                    SettingsSkinBackground(style: additionalStyle)
                }
            } else {
                AppCanvas().ignoresSafeArea()
            }
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    Text(L10n.tabSettings)
                        .font(.system(size: 26, weight: .heavy, design: .rounded))
                        .foregroundStyle(CuteDecorKind.current(theme).ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .modifier(CutePageTitle())
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(L10n.tabSettings)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("settings.title")
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .zIndex(1)

            List {
                Section {
                    languageCard
                }
                .listRowBackground(SettingsSkinCard(tape: .topLeading))

                Section {
                    Button {
                        showTheme = true
                    } label: {
                        HStack(spacing: 8) {
                            if SettingsScrapbook.enabled(theme) {
                                Label(L10n.themeTitle, systemImage: "paintpalette.fill")
                                    .labelStyle(SettingsIllustratedLabelStyle(asset: "settings_art_palette", size: 36))
                                    .foregroundStyle((additionalStyle?.ink ?? theme.palette.textPrimary))
                            } else {
                                Label(L10n.themeTitle, systemImage: "paintpalette.fill")
                                    .foregroundStyle((additionalStyle?.ink ?? theme.palette.textPrimary))
                            }
                            Spacer()
                            if SettingsScrapbook.enabled(theme) {
                                SettingsSeasonSticker(width: 52, height: 38)
                                    .padding(.trailing, 4)
                            }
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle((additionalStyle?.secondaryInk ?? theme.palette.textSecondary))
                        }
                        .modifier(SettingsContentInset(top: 4, bottom: 2))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings.theme")
                }
                .listRowBackground(SettingsSkinCard(tape: .topTrailing))

                SubscriptionSettingsSection(languageCode: language.effective, onOpenInvite: { showInvite = true })

                Section {
                    Toggle(L10n.noticesDemo, isOn: $store.demoMode)
                        .foregroundStyle((additionalStyle?.ink ?? theme.palette.textPrimary))
                        .tint(theme.palette.accentGreen)
                        .modifier(SettingsContentInset(top: 4, bottom: 2))
                        .accessibilityIdentifier("settings.demo")
                    Text(L10n.noticesAbout)
                        .font(.footnote)
                        .foregroundStyle((additionalStyle?.secondaryInk ?? theme.palette.textSecondary))
                        .modifier(SettingsContentInset(top: 4, bottom: 2))
                }
                .listRowBackground(SettingsSkinCard(tape: .topTrailing))

                Section {
                    Link(destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!) {
                        Label(L10n.pwTerms, systemImage: "doc.text")
                            .foregroundStyle((additionalStyle?.ink ?? theme.palette.textPrimary))
                    }
                    .modifier(SettingsContentInset(top: 4, bottom: 2))
                    .accessibilityIdentifier("settings.terms")
                    Link(destination: URL(string: "https://fhao416155-alt.github.io/poranekotabi/privacy.html")!) {
                        Label(L10n.pwPrivacy, systemImage: "hand.raised")
                            .foregroundStyle((additionalStyle?.ink ?? theme.palette.textPrimary))
                    }
                    .modifier(SettingsContentInset(top: 4, bottom: 2))
                    .accessibilityIdentifier("settings.privacy")
                }
                .listRowBackground(SettingsSkinCard(tape: .topLeading))
            }
            .scrollContentBackground(.hidden)
            .clipped()
            .tint(theme.palette.primaryButtonBottom)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("screen.settings")
            .fullScreenCover(isPresented: $showInvite) {
                InviteView()
                    .environmentObject(theme)
                    .environmentObject(subscription)
                    .environmentObject(language)
                    .preferredColorScheme(theme.palette.prefersDarkChrome ? .dark : .light)
            }
            .sheet(isPresented: $showTheme) {
                ThemePickerSheet()
                    .environmentObject(store)
                    .environmentObject(theme)
                    .environmentObject(language)
            }
            // Settings is a root tab; RootView presents the subscription sheet.
        }
    }
}
