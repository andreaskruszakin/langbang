import SwiftUI
import Observation

/// Initial sign-up screen with email/password and Apple sign-in options.
struct AuthSignupOptionsView: View {
   @Environment(\.dismiss) private var dismiss
   @Environment(AuthFlowManager.self) private var authManager
   @Bindable var viewModel: AuthViewModel
   @State private var showSignIn: Bool = false

   init(viewModel: AuthViewModel) {
       self.viewModel = viewModel
   }

   var body: some View {
       NavigationStack {
           ScrollView {
               VStack(spacing: 40) {
                   CenteredHeader(
                       showAppTitle: false,
                       headline: "Let's create your account",
                       subtitle: "Join visionaries who make habits milestones"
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
       }
       .alert("Couldn't Sign Up", isPresented: .init(
           get: { viewModel.errorMessage != nil },
           set: { if !$0 { viewModel.errorMessage = nil } }
       )) {
           Button("OK") { viewModel.errorMessage = nil }
       } message: {
           Text(viewModel.errorMessage ?? "")
       }
       .sheet(isPresented: $showSignIn) {
           AuthSignInView(viewModel: viewModel)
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
                       textContentType: .newPassword
                   )
               }

               ActionButton(
                   title: "Create account",
                   isLoading: viewModel.isLoading,
                   isDisabled: !viewModel.canCreateAccount
               ) {
                   viewModel.createAccount()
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

               Button { showSignIn = true } label: {
                   Text("Already have an account?")
                       .font(AuthStyles.bodyFont)
                       .foregroundStyle(.gray)
               }
           }
       }
   }
}

#Preview {
   let factory = MockAppContainer()
       let viewModel = factory.auth.makeAuthViewModel()
   
   AuthSignupOptionsView(viewModel: viewModel)
       .withAppContainer(factory)
}
