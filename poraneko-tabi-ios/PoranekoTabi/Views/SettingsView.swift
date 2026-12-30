import SwiftUI

/// Settings page opened from the 設定 button at the right end of the bottom bar
/// (same place as にゃんこ家計簿). Language, skin, subscription, invite, sample
/// memories and the legal links all live here now.
struct SettingsView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
    @EnvironmentObject private var subscription: SubscriptionManager
    @State private var showTheme = false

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

                Section {
                    Button {
                        showTheme = true
                    } label: {
                        HStack {
                            Label(L10n.themeTitle, systemImage: "paintpalette.fill")
                                .foregroundStyle(theme.palette.textPrimary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(theme.palette.textSecondary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings.theme")
                }
                .listRowBackground(theme.palette.cardBg)

                SubscriptionSettingsSection()

                Section {
                    Toggle(L10n.noticesDemo, isOn: $store.demoMode)
                        .foregroundStyle(theme.palette.textPrimary)
                        .tint(theme.palette.accentGreen)
                        .accessibilityIdentifier("settings.demo")
                    Text(L10n.noticesAbout)
                        .font(.footnote)
                        .foregroundStyle(theme.palette.textSecondary)
                }
                .listRowBackground(theme.palette.cardBg)

                Section {
                    Link(destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!) {
                        Label(L10n.pwTerms, systemImage: "doc.text")
                            .foregroundStyle(theme.palette.textPrimary)
                    }
                    .accessibilityIdentifier("settings.terms")
                    Link(destination: URL(string: "https://fhao416155-alt.github.io/poranekotabi/privacy.html")!) {
                        Label(L10n.pwPrivacy, systemImage: "hand.raised")
                            .foregroundStyle(theme.palette.textPrimary)
                    }
                    .accessibilityIdentifier("settings.privacy")
                }
                .listRowBackground(theme.palette.cardBg)
            }
            .scrollContentBackground(.hidden)
            .background(AppCanvas().ignoresSafeArea())
            .tint(theme.palette.primaryButtonBottom)
            .navigationTitle(L10n.tabSettings)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarBackground(Color(red: 0.98, green: 0.96, blue: 0.92), for: .navigationBar)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("screen.settings")
            .sheet(isPresented: $showTheme) {
                ThemePickerSheet()
                    .environmentObject(store)
                    .environmentObject(theme)
                    .environmentObject(language)
            }
            .sheet(isPresented: $subscription.showPaywall) {
                PaywallView()
                    .environmentObject(subscription)
                    .environmentObject(theme)
                    .environmentObject(language)
            }
        }
    }
}
