import SwiftUI
import AVFoundation
import Combine

class CameraViewModel: NSObject, ObservableObject {
    @Published var backCameraImage: UIImage?
    @Published var frontCameraImage: UIImage?
    @Published var isCapturing = false
    @Published var isPhotoMode = true
    @Published var isFrontCamera = false
    @Published var isFlashOn = false
    @Published var captureStep: CaptureStep = .ready
    @Published var currentZoomFactor: CGFloat = 1.0
    
    enum CaptureStep {
        case ready
        case takingBackPhoto
        case switchingToFront
        case takingFrontPhoto
        case completed
    }
    
    // Camera session management
    var captureSession: AVCaptureSession?
    var backCameraInput: AVCaptureDeviceInput?
    var frontCameraInput: AVCaptureDeviceInput?
    var photoOutput: AVCapturePhotoOutput?
    
    // Cancellables
    private var cancellables = Set<AnyCancellable>()
    
    // Flag to determine if we should set up the capture session
    private var shouldSetupCaptureSession: Bool
    
    init(shouldSetupCaptureSession: Bool = true) {
        self.shouldSetupCaptureSession = shouldSetupCaptureSession
        super.init()
        
        if shouldSetupCaptureSession {
            setupCaptureSession()
        }
    }
    
    func setupCaptureSession() {
        // Initialize capture session
        captureSession = AVCaptureSession()
        captureSession?.sessionPreset = .photo
        
        // Setup outputs
        photoOutput = AVCapturePhotoOutput()
        
        // Configure back camera
        if let backCamera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
           let backInput = try? AVCaptureDeviceInput(device: backCamera) {
            self.backCameraInput = backInput
            
            if let captureSession = captureSession, captureSession.canAddInput(backInput) {
                captureSession.addInput(backInput)
            }
        }
        
        // Configure front camera
        if let frontCamera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
           let frontInput = try? AVCaptureDeviceInput(device: frontCamera) {
            self.frontCameraInput = frontInput
        }
        
        // Add photo output to session
        if let captureSession = captureSession,
           let photoOutput = photoOutput,
           captureSession.canAddOutput(photoOutput) {
            captureSession.addOutput(photoOutput)
        }
        
        // Start the session on a background thread
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.captureSession?.startRunning()
        }
    }
    
    func capturePhoto() {
        guard let captureSession = captureSession, captureSession.isRunning else { return }
        
        // Reset state if starting fresh
        if captureStep == .ready {
            backCameraImage = nil
            frontCameraImage = nil
            
            // Make sure we start with back camera
            if isFrontCamera {
                switchCamera()
            }
        }
        
        isCapturing = true
        captureStep = .takingBackPhoto
        
        // Configure photo settings
        let photoSettings = AVCapturePhotoSettings()
        
        // Set flash mode based on current state and device capability
        if let device = getCurrentCameraDevice() {
            if device.hasFlash {
                photoSettings.flashMode = isFlashOn ? .on : .off
            }
        }
        
        // Take photo
        self.photoOutput?.capturePhoto(with: photoSettings, delegate: self)
    }
    
    private func getCurrentCameraDevice() -> AVCaptureDevice? {
        if isFrontCamera {
            return AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
        } else {
            return AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
        }
    }
    
    func switchCamera() {
        guard let captureSession = captureSession, let backCameraInput = backCameraInput, let frontCameraInput = frontCameraInput else { return }
        
        // Begin configuration
        captureSession.beginConfiguration()
        
        if isFrontCamera {
            captureSession.removeInput(frontCameraInput)
            captureSession.addInput(backCameraInput)
            isFrontCamera = false
        } else {
            captureSession.removeInput(backCameraInput)
            captureSession.addInput(frontCameraInput)
            isFrontCamera = true
        }
        
        // Commit configuration
        captureSession.commitConfiguration()
        
        // Reset zoom to 1x when switching cameras
        DispatchQueue.main.async {
            self.currentZoomFactor = 1.0
        }
        setZoomFactor(1.0)
    }
    
    func toggleMode() {
        isPhotoMode.toggle()
        // Would implement video mode here in a full app
    }
    
    func toggleFlash() {
        isFlashOn.toggle()
        print("Flash toggled: \(isFlashOn ? "ON" : "OFF")")
    }
    
    func resetCapture() {
        DispatchQueue.main.async {
            self.backCameraImage = nil
            self.frontCameraImage = nil
            self.captureStep = .ready
            self.isCapturing = false
        }
    }
    
    // MARK: - Zoom Functionality
    
    func toggleZoom() {
        let targetZoom: CGFloat = currentZoomFactor == 1.0 ? 2.0 : 1.0
        setZoomFactor(targetZoom)
    }
    
    func setZoomFactor(_ factor: CGFloat) {
        guard let device = getCurrentCameraDevice(),
              factor >= device.minAvailableVideoZoomFactor,
              factor <= device.maxAvailableVideoZoomFactor else {
            print("📱 Zoom factor \(factor) not supported")
            return
        }
        
        do {
            try device.lockForConfiguration()
            
            // Animate zoom change
            device.ramp(toVideoZoomFactor: factor, withRate: 2.0)
            
            DispatchQueue.main.async {
                self.currentZoomFactor = factor
            }
            
            device.unlockForConfiguration()
            print("📱 Zoom set to \(factor)x")
        } catch {
            print("📱 Failed to set zoom: \(error)")
        }
    }
}

