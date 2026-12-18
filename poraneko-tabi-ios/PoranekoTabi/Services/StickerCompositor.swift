import UIKit

enum StickerCompositor {
    /// Bakes stickers into the photo. SwiftUI rotations are clockwise; Core Graphics rotates the other way.
    /// Safe inset zone so a sticker is never clipped by the photo edge or a square frame crop.
    static let safeInset: CGFloat = 0.15

    static func clampedCenter(_ value: CGFloat, stickerHalfExtent: CGFloat) -> CGFloat {
        let low = max(safeInset, stickerHalfExtent)
        let high = min(1 - safeInset, 1 - stickerHalfExtent)
        guard low <= high else { return 0.5 }
        return min(high, max(low, value))
    }

    static func composite(image: UIImage, stickers: [StickerPlacement]) -> UIImage {
        guard !stickers.isEmpty else { return image }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let size = image.size
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            image.draw(in: CGRect(origin: .zero, size: size))
            for sticker in stickers {
                guard let art = UIImage(named: sticker.assetName) else { continue }
                let side = size.width * 0.22 * CGFloat(sticker.scale)
                let halfX = (side / 2) / max(size.width, 1)
                let halfY = (side / 2) / max(size.height, 1)
                let center = CGPoint(
                    x: clampedCenter(CGFloat(sticker.normalizedCenterX), stickerHalfExtent: halfX) * size.width,
                    y: clampedCenter(CGFloat(sticker.normalizedCenterY), stickerHalfExtent: halfY) * size.height
                )
                let context = renderer.cgContext
                context.saveGState()
                context.translateBy(x: center.x, y: center.y)
                context.rotate(by: CGFloat(-sticker.rotationRadians))
                art.draw(in: CGRect(x: -side / 2, y: -side / 2, width: side, height: side))
                context.restoreGState()
            }
        }
    }
}
