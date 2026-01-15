import SwiftUI

/// Centralized typography tokens for TunnelVision design system
public enum DSTypography {
    // MARK: - Headers
    
    /// Large title (app headers)
    public static let largeTitle = Font.largeTitle.bold()
    
    /// Title (section headers)
    public static let title = Font.title.bold()
    
    /// Title 2
    public static let title2 = Font.title2.bold()
    
    /// Title 3
    public static let title3 = Font.title3.bold()
    
    /// Headline
    public static let headline = Font.headline.bold()
    
    // MARK: - Body Text
    
    /// Standard body text
    public static let body = Font.body
    
    /// Medium body text (15pt)
    public static let bodyMedium = Font.system(size: 15)
    
    /// Small body text (14pt)
    public static let bodySmall = Font.system(size: 14)
    
    // MARK: - UI Text
    
    /// Caption text
    public static let caption = Font.caption
    
    /// Small UI text (12pt)
    public static let small = Font.system(size: 12)
    
    /// Tiny text (11pt)
    public static let tiny = Font.system(size: 11)
    
    // MARK: - Component-Specific
    
    /// Tab bar label
    public static let tabBarLabel = Font.system(size: 12)
    
    /// Tab bar icon
    public static let tabBarIcon = Font.system(size: 24)
    
    /// Button text
    public static let button = Font.system(size: 17, weight: .semibold)
    
    /// Input field text
    public static let input = Font.system(size: 17)
    
    /// Input field placeholder
    public static let inputPlaceholder = Font.system(size: 17)
}

// MARK: - Text Style Modifiers

public extension View {
    /// Apply primary text styling
    func textPrimary() -> some View {
        self
            .foregroundStyle(DSColors.textPrimary)
            .font(DSTypography.body)
    }
    
    /// Apply secondary text styling
    func textSecondary() -> some View {
        self
            .foregroundStyle(DSColors.textSecondary)
            .font(DSTypography.bodySmall)
    }
    
    /// Apply headline styling
    func textHeadline() -> some View {
        self
            .foregroundStyle(DSColors.textPrimary)
            .font(DSTypography.headline)
    }
}
