import SwiftUI

/// Shared design tokens for input fields
public enum InputTokens {
    // MARK: - Dimensions
    
    /// Standard input field height
    public static let height: CGFloat = 53
    
    /// Search field height
    public static let searchHeight: CGFloat = 44
    
    /// Corner radius
    public static let cornerRadius: CGFloat = 16
    
    /// Search field corner radius
    public static let searchCornerRadius: CGFloat = 12
    
    // MARK: - Colors
    
    /// Placeholder text color
    public static let placeholderColor = Color(red: 0.46382, green: 0.46429, blue: 0.47678)
    
    /// Border/stroke color
    public static let borderColor = Color(red: 0.3536, green: 0.35394, blue: 0.36296)
    
    /// Search field background
    public static let searchBackground = Color.white.opacity(0.08)
    
    /// Focused border color
    public static let focusedBorderColor = Color.white.opacity(0.5)
}
