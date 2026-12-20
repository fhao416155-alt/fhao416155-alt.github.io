import Foundation

/// App Group keys for the active skin. The widget reads the same suite.
enum ThemeStorage {
    static let id = "theme.id"
    static let baseID = "theme.baseID"
    static let blur = "theme.blurRadius"
    static let veil = "theme.overlayOpacity"
    static let backgroundPath = "theme.customBackgroundPath"
    static let seasonChoice = "theme.seasonChoice"

    static let `defaults`: UserDefaults = UserDefaults(suiteName: AppGroup.suiteName) ?? .standard

    /// Matches `customPhotoBackground.background.blurRadius.default` in themes.json v2.
    static let defaultBlur: Double = 14
    static let defaultVeil: Double = 0.42
}
