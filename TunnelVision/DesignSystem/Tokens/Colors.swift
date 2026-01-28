import SwiftUI

/// Centralized color tokens for TunnelVision design system
public enum DSColors {
    // MARK: - Background Colors
    
    /// Primary app background (black)
    public static let background = Color.black
    
    /// Surface background (same as background for dark mode)
    public static let surface = Color.black
    
    /// Elevated surface background (dark gray for sheets/cards)
    public static let surfaceElevated = Color(red: 0.1098, green: 0.1098, blue: 0.1192)
    
    /// Secondary elevated surface background (slightly darker gray)
    public static let surfaceSecondary = Color(red: 0.10588, green: 0.10588, blue: 0.1106)
    
    // MARK: - Text Colors
    
    /// Primary text (white)
    public static let textPrimary = Color.white
    
    /// Secondary text (gray)
    public static let textSecondary = Color.gray
    
    /// Tertiary/muted text
    public static let textTertiary = Color.gray.opacity(0.6)
    
    // MARK: - Interactive Colors
    
    /// Accent color (white for dark theme)
    public static let accent = Color.white
    
    /// Success state
    public static let success = Color.green
    
    /// Warning state
    public static let warning = Color.orange
    
    /// Error/destructive state
    public static let error = Color.red
    
    // MARK: - Surface Tints
    
    /// Card background tint
    public static let cardBackground = Color.gray.opacity(0.2)
    
    /// Placeholder background
    public static let placeholder = Color.gray.opacity(0.3)
    
    /// Overlay/scrim
    public static let overlay = Color.black.opacity(0.3)
    
    /// Divider color
    public static let divider = Color.white.opacity(0.2)
    
    /// Subtle divider
    public static let dividerSubtle = Color.gray.opacity(0.3)
}

// MARK: - Semantic Aliases

public extension DSColors {
    /// Primary button background
    static let buttonPrimary = Color.white
    
    /// Primary button text
    static let buttonPrimaryText = Color.black
    
    /// Secondary button background
    static let buttonSecondary = Color.white.opacity(0.15)
    
    /// Destructive button background
    static let buttonDestructive = Color.red.opacity(0.15)
}
