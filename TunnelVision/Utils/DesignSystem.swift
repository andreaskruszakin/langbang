import SwiftUI

/// Centralized design system for TunnelVision app
/// Provides consistent spacing, colors, typography, and component dimensions
struct DesignSystem {
    
    // MARK: - Spacing
    struct Spacing {
        static let xs: CGFloat = 4
        static let small: CGFloat = 8
        static let medium: CGFloat = 16
        static let large: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 40
        
        // Specific spacing
        static let cardSpacing: CGFloat = 40
        static let tabBarPadding: CGFloat = 12
        static let buttonPadding: CGFloat = 20
    }
    
    // MARK: - Colors
    struct Colors {
        // Primary colors
        static let background = Color.black
        static let surface = Color.black
        static let primary = Color.white
        static let secondary = Color.gray
        
        // Text colors
        static let textPrimary = Color.white
        static let textSecondary = Color.gray
        static let textTertiary = Color.gray.opacity(0.6)
        
        // Interactive colors
        static let accent = Color.white
        static let success = Color.green
        static let warning = Color.orange
        static let error = Color.red
        
        // Overlay colors
        static let overlay = Color.black.opacity(0.3)
        static let cardBackground = Color.gray.opacity(0.2)
        static let placeholderBackground = Color.gray.opacity(0.3)
    }
    
    // MARK: - Typography
    struct Typography {
        // Headers
        static let largeTitle = Font.largeTitle.bold()
        static let title = Font.title.bold()
        static let headline = Font.headline.bold()
        
        // Body text
        static let body = Font.body
        static let bodyMedium = Font.system(size: 15)
        static let bodySmall = Font.system(size: 14)
        
        // UI text
        static let caption = Font.caption
        static let small = Font.system(size: 12)
        static let tiny = Font.system(size: 11)
        
        // Custom sizes
        static let tabBarText = Font.system(size: 12)
        static let tabBarIcon = Font.system(size: 24)
        static let profileImageSmall = Font.system(size: 18)
    }
    
    // MARK: - Component Dimensions
    struct Dimensions {
        // Vision Cards
        static let visionCardWidth: CGFloat = 120
        static let visionCardHeight: CGFloat = 160
        static let visionCardCornerRadius: CGFloat = 8
        
        // Post Cards
        static let postCardHeight: CGFloat = 520
        static let postCardCornerRadius: CGFloat = 16
        static let frontCameraOverlayWidth: CGFloat = 120
        static let frontCameraOverlayHeight: CGFloat = 160
        
        // Profile Images
        static let profileImageSmall: CGFloat = 24  // Tab bar
        static let profileImageMedium: CGFloat = 36 // Post headers
        static let profileImageLarge: CGFloat = 80  // Profile views
        
        // Tab Bar
        static let tabBarIconSize: CGFloat = 24
        static let tabBarHeight: CGFloat = 60
        
        // Camera Button
        static let cameraButtonWidth: CGFloat = 16.46543
        static let cameraButtonHeight: CGFloat = 19
        static let cameraButtonPadding: CGFloat = 20
        static let cameraButtonCornerRadius: CGFloat = 24
        
        // Generic
        static let cornerRadiusSmall: CGFloat = 8
        static let cornerRadiusMedium: CGFloat = 16
        static let cornerRadiusLarge: CGFloat = 24
        static let borderWidthThin: CGFloat = 1
        static let borderWidthMedium: CGFloat = 1.5
        static let borderWidthThick: CGFloat = 2
    }
    
    // MARK: - Animation
    struct Animation {
        static let fast = SwiftUI.Animation.easeInOut(duration: 0.2)
        static let medium = SwiftUI.Animation.easeInOut(duration: 0.4)
        static let slow = SwiftUI.Animation.easeInOut(duration: 0.6)
        
        // Carousel specific
        static let carouselSpring = SwiftUI.Animation.spring(response: 0.6, dampingFraction: 0.8)
        static let carouselTransition = SwiftUI.Animation.spring(response: 0.4, dampingFraction: 0.8)
    }
    
    // MARK: - Layout
    struct Layout {
        static let screenPadding: CGFloat = 16
        static let cardPadding: CGFloat = 16
        static let sectionSpacing: CGFloat = 32
        
        // Carousel
        static let carouselHeight: CGFloat = 300
        static let carouselCardSpacing: CGFloat = 40
        
        // Grid
        static let gridSpacing: CGFloat = 16
        static let gridColumns = 2
    }
}

// MARK: - Convenience Extensions
extension View {
    /// Apply standard screen padding
    func screenPadding() -> some View {
        self.padding(.horizontal, DesignSystem.Layout.screenPadding)
    }
    
    /// Apply standard card styling
    func cardStyle() -> some View {
        self
            .background(DesignSystem.Colors.cardBackground)
            .cornerRadius(DesignSystem.Dimensions.cornerRadiusMedium)
    }
    
    /// Apply primary text styling
    func primaryText() -> some View {
        self
            .foregroundColor(DesignSystem.Colors.textPrimary)
            .font(DesignSystem.Typography.body)
    }
    
    /// Apply secondary text styling
    func secondaryText() -> some View {
        self
            .foregroundColor(DesignSystem.Colors.textSecondary)
            .font(DesignSystem.Typography.bodySmall)
    }
} 