extension CameraViewModel: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        if let error = error {
            print("Error capturing photo: \(error.localizedDescription)")
            DispatchQueue.main.async {
                self.isCapturing = false
                self.captureStep = .ready
            }
            return
        }
        
        guard let imageData = photo.fileDataRepresentation(),
              let image = UIImage(data: imageData) else {
            print("Error converting photo data to image")
            DispatchQueue.main.async {
                self.isCapturing = false
                self.captureStep = .ready
            }
            return
        }
        
        DispatchQueue.main.async {
            switch self.captureStep {
            case .takingBackPhoto:
                // Store back camera image
                self.backCameraImage = image
                self.captureStep = .switchingToFront
                print("📸 Back camera photo captured, switching to front")
                
                // Switch to front camera for selfie
                self.switchCamera()
                
                // Small delay for camera switch, then take front photo
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    self.captureStep = .takingFrontPhoto
                    print("📸 Taking front camera photo")
                    
                    // Configure photo settings for front camera
                    let photoSettings = AVCapturePhotoSettings()
                    if let device = self.getCurrentCameraDevice() {
                        if device.hasFlash {
                            photoSettings.flashMode = self.isFlashOn ? .on : .off
                        }
                    }
                    
                    // Take front photo
                    self.photoOutput?.capturePhoto(with: photoSettings, delegate: self)
                }
                
            case .takingFrontPhoto:
                // Store front camera image
                self.frontCameraImage = image
                self.captureStep = .completed
                print("📸 Front camera photo captured, both photos complete!")
                
                // Switch back to back camera for next capture
                self.switchCamera()
                
                // Reset capturing state
                self.isCapturing = false
                
            default:
                break
            }
        }
    }
}

struct CameraPreviewView: UIViewRepresentable {
    let captureSession: AVCaptureSession
    
    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: UIScreen.main.bounds)
        
        let previewLayer = AVCaptureVideoPreviewLayer(session: captureSession)
        previewLayer.frame = view.bounds
        previewLayer.videoGravity = .resizeAspectFill
        view.layer.addSublayer(previewLayer)
        
        return view
    }
    
    func updateUIView(_ uiView: UIView, context: Context) {}
}

struct CameraCaptureView: View {
    @StateObject private var viewModel: CameraViewModel
    @Environment(\.presentationMode) var presentationMode
    @State private var navigateToPreview = false
    
    init(viewModel: CameraViewModel? = nil) {
        // Use provided viewModel or create a new one
        let model = viewModel ?? CameraViewModel()
        _viewModel = StateObject(wrappedValue: model)
    }
    
    var body: some View {
        ZStack {
            // Black background
                Color.black.ignoresSafeArea()
            
            // UI overlay
            VStack {
                // Header
                HStack {
                    Button(action: {
                        presentationMode.wrappedValue.dismiss()
                    }) {
                        Image(systemName: "chevron.down")
                            .font(.title2)
                            .foregroundColor(.white)
                    }
                    
                    Spacer()
                    
                    Text("TUNNELVISION")
                        .font(.system(size: 20, weight: .bold))
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    // Placeholder to balance the header
                    Spacer()
                        .frame(width: 24) // Same width as chevron
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                
                // Camera preview area with rounded corners
                ZStack {
                    // Camera feed contained in rounded rectangle
                    if let captureSession = viewModel.captureSession {
                        CameraPreviewView(captureSession: captureSession)
                            .clipShape(RoundedRectangle(cornerRadius: 20))
                    } else {
                        RoundedRectangle(cornerRadius: 20)
                            .fill(Color.gray.opacity(0.3))
                            .overlay(
                                Image(systemName: "camera")
                                    .font(.system(size: 40))
                                    .foregroundColor(.white.opacity(0.6))
                            )
                    }
                    
                    // Zoom indicator overlay
                    VStack {
                        Spacer()
                        
                        Button(action: {
                            withAnimation(.easeInOut(duration: 0.3)) {
                                viewModel.toggleZoom()
                            }
                        }) {
                            Text("\(Int(viewModel.currentZoomFactor))x")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.white)
                                .frame(width: 40, height: 40)
                                .background(
                                    Circle()
                                        .fill(Color.black.opacity(0.5))
                                )
                                .scaleEffect(viewModel.currentZoomFactor == 1.0 ? 1.0 : 1.1)
                                .animation(.easeInOut(duration: 0.3), value: viewModel.currentZoomFactor)
                        }
                        .padding(.bottom, 8) // Reduced from 60 to 30 to move it lower
                    }
                }
                .aspectRatio(3/4, contentMode: .fit)
                .padding(.top, 20)
                
                Spacer()
                
                // Camera controls
                VStack(spacing: 0) {
                    // Photo/Video toggle
                    HStack(spacing: 40) {
                        Text("VIDEO")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(viewModel.isPhotoMode ? .white.opacity(0.6) : .yellow)
                            .onTapGesture {
                                viewModel.toggleMode()
                            }
                        
                        Text("PHOTO")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(viewModel.isPhotoMode ? .yellow : .white.opacity(0.6))
                            .onTapGesture {
                                viewModel.toggleMode()
                            }
                    }
                    .padding(.bottom, 20)
                    
                    // Capture buttons row
                    HStack {
                        // Flash toggle button
                        Button(action: {
                            viewModel.toggleFlash()
                        }) {
                            Image(systemName: viewModel.isFlashOn ? "bolt.fill" : "bolt.slash.fill")
                                .font(.title2)
                                .foregroundColor(.white)
                                .frame(width: 50, height: 50)
                        }
                        
                        Spacer()
                        
                        // Capture button
                        Button(action: {
                            if viewModel.captureStep == .ready {
                                viewModel.capturePhoto()
                            } else if viewModel.captureStep == .completed {
                                viewModel.resetCapture()
                            }
                        }) {
                            ZStack {
                                Circle()
                                    .stroke(Color.white, lineWidth: 6)
                                    .frame(width: 80, height: 80)
                                
                                Circle()
                                    .fill(captureButtonColor)
                                    .frame(width: 60, height: 60)
                                
                                // Show step indicator
                                if viewModel.isCapturing {
                                    Text(captureStepText)
                                        .font(.caption2)
                                        .fontWeight(.bold)
                                        .foregroundColor(.black)
                                        .multilineTextAlignment(.center)
                                }
                            }
                        }
                        .disabled(viewModel.captureStep == .switchingToFront)
                        
                        Spacer()
                        
                        // Flip camera button (disabled during capture)
                        Button(action: {
                            if !viewModel.isCapturing {
                                viewModel.switchCamera()
                            }
                        }) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.title2)
                                .foregroundColor(viewModel.isCapturing ? .gray : .white)
                                .frame(width: 50, height: 50)
                        }
                        .disabled(viewModel.isCapturing)
                    }
                    .padding(.horizontal, 40)
                    .padding(.bottom, 40)
                }
            }
            
