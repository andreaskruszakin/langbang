import Foundation
import AVFoundation
import CoreGraphics

// MARK: - CameraSessionProtocol
protocol CameraSessionProtocol: AnyObject {
    var captureSession: AVCaptureSession? { get }
    var photoOutput: AVCapturePhotoOutput? { get }
    var isFrontCamera: Bool { get }
    func prepare()
    func start()
    func stop()
    func teardown()
    func switchCamera()
    func currentDevice() -> AVCaptureDevice?
    func setZoomFactor(_ factor: CGFloat)
}

// MARK: - CameraSession
final class CameraSession: CameraSessionProtocol {
    private(set) var captureSession: AVCaptureSession?
    private(set) var photoOutput: AVCapturePhotoOutput?
    private var backInput: AVCaptureDeviceInput?
    private var frontInput: AVCaptureDeviceInput?
    private(set) var isFrontCamera: Bool = false
    private let sessionQueue = DispatchQueue(label: "com.tunnelvision.camera.session", qos: .userInitiated)
    private var isPreparing: Bool = false
    private var pendingStart: Bool = false

    func prepare() {
        sessionQueue.async { [weak self] in
            guard let self = self, self.captureSession == nil, !self.isPreparing else { return }
            self.isPreparing = true
            
            let session = AVCaptureSession()
            session.sessionPreset = .photo
            self.captureSession = session

            let output = AVCapturePhotoOutput()
            self.photoOutput = output
            if session.canAddOutput(output) { session.addOutput(output) }

            if let back = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
               let backInput = try? AVCaptureDeviceInput(device: back),
               session.canAddInput(backInput) {
                self.backInput = backInput
                session.addInput(backInput)
                self.isFrontCamera = false
            }

            if let front = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
               let frontInput = try? AVCaptureDeviceInput(device: front) {
                self.frontInput = frontInput
            }
            
            self.isPreparing = false
            
            // If start was requested while preparing, start now
            if self.pendingStart {
                self.pendingStart = false
                session.startRunning()
            }
        }
    }

    func start() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            
            // If session exists, start it
            if let session = self.captureSession {
                if !session.isRunning {
                    session.startRunning()
                }
                return
            }
            
            // If still preparing, mark pending start
            if self.isPreparing {
                self.pendingStart = true
                return
            }
            
            // Session doesn't exist and not preparing - prepare and start
            self.pendingStart = true
            DispatchQueue.main.async { [weak self] in
                self?.prepare()
            }
        }
    }

    func stop() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.captureSession?.isRunning == true {
                self.captureSession?.stopRunning()
            }
        }
    }
    
    func teardown() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if let session = self.captureSession {
                session.beginConfiguration()
                session.inputs.forEach { session.removeInput($0) }
                session.outputs.forEach { session.removeOutput($0) }
                session.commitConfiguration()
                if session.isRunning { session.stopRunning() }
            }
            self.photoOutput = nil
            self.backInput = nil
            self.frontInput = nil
            self.captureSession = nil
            self.isFrontCamera = false
        }
    }

    func switchCamera() {
        guard let session = captureSession, let back = backInput, let front = frontInput else { return }
        session.beginConfiguration()
        if isFrontCamera {
            session.removeInput(front)
            session.addInput(back)
            isFrontCamera = false
        } else {
            session.removeInput(back)
            session.addInput(front)
            isFrontCamera = true
        }
        session.commitConfiguration()
    }

    func currentDevice() -> AVCaptureDevice? {
        if isFrontCamera {
            return AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
        } else {
            return AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
        }
    }

    func setZoomFactor(_ factor: CGFloat) {
        guard let device = currentDevice(),
              factor >= device.minAvailableVideoZoomFactor,
              factor <= device.maxAvailableVideoZoomFactor else { return }
        do {
            try device.lockForConfiguration()
            device.ramp(toVideoZoomFactor: factor, withRate: 2.0)
            device.unlockForConfiguration()
        } catch {
            // ignore for now
        }
    }
}


