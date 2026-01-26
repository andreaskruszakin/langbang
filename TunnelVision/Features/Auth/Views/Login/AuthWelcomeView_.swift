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
                brandingSection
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

    // MARK: - Branding Section

    private var brandingSection: some View {
        VStack(spacing: 12) {
            // App Icon
            Image("Icon-iOS-Default-1024x1024")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 80, height: 80)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: .black.opacity(0.3), radius: 10, y: 5)
                .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 8) {
                Text("Get Started")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text("Let's get started on your flow journey.")
                    .font(.system(size: 16))
                    .foregroundStyle(Color(.white))
                    .multilineTextAlignment(.leading)
                    .lineSpacing(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Buttons Section

    private var buttonsSection: some View {
        VStack(spacing: 10) {
            // Continue with Apple (primary)
            WelcomeButton(
                title: "Sign in with Apple",
                icon: "apple.logo",
                style: .primary,
                isLoading: viewModel.isLoading
            ) {
                viewModel.signInWithApple()
            }

            // Sign up with email (secondary)
            WelcomeButton(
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
            (Text("Already have an account? ")
                .foregroundStyle(Color(white: 0.5))
                .fontWeight(.medium) +
             Text("Sign in")
                .foregroundStyle(.white)
                .fontWeight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.system(size: 14))
        .buttonStyle(.plain)
    }
}

// MARK: - Welcome Button Component

private struct WelcomeButton: View {
    let title: String
    let icon: String
    let style: ButtonStyle
    var isLoading: Bool = false
    let action: () -> Void

    enum ButtonStyle {
        case primary   // Apple button
        case secondary // Email button (filled gray)
    }

    var body: some View {
        if #available(iOS 26.0, *) {
            Button(action: action) {
                label
                    .frame(height: glassHeight)
                    .padding(.horizontal, glassHorizontalPadding)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .tint(tintColor)               // primary: white, secondary: systemGray5
            .foregroundStyle(foreground26) // primary: black, secondary: white
            .disabled(isLoading)
            .contentShape(Rectangle())
        } else {
            Button(action: action) {
                label
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(background)
                    .clipShape(Capsule())
            }
            .disabled(isLoading)
            .buttonStyle(.plain)
            .contentShape(Rectangle())
        }
    }

    // Center group: icon + text together, with invisible mirrors to keep perfect centering
    private var label: some View {
        ZStack {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                Text(title)
                    .font(.system(size: 16, weight: .medium))
            }
            .foregroundStyle(pre26ForegroundColor)
            .frame(maxWidth: .infinity, alignment: .center)

            // Left mirror
            HStack {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                    .opacity(0)
                Spacer()
            }
            .padding(.horizontal, 16)

            // Right mirror
            HStack {
                Spacer()
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                    .opacity(0)
            }
            .padding(.horizontal, 16)
        }
    }

    // iOS 26+ sizing for glass button
    @available(iOS 26.0, *)
    private var glassHeight: CGFloat { 40 }

    @available(iOS 26.0, *)
    private var glassHorizontalPadding: CGFloat { 12 }

    // iOS 26+ tint color
    private var tintColor: Color {
        switch style {
        case .primary:   return .white
        case .secondary: return Color(.systemGray5)
        }
    }

    // iOS 26+ foreground for label
    private var foreground26: Color {
        switch style {
        case .primary:   return .black
        case .secondary: return .white
        }
    }

    // Pre-iOS 26 label color (used in custom style)
    private var pre26ForegroundColor: Color {
        switch style {
        case .primary:   return .black
        case .secondary: return .white
        }
    }

    // Pre-iOS 26 background (used in custom style)
    @ViewBuilder
    private var background: some View {
        switch style {
        case .primary:
            Color.white
        case .secondary:
            Color(.systemGray5)
        }
    }
}

// MARK: - Preview

#Preview {
    let deps = AppDependencies()
    let viewModel = AuthViewModel(dependencies: deps)
    return AuthWelcomeView(viewModel: viewModel)
        .withAppDependencies(deps)
}
