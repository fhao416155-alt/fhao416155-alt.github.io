import Foundation

struct NormalizedPhotoRect: Codable, Equatable {
    var x: Double
    var y: Double
    var w: Double
    var h: Double
    var cornerRadiusNorm: Double
}

struct PixelPhotoRect: Codable, Equatable {
    var x: Double
    var y: Double
    var w: Double
    var h: Double
    var cornerRadius: Double
}

struct PolaroidFrame: Identifiable, Equatable {
    var id: String
    var assetName: String
    var nameJa: String
    var nameZh: String
    var nameEn: String
    var photoRectNormalized: NormalizedPhotoRect
    var photoRectPx: PixelPhotoRect

    var localizedName: String {
        AppLanguage.pick(zh: nameZh, en: nameEn, ja: nameJa)
    }
}

enum FrameCatalog {
    static let canvasWidth = 1170
    static let canvasHeight = 1440

    private static let chineseNames = [
        "frame_polaroid_cream": "奶油拍立得",
        "frame_sakura_washi": "樱花和纸",
        "frame_ticket_kraft": "复古车票",
        "frame_cat_ears": "猫耳圆点"
    ]

    private static let englishNames = [
        "frame_polaroid_cream": "Cream Polaroid",
        "frame_sakura_washi": "Sakura Washi",
        "frame_ticket_kraft": "Retro Ticket",
        "frame_cat_ears": "Cat-ear Dots"
    ]

    static func load(bundle: Bundle = .main) -> [PolaroidFrame] {
        guard let url = bundledURL(bundle: bundle),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(FrameSpecFile.self, from: data) else {
            return fallback
        }
        let frames = file.frames.map { item in
            PolaroidFrame(
                id: item.id,
                assetName: assetName(from: item.file),
                nameJa: item.nameJa,
                nameZh: chineseNames[item.id] ?? item.nameJa,
                nameEn: englishNames[item.id] ?? item.nameJa,
                photoRectNormalized: item.photoRectNormalized,
                photoRectPx: item.photoRectPx
            )
        }
        return frames.isEmpty ? fallback : frames
    }

    static func frame(id: String, bundle: Bundle = .main) -> PolaroidFrame? {
        load(bundle: bundle).first { $0.id == id }
    }

    private static func bundledURL(bundle: Bundle) -> URL? {
        bundle.url(forResource: "frames_spec", withExtension: "json")
            ?? bundle.url(forResource: "frames_spec", withExtension: "json", subdirectory: "Resources")
    }

    private static func assetName(from file: String) -> String {
        URL(fileURLWithPath: file).deletingPathExtension().lastPathComponent
    }

    private static let fallback: [PolaroidFrame] = [
        PolaroidFrame(
            id: "frame_polaroid_cream",
            assetName: "frame_polaroid_cream",
            nameJa: "クリームチェキ",
            nameZh: "奶油拍立得",
            nameEn: "Cream Polaroid",
            photoRectNormalized: NormalizedPhotoRect(x: 0.0718, y: 0.0667, w: 0.8564, h: 0.6958, cornerRadiusNorm: 0.0239),
            photoRectPx: PixelPhotoRect(x: 84, y: 96, w: 1002, h: 1002, cornerRadius: 28)
        )
    ]
}

private struct FrameSpecFile: Codable {
    var canvasSize: FrameCanvasSize
    var frames: [FrameSpecItem]
}

private struct FrameCanvasSize: Codable {
    var width: Int
    var height: Int
}

private struct FrameSpecItem: Codable {
    var id: String
    var file: String
    var nameJa: String
    var photoRectPx: PixelPhotoRect
    var photoRectNormalized: NormalizedPhotoRect
}
