import SwiftUI

/// A styled secure field for passwords with consistent design system styling.
///
/// Usage:
/// ```swift
/// StyledSecureField(
///     placeholder: "Password",
///     text: $password
/// )
/// ```
public struct StyledSecureField: View {
    public let placeholder: String
    @Binding public var text: String
    public var textContentType: UITextContentType? = .password
    
    public init(
        placeholder: String,
        text: Binding<String>,
        textContentType: UITextContentType? = .password
    ) {
        self.placeholder = placeholder
        self._text = text
        self.textContentType = textContentType
    }
    
    public var body: some View {
        SecureField(
            placeholder,
            text: $text,
            prompt: Text(placeholder).foregroundStyle(InputTokens.placeholderColor)
        )
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled(true)
        .textContentType(textContentType)
        .foregroundStyle(.white)
        .padding()
        .frame(maxWidth: .infinity)
        .frame(height: InputTokens.height)
        .clipShape(RoundedRectangle(cornerRadius: InputTokens.cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: InputTokens.cornerRadius, style: .continuous)
                .stroke(InputTokens.borderColor, lineWidth: 1)
        }
    }
}

// MARK: - Legacy Compatibility

/// Backward-compatible typealias
public typealias AuthSecureField = StyledSecureField

// MARK: - Preview

#Preview("Styled Secure Field") {
    ZStack {
        AppBackground()
        VStack(spacing: 16) {
            StyledSecureField(
                placeholder: "Password",
                text: .constant("")
            )
            
            StyledSecureField(
                placeholder: "Confirm Password",
                text: .constant("••••••")
            )
        }
        .padding()
    }
}
