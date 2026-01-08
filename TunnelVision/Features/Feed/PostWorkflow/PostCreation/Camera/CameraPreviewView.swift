import SwiftUI
import AVFoundation

struct CameraPreviewView: UIViewRepresentable {
    let captureSession: AVCaptureSession
    
    func makeUIView(context: Context) -> PreviewContainerView {
        let view = PreviewContainerView()
        view.setSession(captureSession)
        return view
    }
    
    func updateUIView(_ uiView: PreviewContainerView, context: Context) {
        // Update session if it changed
        uiView.setSession(captureSession)
    }
}

/// Custom UIView that properly manages the AVCaptureVideoPreviewLayer
final class PreviewContainerView: UIView {
    private var previewLayer: AVCaptureVideoPreviewLayer?
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    func setSession(_ session: AVCaptureSession) {
        // Remove existing layer if session changed
        if let existing = previewLayer, existing.session !== session {
            existing.removeFromSuperlayer()
            previewLayer = nil
        }
        
        // Create new layer if needed
        if previewLayer == nil {
            let layer = AVCaptureVideoPreviewLayer(session: session)
            layer.videoGravity = .resizeAspectFill
            layer.frame = bounds
            self.layer.addSublayer(layer)
            previewLayer = layer
        }
    }
    
    override func layoutSubviews() {
        super.layoutSubviews()
        // Update preview layer frame when view resizes
        previewLayer?.frame = bounds
    }
}


