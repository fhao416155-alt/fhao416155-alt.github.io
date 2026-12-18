import Combine
import SwiftUI
import UIKit
import WidgetKit

@MainActor
final class ThemeManager: ObservableObject {
    @AppStorage(ThemeStorage.id, store: ThemeStorage.defaults)
    var themeID: String = ThemeFile.defaultThemeID

    /// Built-in theme whose hero, tab bar, and buttons stay in place under a custom photo.
    @AppStorage(ThemeStorage.baseID, store: ThemeStorage.defaults)
    var baseThemeID: String = ThemeFile.defaultThemeID

    @AppStorage(ThemeStorage.blur, store: ThemeStorage.defaults)
    var blurRadius: Double = ThemeStorage.defaultBlur

    @AppStorage(ThemeStorage.veil, store: ThemeStorage.defaults)
    var overlayOpacity: Double = ThemeStorage.defaultVeil

    @AppStorage(ThemeStorage.backgroundPath, store: ThemeStorage.defaults)
    var customBackgroundPath: String = ""

    @Published private(set) var customBackgroundImage: UIImage?

    private let document: ThemeDocument
    private var observer: NSObjectProtocol?
    private var loadedPath: String?

    init(bundle: Bundle = .main) {
        document = ThemeFile.load(bundle: bundle)
        reloadBackgroundIfNeeded()
        observer = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: ThemeStorage.defaults,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.objectWillChange.send()
                self?.reloadBackgroundIfNeeded()
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
    }

    deinit {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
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

    func selectTheme(_ id: String) {
        if id != ThemeFile.customPhotoID {
            baseThemeID = id
        }
        themeID = id
        WidgetCenter.shared.reloadAllTimelines()
    }

    func setCustomBackground(_ image: UIImage) {
        let prepared = PhotoImportService.downscaled(image, maxDimension: 1600)
        let filename = "custom-background.jpg"
        let url = AppGroup.storeDirectory().appendingPathComponent(filename)
        guard let data = prepared.jpegData(compressionQuality: 0.86) else { return }
        try? data.write(to: url, options: .atomic)
        customBackgroundImage = prepared
        loadedPath = filename
        customBackgroundPath = filename
        if themeID != ThemeFile.customPhotoID {
            baseThemeID = themeID
        }
        themeID = ThemeFile.customPhotoID
        WidgetCenter.shared.reloadAllTimelines()
    }

    func useJournalPhoto(_ image: UIImage) {
        setCustomBackground(image)
    }

    private func reloadBackgroundIfNeeded() {
        let path = customBackgroundPath
        guard path != loadedPath else { return }
        loadedPath = path
        guard !path.isEmpty else {
            customBackgroundImage = nil
            return
        }
        let url = AppGroup.storeDirectory().appendingPathComponent(path)
        customBackgroundImage = UIImage(contentsOfFile: url.path)
    }
}
