import SwiftUI

/// Action button style variants
public enum ActionButtonStyle {
    /// Focused action (e.g. Create Account). White background, black text.
    case primary
    /// Subtle action (e.g. Skip). Dark background/glass.
    case secondary
    /// Plain text action (e.g. Secondary skip). No background.
    case tertiary
    /// Apple Sign-In specific (White bg, black text, apple logo).
    case apple
    /// Destructive action (e.g. Delete). Dark background, red text.
    case destructive
    /// Blue action button (e.g. Save, Done in Habit flow).
    case blue
    
    var tint: Color {
        switch self {
        case .primary, .apple: return .white
        case .secondary: return ButtonTokens.secondaryTint
        case .tertiary: return .clear
        case .destructive: return ButtonTokens.destructiveBackground
        case .blue: return .blue
        }
    }
    
    var fallbackTint: Color {
        switch self {
        case .secondary: return ButtonTokens.darkBackground
        default: return tint
        }
    }
    
    var foreground: Color {
        switch self {
        case .primary, .apple: return .black
        case .secondary, .blue: return .white
        case .tertiary: return .gray
        case .destructive: return .red
        }
    }
}

/// A centralized action button that supports multiple styles and states.
/// Replaces feature-specific buttons like AuthActionButton, AuthAppleButton, and LeaderboardCTAButton.
public struct ActionButton: View {
    public let title: String
    public var icon: String? = nil
    public let style: ActionButtonStyle
    public var isLoading: Bool = false
    public var isDisabled: Bool = false
    public var enableHaptics: Bool = true
    public var tintColor: Color? = nil
    public var foregroundColor: Color? = nil
    public var isFullWidth: Bool = true
    public var horizontalPadding: CGFloat = 16
    public var verticalPadding: CGFloat? = nil
    public let action: () -> Void
    
    @State private var hapticTrigger = false
    
    public init(
        title: String,
        icon: String? = nil,
        style: ActionButtonStyle = .primary,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        enableHaptics: Bool = true,
        tintColor: Color? = nil,
        foregroundColor: Color? = nil,
        isFullWidth: Bool = true,
        horizontalPadding: CGFloat = 16,
        verticalPadding: CGFloat? = nil,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.style = style
        self.isLoading = isLoading
        self.isDisabled = isDisabled
        self.enableHaptics = enableHaptics
        self.tintColor = tintColor
        self.foregroundColor = foregroundColor
        self.isFullWidth = isFullWidth
        self.horizontalPadding = horizontalPadding
        self.verticalPadding = verticalPadding
        self.action = action
    }
    
    private var effectiveTint: Color {
        tintColor ?? style.tint
    }
    
    private var effectiveFallbackTint: Color {
        tintColor ?? style.fallbackTint
    }
    
    private var effectiveForeground: Color {
        foregroundColor ?? style.foreground
    }
    
    public var body: some View {
        if style == .tertiary {
            tertiaryButton
        } else if #available(iOS 26.0, *) {
            glassButton
        } else {
            fallbackButton
        }
    }
    
    // MARK: - Tertiary Style
    
    private var tertiaryButton: some View {
        applyHaptics(to:
            Button(action: performAction) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(effectiveForeground)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
        }
        )
        .buttonStyle(.plain)
        .disabled(isLoading || isDisabled)
    }
    
    // MARK: - iOS 26+ Glass Style
    
    @available(iOS 26.0, *)
    private var glassButton: some View {
        applyHaptics(to:
            Button(action: performAction) {
            buttonContent
                .padding(.vertical, verticalPadding ?? ButtonTokens.glassVerticalPadding)
                .frame(maxWidth: isFullWidth ? .infinity : nil)
                .padding(.horizontal, isFullWidth ? 0 : horizontalPadding)
        }
        )
        .buttonStyle(.glassProminent)
        .tint(effectiveTint)
        .foregroundStyle(effectiveForeground)
        .disabled(isLoading || isDisabled)
    }
    
    // MARK: - Fallback Style (< iOS 26)
    
    private var fallbackButton: some View {
        applyHaptics(to:
            Button(action: performAction) {
            buttonContent
                .padding(.vertical, verticalPadding ?? ButtonTokens.verticalPadding)
                .frame(maxWidth: isFullWidth ? .infinity : nil)
                .padding(.horizontal, isFullWidth ? 0 : horizontalPadding)
        }
        )
        .disabled(isLoading || isDisabled)
        .background(effectiveFallbackTint)
        .foregroundStyle(effectiveForeground)
        .clipShape(Capsule())
        .buttonStyle(.plain)
    }
    
    // MARK: - Shared Content
    
    private var buttonContent: some View {
        ZStack {
            HStack(spacing: 8) {
                if isLoading {
                    ProgressView()
                        .tint(effectiveForeground)
                } else if let iconName = effectiveIcon {
                    Image(systemName: iconName)
                        .font(.system(size: 16, weight: .regular))
                }
                
                Text(title)
                    .font(ButtonTokens.font)
            }
            .frame(maxWidth: isFullWidth ? .infinity : nil, alignment: .center)
            .foregroundStyle(effectiveForeground) // Explicitly set foreground for icon and text

            // Hidden mirrors to ensure text remains perfectly centered regardless of icon presence
            // This ensures "optical centering" consistent with AuthActionButton
            if isFullWidth, let iconName = effectiveIcon {
                HStack {
                    Image(systemName: iconName)
                        .font(.system(size: 16, weight: .regular))
                        .opacity(0)
                    Spacer()
                }
                .padding(.horizontal, 16)

                HStack {
                    Spacer()
                    Image(systemName: iconName)
                        .font(.system(size: 16, weight: .regular))
                        .opacity(0)
                }
                .padding(.horizontal, 16)
            }
        }
    }
    
    private var effectiveIcon: String? {
        if style == .apple { return "apple.logo" }
        return icon
    }
    
    private var hapticFeedback: SensoryFeedback {
        switch style {
        case .primary, .blue:
            return .impact(weight: .medium)
        case .secondary, .apple:
            return .impact(weight: .light)
        case .tertiary:
            return .selection
        case .destructive:
            return .impact(weight: .heavy)
        }
    }
    
    @ViewBuilder
    private func applyHaptics<Content: View>(to content: Content) -> some View {
        if enableHaptics {
            content
                .sensoryFeedback(hapticFeedback, trigger: hapticTrigger)
        } else {
            content
        }
    }
    
    private func performAction() {
        hapticTrigger.toggle()
        action()
    }
}

#Preview {
    VStack(spacing: 16) {
        ActionButton(title: "Sign in with Apple", style: .apple) {}
        ActionButton(title: "Continue with Email", icon: "envelope.fill", style: .secondary) {}
        ActionButton(title: "Skip", style: .tertiary) {}
        ActionButton(title: "Create Account", style: .primary) {}
        ActionButton(title: "Delete Profile", style: .destructive) {}
        ActionButton(title: "Loading...", style: .primary, isLoading: true) {}
    }
    .padding()
    .background(Color.black)
    .preferredColorScheme(.dark)
}
