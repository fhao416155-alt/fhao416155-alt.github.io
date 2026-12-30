import Combine
import Foundation

/// The three languages the app ships.
enum AppLanguageCode: String, CaseIterable {
    case zhHans = "zh-Hans"
    case en = "en"
    case ja = "ja"

    /// Name of the language written in that language, so it is readable whatever the current language is.
    var nativeName: String {
        switch self {
        case .zhHans: return "简体中文"
        case .en: return "English"
        case .ja: return "日本語"
        }
    }
}

/// What the user picked in the in-app language setting.
enum AppLanguageChoice: String, CaseIterable, Identifiable {
    case system
    case zhHans = "zh-Hans"
    case en = "en"
    case ja = "ja"

    var id: String { rawValue }

    var fixedCode: AppLanguageCode? {
        switch self {
        case .system: return nil
        case .zhHans: return .zhHans
        case .en: return .en
        case .ja: return .ja
        }
    }
}

/// In-app language switch (default: follow the system). Shared by the app and the widget through the App Group.
/// Stored as a `@Published` value instead of `@AppStorage`, so every screen refreshes as soon as the language changes.
final class AppLanguage: ObservableObject {
    static let shared = AppLanguage()
    static let defaultsKey = "app.language"
    static let didChangeNotification = Notification.Name("poraneko.appLanguageDidChange")

    @Published private(set) var choice: AppLanguageChoice

    private let defaults: UserDefaults

    init(defaults: UserDefaults = ThemeStorage.defaults) {
        self.defaults = defaults
        #if DEBUG
        // UI tests start each language from a clean, known state.
        if defaults === ThemeStorage.defaults,
           ProcessInfo.processInfo.arguments.contains("-UITEST_RESET_LANGUAGE") {
            defaults.removeObject(forKey: Self.defaultsKey)
        }
        #endif
        choice = Self.storedChoice(in: defaults)
    }

    /// Language actually shown right now.
    var effective: AppLanguageCode {
        choice.fixedCode ?? Self.systemLanguage()
    }

    var locale: Locale {
        Locale(identifier: effective.rawValue)
    }

    func select(_ newChoice: AppLanguageChoice) {
        guard newChoice != choice else { return }
        defaults.set(newChoice.rawValue, forKey: Self.defaultsKey)
        choice = newChoice
        NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
    }

    // MARK: - Non-UI lookups (models, catalogs, widget)

    /// In-app choice if one was made, otherwise the system language (Chinese -> zh-Hans, Japanese -> ja,
    /// English -> en; any other language falls back to English).
    static var current: AppLanguageCode {
        storedChoice(in: ThemeStorage.defaults).fixedCode ?? systemLanguage()
    }

    static var isChinese: Bool { current == .zhHans }
    static var isEnglish: Bool { current == .en }
    static var isJapanese: Bool { current == .ja }

    /// Picks the text for the language in effect.
    static func pick(zh: String, en: String, ja: String) -> String {
        switch current {
        case .zhHans: return zh
        case .en: return en
        case .ja: return ja
        }
    }

    /// Separator between a prefecture and a spot name ("京都・清水寺" / "Kyoto · Kiyomizu").
    static var placeSeparator: String {
        isEnglish ? " · " : "・"
    }

    /// Bundle of the `.lproj` for the language in effect, searched in the app bundle and then in this code's bundle.
    static var localizedBundle: Bundle {
        let code = current.rawValue
        for candidate in [Bundle.main, Bundle(for: BundleToken.self)] {
            if let path = candidate.path(forResource: code, ofType: "lproj"),
               let bundle = Bundle(path: path) {
                return bundle
            }
        }
        return .main
    }

    static func systemLanguage(preferred: [String] = Locale.preferredLanguages) -> AppLanguageCode {
        guard let first = preferred.first?.lowercased() else { return .en }
        if first.hasPrefix("zh") { return .zhHans }
        if first.hasPrefix("ja") { return .ja }
        return .en
    }

    private static func storedChoice(in defaults: UserDefaults) -> AppLanguageChoice {
        guard let raw = defaults.string(forKey: defaultsKey),
              let choice = AppLanguageChoice(rawValue: raw) else {
            return .system
        }
        return choice
    }
}

private final class BundleToken {}
