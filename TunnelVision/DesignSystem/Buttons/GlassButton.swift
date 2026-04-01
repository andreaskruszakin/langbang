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
    public var enableHaptics: Bool = true
    public let action: () -> Void
    
    @State private var hapticTrigger = false
    
    public init(
        title: String,
        systemImage: String,
        isDisabled: Bool = false,
        enableHaptics: Bool = true,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.isDisabled = isDisabled
        self.enableHaptics = enableHaptics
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
        applyHaptics(to:
            Button(action: performAction) {
            buttonContent
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
        }
        )
        .buttonStyle(.glass)
        .foregroundStyle(.white)
        .disabled(isDisabled)
    }
    
    // MARK: - Fallback Style (< iOS 26)
    
    private var fallbackButton: some View {
        applyHaptics(to:
            Button(action: performAction) {
            buttonContent
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity)
        }
        )
        .disabled(isDisabled)
        .background(
            Capsule(style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.12),
                            Color.white.opacity(0.06)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        )
        .clipShape(Capsule())
        .contentShape(Capsule())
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
    
    @ViewBuilder
    private func applyHaptics<Content: View>(to content: Content) -> some View {
        if enableHaptics {
            content
                .sensoryFeedback(.impact(weight: .light), trigger: hapticTrigger)
        } else {
            content
        }
    }
    
    private func performAction() {
        hapticTrigger.toggle()
        action()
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
