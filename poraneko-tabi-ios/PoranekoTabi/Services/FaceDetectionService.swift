import CoreGraphics
import ImageIO
import Vision

enum FaceDetectionService {
    struct DetectedFace: Equatable {
        var visionBoundingBox: CGRect
        var topLeftNormalized: CGRect
    }

    enum Failure: Error {
        case missingImage
    }

    /// Runs `VNDetectFaceRectanglesRequest` on-device. Pass the orientation of the pixel buffer.
    /// After `PhotoImportService` uprights a photo, use `.up`.
    static func detect(cgImage: CGImage, orientation: CGImagePropertyOrientation = .up) throws -> [DetectedFace] {
        let request = VNDetectFaceRectanglesRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
        try handler.perform([request])
        return (request.results ?? []).map { face in
            DetectedFace(
                visionBoundingBox: face.boundingBox,
                topLeftNormalized: VisionCoordinateConverter.topLeftNormalized(fromVisionBottomLeft: face.boundingBox)
            )
        }
    }
}
