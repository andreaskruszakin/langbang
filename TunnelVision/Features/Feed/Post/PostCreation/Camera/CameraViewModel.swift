import Foundation
import AVFoundation
import SwiftUI
import Combine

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
    @Published private(set) var isSessionReady: Bool = false

    // Session
    private let session: CameraSessionProtocol
    private var sessionCheckTimer: Timer?
    
    var captureSession: AVCaptureSession? { session.captureSession }
    var photoOutput: AVCapturePhotoOutput? { session.photoOutput }
    var isFrontCamera: Bool { session.isFrontCamera }

    init(session: CameraSessionProtocol = CameraSession()) {
        self.session = session
        super.init()
    }

    // MARK: Lifecycle
    func prepare() {
        session.prepare()
        startSessionReadyPolling()
    }
    
    func start() {
        session.start()
        startSessionReadyPolling()
    }
    
    func stop() {
        session.stop()
        stopSessionReadyPolling()
        isSessionReady = false
    }

    // Backward-compat helpers (used by MainTabView today)
    func prepareSessionIfNeeded() { prepare() }
    func startSessionIfNeeded() { start() }
    func stopSessionIfRunning() { stop() }
    
    // MARK: - Session Ready Polling
    // Since CameraSession runs on a background queue, we poll to detect when session is ready
    private func startSessionReadyPolling() {
        stopSessionReadyPolling()
        // Poll at 0.2s instead of 0.05s - still responsive, but 4x less CPU
        sessionCheckTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] timer in
            Task { @MainActor [weak self] in
                guard let self else {
                    timer.invalidate()
                    return
                }
                if self.session.captureSession?.isRunning == true {
                    self.isSessionReady = true
                    timer.invalidate()
                    self.sessionCheckTimer = nil
                }
            }
        }
    }
    
    private func stopSessionReadyPolling() {
        sessionCheckTimer?.invalidate()
        sessionCheckTimer = nil
    }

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
        stopSessionReadyPolling()
        resetCapture()
        isSessionReady = false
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


