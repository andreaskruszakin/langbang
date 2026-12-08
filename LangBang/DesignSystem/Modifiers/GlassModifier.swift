import SwiftUI

/// A unified glass effect modifier supporting iOS 26 native glass and fallback.
/// Copied from TunnelVision's DesignSystem so both apps share one glass.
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
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    tint.opacity(0.82),
                                    Color.white.opacity(0.06)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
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
}
