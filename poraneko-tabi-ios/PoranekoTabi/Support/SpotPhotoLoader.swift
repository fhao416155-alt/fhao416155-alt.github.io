import Foundation
import ImageIO
import SwiftUI
import UIKit

/// Fast, memory-safe loader for offline scenic spot photos and downsampled user check-in thumbnails.
enum SpotPhotoLoader {
    private static let scenicCache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 90
        cache.totalCostLimit = 96 * 1024 * 1024
        return cache
    }()

    private static let userThumbCache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 60
        cache.totalCostLimit = 64 * 1024 * 1024
        return cache
    }()

    /// Loads bundled offline scenic photo (800×800 HD) for a spot ID at full resolution — never downscaled.
    /// Checks both SpotPhotos/ folder reference and flat bundle root.
    static func scenicPhoto(for spotID: String) -> UIImage? {
        let key = spotID as NSString
        if let cached = scenicCache.object(forKey: key) {
            return cached
        }
        let url = Bundle.main.url(forResource: spotID, withExtension: "jpg", subdirectory: "SpotPhotos")
            ?? Bundle.main.url(forResource: spotID, withExtension: "jpg")
        guard let url, let image = UIImage(contentsOfFile: url.path) else {
            return nil
        }
        let cost = Int(image.size.width * image.size.height * 4)
        scenicCache.setObject(image, forKey: key, cost: max(cost, 1))
        return image
    }

    /// Loads a lightweight, scroll-safe thumbnail of the user's linked journal entry photo.
    @MainActor
    static func userThumbnail(for entry: JournalEntry, store: LocalStore, maxPixelSize: CGFloat = 360) -> UIImage? {
        let relativePath = entry.compositedRelativePath ?? entry.photoRelativePath
        if !relativePath.isEmpty {
            let fileURL = store.directory.appendingPathComponent(relativePath)
            let cacheKey = "\(fileURL.path)#\(Int(maxPixelSize))" as NSString
            if let cached = userThumbCache.object(forKey: cacheKey) {
                return cached
            }
            if let thumb = downsampledImage(at: fileURL, maxPixelSize: maxPixelSize) {
                let cost = Int(thumb.size.width * thumb.size.height * 4)
                userThumbCache.setObject(thumb, forKey: cacheKey, cost: max(cost, 1))
                return thumb
            }
        }
        if let demo = DemoData.bundledPhoto(for: entry) {
            return demo
        }
        return nil
    }

    private static func downsampledImage(at url: URL, maxPixelSize: CGFloat) -> UIImage? {
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions as CFDictionary) else {
            return nil
        }
        let thumbOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }
}

/// Vintage Japanese vermilion cat-paw circular hanko stamp shown after check-in.
struct VermilionCatHankoStamp: View {
    let date: Date
    var size: CGFloat = 56
    var overPhoto: Bool = false

    private static let inkRed = Color(hex: "#C83B2B")

    private static let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.calendar = Calendar(identifier: .gregorian)
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yy.MM.dd"
        return df
    }()

    private var formattedDate: String {
        Self.dateFormatter.string(from: date)
    }

    private var stampLabel: String {
        L10n.spotsHankoStamped
    }

    private var labelFontSize: CGFloat {
        stampLabel.count <= 1 ? size * 0.27 : size * 0.185
    }

    var body: some View {
        ZStack {
            if overPhoto {
                Circle()
                    .fill(Color(hex: "#FFF9F2").opacity(0.86))
                    .frame(width: size + 4, height: size + 4)
                    .shadow(color: .black.opacity(0.16), radius: 3, y: 1)
            }

            Circle()
                .fill(Self.inkRed.opacity(overPhoto ? 0.08 : 0.055))
                .frame(width: size, height: size)

            Circle()
                .stroke(Self.inkRed.opacity(0.88), lineWidth: max(1.8, size * 0.038))
                .frame(width: size, height: size)

            Circle()
                .stroke(Self.inkRed.opacity(0.62), lineWidth: 0.9)
                .frame(width: size - 6.5, height: size - 6.5)

            VStack(spacing: max(1, size * 0.02)) {
                Image(systemName: "pawprint.fill")
                    .font(.system(size: size * 0.19, weight: .bold))
                    .foregroundStyle(Self.inkRed.opacity(0.9))

                Rectangle()
                    .fill(Self.inkRed.opacity(0.45))
                    .frame(width: size * 0.56, height: 0.7)

                Text(stampLabel)
                    .font(.system(size: labelFontSize, weight: .black, design: .rounded))
                    .foregroundStyle(Self.inkRed.opacity(0.94))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .frame(maxWidth: size * 0.76)

                Rectangle()
                    .fill(Self.inkRed.opacity(0.45))
                    .frame(width: size * 0.56, height: 0.7)

                Text(formattedDate)
                    .font(.system(size: size * 0.138, weight: .bold, design: .monospaced))
                    .foregroundStyle(Self.inkRed.opacity(0.86))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.vertical, 3)
        }
        .frame(width: size, height: size)
        .opacity(overPhoto ? 0.95 : 0.86)
        .rotationEffect(.degrees(-12))
        .accessibilityHidden(true)
    }
}
