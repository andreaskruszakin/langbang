import SwiftUI

/// Divider style options
public enum DividerStyle {
    /// Standard divider - white 20%
    case standard
    /// Subtle divider - gray 30%
    case subtle
    
    var color: Color {
        switch self {
        case .standard: return BackgroundTokens.divider
        case .subtle: return BackgroundTokens.dividerSubtle
        }
    }
}

/// A styled divider with configurable color and padding.
///
/// Usage:
/// ```swift
/// StyledDivider()                           // standard style
/// StyledDivider(.subtle)                    // subtle gray
/// StyledDivider(.standard, padding: 20)     // with horizontal padding
/// ```
public struct StyledDivider: View {
    public var style: DividerStyle
    public var horizontalPadding: CGFloat
    
    public init(
        _ style: DividerStyle = .standard,
        padding horizontalPadding: CGFloat = 0
    ) {
        self.style = style
        self.horizontalPadding = horizontalPadding
    }
    
    public var body: some View {
        Divider()
            .background(style.color)
            .padding(.horizontal, horizontalPadding)
    }
}

// MARK: - Preview

#Preview("Styled Dividers") {
    ZStack {
        AppBackground()
        
        VStack(spacing: 24) {
            Text("Content above")
            StyledDivider()
            Text("Standard divider above")
            
            StyledDivider(.subtle)
            Text("Subtle divider above")
            
            StyledDivider(.subtle, padding: 20)
            Text("Subtle with 20pt padding")
        }
        .foregroundStyle(.white)
        .padding()
    }
}
