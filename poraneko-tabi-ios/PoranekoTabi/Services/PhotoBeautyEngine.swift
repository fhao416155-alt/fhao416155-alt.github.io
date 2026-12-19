import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins
import CoreML
import Foundation
import UIKit
import Vision

struct BeautySettings: Equatable {
    var isEnabled: Bool = false
    /// 磨皮 (0...1)
    var smooth: Double = 0
    /// 美白 (0...1)
    var whiten: Double = 0
    /// 提亮 (0...1)
    var brighten: Double = 0
    /// 瘦脸 (0...1)
    var slimFace: Double = 0
    /// 大眼 (0...1)
    var bigEyes: Double = 0

    static let off = BeautySettings()

    static let naturalDefault = BeautySettings(
        isEnabled: true,
        smooth: 0.65,
        whiten: 0.55,
        brighten: 0.45,
        slimFace: 0.35,
        bigEyes: 0.30
    )

    var hasSkinEffect: Bool {
        isEnabled && (smooth > 0.001 || whiten > 0.001 || brighten > 0.001)
    }

    var hasFaceShapeEffect: Bool {
        isEnabled && (slimFace > 0.001 || bigEyes > 0.001)
    }

    var hasAnyEffect: Bool {
        hasSkinEffect || hasFaceShapeEffect
    }
}

enum PhotoStylePreset: String, CaseIterable, Identifiable, Equatable {
    case original
    case handDrawnAnime
    case warmStoryAnime
    case softWatercolor
    case pastelPictureBook
    case pencilSketch

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .original: return L10n.styleOriginal
        case .handDrawnAnime: return L10n.styleHandDrawnAnime
        case .warmStoryAnime: return L10n.styleWarmStoryAnime
        case .softWatercolor: return L10n.styleSoftWatercolor
        case .pastelPictureBook: return L10n.stylePastelPictureBook
        case .pencilSketch: return L10n.stylePencilSketch
        }
    }

    var sfSymbol: String {
        switch self {
        case .original: return "photo"
        case .handDrawnAnime: return "sparkles"
        case .warmStoryAnime: return "sun.max.fill"
        case .softWatercolor: return "drop.fill"
        case .pastelPictureBook: return "book.closed.fill"
        case .pencilSketch: return "pencil.tip"
        }
    }
}

/// Detected face landmarks in normalized top-left image coordinates (0...1).
struct FaceBeautyLandmarks: Equatable {
    var boundingBoxTopLeft: CGRect
    var leftEyeCenter: CGPoint?
    var leftEyeWidth: CGFloat
    var rightEyeCenter: CGPoint?
    var rightEyeWidth: CGFloat
    var leftEyebrowRect: CGRect?
    var rightEyebrowRect: CGRect?
    var mouthRect: CGRect?
    var leftCheekPoints: [CGPoint]
    var rightCheekPoints: [CGPoint]
    var jawCenterTarget: CGPoint
}

enum PhotoBeautyEngine {
    private static let ciContext = CIContext(options: [.cacheIntermediates: false])
    private static let modelLock = NSLock()
    private static var cachedAnimeModel: MLModel?
    private static var modelLoadAttempted = false

    // MARK: - Face Landmark Detection (On-Device Vision)

