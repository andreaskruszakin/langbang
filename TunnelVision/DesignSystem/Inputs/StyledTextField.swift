import SwiftUI

/// A styled text field with consistent design system styling.
///
/// Usage:
/// ```swift
/// StyledTextField(
///     placeholder: "Email",
///     text: $email,
///     keyboardType: .emailAddress
/// )
/// ```
public struct StyledTextField: View {
    public let placeholder: String
    @Binding public var text: String
    public var keyboardType: UIKeyboardType = .default
    public var autocapitalization: TextInputAutocapitalization = .never
    public var textContentType: UITextContentType? = nil
    public var isFocused: SwiftUI.FocusState<Bool>.Binding?
    public var submitLabel: SubmitLabel = .done
    public var onSubmit: (() -> Void)? = nil
    
    public init(
        placeholder: String,
        text: Binding<String>,
        keyboardType: UIKeyboardType = .default,
        autocapitalization: TextInputAutocapitalization = .never,
        textContentType: UITextContentType? = nil,
        isFocused: SwiftUI.FocusState<Bool>.Binding? = nil,
        submitLabel: SubmitLabel = .done,
        onSubmit: (() -> Void)? = nil
    ) {
        self.placeholder = placeholder
        self._text = text
        self.keyboardType = keyboardType
        self.autocapitalization = autocapitalization
        self.textContentType = textContentType
        self.isFocused = isFocused
        self.submitLabel = submitLabel
        self.onSubmit = onSubmit
    }
    
    public var body: some View {
        TextField(
            placeholder,
            text: $text,
            prompt: Text(placeholder).foregroundStyle(InputTokens.placeholderColor)
        )
        .keyboardType(keyboardType)
        .textInputAutocapitalization(autocapitalization)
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
        .modifier(InputFocusModifier(isFocused: isFocused))
        .onSubmit {
            onSubmit?()
        }
    }
}

/// Conditionally applies focus binding if provided
private struct InputFocusModifier: ViewModifier {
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

#Preview("Styled Text Field") {
    ZStack {
        AppBackground()
        VStack(spacing: 16) {
            StyledTextField(
                placeholder: "Email",
                text: .constant(""),
                keyboardType: .emailAddress
            )
            
            StyledTextField(
                placeholder: "Name",
                text: .constant("David"),
                autocapitalization: .words
            )
        }
        .padding()
    }
}
