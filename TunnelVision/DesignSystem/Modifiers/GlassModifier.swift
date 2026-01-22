import SwiftUI

/// A unified glass effect modifier supporting iOS 26 native glass and fallback.
///
/// Usage:
/// ```swift
/// view.glassEffect()
/// view.glassEffect(cornerRadius: 24, tint: .white.opacity(0.3))
/// ```
public struct GlassModifier: ViewModifier {
    public var cornerRadius: CGFloat = 16
    public var tint: Color = Color.white.opacity(0.35)
    public var isInteractive: Bool = false
    
    public func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            if isInteractive {
                content
                    .glassEffect(
                        .regular.tint(tint).interactive(),
                        in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    )
            } else {
                content
                    .glassEffect(
                        .regular.tint(tint),
                        in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    )
            }
        } else {
            content
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(.ultraThinMaterial)
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(tint)
                    }
                )
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }
}

// MARK: - View Extensions

public extension View {
    /// Applies a glass effect with the specified parameters.
    func glassEffect(
        cornerRadius: CGFloat = 16,
        tint: Color = Color.white.opacity(0.35),
        isInteractive: Bool = false
    ) -> some View {
        modifier(GlassModifier(
            cornerRadius: cornerRadius,
            tint: tint,
            isInteractive: isInteractive
        ))
    }
    
    /// Applies an interactive glass effect (highlights on press).
    func interactiveGlass(cornerRadius: CGFloat = 16) -> some View {
        glassEffect(cornerRadius: cornerRadius, isInteractive: true)
    }
}

// MARK: - Preview

#Preview("Glass Modifier") {
    ZStack {
        AppBackground()
        
        VStack(spacing: 24) {
            Text("Standard Glass")
                .padding()
                .frame(maxWidth: .infinity)
                .glassEffect()
            
            Text("Interactive Glass")
                .padding()
                .frame(maxWidth: .infinity)
                .interactiveGlass()
            
            Text("Custom Tint")
                .padding()
                .frame(maxWidth: .infinity)
                .glassEffect(cornerRadius: 24, tint: .blue.opacity(0.3))
        }
        .foregroundStyle(.white)
        .padding()
    }
}
