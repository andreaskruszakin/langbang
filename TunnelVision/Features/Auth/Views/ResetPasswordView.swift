import SwiftUI
import Supabase

/// View shown when user opens a password reset link and we have a recovery session.
struct ResetPasswordView: View {
    @EnvironmentObject private var authManager: AuthFlowManager
    @Environment(\.appDependencies) private var dependencies
    @State private var newPassword: String = ""
    @State private var confirmPassword: String = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var successMessage: String?
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                header
                fields
                submitButton
                if let errorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if let successMessage {
                    Text(successMessage)
                        .font(.footnote)
                        .foregroundStyle(.green)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.horizontal, AuthStyles.horizontalPadding)
            .padding(.top, 24)
        }
        .authBackground()
    }
    
    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Reset password")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(.white)
            Text("Enter a new password to secure your account.")
                .font(AuthStyles.bodyFont)
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    private var fields: some View {
        VStack(spacing: 16) {
            AuthSecureField(placeholder: "New password", text: $newPassword)
            AuthSecureField(placeholder: "Confirm password", text: $confirmPassword)
        }
    }
    
    private var submitButton: some View {
        PrimaryButton(
            title: "Update password",
            isLoading: isLoading,
            isDisabled: isLoading || !canSubmit
        ) {
            Task { await submit() }
        }
    }
    
    private var canSubmit: Bool {
        !newPassword.isEmpty && !confirmPassword.isEmpty
    }
    
    @MainActor
    private func submit() async {
        guard newPassword.count >= 6 else {
            errorMessage = "Password must be at least 6 characters."
            successMessage = nil
            return
        }
        guard newPassword == confirmPassword else {
            errorMessage = "Passwords do not match."
            successMessage = nil
            return
        }
        
        isLoading = true
        errorMessage = nil
        successMessage = nil
        do {
            try await dependencies.authManager.updatePassword(newPassword)
            successMessage = "Password updated. Signing you in…"
            // Proceed to the normal authenticated flow
            authManager.currentState = .complete
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}

#Preview {
    let deps = AppDependencies()
    return ResetPasswordView()
        .environmentObject(AuthFlowManager.shared)
        .withAppDependencies(deps)
}
