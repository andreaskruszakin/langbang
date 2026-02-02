import SwiftUI
import Observation

/// Sign-in screen for returning users.
struct AuthSignInView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: AuthViewModel
    @State private var showForgot: Bool = false

    init(viewModel: AuthViewModel) {
        self.viewModel = viewModel
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 40) {
                    CenteredHeader(
                        showAppTitle: false,
                        headline: "Welcome Back",
                        subtitle: "Let's sign you in to Tunnelvision."
                    )

                    formSection
                }
                .padding(.horizontal, AuthStyles.horizontalPadding)
                .padding(.top, 16)
                .frame(maxWidth: .infinity, alignment: .top)
            }
            .scrollDisabled(true)
            .authBackground()
            .navigationTitle("TUNNELVISION")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                }
            }
        }
        .sheet(isPresented: $showForgot) {
            AuthForgotPasswordView(viewModel: viewModel)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Form Section

    private var formSection: some View {
        VStack(spacing: 16) {
            VStack(spacing: 24) {
                VStack(spacing: 12) {
                    StyledTextField(
                        placeholder: "Your Email",
                        text: $viewModel.email,
                        keyboardType: .emailAddress,
                        textContentType: .username
                    )

                    StyledSecureField(
                        placeholder: "Your Password",
                        text: $viewModel.password,
                        textContentType: .password
                    )
                }

                Button { showForgot = true } label: {
                    Text("Forgot password?")
                        .font(.system(.body, weight: .semibold))
                        .foregroundStyle(AuthStyles.placeholderColor)
                }

                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                ActionButton(
                    title: viewModel.isLoading ? "Signing in…" : "Sign in",
                    isLoading: viewModel.isLoading,
                    isDisabled: !viewModel.canSignIn
                ) {
                    viewModel.signIn()
                }
            }

            TitledDivider()

            VStack(spacing: 32) {
                ActionButton(
                    title: "Sign in with Apple",
                    style: .apple,
                    isLoading: viewModel.isLoading
                ) {
                    viewModel.signInWithApple()
                }

                Button { dismiss() } label: {
                    Text("Don't have an account?")
                        .font(.system(.body, weight: .semibold))
                        .foregroundStyle(AuthStyles.placeholderColor)
                }
            }
        }
    }
}

#Preview {
    let factory = MockAppContainer()
    let viewModel = factory.auth.makeAuthViewModel()
    AuthSignInView(viewModel: viewModel)
        .withAppContainer(factory)
}
