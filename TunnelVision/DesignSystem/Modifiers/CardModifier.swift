import SwiftUI

/// A card style modifier with background and corner radius.
///
/// Usage:
/// ```swift
/// view.cardStyle()
/// view.cardStyle(cornerRadius: 24)
/// ```
public struct CardStyleModifier: ViewModifier {
    public var cornerRadius: CGFloat = 16
    public var backgroundColor: Color = DSColors.cardBackground
    
    public func body(content: Content) -> some View {
        content
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

// MARK: - View Extensions

public extension View {
    /// Applies standard card styling with background and corner radius.
    func cardStyle(
        cornerRadius: CGFloat = DSDimensions.cornerRadiusMd,
        backgroundColor: Color = DSColors.cardBackground
    ) -> some View {
        modifier(CardStyleModifier(
            cornerRadius: cornerRadius,
            backgroundColor: backgroundColor
        ))
    }
    
    /// Applies a bordered card style with stroke.
    func borderedCard(
        cornerRadius: CGFloat = DSDimensions.cornerRadiusMd,
        strokeColor: Color = DSColors.divider,
        lineWidth: CGFloat = DSDimensions.borderThin
    ) -> some View {
        self
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(strokeColor, lineWidth: lineWidth)
            }
    }
}

// MARK: - Preview

#Preview("Card Modifier") {
    ZStack {
        AppBackground()
        
        VStack(spacing: 24) {
            Text("Standard Card")
                .padding()
                .frame(maxWidth: .infinity)
                .cardStyle()
            
            Text("Large Corner Radius")
                .padding()
                .frame(maxWidth: .infinity)
                .cardStyle(cornerRadius: 24)
            
            Text("Bordered Card")
                .padding()
                .frame(maxWidth: .infinity)
                .borderedCard()
        }
        .foregroundStyle(.white)
        .padding()
    }
}
