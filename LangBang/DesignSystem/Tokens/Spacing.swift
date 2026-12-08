import SwiftUI

/// Centralized spacing tokens shared with TunnelVision, where these tokens started
public enum DSSpacing {
    // MARK: - Base Scale
    
    /// Extra small (4pt)
    public static let xs: CGFloat = 4
    
    /// Small (8pt)
    public static let sm: CGFloat = 8
    
    /// Medium (16pt)
    public static let md: CGFloat = 16
    
    /// Large (24pt)
    public static let lg: CGFloat = 24
    
    /// Extra large (32pt)
    public static let xl: CGFloat = 32
    
    /// Extra extra large (40pt)
    public static let xxl: CGFloat = 40
    
    // MARK: - Component Spacing
    
    /// Card internal spacing
    public static let cardSpacing: CGFloat = 40
    
    /// Tab bar padding
    public static let tabBarPadding: CGFloat = 12
    
    /// Button internal padding
    public static let buttonPadding: CGFloat = 20
    
    /// Screen horizontal padding
    public static let screenPadding: CGFloat = 16
    
    /// Section spacing
    public static let sectionSpacing: CGFloat = 32
    
    /// Grid spacing
    public static let gridSpacing: CGFloat = 16
}

// MARK: - Layout Convenience

public extension View {
    /// Apply standard horizontal screen padding
    func screenPadding() -> some View {
        self.padding(.horizontal, DSSpacing.screenPadding)
    }
    
    /// Apply standard card padding
    func cardPadding() -> some View {
        self.padding(DSSpacing.md)
    }
}
