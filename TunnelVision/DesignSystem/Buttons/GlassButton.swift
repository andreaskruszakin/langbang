import SwiftUI

/// Translucent glass-style button.
/// Uses iOS 26 Liquid Glass when available, falls back to material blur.
///
/// Usage:
/// ```swift
/// GlassButton(title: "Share", systemImage: "square.and.arrow.up") { share() }
/// ```
public struct GlassButton: View {
    public let title: String
    public let systemImage: String
    public var isDisabled: Bool = false
    public let action: () -> Void
    
    public init(
        title: String,
        systemImage: String,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.isDisabled = isDisabled
        self.action = action
    }
    
    public var body: some View {
        if #available(iOS 26.0, *) {
            glassButton
        } else {
            fallbackButton
        }
    }
    
    // MARK: - iOS 26+ Glass Style
    
    @available(iOS 26.0, *)
    private var glassButton: some View {
        Button(action: action) {
            buttonContent
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
        }
        .buttonStyle(.glass)
        .foregroundStyle(.white)
        .disabled(isDisabled)
    }
    
    // MARK: - Fallback Style (< iOS 26)
    
    private var fallbackButton: some View {
        Button(action: action) {
            buttonContent
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity)
        }
        .disabled(isDisabled)
        .background(.regularMaterial)
        .clipShape(Capsule())
    }
    
    // MARK: - Shared Content
    
    private var buttonContent: some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .fontWeight(.semibold)
                .foregroundStyle(.white)
            Text(title)
                .font(.system(.body, weight: .medium))
                .foregroundStyle(.white)
        }
    }
}

// MARK: - Previews

#Preview("Glass Button") {
    VStack(spacing: 16) {
        GlassButton(title: "Share Profile", systemImage: "square.and.arrow.up") {}
        
        GlassButton(title: "Edit", systemImage: "pencil") {}
        
        GlassButton(title: "Disabled", systemImage: "xmark", isDisabled: true) {}
    }
    .padding()
    .background(Color.black)
    .preferredColorScheme(.dark)
}
