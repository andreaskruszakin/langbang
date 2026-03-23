import SwiftUI
import Observation

/// Initial sign-up screen with email/password and Apple sign-in options.
struct AuthSignupOptionsView: View {
   @Bindable var viewModel: AuthViewModel
   @State private var showSignIn: Bool = false
   @SwiftUI.FocusState private var isEmailFocused: Bool
   @SwiftUI.FocusState private var isPasswordFocused: Bool
   private let progress: CGFloat?
   private let onBack: (() -> Void)?

   private var isEmbeddedInOnboarding: Bool {
       progress != nil
   }

   init(viewModel: AuthViewModel, progress: CGFloat? = nil, onBack: (() -> Void)? = nil) {
       self.viewModel = viewModel
       self.progress = progress
       self.onBack = onBack
   }

   var body: some View {
       ZStack(alignment: .top) {
           if isEmbeddedInOnboarding {
               embeddedSignupContent
           } else {
               standaloneSignupContent
           }

           if let progress {
               OnboardingQuestionTopBar(
                   progress: progress,
                   showsBackButton: onBack != nil,
                   onBack: { onBack?() }
               )
               .padding(.horizontal, 14)
           }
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

   private var embeddedSignupContent: some View {
       ScrollView {
           VStack(spacing: 40) {
               CenteredHeader(
                   showAppTitle: false,
                   headline: "Let's create your account",
                   subtitle: "Join visionaries who make habits milestones"
               )

               formSection

               Spacer(minLength: 0)
           }
           .padding(.horizontal, AuthStyles.horizontalPadding)
           .padding(.top, 108)
           .frame(maxWidth: .infinity, alignment: .top)
       }
       .scrollIndicators(.hidden)
       .scrollDismissesKeyboard(.immediately)
       .contentShape(Rectangle())
       .onTapGesture {
           isEmailFocused = false
           isPasswordFocused = false
       }
       .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
       .authBackground()
   }

   private var standaloneSignupContent: some View {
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
           .scrollIndicators(.hidden)
           .scrollDismissesKeyboard(.immediately)
           .contentShape(Rectangle())
           .onTapGesture {
               isEmailFocused = false
               isPasswordFocused = false
           }
           .authBackground()
           .navigationTitle("TUNNELVISION")
           .navigationBarTitleDisplayMode(.inline)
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
                       textContentType: .emailAddress,
                       isFocused: $isEmailFocused,
                       submitLabel: .next,
                       onSubmit: {
                           isEmailFocused = false
                           isPasswordFocused = true
                       }
                   )

                   StyledSecureField(
                       placeholder: "Your Password",
                       text: $viewModel.password,
                       textContentType: .newPassword,
                       isFocused: $isPasswordFocused,
                       submitLabel: .go,
                       onSubmit: {
                           if viewModel.canCreateAccount {
                               viewModel.createAccount()
                           }
                       }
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
       .toolbar {
           ToolbarItemGroup(placement: .keyboard) {
               Spacer()
               Button("Done") {
                   isEmailFocused = false
                   isPasswordFocused = false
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
