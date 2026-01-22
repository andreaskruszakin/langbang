import SwiftUI

/// Shared design tokens for backgrounds and surfaces
public enum BackgroundTokens {
    // MARK: - App Background
    
    /// Primary app background color
    public static let appBackground = Color.black
    
    // MARK: - Surface Backgrounds (Cards, Containers)
    
    /// Standard surface background (cards, rows)
    public static let surface = Color.white.opacity(0.08)
    
    /// Light surface background (form fields)
    public static let surfaceLight = Color.white.opacity(0.05)
    
    /// Elevated surface (modals, sheets)
    public static let surfaceElevated = Color.white.opacity(0.12)
    
    /// Interactive surface (buttons, tappable areas)
    public static let surfaceInteractive = Color.white.opacity(0.15)
    
    // MARK: - Dividers
    
    /// Standard divider color
    public static let divider = Color.white.opacity(0.2)
    
    /// Subtle divider color
    public static let dividerSubtle = Color.gray.opacity(0.3)
    
    // MARK: - Overlays
    
    /// Scrim overlay (behind modals)
    public static let scrim = Color.black.opacity(0.5)
    
    /// Touch target overlay (invisible but tappable)
    public static let touchTarget = Color.black.opacity(0.001)
}
