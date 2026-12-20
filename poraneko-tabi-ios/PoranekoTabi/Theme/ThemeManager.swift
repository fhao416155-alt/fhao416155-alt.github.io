import Combine
import SwiftUI
import UIKit
import WidgetKit

@MainActor
final class ThemeManager: ObservableObject {
    // Stored as @Published values (not @AppStorage): @AppStorage inside an ObservableObject
    // does not reliably tell SwiftUI that the object changed, so picking another skin saved
    // the choice but the check mark and the screens kept showing the old skin.
    // Every change is written to the App Group defaults so it survives relaunch and the widget sees it.
    /// Season picked in the skin list: "spring" | "summer" | "autumn" | "winter".
    /// Empty = never picked, so the season of the current month is used.
    @Published var seasonChoice: String {
        didSet {
            guard oldValue != seasonChoice, !isSyncingFromDefaults else { return }
            writeDefault { defaults.set(seasonChoice, forKey: ThemeStorage.seasonChoice) }
        }
    }

    @Published var themeID: String {
        didSet {
            guard oldValue != themeID, !isSyncingFromDefaults else { return }
            writeDefault { defaults.set(themeID, forKey: ThemeStorage.id) }
        }
    }

    /// Built-in theme whose hero, tab bar, and buttons stay in place under a custom photo.
    @Published var baseThemeID: String {
        didSet {
            guard oldValue != baseThemeID, !isSyncingFromDefaults else { return }
            writeDefault { defaults.set(baseThemeID, forKey: ThemeStorage.baseID) }
        }
    }

    @Published var blurRadius: Double {
        didSet {
            guard oldValue != blurRadius, !isSyncingFromDefaults else { return }
            writeDefault { defaults.set(blurRadius, forKey: ThemeStorage.blur) }
        }
    }

    @Published var overlayOpacity: Double {
        didSet {
            guard oldValue != overlayOpacity, !isSyncingFromDefaults else { return }
            writeDefault { defaults.set(overlayOpacity, forKey: ThemeStorage.veil) }
        }
    }

    @Published var customBackgroundPath: String {
        didSet {
            guard oldValue != customBackgroundPath, !isSyncingFromDefaults else { return }
            writeDefault { defaults.set(customBackgroundPath, forKey: ThemeStorage.backgroundPath) }
        }
    }

    private let defaults: UserDefaults

    @Published private(set) var customBackgroundImage: UIImage?

    private let document: ThemeDocument
    private var observer: NSObjectProtocol?
    private var loadedPath: String?
    private var lastLocalWrite: Date = .distantPast
    private var isSyncingFromDefaults = false

    init(bundle: Bundle = .main, defaults: UserDefaults = ThemeStorage.defaults) {
        document = ThemeFile.load(bundle: bundle)
        self.defaults = defaults
        seasonChoice = defaults.string(forKey: ThemeStorage.seasonChoice) ?? ""
        themeID = ThemeManager.normalizedThemeID(defaults.string(forKey: ThemeStorage.id) ?? ThemeFile.defaultThemeID)
        baseThemeID = defaults.string(forKey: ThemeStorage.baseID) ?? ThemeFile.defaultThemeID
        // Persist the fallback so a retired skin does not come back.
        if let stored = defaults.string(forKey: ThemeStorage.id), stored != themeID {
            defaults.set(themeID, forKey: ThemeStorage.id)
        }
        blurRadius = (defaults.object(forKey: ThemeStorage.blur) as? Double) ?? ThemeStorage.defaultBlur
        overlayOpacity = (defaults.object(forKey: ThemeStorage.veil) as? Double) ?? ThemeStorage.defaultVeil
        customBackgroundPath = defaults.string(forKey: ThemeStorage.backgroundPath) ?? ""
        reloadBackgroundIfNeeded()
        observer = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: defaults,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor [weak self] in
                guard let self, Date().timeIntervalSince(self.lastLocalWrite) > 0.25 else { return }
                self.syncFromDefaults()
                self.reloadBackgroundIfNeeded()
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
    }

