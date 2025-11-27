import SwiftUI
import AVFoundation

// CameraCaptureView: thin container composing modular camera components
struct CameraCaptureView: View {
    @StateObject private var viewModel: CameraViewModel
    var onDismiss: (() -> Void)? = nil
    var requestPermissionOnAppear: Bool = true
    // Interactive close drag callbacks (used by containers for interactive transitions)
    var onCloseDragChanged: ((CGFloat) -> Void)? = nil
    var onCloseDragEnded: ((CGFloat, CGFloat) -> Void)? = nil
    var onPostCreated: (() async -> Void)? = nil
    @Environment(\.presentationMode) var presentationMode
    @State private var navigateToPreview = false
    @State private var dismissDragX: CGFloat = 0
    @State private var isCapturingCloseSwipe: Bool = false
    private let closeGestureExclusionHeight: CGFloat = 260

    init(
        viewModel: CameraViewModel? = nil,
        onDismiss: (() -> Void)? = nil,
        requestPermissionOnAppear: Bool = true,
        onCloseDragChanged: ((CGFloat) -> Void)? = nil,
        onCloseDragEnded: ((CGFloat, CGFloat) -> Void)? = nil,
        onPostCreated: (() async -> Void)? = nil
    ) {
        let model = viewModel ?? CameraViewModel(session: CameraSession())
        _viewModel = StateObject(wrappedValue: model)
        self.onDismiss = onDismiss
        self.requestPermissionOnAppear = requestPermissionOnAppear
        self.onCloseDragChanged = onCloseDragChanged
        self.onCloseDragEnded = onCloseDragEnded
        self.onPostCreated = onPostCreated
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 8) {
                CameraTopBar(title: "TUNNELVISION", isFlashOn: viewModel.isFlashOn) { viewModel.toggleFlash() }

                ZStack {
                    if viewModel.isSessionReady, let session = viewModel.captureSession {
                        CameraPreviewView(captureSession: session)
                            .clipShape(RoundedRectangle(cornerRadius: 20))
                    } else {
                        // Show loading state while camera initializes
                        RoundedRectangle(cornerRadius: 20)
                            .fill(Color.black)
                            .overlay {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                    .scaleEffect(1.2)
                            }
                    }
                    CameraZoomRing(zoomText: "\(Int(viewModel.zoomFactor))x", isFrontCamera: viewModel.isFrontCamera, zoomFactor: viewModel.zoomFactor) { viewModel.toggleZoom() }
                }
                .frame(width: UIScreen.main.bounds.width)
                .aspectRatio(3/4, contentMode: .fit)
                .ignoresSafeArea(edges: .horizontal)
                .contentShape(Rectangle())
                .simultaneousGesture(closeDragGesture)


                VStack(spacing: 16) {
                    HStack { Spacer(); CameraShutterButton(color: .white, enabled: !viewModel.isCapturing && viewModel.photoOutput != nil) {
                        guard let output = viewModel.photoOutput else { return }
                        if viewModel.captureStep == .ready { viewModel.capture(photoOutput: output) }
                        else if viewModel.captureStep == .completed { viewModel.resetCapture() }
                    }; Spacer() }

                    CameraShutterBar(
                        mode: $viewModel.captureMode,
                        isFlippable: !viewModel.isCapturing,
                        onDismiss: { dismissCamera() },
                        onFlip: { if !viewModel.isCapturing { viewModel.switchCamera() } },
                        onModeChanged: { viewModel.resetCapture() }
                    )
                    .allowsHitTesting(true)
                }
            }

