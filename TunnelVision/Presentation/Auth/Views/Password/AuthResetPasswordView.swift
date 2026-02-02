import SwiftUI
import Observation

/// View shown when user opens a password reset link and we have a recovery session.
struct AuthResetPasswordView: View {
    @Environment(AuthFlowManager.self) private var authManager
    @Bindable var viewModel: AuthViewModel
    
    init(viewModel: AuthViewModel) {
        self.viewModel = viewModel
    }
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                header
                fields
                submitButton
                if let errorMessage = viewModel.errorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if let successMessage = viewModel.successMessage {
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
            StyledSecureField(placeholder: "New password", text: $viewModel.newPassword)
            StyledSecureField(placeholder: "Confirm password", text: $viewModel.confirmPassword)
        }
    }
    
    private var submitButton: some View {
        ActionButton(
            title: "Update password",
            isLoading: viewModel.isLoading,
            isDisabled: !viewModel.canSubmitReset
        ) {
            viewModel.updatePassword()
        }
    }
}

#Preview {
    let factory = MockAppContainer()
    let viewModel = factory.auth.makeAuthViewModel()
    AuthResetPasswordView(viewModel: viewModel)
        .withAppContainer(factory)
}
