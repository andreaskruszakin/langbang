import SwiftUI

/// Shared styling constants for the Auth module.
enum AuthStyles {
    // MARK: - Colors
    
    /// Placeholder text color
    static let placeholderColor = Color(red: 0.46382, green: 0.46429, blue: 0.47678)
    
    /// Border/stroke color for text fields
    static let borderColor = Color(red: 0.3536, green: 0.35394, blue: 0.36296)
    
    /// Dark button background (Apple sign-in, etc.)
    static let darkButtonBackground = Color(red: 0.14618, green: 0.14662, blue: 0.15795)
    
    // MARK: - Dimensions
    
    /// Standard text field height
    static let textFieldHeight: CGFloat = 53
    
    /// Standard text field corner radius
    static let textFieldCornerRadius: CGFloat = 16
    
    /// Primary button corner radius (pill shape)
    static let buttonCornerRadius: CGFloat = 64
    
    /// Standard horizontal padding
    static let horizontalPadding: CGFloat = 16
    
    // MARK: - Fonts
    
    /// App title font
    static let titleFont = Font.system(.title2, weight: .semibold)
    
    /// Headline font
    static let headlineFont = Font.system(.title, weight: .semibold)
    
    /// Body font
    static let bodyFont = Font.system(.body)
    
    /// Button font
    static let buttonFont = Font.system(.body, weight: .medium)
}

// MARK: - View Modifiers

/// Standard auth screen background modifier
struct AuthBackgroundModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black)
            .preferredColorScheme(.dark)
    }
}

extension View {
    /// Apply standard auth screen background styling
    func authBackground() -> some View {
        modifier(AuthBackgroundModifier())
    }
}

#Preview {
    VStack(spacing: 20) {
        Text("Auth Styles Preview")
            .font(AuthStyles.headlineFont)
            .foregroundStyle(.white)
        
        RoundedRectangle(cornerRadius: AuthStyles.textFieldCornerRadius)
            .stroke(AuthStyles.borderColor, lineWidth: 2)
            .frame(height: AuthStyles.textFieldHeight)
            .padding(.horizontal, AuthStyles.horizontalPadding)
        
        Text("Placeholder")
            .foregroundStyle(AuthStyles.placeholderColor)
    }
    .authBackground()
}

