import AVFoundation
import CoreImage
import SwiftUI
import UIKit

/// Live camera embedded in the capture screen (no separate system camera sheet).
/// Frames come from AVCaptureVideoDataOutput so the preview can show the beauty effect
/// before the shutter is pressed, and the captured photo keeps the same effect.
@MainActor
final class LiveCameraController: NSObject, ObservableObject {
    enum Status: Equatable {
        case idle
        case running
        case denied
        case unavailable
    }

    @Published private(set) var status: Status = .idle
    @Published private(set) var previewImage: UIImage?
    @Published private(set) var isCapturing = false
    @Published private(set) var isFront = false
    @Published private(set) var canSwitchCamera = false

    nonisolated(unsafe) let session = AVCaptureSession()

    private let sessionQueue = DispatchQueue(label: "com.fhao.poranekotabi.camera.session")
    private let videoQueue = DispatchQueue(label: "com.fhao.poranekotabi.camera.video")
    private nonisolated(unsafe) let photoOutput = AVCapturePhotoOutput()
    private nonisolated(unsafe) let videoOutput = AVCaptureVideoDataOutput()
    // Only touched on sessionQueue.
    private nonisolated(unsafe) var currentInput: AVCaptureDeviceInput?
    private var configured = false
    private var captureCompletion: ((UIImage?) -> Void)?

    // Shared with the video queue.
    private nonisolated let settingsLock = NSLock()
    private nonisolated(unsafe) var liveBeauty: BeautySettings = .off
    private nonisolated(unsafe) var cachedFaces: [FaceBeautyLandmarks] = []
    private nonisolated(unsafe) var framesSinceDetection = 1_000
    private nonisolated(unsafe) var isRendering = false

    private nonisolated static let ciContext = CIContext(options: [.cacheIntermediates: false])

    func updateBeauty(_ settings: BeautySettings) {
        settingsLock.lock()
        liveBeauty = settings
        settingsLock.unlock()
    }

    func start() {
        guard status != .denied else { return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureAndRun(front: isFront)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor in
                    if granted {
                        self.configureAndRun(front: self.isFront)
                    } else {
                        self.status = .denied
                    }
                }
            }
        default:
            status = .denied
        }
    }

    func stop() {
        let session = session
        sessionQueue.async {
            if session.isRunning {
                session.stopRunning()
            }
        }
    }

    func switchCamera() {
        guard canSwitchCamera else { return }
        let front = !isFront
        isFront = front
        previewImage = nil
        settingsLock.lock()
        cachedFaces = []
        framesSinceDetection = 1_000
        settingsLock.unlock()
        let session = session
        sessionQueue.async {
            self.attachInput(front: front, session: session)
        }
    }

    func capturePhoto(completion: @escaping (UIImage?) -> Void) {
        guard status == .running, !isCapturing else {
            completion(nil)
            return
        }
        isCapturing = true
        captureCompletion = completion
        let output = photoOutput
        let front = isFront
        sessionQueue.async {
            if let connection = output.connection(with: .video) {
                if connection.isVideoOrientationSupported {
                    connection.videoOrientation = .portrait
                }
                if connection.isVideoMirroringSupported {
                    connection.automaticallyAdjustsVideoMirroring = false
                    connection.isVideoMirrored = front
                }
            }
            let settings = AVCapturePhotoSettings()
            output.capturePhoto(with: settings, delegate: self)
        }
    }

    private func configureAndRun(front: Bool) {
        guard AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) != nil
                || AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) != nil else {
            status = .unavailable
            return
        }
        let session = session
        let alreadyConfigured = configured
        configured = true
        sessionQueue.async {
            if !alreadyConfigured {
                session.beginConfiguration()
                session.sessionPreset = .photo
                self.attachInputLocked(front: front, session: session)
                if session.canAddOutput(self.photoOutput) {
                    session.addOutput(self.photoOutput)
                }
                self.videoOutput.alwaysDiscardsLateVideoFrames = true
                self.videoOutput.videoSettings = [
                    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
                ]
                self.videoOutput.setSampleBufferDelegate(self, queue: self.videoQueue)
                if session.canAddOutput(self.videoOutput) {
                    session.addOutput(self.videoOutput)
                }
                session.commitConfiguration()
                self.configureVideoConnection(front: front)
            }
            if !session.isRunning {
                session.startRunning()
            }
            let running = session.isRunning
            let hasFront = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) != nil
            let hasBack = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) != nil
            Task { @MainActor in
                self.status = running ? .running : .unavailable
                self.canSwitchCamera = hasFront && hasBack
            }
        }
    }

    private nonisolated func attachInput(front: Bool, session: AVCaptureSession) {
        session.beginConfiguration()
        attachInputLocked(front: front, session: session)
        session.commitConfiguration()
        configureVideoConnection(front: front)
    }

    private nonisolated func attachInputLocked(front: Bool, session: AVCaptureSession) {
        if let currentInput {
            session.removeInput(currentInput)
        }
        let position: AVCaptureDevice.Position = front ? .front : .back
        let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
            ?? AVCaptureDevice.default(for: .video)
        guard let device, let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else {
            if let currentInput, session.canAddInput(currentInput) {
                session.addInput(currentInput)
            }
            return
        }
        session.addInput(input)
        currentInput = input
    }

    private nonisolated func configureVideoConnection(front: Bool) {
        guard let connection = videoOutput.connection(with: .video) else { return }
        if connection.isVideoOrientationSupported {
            connection.videoOrientation = .portrait
        }
        if connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = front
        }
    }

    private nonisolated func finishCapture(_ image: UIImage?) {
        Task { @MainActor in
            self.isCapturing = false
            let completion = self.captureCompletion
            self.captureCompletion = nil
            completion?(image)
        }
    }
}

