import Foundation

enum SnapshotStore {
    static func write(_ snapshot: WidgetSnapshot, directory: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(snapshot)
        let url = directory.appendingPathComponent(AppGroup.snapshotFilename)
        try data.write(to: url, options: .atomic)
    }

    static func read(directory: URL) -> WidgetSnapshot? {
        let url = directory.appendingPathComponent(AppGroup.snapshotFilename)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    static func readFromAppGroup() -> WidgetSnapshot? {
        read(directory: AppGroup.storeDirectory())
    }

    static func widgetPhotoURL(directory: URL) -> URL {
        directory.appendingPathComponent(AppGroup.widgetPhotoFilename)
    }
}