    static func detectLandmarks(in image: UIImage) -> [FaceBeautyLandmarks] {
        guard let cgImage = image.cgImage else { return [] }
        let request = VNDetectFaceLandmarksRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return []
        }
        guard let observations = request.results, !observations.isEmpty else { return [] }
        return observations.map { buildLandmarks(from: $0) }
    }

    private static func buildLandmarks(from face: VNFaceObservation) -> FaceBeautyLandmarks {
        let box = face.boundingBox
        let topLeftBox = CGRect(
            x: box.origin.x,
            y: 1.0 - box.origin.y - box.size.height,
            width: box.size.width,
            height: box.size.height
        )

        func toImageTopLeft(_ pt: CGPoint) -> CGPoint {
            let nx = box.origin.x + pt.x * box.size.width
            let ny = box.origin.y + pt.y * box.size.height
            return CGPoint(x: nx, y: 1.0 - ny)
        }

        func regionRect(_ region: VNFaceLandmarkRegion2D?) -> CGRect? {
            guard let pts = region?.normalizedPoints, !pts.isEmpty else { return nil }
            let mapped = pts.map(toImageTopLeft)
            guard let minX = mapped.map(\.x).min(),
                  let maxX = mapped.map(\.x).max(),
                  let minY = mapped.map(\.y).min(),
                  let maxY = mapped.map(\.y).max() else {
                return nil
            }
            return CGRect(x: minX, y: minY, width: max(maxX - minX, 0.01), height: max(maxY - minY, 0.01))
        }

        func eyeStats(_ region: VNFaceLandmarkRegion2D?) -> (CGPoint?, CGFloat) {
            guard let pts = region?.normalizedPoints, !pts.isEmpty else { return (nil, 0) }
            let mapped = pts.map(toImageTopLeft)
            let cx = mapped.reduce(CGFloat(0)) { $0 + $1.x } / CGFloat(mapped.count)
            let cy = mapped.reduce(CGFloat(0)) { $0 + $1.y } / CGFloat(mapped.count)
            let minX = mapped.map(\.x).min() ?? cx
            let maxX = mapped.map(\.x).max() ?? cx
            return (CGPoint(x: cx, y: cy), max(maxX - minX, topLeftBox.width * 0.14))
        }

        let (leftCenter, leftWidth) = eyeStats(face.landmarks?.leftEye)
        let (rightCenter, rightWidth) = eyeStats(face.landmarks?.rightEye)
        let leftBrow = regionRect(face.landmarks?.leftEyebrow)
        let rightBrow = regionRect(face.landmarks?.rightEyebrow)
        let mouth = regionRect(face.landmarks?.outerLips)

        var leftCheeks: [CGPoint] = []
        var rightCheeks: [CGPoint] = []
        var jawTarget = CGPoint(x: topLeftBox.midX, y: topLeftBox.minY + topLeftBox.height * 0.68)

        if let contour = face.landmarks?.faceContour?.normalizedPoints, contour.count >= 9 {
            let mapped = contour.map(toImageTopLeft)
            let count = mapped.count
            let l1 = mapped[max(0, min(count - 1, Int(Double(count) * 0.20)))]
            let l2 = mapped[max(0, min(count - 1, Int(Double(count) * 0.34)))]
            let r1 = mapped[max(0, min(count - 1, Int(Double(count) * 0.80)))]
            let r2 = mapped[max(0, min(count - 1, Int(Double(count) * 0.66)))]
            leftCheeks = [l1, l2]
            rightCheeks = [r1, r2]
            let chin = mapped[count / 2]
            jawTarget = CGPoint(
                x: (l2.x + r2.x) * 0.5,
                y: min(chin.y, (l2.y + r2.y) * 0.5 + topLeftBox.height * 0.06)
            )
        } else {
            leftCheeks = [
                CGPoint(x: topLeftBox.minX + topLeftBox.width * 0.08, y: topLeftBox.minY + topLeftBox.height * 0.58),
                CGPoint(x: topLeftBox.minX + topLeftBox.width * 0.18, y: topLeftBox.minY + topLeftBox.height * 0.78)
            ]
            rightCheeks = [
                CGPoint(x: topLeftBox.maxX - topLeftBox.width * 0.08, y: topLeftBox.minY + topLeftBox.height * 0.58),
                CGPoint(x: topLeftBox.maxX - topLeftBox.width * 0.18, y: topLeftBox.minY + topLeftBox.height * 0.78)
            ]
        }

        return FaceBeautyLandmarks(
            boundingBoxTopLeft: topLeftBox,
            leftEyeCenter: leftCenter,
            leftEyeWidth: leftWidth,
            rightEyeCenter: rightCenter,
            rightEyeWidth: rightWidth,
            leftEyebrowRect: leftBrow,
            rightEyebrowRect: rightBrow,
            mouthRect: mouth,
            leftCheekPoints: leftCheeks,
            rightCheekPoints: rightCheeks,
            jawCenterTarget: jawTarget
        )
    }

    // MARK: - Main Processing Pipeline

    static func process(
        original: UIImage,
        settings: BeautySettings,
        style: PhotoStylePreset,
        cachedFaces: [FaceBeautyLandmarks]? = nil,
        previewMaxSide: CGFloat? = nil
    ) -> UIImage {
        let base: UIImage
        if let maxSide = previewMaxSide {
            base = PhotoImportService.downscaled(original, maxDimension: maxSide)
        } else {
            base = original
        }

        if !settings.hasAnyEffect && style == .original {
            return base
        }

        let faces: [FaceBeautyLandmarks]
        if settings.hasAnyEffect || style != .original {
            faces = cachedFaces ?? detectLandmarks(in: base)
        } else {
            faces = []
        }

        var working = base

        // 1. Face slimming & eye enlargement: strictly applied ONLY when faces are detected.
        if settings.hasFaceShapeEffect && !faces.isEmpty {
            working = applyFaceWarp(to: working, faces: faces, slim: settings.slimFace, bigEyes: settings.bigEyes)
        }

        // 2. Skin smoothing (with eyes/brows/lips/hair sharpness protection), whitening & brightening.
        if settings.hasSkinEffect {
            working = applySkinBeauty(to: working, faces: faces, settings: settings)
        }

        // 3. On-device offline style transfer (crisp full-res landscape pipeline + neural face blending).
        if style != .original {
            working = applyStyle(to: working, style: style, faces: faces)
        }

        return working
    }

    // MARK: - Face Slimming & Big Eyes (Local Smooth Liquify Warp)

    private struct EyeWarp {
        var cx: Float
        var cy: Float
        var radius: Float
        var radiusSq: Float
        var strength: Float
    }

    private struct CheekPush {
        var sx: Float
        var sy: Float
        var vx: Float
        var vy: Float
        var radiusSq: Float
    }

    static func applyFaceWarp(
        to image: UIImage,
        faces: [FaceBeautyLandmarks],
        slim: Double,
        bigEyes: Double
    ) -> UIImage {
        guard !faces.isEmpty, (slim > 0.001 || bigEyes > 0.001), let cgImage = image.cgImage else {
            return image
        }

        let width = cgImage.width
        let height = cgImage.height
        guard width > 0, height > 0 else { return image }

        let wf = Float(width)
        let hf = Float(height)
        var eyeWarps: [EyeWarp] = []
        var cheekPushes: [CheekPush] = []

        var roiMinX = width
        var roiMinY = height
        var roiMaxX = 0
        var roiMaxY = 0

        func expandROI(cx: Float, cy: Float, r: Float) {
            roiMinX = min(roiMinX, max(0, Int(floor(cx - r))))
            roiMinY = min(roiMinY, max(0, Int(floor(cy - r))))
            roiMaxX = max(roiMaxX, min(width - 1, Int(ceil(cx + r))))
            roiMaxY = max(roiMaxY, min(height - 1, Int(ceil(cy + r))))
        }

        for face in faces {
            let faceW = Float(face.boundingBoxTopLeft.width) * wf
            let faceH = Float(face.boundingBoxTopLeft.height) * hf
            let faceScale = max(faceW, faceH)

            if bigEyes > 0.001 {
                let kEye = Float(min(max(bigEyes, 0), 1)) * 0.21
                if let left = face.leftEyeCenter {
                    let r = max(Float(face.leftEyeWidth) * wf * 1.12, faceScale * 0.13)
                    let cx = Float(left.x) * wf
                    let cy = Float(left.y) * hf
                    eyeWarps.append(EyeWarp(cx: cx, cy: cy, radius: r, radiusSq: r * r, strength: kEye))
                    expandROI(cx: cx, cy: cy, r: r)
                }
                if let right = face.rightEyeCenter {
                    let r = max(Float(face.rightEyeWidth) * wf * 1.12, faceScale * 0.13)
                    let cx = Float(right.x) * wf
                    let cy = Float(right.y) * hf
                    eyeWarps.append(EyeWarp(cx: cx, cy: cy, radius: r, radiusSq: r * r, strength: kEye))
                    expandROI(cx: cx, cy: cy, r: r)
                }
            }

            if slim > 0.001 {
                let kSlim = Float(min(max(slim, 0), 1)) * 0.135
                let tx = Float(face.jawCenterTarget.x) * wf
                let ty = Float(face.jawCenterTarget.y) * hf
                let radius = max(faceW * 0.40, 16)
                let radiusSq = radius * radius

                for pt in face.leftCheekPoints + face.rightCheekPoints {
                    let sx = Float(pt.x) * wf
                    let sy = Float(pt.y) * hf
                    let dx = tx - sx
                    let dy = (ty - sy) * 0.30
                    let vx = dx * kSlim
                    let vy = dy * kSlim
                    cheekPushes.append(CheekPush(sx: sx, sy: sy, vx: vx, vy: vy, radiusSq: radiusSq))
                    expandROI(cx: sx, cy: sy, r: radius)
                }
            }
        }

        guard !eyeWarps.isEmpty || !cheekPushes.isEmpty, roiMinX <= roiMaxX, roiMinY <= roiMaxY else {
            return image
        }

        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel
        let totalBytes = bytesPerRow * height
        var srcPixels = [UInt8](repeating: 0, count: totalBytes)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue

        guard let srcContext = CGContext(
            data: &srcPixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return image
        }
        srcContext.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var dstPixels = srcPixels
        let maxXf = Float(width - 1)
        let maxYf = Float(height - 1)

        srcPixels.withUnsafeBufferPointer { srcBuf in
            dstPixels.withUnsafeMutableBufferPointer { dstBuf in
                guard let srcPtr = srcBuf.baseAddress, let dstPtr = dstBuf.baseAddress else { return }

                for y in roiMinY...roiMaxY {
                    let yf = Float(y)
                    let rowOffset = y * bytesPerRow
                    for x in roiMinX...roiMaxX {
                        var sx = Float(x)
                        var sy = yf

                        for push in cheekPushes {
                            let dx = sx - push.sx
                            let dy = sy - push.sy
                            let distSq = dx * dx + dy * dy
                            if distSq < push.radiusSq {
                                let u = 1.0 - distSq / push.radiusSq
                                let w = u * u
                                sx -= push.vx * w
                                sy -= push.vy * w
                            }
                        }

                        for eye in eyeWarps {
                            let dx = sx - eye.cx
                            let dy = sy - eye.cy
                            let distSq = dx * dx + dy * dy
                            if distSq < eye.radiusSq {
                                let rSq = distSq / eye.radiusSq
                                let oneMinus = 1.0 - rSq
                                let scale = 1.0 - eye.strength * oneMinus * oneMinus
                                sx = eye.cx + dx * scale
                                sy = eye.cy + dy * scale
                            }
                        }

                        let cx = min(max(sx, 0), maxXf)
                        let cy = min(max(sy, 0), maxYf)
                        let x0 = Int(cx)
                        let y0 = Int(cy)
                        let x1 = min(x0 + 1, width - 1)
                        let y1 = min(y0 + 1, height - 1)
                        let fx = cx - Float(x0)
                        let fy = cy - Float(y0)
                        let invFx = 1.0 - fx
                        let invFy = 1.0 - fy
                        let w00 = invFx * invFy
                        let w10 = fx * invFy
                        let w01 = invFx * fy
                        let w11 = fx * fy

                        let i00 = y0 * bytesPerRow + x0 * 4
                        let i10 = y0 * bytesPerRow + x1 * 4
                        let i01 = y1 * bytesPerRow + x0 * 4
                        let i11 = y1 * bytesPerRow + x1 * 4
                        let outIdx = rowOffset + x * 4

                        for c in 0..<4 {
                            let val = Float(srcPtr[i00 + c]) * w00
                                + Float(srcPtr[i10 + c]) * w10
                                + Float(srcPtr[i01 + c]) * w01
                                + Float(srcPtr[i11 + c]) * w11
                            dstPtr[outIdx + c] = UInt8(min(max(Int(val + 0.5), 0), 255))
                        }
                    }
                }
            }
        }

        guard let outContext = CGContext(
            data: &dstPixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ), let outCG = outContext.makeImage() else {
            return image
        }

        return UIImage(cgImage: outCG, scale: image.scale, orientation: .up)
    }

    // MARK: - Skin Smoothing (Feature-Protected), Whitening & Brightening

    static func applySkinBeauty(
        to image: UIImage,
        faces: [FaceBeautyLandmarks],
        settings: BeautySettings
    ) -> UIImage {
        guard let cgImage = image.cgImage else { return image }
        let input = CIImage(cgImage: cgImage)
        let extent = input.extent
        var current = input

        // Skin-only mask excludes eyes, eyebrows, lips and hair so facial features stay razor sharp!
        let skinOnlyMask: CIImage? = faces.isEmpty ? nil : buildFaceMask(extent: extent, faces: faces, excludeFeatures: true)
        let wholeFaceMask: CIImage? = faces.isEmpty ? nil : buildFaceMask(extent: extent, faces: faces, excludeFeatures: false)

        // 1. Smoothing: visible silky-skin denoise + soft-focus blend (eyes/brows/lips/hair remain crisp via mask)
        if settings.smooth > 0.001 {
            let s = min(max(settings.smooth, 0), 1)
            let nr = CIFilter.noiseReduction()
            nr.inputImage = current.clampedToExtent()
            nr.noiseLevel = Float(0.022 + s * 0.072)
            nr.sharpness = Float(0.36 - s * 0.16)
            let denoised = (nr.outputImage ?? current).cropped(to: extent)

            let blurRadius = max(2.2, Double(max(extent.width, extent.height)) * 0.0052 * (0.45 + s * 0.75))
            let blurred = denoised
                .clampedToExtent()
                .applyingGaussianBlur(sigma: blurRadius)
                .cropped(to: extent)

            let softSkin = blend(foreground: blurred, over: denoised, alpha: CGFloat(0.24 + s * 0.48), extent: extent)

            if let mask = skinOnlyMask {
                // Smooth skin clearly inside skin mask while keeping eyes, eyebrows, lips & hair crisp,
                // plus a gentle global denoise so neck/hands blend naturally.
                let softBg = blend(foreground: denoised, over: current, alpha: CGFloat(s * 0.35), extent: extent)
                let blendMask = CIFilter.blendWithMask()
                blendMask.inputImage = softSkin
                blendMask.backgroundImage = softBg
                blendMask.maskImage = mask
                current = (blendMask.outputImage ?? softSkin).cropped(to: extent)
            } else {
                // No face detected yet (or angled shot): still give clearly visible soft-focus smoothing
                let softGeneral = blend(foreground: blurred, over: denoised, alpha: CGFloat(s * 0.36), extent: extent)
                current = blend(foreground: softGeneral, over: current, alpha: CGFloat(0.30 + s * 0.45), extent: extent)
            }
        }

        // 2. Whitening & rosy glow: unmistakable translucent porcelain-pink lift without chalky cast
        if settings.whiten > 0.001 {
            let w = min(max(settings.whiten, 0), 1)
            let tone = CIFilter.toneCurve()
            tone.inputImage = current
            tone.point0 = CGPoint(x: 0.0, y: 0.0)
            tone.point1 = CGPoint(x: 0.25, y: 0.25 + 0.068 * w)
            tone.point2 = CGPoint(x: 0.50, y: 0.50 + 0.125 * w)
            tone.point3 = CGPoint(x: 0.75, y: 0.75 + 0.072 * w)
            tone.point4 = CGPoint(x: 1.0, y: 1.0)
            var whitened = (tone.outputImage ?? current).cropped(to: extent)

            let color = CIFilter.colorControls()
            color.inputImage = whitened
            color.saturation = Float(1.0 - 0.04 * w)
            color.brightness = Float(0.036 * w)
            color.contrast = Float(1.0 + 0.032 * w)
            whitened = (color.outputImage ?? whitened).cropped(to: extent)

            // Clean rosy-cool porcelain tint (reduces dull yellow cast, adds subtle healthy pink warmth)
            let temp = CIFilter.temperatureAndTint()
            temp.inputImage = whitened
            temp.neutral = CIVector(x: 6500, y: 0)
            temp.targetNeutral = CIVector(x: CGFloat(6500 + 310 * w), y: CGFloat(-13 * w))
            whitened = (temp.outputImage ?? whitened).cropped(to: extent)

            if let mask = wholeFaceMask {
                let softBg = blend(foreground: whitened, over: current, alpha: CGFloat(w * 0.48), extent: extent)
                let blendMask = CIFilter.blendWithMask()
                blendMask.inputImage = whitened
                blendMask.backgroundImage = softBg
                blendMask.maskImage = mask
                current = (blendMask.outputImage ?? whitened).cropped(to: extent)
            } else {
                current = blend(foreground: whitened, over: current, alpha: CGFloat(0.22 + w * 0.58), extent: extent)
            }
        }

        // 3. Brightening & soft luminous glow: lifts indoor shadows and adds airy Japanese portrait radiance
        if settings.brighten > 0.001 {
            let b = min(max(settings.brighten, 0), 1)
            let exp = CIFilter.exposureAdjust()
            exp.inputImage = current
            exp.ev = Float(b * 0.62)
            var bright = (exp.outputImage ?? current).cropped(to: extent)

            let hs = CIFilter.highlightShadowAdjust()
            hs.inputImage = bright
            hs.shadowAmount = Float(b * 0.38)
            hs.highlightAmount = Float(1.0 - b * 0.16)
            bright = (hs.outputImage ?? bright).cropped(to: extent)

            // Subtle dreamy soft-glow bloom
            let glowSigma = max(4.0, Double(max(extent.width, extent.height)) * 0.012)
            let glowBlur = bright
                .clampedToExtent()
                .applyingGaussianBlur(sigma: glowSigma)
                .cropped(to: extent)
            let screen = CIFilter.screenBlendMode()
            screen.inputImage = glowBlur
            screen.backgroundImage = bright
            if let glowed = screen.outputImage?.cropped(to: extent) {
                bright = blend(foreground: glowed, over: bright, alpha: CGFloat(b * 0.18), extent: extent)
            }
            current = bright
        }

        // 4. Subtle clarity restore so eyes, lashes, eyebrows and hair stay crisp
        let unsharp = CIFilter.unsharpMask()
        unsharp.inputImage = current
        unsharp.radius = 1.2
        unsharp.intensity = 0.24
        current = (unsharp.outputImage ?? current).cropped(to: extent)

        guard let outCG = ciContext.createCGImage(current, from: extent) else { return image }
        return UIImage(cgImage: outCG, scale: image.scale, orientation: .up)
    }

    private static func buildFaceMask(
        extent: CGRect,
        faces: [FaceBeautyLandmarks],
        excludeFeatures: Bool
    ) -> CIImage? {
        let w = Int(extent.width)
        let h = Int(extent.height)
        guard w > 0, h > 0 else { return nil }
        let scale = min(1.0, 320.0 / max(extent.width, extent.height))
        let mw = max(16, Int(round(extent.width * scale)))
        let mh = max(16, Int(round(extent.height * scale)))
        let mwf = CGFloat(mw)
        let mhf = CGFloat(mh)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let maskUI = UIGraphicsImageRenderer(size: CGSize(width: mw, height: mh), format: format).image { ctx in
            UIColor.black.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: mw, height: mh))
            for face in faces {
                let box = face.boundingBoxTopLeft
                UIColor.white.setFill()
                let faceRect = CGRect(
                    x: (box.origin.x - box.width * 0.04) * mwf,
                    y: (box.origin.y - box.height * 0.06) * mhf,
                    width: box.width * 1.08 * mwf,
                    height: box.height * 1.14 * mhf
                )
                ctx.cgContext.fillEllipse(in: faceRect)

                if excludeFeatures {
                    // Punch out eyes, eyebrows and mouth so they stay 100% sharp!
                    UIColor.black.setFill()
                    if let left = face.leftEyeCenter {
                        let ew = max(face.leftEyeWidth * 1.45, box.width * 0.22) * mwf
                        let eh = ew * 0.65
                        ctx.cgContext.fillEllipse(in: CGRect(x: left.x * mwf - ew * 0.5, y: left.y * mhf - eh * 0.5, width: ew, height: eh))
                    }
                    if let right = face.rightEyeCenter {
                        let ew = max(face.rightEyeWidth * 1.45, box.width * 0.22) * mwf
                        let eh = ew * 0.65
                        ctx.cgContext.fillEllipse(in: CGRect(x: right.x * mwf - ew * 0.5, y: right.y * mhf - eh * 0.5, width: ew, height: eh))
                    }
                    if let lb = face.leftEyebrowRect {
                        let r = lb.insetBy(dx: -box.width * 0.04, dy: -box.height * 0.03)
                        ctx.cgContext.fillEllipse(in: CGRect(x: r.origin.x * mwf, y: r.origin.y * mhf, width: r.width * mwf, height: r.height * mhf))
                    }
                    if let rb = face.rightEyebrowRect {
                        let r = rb.insetBy(dx: -box.width * 0.04, dy: -box.height * 0.03)
                        ctx.cgContext.fillEllipse(in: CGRect(x: r.origin.x * mwf, y: r.origin.y * mhf, width: r.width * mwf, height: r.height * mhf))
                    }
                    if let m = face.mouthRect {
                        let r = m.insetBy(dx: -box.width * 0.03, dy: -box.height * 0.025)
                        ctx.cgContext.fillEllipse(in: CGRect(x: r.origin.x * mwf, y: r.origin.y * mhf, width: r.width * mwf, height: r.height * mhf))
                    }
                }
            }
        }
        guard let cg = maskUI.cgImage else { return nil }
        let blurSigma = Double(max(mw, mh)) * (excludeFeatures ? 0.018 : 0.032)
        let smallCI = CIImage(cgImage: cg)
            .clampedToExtent()
            .applyingGaussianBlur(sigma: blurSigma)
            .cropped(to: CGRect(x: 0, y: 0, width: mw, height: mh))
        let sx = extent.width / mwf
        let sy = extent.height / mhf
        return smallCI.transformed(by: CGAffineTransform(scaleX: sx, y: sy)).cropped(to: extent)
    }

    private static func blend(foreground: CIImage, over background: CIImage, alpha: CGFloat, extent: CGRect) -> CIImage {
        let clampedAlpha = min(max(alpha, 0), 1)
        let alphaFilter = CIFilter.colorMatrix()
        alphaFilter.inputImage = foreground
        alphaFilter.aVector = CIVector(x: 0, y: 0, z: 0, w: clampedAlpha)
        let semi = alphaFilter.outputImage ?? foreground
        return semi.composited(over: background).cropped(to: extent)
    }

    // MARK: - On-Device Offline Style Transfer (Crisp Full-Res Landscape + Neural Portrait)

    static func applyStyle(
        to image: UIImage,
        style: PhotoStylePreset,
        faces: [FaceBeautyLandmarks] = []
    ) -> UIImage {
        switch style {
        case .original:
            return image
        case .handDrawnAnime:
            return buildCrispAnimeStyle(image: image, faces: faces, variant: .handDrawn)
        case .warmStoryAnime:
            return buildCrispAnimeStyle(image: image, faces: faces, variant: .warmStory)
        case .softWatercolor:
            return buildCrispAnimeStyle(image: image, faces: faces, variant: .watercolor)
        case .pastelPictureBook:
            return buildCrispAnimeStyle(image: image, faces: faces, variant: .pictureBook)
        case .pencilSketch:
            return applyPencilSketch(to: image)
        }
    }

    private enum AnimeVariant {
        case handDrawn
        case warmStory
        case watercolor
        case pictureBook
    }

    /// Full-resolution hand-painted anime pipeline that keeps both portraits and landscapes
    /// crisp, soft, and natural — never distorting facial features or drawing harsh black outlines.
    private static func buildCrispAnimeStyle(
        image: UIImage,
        faces: [FaceBeautyLandmarks],
        variant: AnimeVariant
    ) -> UIImage {
        guard let origCG = image.cgImage else { return image }
        let origCI = CIImage(cgImage: origCG)
        let extent = origCI.extent

        let neuralUI = runAnimeCoreML(on: image)
        let neuralCI = neuralUI?.cgImage.map { CIImage(cgImage: $0) } ?? origCI
        let hasFace = !faces.isEmpty

        // Portraits: the neural anime model draws clean illustration lines and flat cel colours,
        // so use its drawing as the base and only change colour/texture per style.
        if hasFace, neuralUI != nil {
            return buildPortraitIllustration(neuralCI: neuralCI, extent: extent, variant: variant, scale: image.scale) ?? image
        }

        // Step A: Build crisp full-resolution hand-painted gouache base (edge-preserving smooth + neural color mood)
        var working = buildCrispPaintedBase(
            origCI: origCI,
            neuralCI: neuralCI,
            extent: extent,
            variant: variant,
            hasFace: hasFace
        )

        // Step B: For handDrawnAnime with faces, add only a gentle, natural portrait illustration blend
        // (never harsh distorted lines); warmStory/watercolor/pictureBook keep natural soft facial geometry!
        if hasFace, variant == .handDrawn,
           let faceMask = buildFaceMask(extent: extent, faces: faces, excludeFeatures: false) {
            let gentleNeuralFace = blend(foreground: neuralCI, over: working, alpha: 0.36, extent: extent)
            let crispFace = sharpenWithOriginalMicroDetail(target: gentleNeuralFace, original: origCI, strength: 0.32, extent: extent)
            let blendMask = CIFilter.blendWithMask()
            blendMask.inputImage = crispFace
            blendMask.backgroundImage = working
            blendMask.maskImage = faceMask
            working = (blendMask.outputImage ?? working).cropped(to: extent)
        }

        // Step C: Variant-specific anime film color grading (soft, luminous, crisp — never blotchy or harsh)
        switch variant {
        case .handDrawn:
            let curve = CIFilter.toneCurve()
            curve.inputImage = working
            curve.point0 = CGPoint(x: 0.0, y: 0.025)
            curve.point1 = CGPoint(x: 0.25, y: 0.275)
            curve.point2 = CGPoint(x: 0.50, y: 0.54)
            curve.point3 = CGPoint(x: 0.78, y: 0.82)
            curve.point4 = CGPoint(x: 1.0, y: 0.99)
            working = (curve.outputImage ?? working).cropped(to: extent)

            let color = CIFilter.colorControls()
            color.inputImage = working
            color.saturation = 1.16
            color.contrast = 1.03
            color.brightness = 0.015
            working = (color.outputImage ?? working).cropped(to: extent)

        case .warmStory:
            // Soft, warm, sunlit hand-drawn animation look (airy lifted shadows, peach-gold warmth, silky skin & crisp scenery)
            let curve = CIFilter.toneCurve()
            curve.inputImage = working
            curve.point0 = CGPoint(x: 0.0, y: 0.045)
            curve.point1 = CGPoint(x: 0.25, y: 0.295)
            curve.point2 = CGPoint(x: 0.50, y: 0.565)
            curve.point3 = CGPoint(x: 0.78, y: 0.835)
            curve.point4 = CGPoint(x: 1.0, y: 0.99)
            working = (curve.outputImage ?? working).cropped(to: extent)

            let temp = CIFilter.temperatureAndTint()
            temp.inputImage = working
            temp.neutral = CIVector(x: 6500, y: 0)
            temp.targetNeutral = CIVector(x: 5400, y: -14)
            working = (temp.outputImage ?? working).cropped(to: extent)

            let color = CIFilter.colorControls()
            color.inputImage = working
            color.saturation = 1.15
            color.contrast = 1.01
            color.brightness = 0.018
            working = (color.outputImage ?? working).cropped(to: extent)

            // Very delicate highlight sunlight glow (kept subtle so edges & eyes remain crystal clear)
            let bloom = CIFilter.bloom()
            bloom.inputImage = working.clampedToExtent()
            bloom.intensity = 0.16
            bloom.radius = Float(max(extent.width, extent.height) * 0.014)
            let bloomed = (bloom.outputImage ?? working).cropped(to: extent)
            working = blend(foreground: bloomed, over: working, alpha: 0.22, extent: extent)

        case .watercolor:
            // Airy translucent watercolor wash while keeping blossoms, eyes and landmarks clear
            let curve = CIFilter.toneCurve()
            curve.inputImage = working
            curve.point0 = CGPoint(x: 0.0, y: 0.07)
            curve.point1 = CGPoint(x: 0.25, y: 0.335)
            curve.point2 = CGPoint(x: 0.50, y: 0.595)
            curve.point3 = CGPoint(x: 0.75, y: 0.825)
            curve.point4 = CGPoint(x: 1.0, y: 0.99)
            working = (curve.outputImage ?? working).cropped(to: extent)

            let color = CIFilter.colorControls()
            color.inputImage = working
            color.saturation = 0.86
            color.contrast = 0.93
            color.brightness = 0.03
            working = (color.outputImage ?? working).cropped(to: extent)

            let paper = CIImage(color: CIColor(red: 0.99, green: 0.97, blue: 0.93, alpha: 1.0)).cropped(to: extent)
            let mult = CIFilter.multiplyBlendMode()
            mult.inputImage = paper
            mult.backgroundImage = working
            working = blend(foreground: (mult.outputImage ?? working).cropped(to: extent), over: working, alpha: 0.22, extent: extent)

        case .pictureBook:
            let temp = CIFilter.temperatureAndTint()
            temp.inputImage = working
            temp.neutral = CIVector(x: 6500, y: 0)
            temp.targetNeutral = CIVector(x: 6250, y: -16)
            working = (temp.outputImage ?? working).cropped(to: extent)

            let curve = CIFilter.toneCurve()
            curve.inputImage = working
            curve.point0 = CGPoint(x: 0.0, y: 0.055)
            curve.point1 = CGPoint(x: 0.25, y: 0.315)
            curve.point2 = CGPoint(x: 0.50, y: 0.585)
            curve.point3 = CGPoint(x: 0.75, y: 0.825)
            curve.point4 = CGPoint(x: 1.0, y: 0.99)
            working = (curve.outputImage ?? working).cropped(to: extent)

            let color = CIFilter.colorControls()
            color.inputImage = working
            color.saturation = 0.95
            color.contrast = 0.95
            color.brightness = 0.03
            working = (color.outputImage ?? working).cropped(to: extent)
        }

        // Crisp micro-sharpen so eyes, hair, sakura petals and skyline stay clean
        let sharpen = CIFilter.unsharpMask()
        sharpen.inputImage = working
        sharpen.radius = 1.1
        sharpen.intensity = variant == .watercolor ? 0.20 : 0.28
        working = (sharpen.outputImage ?? working).cropped(to: extent)

        guard let outCG = ciContext.createCGImage(working, from: extent) else { return image }
        return UIImage(cgImage: outCG, scale: image.scale, orientation: .up)
    }

    /// Full-resolution edge-preserving painted gouache base + gentle neural color transfer + delicate contours.
    private static func buildCrispPaintedBase(
        origCI: CIImage,
        neuralCI: CIImage,
        extent: CGRect,
        variant: AnimeVariant,
        hasFace: Bool
    ) -> CIImage {
        // 1. Edge-preserving smoothing (2x median + edge-preserving noise reduction -> silky hand-painted planes)
        var smooth = origCI
        for _ in 0..<2 {
            let median = CIFilter.median()
            median.inputImage = smooth.clampedToExtent()
            smooth = (median.outputImage ?? smooth).cropped(to: extent)
        }
        let nr = CIFilter.noiseReduction()
        nr.inputImage = smooth.clampedToExtent()
        nr.noiseLevel = hasFace ? 0.035 : 0.05
        nr.sharpness = 0.55
        smooth = (nr.outputImage ?? smooth).cropped(to: extent)

        // 2. Transfer neural anime color palette onto crisp full-resolution luminance
        let colorTransfer = CIFilter.colorBlendMode()
        colorTransfer.inputImage = neuralCI
        colorTransfer.backgroundImage = smooth
        let colorized = (colorTransfer.outputImage ?? smooth).cropped(to: extent)
        // Portraits use gentler color transfer so skin tones remain natural and never blotchy
        let colorAlpha: CGFloat = hasFace ? 0.32 : 0.62
        var painted = blend(foreground: colorized, over: smooth, alpha: colorAlpha, extent: extent)

        // Subtle painterly brush feel from neural output (very light on portraits so features NEVER warp)
        let brushAlpha: CGFloat
        if hasFace {
            brushAlpha = (variant == .warmStory) ? 0.12 : 0.16
        } else {
            brushAlpha = (variant == .watercolor) ? 0.22 : 0.18
        }
        painted = blend(foreground: neuralCI, over: painted, alpha: brushAlpha, extent: extent)

        // Restore crisp high-frequency luminance detail (eyes, lashes, sakura petals, architecture)
        painted = sharpenWithOriginalMicroDetail(
            target: painted,
            original: origCI,
            strength: hasFace ? 0.38 : (variant == .watercolor ? 0.35 : 0.48),
            extent: extent
        )

        // 3. Delicate hand-drawn contour lines (extra gentle on portraits so there are zero harsh dark lines!)
        let inkContours = buildDelicateInkContours(from: origCI, extent: extent)
        let mult = CIFilter.multiplyBlendMode()
        mult.inputImage = inkContours
        mult.backgroundImage = painted
        let inked = (mult.outputImage ?? painted).cropped(to: extent)
        let inkStrength: CGFloat
        if hasFace {
            inkStrength = (variant == .warmStory) ? 0.14 : 0.20
        } else {
            inkStrength = (variant == .watercolor) ? 0.26 : 0.38
        }
        return blend(foreground: inked, over: painted, alpha: inkStrength, extent: extent)
    }

    private static func sharpenWithOriginalMicroDetail(
        target: CIImage,
        original: CIImage,
        strength: Float,
        extent: CGRect
    ) -> CIImage {
        // High-pass luminance detail transfer via luminosity blend of sharpened original
        let unsharp = CIFilter.unsharpMask()
        unsharp.inputImage = original
        unsharp.radius = 1.6
        unsharp.intensity = 0.85
        let crispOrig = (unsharp.outputImage ?? original).cropped(to: extent)

        let lum = CIFilter.luminosityBlendMode()
        lum.inputImage = crispOrig
        lum.backgroundImage = target
        let crispMerged = (lum.outputImage ?? target).cropped(to: extent)
        return blend(foreground: crispMerged, over: target, alpha: CGFloat(strength), extent: extent)
    }

    /// Generates clean, thin dark-sepia hand-drawn contours on white background for soft multiply overlay.
    private static func buildDelicateInkContours(from input: CIImage, extent: CGRect) -> CIImage {
        let mono = CIFilter.colorControls()
        mono.inputImage = input
        mono.saturation = 0
        mono.contrast = 1.12
        let gray = (mono.outputImage ?? input).cropped(to: extent)

        let invert = CIFilter.colorInvert()
        invert.inputImage = gray
        let inverted = (invert.outputImage ?? gray).cropped(to: extent)

        let blurred = inverted
            .clampedToExtent()
            .applyingGaussianBlur(sigma: 2.2)
            .cropped(to: extent)

        let dodge = CIFilter.colorDodgeBlendMode()
        dodge.inputImage = blurred
        dodge.backgroundImage = gray
        let lines = (dodge.outputImage ?? gray).cropped(to: extent)

        // Keep only clean structural contours; lift faint sky/water noise back to pure white
        let curve = CIFilter.toneCurve()
        curve.inputImage = lines
        curve.point0 = CGPoint(x: 0.0, y: 0.22)
        curve.point1 = CGPoint(x: 0.45, y: 0.62)
        curve.point2 = CGPoint(x: 0.78, y: 0.96)
        curve.point3 = CGPoint(x: 0.90, y: 1.0)
        curve.point4 = CGPoint(x: 1.0, y: 1.0)
        return (curve.outputImage ?? lines).cropped(to: extent)
    }


    /// Portrait illustration styles built on the MIT AnimeStyleV2 drawing (on-device, offline).
    private static func buildPortraitIllustration(
        neuralCI: CIImage,
        extent: CGRect,
        variant: AnimeVariant,
        scale: CGFloat
    ) -> UIImage? {
        var working = neuralCI.cropped(to: extent)
        let side = max(extent.width, extent.height)

        switch variant {
        case .handDrawn:
            // Clean, crisp hand-drawn anime cel look.
            let color = CIFilter.colorControls()
            color.inputImage = working
            color.saturation = 1.04
            color.contrast = 1.03
            working = (color.outputImage ?? working).cropped(to: extent)
            let sharp = CIFilter.unsharpMask()
            sharp.inputImage = working
            sharp.radius = 1.2
            sharp.intensity = 0.35
            working = (sharp.outputImage ?? working).cropped(to: extent)

        case .warmStory:
            // Soft warm hand-drawn animation: keep the illustration drawing, gently soften
            // line weight, warm golden light, lifted airy shadows.
            let soft = working.clampedToExtent()
                .applyingGaussianBlur(sigma: Double(side) * 0.0016)
                .cropped(to: extent)
            working = blend(foreground: soft, over: working, alpha: 0.35, extent: extent)

            let curve = CIFilter.toneCurve()
            curve.inputImage = working
            curve.point0 = CGPoint(x: 0.0, y: 0.05)
            curve.point1 = CGPoint(x: 0.25, y: 0.30)
            curve.point2 = CGPoint(x: 0.50, y: 0.565)
            curve.point3 = CGPoint(x: 0.78, y: 0.835)
            curve.point4 = CGPoint(x: 1.0, y: 0.99)
            working = (curve.outputImage ?? working).cropped(to: extent)

            let temp = CIFilter.temperatureAndTint()
            temp.inputImage = working
            temp.neutral = CIVector(x: 6500, y: 0)
            temp.targetNeutral = CIVector(x: 5650, y: -10)
            working = (temp.outputImage ?? working).cropped(to: extent)

            let color = CIFilter.colorControls()
            color.inputImage = working
            color.saturation = 1.06
            color.contrast = 0.98
            working = (color.outputImage ?? working).cropped(to: extent)

            let bloom = CIFilter.bloom()
            bloom.inputImage = working.clampedToExtent()
            bloom.intensity = 0.22
            bloom.radius = Float(side * 0.012)
            let bloomed = (bloom.outputImage ?? working).cropped(to: extent)
            working = blend(foreground: bloomed, over: working, alpha: 0.30, extent: extent)

        case .watercolor:
            // Translucent watercolour: softer washes, muted colour, warm paper, visible paper grain.
            let soft = working.clampedToExtent()
                .applyingGaussianBlur(sigma: Double(side) * 0.0022)
                .cropped(to: extent)
            working = blend(foreground: soft, over: working, alpha: 0.45, extent: extent)

            let color = CIFilter.colorControls()
            color.inputImage = working
            color.saturation = 0.70
            color.contrast = 0.86
            color.brightness = 0.035
            working = (color.outputImage ?? working).cropped(to: extent)

            let paper = CIImage(color: CIColor(red: 0.98, green: 0.955, blue: 0.905, alpha: 1.0)).cropped(to: extent)
            let mult = CIFilter.multiplyBlendMode()
            mult.inputImage = paper
            mult.backgroundImage = working
            working = blend(foreground: (mult.outputImage ?? working).cropped(to: extent), over: working, alpha: 0.45, extent: extent)

            if let noise = CIFilter.randomGenerator().outputImage {
                let mono = CIFilter.colorControls()
                mono.inputImage = noise
                mono.saturation = 0
                mono.contrast = 0.9
                let grain = (mono.outputImage ?? noise).cropped(to: extent)
                let overlay = CIFilter.overlayBlendMode()
                overlay.inputImage = grain
                overlay.backgroundImage = working
                working = blend(foreground: (overlay.outputImage ?? working).cropped(to: extent), over: working, alpha: 0.16, extent: extent)
            }

        case .pictureBook:
            // Pastel picture-book: flatter, lighter, dreamy cream-pink wash.
            var flat = working
            for _ in 0..<2 {
                let median = CIFilter.median()
                median.inputImage = flat.clampedToExtent()
                flat = (median.outputImage ?? flat).cropped(to: extent)
            }
            working = blend(foreground: flat, over: working, alpha: 0.7, extent: extent)

            let color = CIFilter.colorControls()
            color.inputImage = working
            color.saturation = 0.74
            color.contrast = 0.78
            color.brightness = 0.07
            working = (color.outputImage ?? working).cropped(to: extent)

            let cream = CIImage(color: CIColor(red: 1.0, green: 0.93, blue: 0.90, alpha: 1.0)).cropped(to: extent)
            working = blend(foreground: cream, over: working, alpha: 0.14, extent: extent)
        }

        guard let cg = ciContext.createCGImage(working, from: extent) else { return nil }
        return UIImage(cgImage: cg, scale: scale, orientation: .up)
    }

    static func isAnimeModelAvailable() -> Bool {
        loadAnimeModel() != nil
    }

    private static func loadAnimeModel() -> MLModel? {
        modelLock.lock()
        defer { modelLock.unlock() }
        if modelLoadAttempted {
            return cachedAnimeModel
        }
        modelLoadAttempted = true

        let candidates: [URL?] = [
            Bundle.main.url(forResource: "AnimeStyleV2", withExtension: "mlmodelc"),
            Bundle.main.url(forResource: "AnimeStyleV2", withExtension: "mlpackage")
        ]
        for case let url? in candidates {
            let compiledURL: URL
            if url.pathExtension == "mlpackage" {
                guard let compiled = try? MLModel.compileModel(at: url) else { continue }
                compiledURL = compiled
            } else {
                compiledURL = url
            }
            for units in [MLComputeUnits.all, MLComputeUnits.cpuOnly] {
                let config = MLModelConfiguration()
                config.computeUnits = units
                if let model = try? MLModel(contentsOf: compiledURL, configuration: config) {
                    cachedAnimeModel = model
                    return model
                }
            }
        }
        return nil
    }

    /// Runs the 512x512 MIT-licensed AnimeStyleV2 CoreML model without stretching aspect ratio.
    private static func runAnimeCoreML(on image: UIImage) -> UIImage? {
        guard let model = loadAnimeModel(), let srcCG = image.cgImage else { return nil }
        let srcW = CGFloat(srcCG.width)
        let srcH = CGFloat(srcCG.height)
        guard srcW > 0, srcH > 0 else { return nil }

        let targetSide: CGFloat = 512
        let scale = targetSide / max(srcW, srcH)
        let drawW = max(1, round(srcW * scale))
        let drawH = max(1, round(srcH * scale))
        let offsetX = floor((targetSide - drawW) * 0.5)
        let offsetY = floor((targetSide - drawH) * 0.5)
        let contentRectTopLeft = CGRect(x: offsetX, y: offsetY, width: drawW, height: drawH)

        let srcCI = CIImage(cgImage: srcCG)
        let scaledCI = srcCI
            .transformed(by: CGAffineTransform(scaleX: drawW / srcW, y: drawH / srcH))
            .transformed(by: CGAffineTransform(translationX: offsetX, y: targetSide - offsetY - drawH))
        let paddedCI = scaledCI
            .clampedToExtent()
            .cropped(to: CGRect(x: 0, y: 0, width: targetSide, height: targetSide))

        guard let paddedCG = ciContext.createCGImage(paddedCI, from: paddedCI.extent) else { return nil }

        guard let inputValue = try? MLFeatureValue(
            cgImage: paddedCG,
            pixelsWide: 512,
            pixelsHigh: 512,
            pixelFormatType: kCVPixelFormatType_32BGRA,
            options: nil
        ), let provider = try? MLDictionaryFeatureProvider(dictionary: ["inputImage": inputValue]),
              let output = try? model.prediction(from: provider),
              let outBuffer = output.featureValue(for: "outputImage")?.imageBufferValue else {
            return nil
        }

        let outCI = CIImage(cvPixelBuffer: outBuffer)
        let cropCI = CGRect(
            x: contentRectTopLeft.minX,
            y: targetSide - contentRectTopLeft.maxY,
            width: contentRectTopLeft.width,
            height: contentRectTopLeft.height
        )
        let cropped = outCI
            .cropped(to: cropCI)
            .transformed(by: CGAffineTransform(translationX: -cropCI.minX, y: -cropCI.minY))
        let restored = cropped
            .transformed(by: CGAffineTransform(scaleX: srcW / cropCI.width, y: srcH / cropCI.height))
            .cropped(to: CGRect(x: 0, y: 0, width: srcW, height: srcH))

        guard let finalCG = ciContext.createCGImage(restored, from: restored.extent) else { return nil }
        return UIImage(cgImage: finalCG, scale: image.scale, orientation: .up)
    }

    /// Clean hand-drawn pencil sketch on warm journal paper (on-device CoreImage).
    private static func applyPencilSketch(to image: UIImage) -> UIImage {
        guard let cg = image.cgImage else { return image }
        let input = CIImage(cgImage: cg)
        let extent = input.extent

        let mono = CIFilter.colorControls()
        mono.inputImage = input
        mono.saturation = 0
        mono.contrast = 1.08
        let gray = (mono.outputImage ?? input).cropped(to: extent)

        let invert = CIFilter.colorInvert()
        invert.inputImage = gray
        let inverted = (invert.outputImage ?? gray).cropped(to: extent)

        let sigma = Double(max(extent.width, extent.height)) * 0.0095
        let blurred = inverted
            .clampedToExtent()
            .applyingGaussianBlur(sigma: max(3.0, sigma))
            .cropped(to: extent)

        let dodge = CIFilter.colorDodgeBlendMode()
        dodge.inputImage = blurred
        dodge.backgroundImage = gray
        var sketch = (dodge.outputImage ?? gray).cropped(to: extent)

        let deepen = CIFilter.gammaAdjust()
        deepen.inputImage = sketch
        deepen.power = 1.35
        sketch = (deepen.outputImage ?? sketch).cropped(to: extent)

        let paper = CIImage(color: CIColor(red: 0.985, green: 0.965, blue: 0.925, alpha: 1.0)).cropped(to: extent)
        let mult = CIFilter.multiplyBlendMode()
        mult.inputImage = paper
        mult.backgroundImage = sketch
        let onPaper = (mult.outputImage ?? sketch).cropped(to: extent)

        guard let outCG = ciContext.createCGImage(onPaper, from: extent) else { return image }
        return UIImage(cgImage: outCG, scale: image.scale, orientation: .up)
    }
}