    deinit {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    private func writeDefault(_ block: () -> Void) {
        lastLocalWrite = Date()
        block()
        lastLocalWrite = Date()
    }

    /// Skins that can be shown now: the seasonal default, the two anime styles and the custom photo.
    /// The retired skins (sakura_sweet, dreamy_lavender, strawberry_milk, matcha_forest, midnight_sky)
    /// and anything unknown fall back to the seasonal default (= season of the current month
    /// unless a season was picked).
    static let selectableThemeIDs: Set<String> = [
        ThemeFile.defaultThemeID, HomeBackdrop.animeGirlThemeID, HomeBackdrop.animeBoyThemeID, ThemeFile.customPhotoID
    ]

    static func normalizedThemeID(_ id: String) -> String {
        selectableThemeIDs.contains(id) ? id : ThemeFile.defaultThemeID
    }

    /// Season shown on the default background.
    var effectiveSeason: HomeSeason {
        #if DEBUG
        // Screenshot helper: -HOME_SEASON still forces a season.
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-HOME_SEASON"), i + 1 < args.count,
           let forced = HomeSeason(rawValue: args[i + 1]) {
            return forced
        }
        #endif
        return HomeSeason(rawValue: seasonChoice) ?? HomeSeason.current()
    }

    /// Pick one of the four seasons from the skin list.
    func selectSeason(_ season: HomeSeason) {
        lastLocalWrite = Date()
        seasonChoice = season.rawValue
        defaults.set(season.rawValue, forKey: ThemeStorage.seasonChoice)
        themeID = ThemeFile.defaultThemeID
        defaults.set(themeID, forKey: ThemeStorage.id)
        baseThemeID = ThemeFile.defaultThemeID
        defaults.set(baseThemeID, forKey: ThemeStorage.baseID)
        lastLocalWrite = Date()
        WidgetCenter.shared.reloadAllTimelines()
    }

    var palette: ThemePalette {
        ThemeLibrary.palette(id: themeID, document: document, baseID: baseThemeID)
    }

    var blurRange: ClosedRange<Double> {
        guard let radius = document.customPhotoBackground?.background.blurRadius else { return 0...30 }
        return radius.min...radius.max
    }

    var veilRange: ClosedRange<Double> {
        let tone = palette.prefersDarkChrome
            ? document.customPhotoBackground?.frostedOverlay.dark
            : document.customPhotoBackground?.frostedOverlay.light
        guard let opacity = tone?.opacity else { return 0.15...0.75 }
        return opacity.min...opacity.max
    }

    var builtinPalettes: [ThemePalette] {
        ThemeLibrary.builtinPalettes(document: document)
    }

    func palettes(in group: ThemeGroup) -> [ThemePalette] {
        ThemeLibrary.palettes(in: group, document: document)
    }

    func groupTitle(_ group: ThemeGroup) -> String {
        document.localizedGroupName(group)
    }

    var customPalette: ThemePalette {
        ThemeLibrary.palette(id: ThemeFile.customPhotoID, document: document, baseID: baseThemeID)
    }

    var isCustomPhoto: Bool {
        themeID == ThemeFile.customPhotoID
    }

    func selectTheme(_ rawID: String) {
        let id = ThemeManager.normalizedThemeID(rawID)
        // Update themeID first, then baseThemeID, inside a single guarded defaults write so
        // UserDefaults.didChangeNotification can never race and roll themeID back to custom_photo.
        lastLocalWrite = Date()
        themeID = id
        defaults.set(id, forKey: ThemeStorage.id)
        if id != ThemeFile.customPhotoID {
            baseThemeID = id
            defaults.set(id, forKey: ThemeStorage.baseID)
        }
        lastLocalWrite = Date()
        WidgetCenter.shared.reloadAllTimelines()
    }

    func setCustomBackground(_ image: UIImage) {
        let prepared = PhotoImportService.downscaled(PhotoImportService.upright(image), maxDimension: 1600)
        let dir = AppGroup.storeDirectory()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let timestamp = Int(Date().timeIntervalSince1970 * 1000)
        let filename = "custom-background-\(timestamp).jpg"
        let url = dir.appendingPathComponent(filename)
        guard let data = prepared.jpegData(compressionQuality: 0.86) else { return }
        do {
            try data.write(to: url, options: .atomic)
        } catch {
            return
        }
        // Clean up older custom-background files so storage stays tidy
        if let existing = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) {
            for item in existing where item.lastPathComponent.hasPrefix("custom-background") && item.lastPathComponent != filename {
                try? FileManager.default.removeItem(at: item)
            }
        }
        lastLocalWrite = Date()
        customBackgroundImage = prepared
        loadedPath = filename
        customBackgroundPath = filename
        defaults.set(filename, forKey: ThemeStorage.backgroundPath)
        if themeID != ThemeFile.customPhotoID {
            baseThemeID = themeID
            defaults.set(baseThemeID, forKey: ThemeStorage.baseID)
        }
        themeID = ThemeFile.customPhotoID
        defaults.set(ThemeFile.customPhotoID, forKey: ThemeStorage.id)
        lastLocalWrite = Date()
        WidgetCenter.shared.reloadAllTimelines()
    }

    func useJournalPhoto(_ image: UIImage) {
        setCustomBackground(image)
    }

    /// Picks up changes written to the shared defaults from outside this object (e.g. another process).
    private func syncFromDefaults() {
        isSyncingFromDefaults = true
        defer { isSyncingFromDefaults = false }
        if let stored = defaults.string(forKey: ThemeStorage.id) {
            let normalized = ThemeManager.normalizedThemeID(stored)
            if normalized != themeID { themeID = normalized }
        }
        if let stored = defaults.string(forKey: ThemeStorage.seasonChoice), stored != seasonChoice {
            seasonChoice = stored
        }
        if let stored = defaults.string(forKey: ThemeStorage.baseID), stored != baseThemeID {
            baseThemeID = stored
        }
        if let stored = defaults.object(forKey: ThemeStorage.blur) as? Double, stored != blurRadius {
            blurRadius = stored
        }
        if let stored = defaults.object(forKey: ThemeStorage.veil) as? Double, stored != overlayOpacity {
            overlayOpacity = stored
        }
        if let stored = defaults.string(forKey: ThemeStorage.backgroundPath), stored != customBackgroundPath {
            customBackgroundPath = stored
        }
    }

    private func reloadBackgroundIfNeeded() {
        let path = customBackgroundPath
        guard path != loadedPath || (customBackgroundImage == nil && !path.isEmpty) else { return }
        loadedPath = path
        guard !path.isEmpty else {
            customBackgroundImage = nil
            return
        }
        let url = AppGroup.storeDirectory().appendingPathComponent(path)
        customBackgroundImage = UIImage(contentsOfFile: url.path)
    }
}
