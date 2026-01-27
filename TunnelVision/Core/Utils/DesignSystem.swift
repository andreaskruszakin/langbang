import SwiftUI

/// Legacy DesignSystem wrapper that references the centralized tokens in DesignSystem/.
/// New code should use DSColors, DSTypography, DSSpacing, DSDimensions directly.
///
/// @available(*, deprecated, message: "Use DSColors, DSTypography, DSSpacing, DSDimensions instead")
struct DesignSystem {
    
    // MARK: - Spacing (references DSSpacing)
    struct Spacing {
        static var xs: CGFloat { DSSpacing.xs }
        static var small: CGFloat { DSSpacing.sm }
        static var medium: CGFloat { DSSpacing.md }
        static var large: CGFloat { DSSpacing.lg }
        static var xl: CGFloat { DSSpacing.xl }
        static var xxl: CGFloat { DSSpacing.xxl }
        
        static var cardSpacing: CGFloat { DSSpacing.cardSpacing }
        static var tabBarPadding: CGFloat { DSSpacing.tabBarPadding }
        static var buttonPadding: CGFloat { DSSpacing.buttonPadding }
    }
    
    // MARK: - Colors (references DSColors)
    struct Colors {
        static var background: Color { DSColors.background }
        static var surface: Color { DSColors.surface }
        static var primary: Color { DSColors.textPrimary }
        static var secondary: Color { DSColors.textSecondary }
        
        static var textPrimary: Color { DSColors.textPrimary }
        static var textSecondary: Color { DSColors.textSecondary }
        static var textTertiary: Color { DSColors.textTertiary }
        
        static var accent: Color { DSColors.accent }
        static var success: Color { DSColors.success }
        static var warning: Color { DSColors.warning }
        static var error: Color { DSColors.error }
        
        static var overlay: Color { DSColors.overlay }
        static var cardBackground: Color { DSColors.cardBackground }
        static var placeholderBackground: Color { DSColors.placeholder }
    }
    
    // MARK: - Typography (references DSTypography)
    struct Typography {
        static var largeTitle: Font { DSTypography.largeTitle }
        static var title: Font { DSTypography.title }
        static var headline: Font { DSTypography.headline }
        
        static var body: Font { DSTypography.body }
        static var bodyMedium: Font { DSTypography.bodyMedium }
        static var bodySmall: Font { DSTypography.bodySmall }
        
        static var caption: Font { DSTypography.caption }
        static var small: Font { DSTypography.small }
        static var tiny: Font { DSTypography.tiny }
        
        static var tabBarText: Font { DSTypography.tabBarLabel }
        static var tabBarIcon: Font { DSTypography.tabBarIcon }
        static let profileImageSmall = Font.system(size: 18)
    }
    
    // MARK: - Dimensions (references DSDimensions)
    struct Dimensions {
        static var visionCardWidth: CGFloat { DSDimensions.visionCardWidth }
        static var visionCardHeight: CGFloat { DSDimensions.visionCardHeight }
        static let visionCardCornerRadius: CGFloat = 8
        
        static var postCardHeight: CGFloat { DSDimensions.postCardHeight }
        static let postCardCornerRadius: CGFloat = 16
        static let frontCameraOverlayWidth: CGFloat = 120
        static let frontCameraOverlayHeight: CGFloat = 160
        
        static var profileImageSmall: CGFloat { DSDimensions.avatarSm }
        static var profileImageMedium: CGFloat { DSDimensions.avatarMd }
        static var profileImageLarge: CGFloat { DSDimensions.avatarLg }
        
        static var tabBarIconSize: CGFloat { DSDimensions.tabBarIcon }
        static var tabBarHeight: CGFloat { DSDimensions.tabBarHeight }
        
        static let cameraButtonWidth: CGFloat = 16.46543
        static let cameraButtonHeight: CGFloat = 19
        static let cameraButtonPadding: CGFloat = 20
        static let cameraButtonCornerRadius: CGFloat = 24
        
        static var cornerRadiusSmall: CGFloat { DSDimensions.cornerRadiusSm }
        static var cornerRadiusMedium: CGFloat { DSDimensions.cornerRadiusMd }
        static var cornerRadiusLarge: CGFloat { DSDimensions.cornerRadiusLg }
        static var borderWidthThin: CGFloat { DSDimensions.borderThin }
        static var borderWidthMedium: CGFloat { DSDimensions.borderMedium }
        static var borderWidthThick: CGFloat { DSDimensions.borderThick }
    }
    
    // MARK: - Animation (references DSAnimation)
    struct Animation {
        static var fast: SwiftUI.Animation { DSAnimation.fast }
        static var medium: SwiftUI.Animation { DSAnimation.medium }
        static var slow: SwiftUI.Animation { DSAnimation.slow }
        
        static var carouselSpring: SwiftUI.Animation { DSAnimation.spring }
        static var carouselTransition: SwiftUI.Animation { DSAnimation.snappySpring }
    }
    
    // MARK: - Layout
    struct Layout {
        static var screenPadding: CGFloat { DSSpacing.screenPadding }
        static var cardPadding: CGFloat { DSSpacing.md }
        static var sectionSpacing: CGFloat { DSSpacing.sectionSpacing }
        
        static let carouselHeight: CGFloat = 300
        static var carouselCardSpacing: CGFloat { DSSpacing.cardSpacing }
        
        static var gridSpacing: CGFloat { DSSpacing.gridSpacing }
        static let gridColumns = 2
    }
}

// MARK: - Convenience Extensions (legacy compatibility)
extension View {
    /// Apply primary text styling (legacy)
    func primaryText() -> some View {
        self
            .foregroundStyle(DSColors.textPrimary)
            .font(DSTypography.body)
    }
    
    /// Apply secondary text styling (legacy)
    func secondaryText() -> some View {
        self
            .foregroundStyle(DSColors.textSecondary)
            .font(DSTypography.bodySmall)
    }
} 