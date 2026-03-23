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
    public var isFocused: SwiftUI.FocusState<Bool>.Binding?
    public var submitLabel: SubmitLabel = .done
    public var onSubmit: (() -> Void)? = nil
    
    public init(
        placeholder: String,
        text: Binding<String>,
        textContentType: UITextContentType? = .password,
        isFocused: SwiftUI.FocusState<Bool>.Binding? = nil,
        submitLabel: SubmitLabel = .done,
        onSubmit: (() -> Void)? = nil
    ) {
        self.placeholder = placeholder
        self._text = text
        self.textContentType = textContentType
        self.isFocused = isFocused
        self.submitLabel = submitLabel
        self.onSubmit = onSubmit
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
        .submitLabel(submitLabel)
        .foregroundStyle(.white)
        .padding()
        .frame(maxWidth: .infinity)
        .frame(height: InputTokens.height)
        .clipShape(RoundedRectangle(cornerRadius: InputTokens.cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: InputTokens.cornerRadius, style: .continuous)
                .stroke(InputTokens.borderColor, lineWidth: 1)
        }
        .modifier(SecureInputFocusModifier(isFocused: isFocused))
        .onSubmit {
            onSubmit?()
        }
    }
}

private struct SecureInputFocusModifier: ViewModifier {
    var isFocused: SwiftUI.FocusState<Bool>.Binding?

    func body(content: Content) -> some View {
        if let isFocused {
            content.focused(isFocused)
        } else {
            content
        }
    }
}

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