            if viewModel.isCapturing { loadingOverlay }
        }
        .contentShape(Rectangle())
        .navigationBarHidden(true)
        .onChange(of: viewModel.captureStep) { _, newValue in
            handleStepChange(newValue)
        }
        .fullScreenCover(isPresented: $navigateToPreview) { completionDestination }
        .onAppear {
            guard requestPermissionOnAppear else { return }
            AVCaptureDevice.requestAccess(for: .video) { _ in }
        }
        .onDisappear {
            viewModel.shutdown()
        }
    }

    // MARK: - Subviews
    private var loadingOverlay: some View {
        Color.black.opacity(0.7)
            .ignoresSafeArea()
            .overlay(
                VStack(spacing: 16) {
                    ProgressView().progressViewStyle(CircularProgressViewStyle(tint: .white)).scaleEffect(1.5)
                    Text(captureStepDescription).font(.headline).foregroundStyle(.white).multilineTextAlignment(.center)
                    Text(captureStepSubtitle).font(.subheadline).foregroundStyle(.white.opacity(0.8)).multilineTextAlignment(.center)
                }
            )
    }

    private var completionDestination: some View {
        Group {
            if viewModel.captureMode == .single {
                if let primary = viewModel.primaryImage ?? viewModel.selfieImage {
                    PostCompletionView(
                        primaryImage: primary,
                        selfieImage: nil,
                        onPostSubmitted: { await handlePostSubmissionSuccess() }
                    )
                }
            } else {
                if let p = viewModel.primaryImage, let s = viewModel.selfieImage {
                    PostCompletionView(
                        primaryImage: p,
                        selfieImage: s,
                        onPostSubmitted: { await handlePostSubmissionSuccess() }
                    )
                }
            }
        }
    }

    // MARK: - Gestures & State
    private var closeDragGesture: some Gesture {
        DragGesture(minimumDistance: 15, coordinateSpace: .local)
            .onChanged { v in
                if !isCapturingCloseSwipe {
                    let screenHeight = UIScreen.main.bounds.height
                    let exclusionTop = screenHeight - closeGestureExclusionHeight
                    guard v.startLocation.y < exclusionTop else { return }
                    guard abs(v.translation.width) > abs(v.translation.height), v.translation.width < 0 else { return }
                    isCapturingCloseSwipe = true
                }
                guard isCapturingCloseSwipe else { return }
                dismissDragX = v.translation.width
                onCloseDragChanged?(dismissDragX)
            }
            .onEnded { v in
                guard isCapturingCloseSwipe else { return }
                let width = UIScreen.main.bounds.width
                let threshold = max(80, width * 0.2)
                onCloseDragEnded?(v.predictedEndTranslation.width, dismissDragX)
                if v.predictedEndTranslation.width < -threshold || dismissDragX < -threshold {
                    dismissCamera()
                }
                dismissDragX = 0
                onCloseDragChanged?(0)
                isCapturingCloseSwipe = false
            }
    }

    private func handleStepChange(_ step: CameraViewModel.CaptureStep) {
        switch viewModel.captureMode {
        case .single: if step == .completed { navigateToPreview = true }
        case .dual: if step == .completed && viewModel.primaryImage != nil && viewModel.selfieImage != nil { navigateToPreview = true }
        }
    }

    private func handlePostSubmissionSuccess() async {
        await MainActor.run {
            navigateToPreview = false
        }
        await MainActor.run {
            dismissCamera()
        }
        if let onPostCreated {
            await onPostCreated()
        }
    }

    // MARK: - Captions
    private var captureButtonColor: Color { .white }
    private var captureStepDescription: String {
        switch viewModel.captureStep { case .takingBackPhoto: return "Taking main photo..."; case .takingFrontPhoto: return "Taking selfie..."; default: return "Processing..." }
    }
    private var captureStepSubtitle: String {
        switch viewModel.captureStep { case .takingBackPhoto: return "Hold still"; case .takingFrontPhoto: return "Look at the front camera"; default: return "" }
    }
    
    @MainActor
    private func dismissCamera() {
        viewModel.shutdown()
        if let onDismiss {
            onDismiss()
        } else {
            presentationMode.wrappedValue.dismiss()
        }
    }
}

#Preview {
    let vm = CameraViewModel(session: CameraSession())
    return CameraCaptureView(viewModel: vm)
}


