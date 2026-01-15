import SwiftUI

/// Shared design tokens for button components
public enum ButtonTokens {
    // MARK: - Dimensions
    
    /// Standard button corner radius (pill shape)
    public static let cornerRadius: CGFloat = 64
    
    /// Standard button height for glass style
    public static let glassHeight: CGFloat = 40
    
    /// Standard vertical padding for fallback style
    public static let verticalPadding: CGFloat = 14
    
    // MARK: - Colors
    
    /// Dark button background for secondary buttons
    public static let darkBackground = Color(red: 0.14618, green: 0.14662, blue: 0.15795)
    
    /// Destructive button background
    public static let destructiveBackground = Color(red: 0.1549, green: 0.14864, blue: 0.16295)
    
    /// Secondary button tint (glass)
    public static let secondaryTint = Color.white.opacity(0.15)
    
    // MARK: - Typography
    
    /// Standard button font
    public static let font = Font.system(.body, weight: .medium)
    
    /// Icon font size
    public static let iconSize: CGFloat = 17
}