extension LiveCameraController: AVCaptureVideoDataOutputSampleBufferDelegate {
    nonisolated func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        settingsLock.lock()
        let settings = liveBeauty
        if isRendering {
            settingsLock.unlock()
            return
        }
        isRendering = true
        settingsLock.unlock()

        defer {
            settingsLock.lock()
            isRendering = false
            settingsLock.unlock()
        }

        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        let longest = max(ciImage.extent.width, ciImage.extent.height)
        let scale = longest > 720 ? 720 / longest : 1
        let scaled = scale < 1 ? ciImage.transformed(by: CGAffineTransform(scaleX: scale, y: scale)) : ciImage
        guard let cgImage = Self.ciContext.createCGImage(scaled, from: scaled.extent) else { return }
        let frame = UIImage(cgImage: cgImage)

        settingsLock.lock()
        var faces = cachedFaces
        let needsDetection = settings.hasFaceShapeEffect || settings.smooth > 0.001 || settings.whiten > 0.001
        let refresh = framesSinceDetection >= 6
        if needsDetection && refresh {
            framesSinceDetection = 0
        } else {
            framesSinceDetection += 1
        }
        settingsLock.unlock()

        if needsDetection && refresh {
            faces = PhotoBeautyEngine.detectLandmarks(in: frame)
            settingsLock.lock()
            cachedFaces = faces
            settingsLock.unlock()
        }

        let rendered: UIImage
        if settings.hasAnyEffect {
            rendered = PhotoBeautyEngine.process(
                original: frame,
                settings: settings,
                style: .original,
                cachedFaces: faces,
                previewMaxSide: nil
            )
        } else {
            rendered = frame
        }
        Task { @MainActor in
            self.previewImage = rendered
        }
    }
}

extension LiveCameraController: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        guard error == nil,
              let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else {
            finishCapture(nil)
            return
        }
        finishCapture(PhotoImportService.upright(image))
    }
}

/// Shows the unprocessed live camera feed (used while beauty is off).
struct CameraFeedView: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {
        if uiView.previewLayer.session !== session {
            uiView.previewLayer.session = session
        }
        if let connection = uiView.previewLayer.connection, connection.isVideoOrientationSupported {
            connection.videoOrientation = .portrait
        }
    }

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}
