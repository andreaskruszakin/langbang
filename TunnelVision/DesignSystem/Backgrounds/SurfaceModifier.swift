import SwiftUI

/// Surface style options for background modifiers
public enum SurfaceStyle {
    /// Standard surface (cards, rows) - white 8%
    case standard
    /// Light surface (form fields) - white 5%
    case light
    /// Elevated surface (modals) - white 12%
    case elevated
    /// Interactive surface (buttons) - white 15%
    case interactive
    
    var color: Color {
        switch self {
        case .standard: return BackgroundTokens.surface
        case .light: return BackgroundTokens.surfaceLight
        case .elevated: return BackgroundTokens.surfaceElevated
        case .interactive: return BackgroundTokens.surfaceInteractive
        }
    }
}

/// A modifier that applies a surface background with rounded corners.
public struct SurfaceModifier: ViewModifier {
    public var style: SurfaceStyle = .standard
    public var cornerRadius: CGFloat = 16
    
    public func body(content: Content) -> some View {
        content
            .background(style.color)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

// MARK: - View Extensions

public extension View {
    /// Applies a surface background with the specified style and corner radius.
    ///
    /// Usage:
    /// ```swift
    /// VStack { ... }
    ///     .surface()                           // standard, 16pt corners
    ///     .surface(.light)                     // light, 16pt corners
    ///     .surface(.elevated, cornerRadius: 24) // elevated, 24pt corners
    /// ```
    func surface(
        _ style: SurfaceStyle = .standard,
        cornerRadius: CGFloat = 16
    ) -> some View {
        modifier(SurfaceModifier(style: style, cornerRadius: cornerRadius))
    }
    
    /// Applies a card-style surface background (standard style, 24pt corners).
    func cardSurface() -> some View {
        surface(.standard, cornerRadius: 24)
    }
    
    /// Applies a form field surface background (light style, 12pt corners).
    func fieldSurface() -> some View {
        surface(.light, cornerRadius: 12)
    }
}

// MARK: - Preview

#Preview("Surface Styles") {
    ZStack {
        AppBackground()
        
        VStack(spacing: 24) {
            Text("Standard Surface")
                .padding()
                .frame(maxWidth: .infinity)
                .surface()
            
            Text("Light Surface")
                .padding()
                .frame(maxWidth: .infinity)
                .surface(.light)
            
            Text("Elevated Surface")
                .padding()
                .frame(maxWidth: .infinity)
                .surface(.elevated)
            
            Text("Interactive Surface")
                .padding()
                .frame(maxWidth: .infinity)
                .surface(.interactive)
            
            Text("Card Surface (24pt)")
                .padding()
                .frame(maxWidth: .infinity)
                .cardSurface()
            
            Text("Field Surface (12pt)")
                .padding()
                .frame(maxWidth: .infinity)
                .fieldSurface()
        }
        .foregroundStyle(.white)
        .padding()
    }
}
