import Foundation

/// Identifiers shared by the app and the widget extension.
enum AppGroup {
    static let suiteName = "group.com.fhao.poranekotabi"
    static let bundleID = "com.fhao.poranekotabi"
    static let widgetBundleID = "com.fhao.poranekotabi.widget"
    static let teamID = "8J37HUKTD9"
    static let widgetPhotoFilename = "widget-photo.jpg"
    static let storeFilename = "store.json"
    static let snapshotFilename = "widget-snapshot.json"

    static func containerURL(fileManager: FileManager = .default) -> URL? {
        fileManager.containerURL(forSecurityApplicationGroupIdentifier: suiteName)
    }

    /// App Group container when the entitlement is present, otherwise the app support directory.
    static func storeDirectory(fileManager: FileManager = .default) -> URL {
        let base = containerURL(fileManager: fileManager)
            ?? fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let directory = base.appendingPathComponent("PoranekoTabi", isDirectory: true)
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    static func url(_ relativePath: String, in directory: URL) -> URL {
        directory.appendingPathComponent(relativePath)
    }
}
