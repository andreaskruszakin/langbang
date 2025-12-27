import SwiftUI

/// Reusable styled secure field for passwords.
struct AuthSecureField: View {
    let placeholder: String
    @Binding var text: String
    var textContentType: UITextContentType? = .password
    
    var body: some View {
        SecureField(
            placeholder,
            text: $text,
            prompt: Text(placeholder).foregroundStyle(AuthStyles.placeholderColor)
        )
        .textInputAutocapitalization(.never)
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
    }
}

#Preview {
    VStack(spacing: 16) {
        AuthSecureField(
            placeholder: "Your Password",
            text: .constant("")
        )
        
        AuthSecureField(
            placeholder: "Confirm Password",
            text: .constant("••••••")
        )
    }
    .padding()
    .authBackground()
}

