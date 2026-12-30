import SwiftUI

struct SettingsPageHeaderLabel: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 13, weight: .bold, design: .rounded))
            .foregroundStyle(Color(red: 0.36, green: 0.23, blue: 0.15))
            .textCase(nil)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(
                Capsule().fill(Color(red: 0.98, green: 0.96, blue: 0.92).opacity(0.96))
            )
    }
}

/// Settings page opened from the 設定 button at the right end of the bottom bar.
struct SettingsView: View {
    @EnvironmentObject private var store: LocalStore
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var language: AppLanguage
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
        ZStack {
            AppCanvas().ignoresSafeArea()
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 21, weight: .semibold))
                    Text(L10n.tabSettings)
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("settings.title")
                    Spacer()
                }
                .foregroundStyle(Color(red: 0.36, green: 0.23, blue: 0.15))
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
                .background(Color(red: 0.98, green: 0.96, blue: 0.92).ignoresSafeArea(edges: .top))
                .zIndex(1)

            List {
                Section {

                    languageRow(.system, title: L10n.languageSystem)
                    ForEach([AppLanguageCode.zhHans, .en, .ja], id: \.self) { code in
                        languageRow(AppLanguageChoice(rawValue: code.rawValue) ?? .system, title: code.nativeName)
                    }
                } header: {
                    SettingsPageHeaderLabel(title: L10n.languageTitle)
                        .accessibilityIdentifier("settings.language")
                }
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

                SubscriptionSettingsSection(languageCode: language.effective)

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
            .clipped()
            .tint(theme.palette.primaryButtonBottom)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("screen.settings")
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
