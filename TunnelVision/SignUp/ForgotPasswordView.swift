import SwiftUI

struct ForgotPasswordView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var email: String = ""
    @State private var isSending = false
    @State private var statusMessage: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Text("Forgot password")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text("No worries, we’ll help you get back in quickly.")
                    .font(.system(.body))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)

                VStack(spacing: 16) {
                    TextField(
                        "Email",
                        text: $email,
                        prompt: Text("Your Email").foregroundStyle(Color(red: 0.46382, green: 0.46429, blue: 0.47678))
                    )
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .foregroundStyle(.white)
                    .padding()
                    .frame(height: 53)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .circular))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .circular)
                            .stroke(Color(red: 0.3536, green: 0.35394, blue: 0.36296), lineWidth: 2)
                    }

                    if let status = statusMessage {
                        Text(status)
                            .font(.system(.footnote))
                            .foregroundStyle(.gray)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                Button(action: sendReset) {
                    Text("Reset password")
                        .font(.system(.body, weight: .medium))
                        .foregroundStyle(.black)
                        .padding(2)
                        .frame(maxWidth: .infinity)
                }
                .padding(12)
                .background(.white)
                .clipShape(RoundedRectangle(cornerRadius: 64, style: .circular))
                .disabled(isSending || email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Spacer(minLength: 24)
            }
            .padding(.horizontal, 16)
            .padding(.top, 24)
        }
        .background(Color.black)
        .preferredColorScheme(.dark)
    }

    private func sendReset() {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        isSending = true
        statusMessage = nil
        SupabaseManager.shared.sendPasswordReset(email: trimmed) { success, error in
            isSending = false
            if success {
                statusMessage = "Check your email for a reset link."
            } else {
                statusMessage = error ?? "Failed to send reset email."
            }
        }
    }
}

#Preview {
    ForgotPasswordView()
}


