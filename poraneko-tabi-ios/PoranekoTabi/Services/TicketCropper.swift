import CoreImage
import UIKit
import Vision

struct TicketCropResult {
    let image: UIImage
    let didCrop: Bool
}

enum TicketCropper {
    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    /// Detects a ticket/receipt rectangle on a background thread and applies perspective correction.
    /// Falls back gently to the upright original image if no clear border is detected.
    static func detectAndCrop(_ image: UIImage) async -> TicketCropResult {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let result = detectAndCropSync(image)
                continuation.resume(returning: result)
            }
        }
    }

    static func detectAndCropSync(_ image: UIImage) -> TicketCropResult {
        let upright = PhotoImportService.upright(image)
        guard let cgImage = upright.cgImage else {
            return TicketCropResult(image: upright, didCrop: false)
        }

        let request = VNDetectRectanglesRequest()
        request.minimumAspectRatio = 0.2
        request.maximumAspectRatio = 1.0
        request.minimumSize = 0.15
        request.minimumConfidence = 0.4
        request.maximumObservations = 1
        request.quadratureTolerance = 35

        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return TicketCropResult(image: upright, didCrop: false)
        }

        guard let observation = request.results?.first else {
            return TicketCropResult(image: upright, didCrop: false)
        }

        let ciImage = CIImage(cgImage: cgImage)
        let width = ciImage.extent.width
        let height = ciImage.extent.height

        func toCIPoint(_ point: CGPoint) -> CIVector {
            CIVector(x: point.x * width, y: point.y * height)
        }

        guard let filter = CIFilter(name: "CIPerspectiveCorrection") else {
            return TicketCropResult(image: upright, didCrop: false)
        }
        filter.setValue(ciImage, forKey: kCIInputImageKey)
        filter.setValue(toCIPoint(observation.topLeft), forKey: "inputTopLeft")
        filter.setValue(toCIPoint(observation.topRight), forKey: "inputTopRight")
        filter.setValue(toCIPoint(observation.bottomLeft), forKey: "inputBottomLeft")
        filter.setValue(toCIPoint(observation.bottomRight), forKey: "inputBottomRight")

        guard let output = filter.outputImage else {
            return TicketCropResult(image: upright, didCrop: false)
        }

        let extent = output.extent.integral
        guard extent.width >= 60, extent.height >= 60,
              let outCG = ciContext.createCGImage(output, from: extent) else {
            return TicketCropResult(image: upright, didCrop: false)
        }

        let cropped = UIImage(cgImage: outCG, scale: 1, orientation: .up)
        return TicketCropResult(
            image: PhotoImportService.downscaled(cropped, maxDimension: 2000),
            didCrop: true
        )
    }
}
