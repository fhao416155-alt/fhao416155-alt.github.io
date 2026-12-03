import Foundation
import Capacitor
import Vision
import UIKit
import ImageIO

/// Offline text recognition with Apple Vision (VNRecognizeTextRequest). No network, no paid API.
/// JS: Capacitor.Plugins.VisionOcr.recognize({ image: "<base64 or data URL>", languages?: ["ja-JP","zh-Hans","en-US"] }) -> { text, lines, languages }
/// `languages` is the Vision recognition-language priority (the app puts the UI language first); default ja, zh, en.
@objc(VisionOcr)
public class VisionOcr: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "VisionOcr"
    public let jsName = "VisionOcr"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "available", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "recognize", returnType: CAPPluginReturnPromise)
    ]

    private struct Piece {
        let text: String
        let box: CGRect
    }

    @objc func available(_ call: CAPPluginCall) {
        call.resolve(["available": true])
    }

    @objc func recognize(_ call: CAPPluginCall) {
        guard var b64 = call.getString("image"), !b64.isEmpty else {
            call.reject("image is required")
            return
        }
        if b64.hasPrefix("data:"), let comma = b64.firstIndex(of: ",") {
            b64 = String(b64[b64.index(after: comma)...])
        }
        guard let data = Data(base64Encoded: b64, options: .ignoreUnknownCharacters),
              let image = UIImage(data: data),
              let cgImage = image.cgImage else {
            call.reject("cannot decode image")
            return
        }
        let orientation = VisionOcr.cgOrientation(image.imageOrientation)
        let allowed = ["ja-JP", "zh-Hans", "en-US"]
        var wanted = (call.getArray("languages", String.self) ?? []).filter { allowed.contains($0) }
        for l in allowed where !wanted.contains(l) { wanted.append(l) }

        DispatchQueue.global(qos: .userInitiated).async {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            // supportedRecognitionLanguages() and Revision3 are iOS 16+; deployment target is 15.0
            var used: [String] = []
            if #available(iOS 16.0, *) {
                request.revision = VNRecognizeTextRequestRevision3
                if let supported = try? request.supportedRecognitionLanguages() {
                    for want in wanted where supported.contains(want) {
                        used.append(want)
                    }
                }
            }
            if used.isEmpty {
                used = wanted
            }
            request.recognitionLanguages = used

            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
            do {
                try handler.perform([request])
            } catch {
                call.reject("vision failed: \(error.localizedDescription)")
                return
            }

            let observations = (request.results as? [VNRecognizedTextObservation]) ?? []
            var pieces: [Piece] = []
            for obs in observations {
                if let cand = obs.topCandidates(1).first {
                    pieces.append(Piece(text: cand.string, box: obs.boundingBox))
                }
            }
            let lines = VisionOcr.groupIntoRows(pieces)
            call.resolve([
                "text": lines.joined(separator: "\n"),
                "lines": lines,
                "languages": used
            ])
        }
    }

    /// Vision returns separate boxes for the left label ("合計") and the right amount ("¥1,100") of the same
    /// printed row. Merge boxes whose vertical centres are close, then read each row left to right.
    private static func groupIntoRows(_ pieces: [Piece]) -> [String] {
        let sorted = pieces.sorted { $0.box.midY > $1.box.midY }
        var rows: [[Piece]] = []
        var rowMid: [CGFloat] = []
        var rowH: [CGFloat] = []
        for p in sorted {
            if let last = rows.indices.last {
                let tol = max(0.4 * min(rowH[last], p.box.height), 0.004)
                if abs(rowMid[last] - p.box.midY) <= tol {
                    rows[last].append(p)
                    continue
                }
            }
            rows.append([p])
            rowMid.append(p.box.midY)
            rowH.append(p.box.height)
        }
        return rows.map { row in
            row.sorted { $0.box.minX < $1.box.minX }.map { $0.text }.joined(separator: " ")
        }
    }

    private static func cgOrientation(_ o: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch o {
        case .up: return .up
        case .upMirrored: return .upMirrored
        case .down: return .down
        case .downMirrored: return .downMirrored
        case .left: return .left
        case .leftMirrored: return .leftMirrored
        case .right: return .right
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}
