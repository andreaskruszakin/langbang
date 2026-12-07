import SwiftUI
import Observation

/// Password reset screen.
struct AuthForgotPasswordView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: AuthViewModel

    init(viewModel: AuthViewModel) {
        self.viewModel = viewModel
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                headerSection
                formSection
                Spacer(minLength: 24)
            }
            .padding(.horizontal, AuthStyles.horizontalPadding)
            .padding(.top, 24)
        }
        .authBackground()
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Forgot password")
                .font(.system(.largeTitle, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("No worries, we'll help you get back in quickly.")
                .font(AuthStyles.bodyFont)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Form

    private var formSection: some View {
        VStack(spacing: 16) {
            StyledTextField(
                placeholder: "Your Email",
                text: $viewModel.email,
                keyboardType: .emailAddress
            )

            if let success = viewModel.successMessage {
                Text(success)
                    .font(.footnote)
                    .foregroundStyle(.green)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            ActionButton(
                title: "Reset password",
                isLoading: viewModel.isLoading,
                isDisabled: viewModel.email.trimmed.isEmpty
            ) {
                viewModel.sendPasswordReset()
            }
        }
    }
}

#Preview {
    let factory = MockAppContainer()
    let viewModel = factory.auth.makeAuthViewModel()
    AuthForgotPasswordView(viewModel: viewModel)
        .withAppContainer(factory)
}
