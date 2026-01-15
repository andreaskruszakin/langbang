import SwiftUI

/// Shared design tokens for row components
public enum RowTokens {
    // MARK: - Spacing
    
    /// Vertical padding inside rows
    public static let verticalPadding: CGFloat = 16
    
    /// Horizontal padding inside rows
    public static let horizontalPadding: CGFloat = 20
    
    /// Compact padding for denser lists
    public static let compactPadding: CGFloat = 12
    
    /// Spacing between icon and title
    public static let iconSpacing: CGFloat = 12
    
    // MARK: - Icon Dimensions
    
    /// Standard icon container width
    public static let iconWidth: CGFloat = 36
    
    /// Standard icon size
    public static let iconSize: CGFloat = 22
    
    /// Small icon size (chevron, etc.)
    public static let accessoryIconSize: CGFloat = 14
    
    // MARK: - Typography
    
    /// Row title font
    public static let titleFont = Font.system(size: 18)
    
    /// Row value/subtitle font
    public static let valueFont = Font.system(size: 16)
    
    /// Small caption font
    public static let captionFont = Font.footnote
    
    // MARK: - Colors
    
    /// Row background color
    public static let background = Color(red: 0.1549, green: 0.14864, blue: 0.16295)
    
    /// Alternate row background (lighter)
    public static let backgroundLight = Color.white.opacity(0.08)
    
    /// Value/secondary text color
    public static let secondaryColor = Color.gray
    
    /// Toggle tint color
    public static let toggleTint = Color.green
    
    // MARK: - Corner Radius
    
    /// Standard row corner radius
    public static let cornerRadius: CGFloat = 16
}
