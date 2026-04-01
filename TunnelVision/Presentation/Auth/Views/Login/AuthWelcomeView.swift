import SwiftUI
import Observation

/// Initial welcome/onboarding screen with sign-in options.
struct AuthWelcomeView: View {
    @Environment(AuthFlowManager.self) private var authManager
    @Bindable var viewModel: AuthViewModel
    @State private var showEmailSignUp = false
    @State private var showLogin = false
    
    /// Callback to switch to login sheet (handled by parent)
    var onSwitchToLogin: (() -> Void)?

    init(viewModel: AuthViewModel, onSwitchToLogin: (() -> Void)? = nil) {
        self.viewModel = viewModel
        self.onSwitchToLogin = onSwitchToLogin
    }

    var body: some View {
        ZStack {
            // Semi-transparent black background
            Color.black.opacity(0.4)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // App icon + branding
                BrandingHeader(
                    title: "Get Started",
                    subtitle: "Let's get started on your flow journey."
                )
                .padding(.horizontal, 24)
                .padding(.top, 24)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity, alignment: .leading)

                // Action buttons
                buttonsSection
                    .padding(.horizontal, 24)
                    .frame(maxWidth: .infinity, alignment: .leading)

                // Footer
                footerSection
                    .padding(.horizontal, 24)
                    .padding(.top, 16)
                    .padding(.bottom, 16)
                    .frame(maxWidth: .infinity, alignment: .leading)

                // Keep paddings, but ensure content starts at the top
                Spacer(minLength: 0)
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showEmailSignUp) {
            AuthSignupOptionsView(viewModel: viewModel)
                .environment(authManager)
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showLogin) {
            AuthLoginView(viewModel: viewModel)
                .environment(authManager)
                .presentationDetents([.large])
        }
        .alert("Couldn't Sign In", isPresented: .init(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("OK") { viewModel.errorMessage = nil }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    // MARK: - Buttons Section

    private var buttonsSection: some View {
        VStack(spacing: 10) {
            // Continue with Apple (primary)
            ActionButton(
                title: "Sign in with Apple",
                style: .apple,
                isLoading: viewModel.isLoading
            ) {
                viewModel.signInWithApple()
            }

            // Sign up with email (secondary)
            ActionButton(
                title: "Continue with Email",
                icon: "envelope.fill",
                style: .secondary
            ) {
                showEmailSignUp = true
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Footer Section

    private var footerSection: some View {
        Button {
            if let onSwitchToLogin = onSwitchToLogin {
                onSwitchToLogin()
                return
            }
            showLogin = true
        } label: {
            let part1 = Text("Already have an account? ")
                .foregroundStyle(Color(white: 0.5))
                .fontWeight(.medium)
            let part2 = Text("Sign in")
                .foregroundStyle(.white)
                .fontWeight(.semibold)
            Text("\(part1)\(part2)")
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.system(size: 14))
        .buttonStyle(.plain)
    }
}

// MARK: - Preview

#Preview {
    let factory = MockAppContainer()
    let viewModel = factory.auth.makeAuthViewModel()
    AuthWelcomeView(viewModel: viewModel)
        .withAppContainer(factory)
}
