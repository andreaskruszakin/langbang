import Foundation
import AVFoundation
import SwiftUI

@MainActor
final class CameraViewModel: NSObject, ObservableObject {
    enum CaptureStep { case ready, takingBackPhoto, takingFrontPhoto, completed }
    enum CaptureMode { case single, dual }

    // Published state
    @Published var primaryImage: UIImage?
    @Published var selfieImage: UIImage?
    @Published var isCapturing: Bool = false
    @Published var captureStep: CaptureStep = .ready
    @Published var captureMode: CaptureMode = .single
    @Published var awaitingSecondShot: Bool = false
    @Published var isFlashOn: Bool = false
    @Published var zoomFactor: CGFloat = 1.0

    // Session
    private let session: CameraSessionProtocol
    var captureSession: AVCaptureSession? { session.captureSession }
    var photoOutput: AVCapturePhotoOutput? { session.photoOutput }
    var isFrontCamera: Bool { session.isFrontCamera }

    init(session: CameraSessionProtocol = CameraSession()) {
        self.session = session
        super.init()
    }

    // MARK: Lifecycle
    func prepare() { session.prepare() }
    func start() { session.start() }
    func stop() { session.stop() }

    // Backward-compat helpers (used by MainTabView today)
    func prepareSessionIfNeeded() { prepare() }
    func startSessionIfNeeded() { start() }
    func stopSessionIfRunning() { stop() }

    // MARK: Actions
    func toggleFlash() { isFlashOn.toggle() }

    func toggleZoom() {
        let target: CGFloat = zoomFactor == 1.0 ? 2.0 : 1.0
        session.setZoomFactor(target)
        zoomFactor = target
    }

    func switchCamera() { session.switchCamera(); zoomFactor = 1.0 }

    func resetCapture() {
        primaryImage = nil
        selfieImage = nil
        captureStep = .ready
        awaitingSecondShot = false
        isCapturing = false
    }
    
    func shutdown() {
        resetCapture()
        session.stop()
        session.teardown()
    }

    func capture(photoOutput: AVCapturePhotoOutput) {
        guard captureSession?.isRunning == true else { return }
        isCapturing = true
        captureStep = isFrontCamera ? .takingFrontPhoto : .takingBackPhoto
        let settings = AVCapturePhotoSettings()
        if let device = session.currentDevice(), device.hasFlash { settings.flashMode = isFlashOn ? .on : .off }
        photoOutput.capturePhoto(with: settings, delegate: self)
    }
}

extension CameraViewModel: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        Task { @MainActor in
            if let _ = error { self.isCapturing = false; self.captureStep = .ready; return }
            guard let data = photo.fileDataRepresentation(), let image = UIImage(data: data) else { self.isCapturing = false; self.captureStep = .ready; return }

            if self.isFrontCamera { self.selfieImage = image } else { self.primaryImage = image }

            switch self.captureMode {
            case .single:
                self.captureStep = .completed; self.isCapturing = false
            case .dual:
                if self.awaitingSecondShot { self.awaitingSecondShot = false; self.captureStep = .completed; self.isCapturing = false }
                else { self.awaitingSecondShot = true; self.captureStep = .ready; self.switchCamera(); self.isCapturing = false }
            }
        }
    }
}


