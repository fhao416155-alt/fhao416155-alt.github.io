import UIKit

enum StickerCompositor {
    /// Kept for legacy thumbnail overlays in Components.swift.
    static let safeInset: CGFloat = 0.04

    static func clampedCenter(_ value: CGFloat, stickerHalfExtent: CGFloat) -> CGFloat {
        let low = min(0.5, max(safeInset, stickerHalfExtent * 0.25))
        let high = max(0.5, min(1 - safeInset, 1 - stickerHalfExtent * 0.25))
        guard low <= high else { return 0.5 }
        return min(high, max(low, value))
    }

    /// Bakes stickers into the photo using the exact same normalized coordinate system
    /// and clockwise rotation direction as StickerOverlayEditorView.
    static func composite(image: UIImage, stickers: [StickerPlacement]) -> UIImage {
        guard !stickers.isEmpty else { return image }
        let format = UIGraphicsImageRendererFormat()
        format.scale = max(image.scale, 1)
        format.opaque = false
        let size = image.size
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            image.draw(in: CGRect(origin: .zero, size: size))
            for sticker in stickers {
                guard let art = UIImage(named: sticker.assetName) else { continue }
                let side = size.width * 0.22 * CGFloat(sticker.scale)
                let centerX = min(1, max(0, CGFloat(sticker.normalizedCenterX))) * size.width
                let centerY = min(1, max(0, CGFloat(sticker.normalizedCenterY))) * size.height
                let context = renderer.cgContext
                context.saveGState()
                context.translateBy(x: centerX, y: centerY)
                // UIGraphicsImageRenderer uses UIKit's top-left Y-down coordinate space,
                // so positive angles rotate clockwise, matching SwiftUI's rotationEffect.
                context.rotate(by: CGFloat(sticker.rotationRadians))
                art.draw(in: CGRect(x: -side / 2, y: -side / 2, width: side, height: side))
                context.restoreGState()
            }
        }
    }
}
