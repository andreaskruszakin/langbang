import SwiftUI

/// Login screen with identical layout to AuthWelcomeView but login-specific text and actions.
struct AuthLoginView: View {
   @EnvironmentObject private var authManager: AuthFlowManager
   @Environment(\.appDependencies) private var dependencies
   @ObservedObject var viewModel: AuthViewModel
   @State private var showEmailSignIn = false
   
   /// Callback to switch to sign-up sheet (handled by parent)
   var onSwitchToSignUp: (() -> Void)?

   init(viewModel: AuthViewModel, onSwitchToSignUp: (() -> Void)? = nil) {
       self.viewModel = viewModel
       self.onSwitchToSignUp = onSwitchToSignUp
   }

   var body: some View {
       ZStack {
           // Semi-transparent black background
           Color.black.opacity(0.4)
               .ignoresSafeArea()

           VStack(spacing: 0) {
               // App icon + branding
               AuthBrandingHeader(
                   title: "Welcome Back",
                   subtitle: "Sign in to continue your journey."
               )
               .padding(.horizontal, 24)
               .padding(.top, 24)
               .padding(.bottom, 16)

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
           AuthSignInView(viewModel: viewModel)
               .presentationDetents([.large])
       }
   }

   // MARK: - Buttons Section

   private var buttonsSection: some View {
       VStack(spacing: 10) {
           // Continue with Apple (primary)
           AuthActionButton(
               title: "Continue with Apple",
               icon: "apple.logo",
               style: .primary,
               isLoading: viewModel.isLoading
           ) {
               viewModel.signInWithApple()
           }

           // Sign in with email (secondary)
           AuthActionButton(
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

// MARK: - Preview

#Preview {
   let deps = AppDependencies()
   let viewModel = AuthViewModel(dependencies: deps)
   return AuthLoginView(viewModel: viewModel)
       .withAppDependencies(deps)
}
