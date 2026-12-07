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

    // MARK: - Shared literals
    // Values that were repeated as literals across screens. Same values, one name each.

    /// Near-black gray used under cards and sheets.
    public static let gray05 = Color(white: 0.05)

    /// Near-black gray, the most common card fill.
    public static let gray07 = Color(white: 0.07)

    /// Near-black gray one step above `gray07`.
    public static let gray09 = Color(white: 0.09)

    /// Dark gray for raised card fills.
    public static let gray10 = Color(white: 0.10)

    /// Dark gray for raised card fills.
    public static let gray12 = Color(white: 0.12)

    /// Dark gray for pressed and selected fills.
    public static let gray15 = Color(white: 0.15)

    /// The RGB twin of `gray07`, kept apart because it renders in another color space.
    public static let rgbGray07 = Color(red: 0.07, green: 0.07, blue: 0.07)

    /// Fill of dark buttons and chips.
    public static let surfaceButton = Color(red: 0.14618, green: 0.14662, blue: 0.15795)

    /// Fill of grouped rows, as in Settings.
    public static let surfaceGrouped = Color(red: 0.1549, green: 0.14864, blue: 0.16295)

    /// Border of inputs and day boxes.
    public static let borderInput = Color(red: 0.3536, green: 0.35394, blue: 0.36296)

    /// Mid gray for muted icons.
    public static let gray47 = Color(red: 0.47, green: 0.47, blue: 0.5)

    /// Light gray for secondary labels.
    public static let gray60 = Color(red: 0.6, green: 0.6, blue: 0.60944)

    /// Slate blob of the aurora backgrounds.
    public static let auroraSlate = Color(red: 0.38, green: 0.43, blue: 0.45)

    /// Ice blue at the top of the fluid light washes.
    public static let auroraIce = Color(red: 0.82, green: 0.94, blue: 1)

    /// Ice blue accent of the paywall.
    public static let paywallIce = Color(red: 0.75, green: 0.94, blue: 1.0)

    /// Top of the streak gradient.
    public static let streakAmber = Color(red: 1, green: 0.72, blue: 0.26)

    /// Bottom of the streak gradient.
    public static let streakCream = Color(red: 1, green: 0.91, blue: 0.52)

    /// Golden yellow of streak counts.
    public static let streakGold = Color(red: 1.0, green: 0.84, blue: 0.0)

    /// Pink accent for hearts and goals.
    public static let accentPink = Color(red: 1.0, green: 0.31, blue: 0.53)

    /// Green accent of shared habits and momentum.
    public static let buddyGreen = Color(red: 0.48, green: 0.95, blue: 0.40)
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
