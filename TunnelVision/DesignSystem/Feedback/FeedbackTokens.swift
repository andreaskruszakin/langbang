import SwiftUI

/// Shared design tokens for feedback components (loading, empty, error states)
public enum FeedbackTokens {
    // MARK: - Spinner Sizes
    
    /// Small spinner (inline loading)
    public static let spinnerSizeSmall: CGFloat = 18
    
    /// Standard spinner
    public static let spinnerSize: CGFloat = 22
    
    /// Large spinner (full-page loading)
    public static let spinnerSizeLarge: CGFloat = 28
    
    // MARK: - Icon Sizes
    
    /// Empty state icon size
    public static let emptyIconSize: CGFloat = 48
    
    /// Error icon size
    public static let errorIconSize: CGFloat = 36
    
    // MARK: - Spacing
    
    /// Vertical spacing between elements
    public static let spacing: CGFloat = 16
    
    /// Compact spacing
    public static let spacingCompact: CGFloat = 12
    
    /// Horizontal padding
    public static let horizontalPadding: CGFloat = 32
    
    /// Vertical padding
    public static let verticalPadding: CGFloat = 40
    
    // MARK: - Colors
    
    /// Warning/error icon color
    public static let warningColor = Color.orange
    
    /// Error color
    public static let errorColor = Color.red
    
    /// Success color
    public static let successColor = Color.green
}
