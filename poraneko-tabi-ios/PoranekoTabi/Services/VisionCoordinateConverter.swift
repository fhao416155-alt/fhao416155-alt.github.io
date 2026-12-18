import CoreGraphics
import ImageIO

/// Converts Vision's bottom-left normalized boxes into SwiftUI top-left view coordinates.
enum VisionCoordinateConverter {
    struct Letterbox: Equatable {
        var origin: CGPoint
        var size: CGSize
    }

    static func topLeftNormalized(fromVisionBottomLeft rect: CGRect) -> CGRect {
        CGRect(
            x: rect.origin.x,
            y: 1 - rect.origin.y - rect.height,
            width: rect.width,
            height: rect.height
        )
    }

    static func aspectFitLetterbox(imageSize: CGSize, viewSize: CGSize) -> Letterbox {
        guard imageSize.width > 0, imageSize.height > 0, viewSize.width > 0, viewSize.height > 0 else {
            return Letterbox(origin: .zero, size: .zero)
        }
        let imageAspect = imageSize.width / imageSize.height
        let viewAspect = viewSize.width / viewSize.height
        if imageAspect > viewAspect {
            let width = viewSize.width
            let height = width / imageAspect
            return Letterbox(
                origin: CGPoint(x: 0, y: (viewSize.height - height) / 2),
                size: CGSize(width: width, height: height)
            )
        }
        let height = viewSize.height
        let width = height * imageAspect
        return Letterbox(
            origin: CGPoint(x: (viewSize.width - width) / 2, y: 0),
            size: CGSize(width: width, height: height)
        )
    }

    static func viewRect(visionNormalizedBottomLeft rect: CGRect, imageSize: CGSize, viewSize: CGSize) -> CGRect {
        let topLeft = topLeftNormalized(fromVisionBottomLeft: rect)
        let box = aspectFitLetterbox(imageSize: imageSize, viewSize: viewSize)
        return CGRect(
            x: box.origin.x + topLeft.origin.x * box.size.width,
            y: box.origin.y + topLeft.origin.y * box.size.height,
            width: topLeft.width * box.size.width,
            height: topLeft.height * box.size.height
        )
    }

    static func imageNormalizedPoint(viewPoint: CGPoint, imageSize: CGSize, viewSize: CGSize) -> CGPoint? {
        let box = aspectFitLetterbox(imageSize: imageSize, viewSize: viewSize)
        guard box.size.width > 0, box.size.height > 0 else { return nil }
        let x = (viewPoint.x - box.origin.x) / box.size.width
        let y = (viewPoint.y - box.origin.y) / box.size.height
        guard x >= 0, x <= 1, y >= 0, y <= 1 else { return nil }
        return CGPoint(x: x, y: y)
    }

    /// Pixel size after applying an EXIF orientation, so face boxes match the upright photo.
    static func orientedPixelSize(width: Int, height: Int, orientation: CGImagePropertyOrientation) -> CGSize {
        switch orientation {
        case .left, .leftMirrored, .right, .rightMirrored:
            return CGSize(width: height, height: width)
        default:
            return CGSize(width: width, height: height)
        }
    }
}
