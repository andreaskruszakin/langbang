import SwiftUI

// MARK: - Glass Card Style

/// Style options for glass card effects
public enum GlassCardStyle {
    /// Standard card (non-interactive)
    case standard
    /// Interactive card (responds to press)
    case interactive
}

// MARK: - Glass Card Modifier

/// Applies iOS 26 Liquid Glass effect with fallback for older iOS.
///
/// Usage:
/// ```swift
/// content.modifier(GlassCardModifier())
/// content.modifier(GlassCardModifier(cornerRadius: 24, style: .interactive))
/// ```
public struct GlassCardModifier: ViewModifier {
    public let cornerRadius: CGFloat
    public let tint: Color
    public let style: GlassCardStyle
    
    public init(
        cornerRadius: CGFloat = CardTokens.cornerRadius,
        tint: Color = CardTokens.glassTintDefault,
        style: GlassCardStyle = .standard
    ) {
        self.cornerRadius = cornerRadius
        self.tint = tint
        self.style = style
    }
    
    public func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            glassContent(content)
        } else {
            fallbackContent(content)
        }
    }
    
    // MARK: - iOS 26+ Glass Effect
    
    @available(iOS 26.0, *)
    @ViewBuilder
    private func glassContent(_ content: Content) -> some View {
        switch style {
        case .standard:
            content.glassEffect(
                .regular.tint(tint),
                in: .rect(cornerRadius: cornerRadius)
            )
        case .interactive:
            content.glassEffect(
                .regular.tint(tint).interactive(),
                in: .rect(cornerRadius: cornerRadius)
            )
        }
    }
    
    // MARK: - Fallback (< iOS 26)
    
    @ViewBuilder
    private func fallbackContent(_ content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
            )
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(tint)
            )
    }
}

// MARK: - Legacy Compatibility Typealiases

/// Main card glass modifier (standard style, 16pt corners)
/// - Note: Use `.glassCard()` for new code
public typealias MainCardGlass = GlassCardModifier

/// Trailing card glass modifier (interactive style, 16pt corners)
/// - Note: Use `.glassCard(style: .interactive)` for new code
public struct TrailingCardGlass: ViewModifier {
    public init() {}
    
    public func body(content: Content) -> some View {
        content.modifier(GlassCardModifier(style: .interactive))
    }
}

// MARK: - View Extensions

public extension View {
    /// Apply glass card effect with default settings.
    ///
    /// - Parameters:
    ///   - cornerRadius: Corner radius (default: 16)
    ///   - tint: Tint color (default: black 0.3 opacity)
    ///   - style: Standard or interactive (default: standard)
    func glassCard(
        cornerRadius: CGFloat = CardTokens.cornerRadius,
        tint: Color = CardTokens.glassTintDefault,
        style: GlassCardStyle = .standard
    ) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius, tint: tint, style: style))
    }
    
    /// Apply interactive glass card effect.
    func glassCardInteractive(
        cornerRadius: CGFloat = CardTokens.cornerRadius,
        tint: Color = CardTokens.glassTintDefault
    ) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius, tint: tint, style: .interactive))
    }
}

// MARK: - Glass Effect ID Helper

/// Helper modifier for applying glass effect IDs (iOS 26+)
public struct GlassEffectIDModifier: ViewModifier {
    public let id: String
    public let namespace: Namespace.ID
    
    public init(id: String, namespace: Namespace.ID) {
        self.id = id
        self.namespace = namespace
    }
    
    @ViewBuilder
    public func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffectID(id, in: namespace)
        } else {
            content
        }
    }
}

public extension View {
    /// Apply glass effect ID for animations (iOS 26+ only)
    func glassEffectID(_ id: String, namespace: Namespace.ID) -> some View {
        modifier(GlassEffectIDModifier(id: id, namespace: namespace))
    }
}

// MARK: - Previews

#Preview("Glass Card Styles") {
    VStack(spacing: 20) {
        Text("Standard")
            .padding()
            .frame(maxWidth: .infinity)
            .glassCard()
        
        Text("Interactive")
            .padding()
            .frame(maxWidth: .infinity)
            .glassCard(style: .interactive)
        
        Text("Large Radius")
            .padding()
            .frame(maxWidth: .infinity)
            .glassCard(cornerRadius: 24)
        
        Text("Strong Tint")
            .padding()
            .frame(maxWidth: .infinity)
            .glassCard(tint: CardTokens.glassTintStrong)
    }
    .padding()
    .background(Color.black)
    .preferredColorScheme(.dark)
}
