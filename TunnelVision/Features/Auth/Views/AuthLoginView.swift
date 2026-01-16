import SwiftUI

/// Login screen with identical layout to AuthWelcomeView but login-specific text and actions.
struct AuthLoginView: View {
    @EnvironmentObject private var authManager: AuthFlowManager
    private let dependencies: AppDependencies
    @StateObject private var vm: AuthViewModel
    @State private var showEmailSignIn = false
    
    /// Callback to switch to sign-up sheet (handled by parent)
    var onSwitchToSignUp: (() -> Void)?

    init(dependencies: AppDependencies, onSwitchToSignUp: (() -> Void)? = nil) {
        self.dependencies = dependencies
        self.onSwitchToSignUp = onSwitchToSignUp
        _vm = StateObject(wrappedValue: AuthViewModel(dependencies: dependencies))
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
        .sheet(isPresented: $showEmailSignIn) {
            SignInView(dependencies: dependencies)
                .presentationDetents([.large])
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
                Text("Welcome Back")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text("Sign in to continue your journey.")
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
            LoginButton(
                title: "Continue with Apple",
                icon: "apple.logo",
                style: .primary,
                isLoading: vm.isLoading
            ) {
                vm.signInWithApple()
            }

            // Sign in with email (secondary)
            LoginButton(
                title: "Continue with Email",
                icon: "envelope.fill",
                style: .secondary
            ) {
                showEmailSignIn = true
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Footer Section

    private var footerSection: some View {
        Button {
            onSwitchToSignUp?()
        } label: {
            (Text("Don't have an account? ")
                .foregroundStyle(Color(white: 0.5))
                .fontWeight(.medium) +
             Text("Sign up")
                .foregroundStyle(.white)
                .fontWeight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.system(size: 14))
        .buttonStyle(.plain)
    }
}

// MARK: - Login Button Component

private struct LoginButton: View {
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
            .tint(tintColor)                // primary: white, secondary: systemGray5
            .foregroundStyle(foreground26)  // primary: black, secondary: white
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

    // MARK: - Shared label (icon + text centered together)
    private var label: some View {
        ZStack {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                Text(title)
                    .font(.system(size: 16, weight: .medium))
            }
            .foregroundStyle(foregroundColor)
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
        case .primary:
            return .white
        case .secondary:
            return Color(.systemGray5)
        }
    }

    // iOS 26+ foreground for label
    private var foreground26: Color {
        switch style {
        case .primary:
            return .black
        case .secondary:
            return .white
        }
    }

    // Pre-iOS 26 label color (used in custom style)
    private var foregroundColor: Color {
        switch style {
        case .primary:
            return .black
        case .secondary:
            return .white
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
    return AuthLoginView(dependencies: deps)
        .environmentObject(AuthFlowManager.shared)
        .withAppDependencies(deps)
}
