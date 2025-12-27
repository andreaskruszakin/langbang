import SwiftUI

/// Reusable styled text field for auth screens.
struct AuthTextField: View {
    let placeholder: String
    @Binding var text: String
    var keyboardType: UIKeyboardType = .default
    var autocapitalization: TextInputAutocapitalization = .never
    var textContentType: UITextContentType? = nil
    var isFocused: FocusState<Bool>.Binding?
    
    var body: some View {
        TextField(
            placeholder,
            text: $text,
            prompt: Text(placeholder).foregroundStyle(AuthStyles.placeholderColor)
        )
        .keyboardType(keyboardType)
        .textInputAutocapitalization(autocapitalization)
        .autocorrectionDisabled(true)
        .textContentType(textContentType)
        .foregroundStyle(.white)
        .padding()
        .frame(maxWidth: .infinity)
        .frame(height: AuthStyles.textFieldHeight)
        .clipShape(RoundedRectangle(cornerRadius: AuthStyles.textFieldCornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: AuthStyles.textFieldCornerRadius, style: .continuous)
                .stroke(AuthStyles.borderColor, lineWidth: 1)
        }
        .modifier(FocusModifier(isFocused: isFocused))
    }
}

/// Conditionally applies focus binding if provided
private struct FocusModifier: ViewModifier {
    var isFocused: FocusState<Bool>.Binding?
    
    func body(content: Content) -> some View {
        if let isFocused {
            content.focused(isFocused)
        } else {
            content
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        AuthTextField(
            placeholder: "Your Email",
            text: .constant(""),
            keyboardType: .emailAddress
        )
        
        AuthTextField(
            placeholder: "Your Name",
            text: .constant("David"),
            autocapitalization: .words
        )
    }
    .padding()
    .authBackground()
}

