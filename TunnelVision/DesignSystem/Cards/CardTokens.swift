import SwiftUI

/// Shared design tokens for card components
public enum CardTokens {
    // MARK: - Corner Radius
    
    /// Small corner radius (8pt)
    public static let cornerRadiusSmall: CGFloat = 8
    
    /// Standard corner radius (16pt)
    public static let cornerRadius: CGFloat = 16
    
    /// Large corner radius (24pt)
    public static let cornerRadiusLarge: CGFloat = 24
    
    /// Extra large corner radius (26pt)
    public static let cornerRadiusXL: CGFloat = 26
    
    // MARK: - Glass Tints
    
    /// Default glass tint (dark overlay)
    public static let glassTintDefault = Color.black.opacity(0.3)
    
    /// Stronger glass tint
    public static let glassTintStrong = Color.black.opacity(0.35)
    
    /// Subtle glass tint
    public static let glassTintSubtle = Color.black.opacity(0.2)
    
    /// Ultra thin material tint color
    public static let materialTint = Color(red: 0.47059, green: 0.47059, blue: 0.50813, opacity: 0.1)
    
    // MARK: - Spacing
    
    /// Standard card padding
    public static let padding: CGFloat = 16
    
    /// Compact card padding
    public static let paddingCompact: CGFloat = 12
}