            // Loading overlay when capturing with step information
            if viewModel.isCapturing {
                Color.black.opacity(0.7)
                    .ignoresSafeArea()
                    .overlay(
                        VStack(spacing: 16) {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .scaleEffect(1.5)
                            
                            Text(captureStepDescription)
                                .font(.headline)
                                .foregroundColor(.white)
                                .multilineTextAlignment(.center)
                            
                            Text(captureStepSubtitle)
                                .font(.subheadline)
                                .foregroundColor(.white.opacity(0.8))
                                .multilineTextAlignment(.center)
                        }
                    )
            }
        }
        .navigationBarHidden(true)
        .onChange(of: viewModel.captureStep) { step in
            // Navigate when both photos are captured
            if step == .completed && 
               viewModel.backCameraImage != nil && 
               viewModel.frontCameraImage != nil {
                print("📸 Both photos captured, navigating to post completion")
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    navigateToPreview = true
                }
            }
        }
        .fullScreenCover(isPresented: $navigateToPreview) {
            // Navigate directly to PostCompletionView instead of CapturePreviewView
            if let backImage = viewModel.backCameraImage, let frontImage = viewModel.frontCameraImage {
                PostCompletionView(
                    backImage: backImage,
                    frontImage: frontImage
                )
            }
        }
        .onAppear {
            // Request camera permission
            AVCaptureDevice.requestAccess(for: .video) { _ in
                // Handle permission result
            }
        }
    }
    
    // Computed properties for better UI feedback
    private var captureButtonColor: Color {
        switch viewModel.captureStep {
        case .ready:
            return .white
        case .completed:
            return .green
        default:
            return .yellow
        }
    }
    
    private var captureStepText: String {
        switch viewModel.captureStep {
        case .takingBackPhoto:
            return "1/2"
        case .switchingToFront:
            return "..."
        case .takingFrontPhoto:
            return "2/2"
        case .completed:
            return "✓"
        default:
            return ""
        }
    }
    
    private var captureStepDescription: String {
        switch viewModel.captureStep {
        case .takingBackPhoto:
            return "Taking main photo..."
        case .switchingToFront:
            return "Switching to front camera..."
        case .takingFrontPhoto:
            return "Taking selfie..."
        default:
            return "Processing..."
        }
    }
    
    private var captureStepSubtitle: String {
        switch viewModel.captureStep {
        case .takingBackPhoto:
            return "Hold still"
        case .switchingToFront:
            return "Please wait"
        case .takingFrontPhoto:
            return "Look at the front camera"
        default:
            return ""
        }
    }
}

// SwiftUI Preview with a disabled camera for the preview
struct CameraCaptureView_Previews: PreviewProvider {
    static var previews: some View {
        // Create a view model that won't try to access the camera
        let mockViewModel = CameraViewModel(shouldSetupCaptureSession: false)
        return CameraCaptureView(viewModel: mockViewModel)
    }
} 
