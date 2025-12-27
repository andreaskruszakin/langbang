import SwiftUI
import AVFoundation

@MainActor
final class CameraController: ObservableObject {
    fileprivate var startHandler: (() -> Void)?
    fileprivate var stopHandler: (() -> Void)?
    fileprivate var prepareHandler: (() -> Void)?

    func startSession() { startHandler?() }
    func stopSession() { stopHandler?() }
    func prepareSession() { prepareHandler?() }

    fileprivate func bind(to camera: CameraViewModel) {
        startHandler = { [weak camera] in
            Task { @MainActor in
                guard let camera else { return }
                if camera.captureSession?.isRunning == true { return }
                
                let status = AVCaptureDevice.authorizationStatus(for: .video)
                switch status {
                case .authorized:
                    // CameraSession.start() now handles prepare-if-needed internally
                    camera.startSessionIfNeeded()
                case .notDetermined:
                    AVCaptureDevice.requestAccess(for: .video) { granted in
                        guard granted else { return }
                        Task { @MainActor [weak camera] in
                            camera?.startSessionIfNeeded()
                        }
                    }
                default:
                    break
                }
            }
        }

        stopHandler = { [weak camera] in
            Task { @MainActor in
                camera?.stopSessionIfRunning()
            }
        }

        prepareHandler = { [weak camera] in
            Task { @MainActor in
                camera?.stopSessionIfRunning()
                camera?.prepareSessionIfNeeded()
            }
        }
    }
}

struct CameraHost: View {
    @ObservedObject var viewModel: MainTabViewModel
    @ObservedObject var controller: CameraController
    var onPostCreated: (() async -> Void)?

    @StateObject private var cameraVM = CameraViewModel()

    var body: some View {
        CameraCaptureView(
            viewModel: cameraVM,
            onDismiss: {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                    viewModel.closeCamera(onStopCamera: controller.stopSession)
                }
            },
            requestPermissionOnAppear: false,
            onCloseDragChanged: { deltaX in
                withAnimation(.interactiveSpring(response: 0.3, dampingFraction: 0.9)) {
                    viewModel.handleCameraCloseDragChanged(deltaX: deltaX)
                }
            },
            onCloseDragEnded: { predicted, actual in
                let width = UIScreen.main.bounds.width
                let threshold = max(80, width * 0.2)
                let shouldClose = predicted < -threshold || actual < -threshold
                let animation = shouldClose
                    ? Animation.spring(response: 0.32, dampingFraction: 0.9)
                    : Animation.spring(response: 0.32, dampingFraction: 0.9)
                withAnimation(animation) {
                    viewModel.completeCameraClose(shouldClose: shouldClose, onStopCamera: controller.stopSession)
                }
            },
            onPostCreated: onPostCreated
        )
        .allowsHitTesting(true)
        .onAppear {
            controller.bind(to: cameraVM)
            // ✅ REMOVED: Don't prepare camera on appear - this was triggering the permission dialog
            // Camera will prepare when user explicitly opens it (via swipe or button)
            // viewModel.prepareCamera(onPrepare: controller.prepareSession)
            
            // Preload habits for PostCompletionView so they're ready when user takes a photo
            PostCompletionViewModel.preloadHabits()
        }
    }
}

