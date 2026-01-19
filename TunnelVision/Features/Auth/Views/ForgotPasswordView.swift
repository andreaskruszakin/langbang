import SwiftUI

/// Password reset screen.
struct ForgotPasswordView: View {
    @Environment(\.dismiss) private var dismiss
    private let dependencies: AppDependencies
    @StateObject private var vm: AuthViewModel

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        _vm = StateObject(wrappedValue: AuthViewModel(dependencies: dependencies))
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
                .font(.system(size: 34, weight: .bold))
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
            AuthTextField(
                placeholder: "Your Email",
                text: $vm.email,
                keyboardType: .emailAddress
            )

            if let success = vm.successMessage {
                Text(success)
                    .font(.footnote)
                    .foregroundStyle(.green)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let error = vm.errorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            PrimaryButton(
                title: "Reset password",
                isLoading: vm.isLoading,
                isDisabled: vm.email.trimmed.isEmpty
            ) {
                vm.sendPasswordReset()
            }
        }
    }
}

#Preview {
    let deps = AppDependencies()
    return ForgotPasswordView(dependencies: deps)
        .withAppDependencies(deps)
}
