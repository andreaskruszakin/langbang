import SwiftUI

/// Sign-in screen for returning users.
struct SignInView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var vm = AuthViewModel()
    @State private var showForgot: Bool = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 40) {
                    AuthHeader(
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
            ForgotPasswordView()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Form Section

    private var formSection: some View {
        VStack(spacing: 16) {
            VStack(spacing: 24) {
                VStack(spacing: 12) {
                    AuthTextField(
                        placeholder: "Your Email",
                        text: $vm.email,
                        keyboardType: .emailAddress,
                        textContentType: .username
                    )

                    AuthSecureField(
                        placeholder: "Your Password",
                        text: $vm.password,
                        textContentType: .password
                    )
                }

                Button { showForgot = true } label: {
                    Text("Forgot password?")
                        .font(.system(.body, weight: .semibold))
                        .foregroundStyle(AuthStyles.placeholderColor)
                }

                if let error = vm.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                AuthPrimaryButton(
                    title: vm.isLoading ? "Signing in…" : "Sign in",
                    isLoading: vm.isLoading,
                    isDisabled: !vm.canSignIn
                ) {
                    vm.signIn()
                }
            }

            AuthDivider()

            VStack(spacing: 32) {
                AuthSecondaryButton(
                    title: "Continue With Apple",
                    systemImage: "apple.logo",
                    isLoading: vm.isLoading
                ) {
                    vm.signInWithApple()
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
    SignInView()
        .environmentObject(AuthFlowManager.shared)
}
