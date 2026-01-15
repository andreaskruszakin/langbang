import SwiftUI

/// Loading spinner size options
public enum LoadingSize {
    case small   // Inline/button loading
    case medium  // Standard loading
    case large   // Full-page loading
    
    var spinnerSize: CGFloat {
        switch self {
        case .small: return FeedbackTokens.spinnerSizeSmall
        case .medium: return FeedbackTokens.spinnerSize
        case .large: return FeedbackTokens.spinnerSizeLarge
        }
    }
    
    var lineWidth: CGFloat {
        switch self {
        case .small: return 2
        case .medium: return 3
        case .large: return 3
        }
    }
}

/// A centralized loading view with optional message.
///
/// Usage:
/// ```swift
/// LoadingView()
/// LoadingView(message: "Loading habits...")
/// LoadingView(size: .large, message: "Please wait...")
/// ```
public struct LoadingView: View {
    public var size: LoadingSize = .medium
    public var message: String? = nil
    public var tint: Color = .white
    
    public init(
        size: LoadingSize = .medium,
        message: String? = nil,
        tint: Color = .white
    ) {
        self.size = size
        self.message = message
        self.tint = tint
    }
    
    public var body: some View {
        VStack(spacing: FeedbackTokens.spacingCompact) {
            AppSpinner(size: size.spinnerSize, lineWidth: size.lineWidth)
                .foregroundStyle(tint)
            
            if let message {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, message != nil ? FeedbackTokens.verticalPadding : 0)
    }
}

/// Inline loading indicator (no message, compact)
public struct InlineLoadingView: View {
    public var tint: Color = .gray
    
    public init(tint: Color = .gray) {
        self.tint = tint
    }
    
    public var body: some View {
        ProgressView()
            .progressViewStyle(.circular)
            .scaleEffect(0.8)
            .tint(tint)
    }
}

/// Full-screen loading overlay
public struct FullScreenLoadingView: View {
    public var message: String? = nil
    
    public init(message: String? = nil) {
        self.message = message
    }
    
    public var body: some View {
        ZStack {
            Color.black.opacity(0.5)
                .ignoresSafeArea()
            
            VStack(spacing: FeedbackTokens.spacing) {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    .scaleEffect(1.5)
                
                if let message {
                    Text(message)
                        .font(.headline)
                        .foregroundStyle(.white)
                }
            }
            .padding(32)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }
}

// MARK: - Previews

#Preview("Loading View Variants") {
    VStack(spacing: 32) {
        LoadingView()
        
        LoadingView(message: "Loading habits...")
        
        LoadingView(size: .large, message: "Please wait...")
        
        HStack {
            Text("Inline:")
            InlineLoadingView()
        }
    }
    .padding()
    .background(Color.black)
    .preferredColorScheme(.dark)
}
