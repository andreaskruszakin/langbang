import SwiftUI
import Observation

/// Profile creation step 2: Username input.
struct AuthUsernameInputView: View {
    @Environment(AuthFlowManager.self) private var authManager
    @Bindable var viewModel: AuthViewModel
    @SwiftUI.FocusState private var fieldFocused: Bool

    init(viewModel: AuthViewModel, progress: CGFloat? = nil) {
        self.viewModel = viewModel
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 40) {
                CenteredHeader(
                    headline: "What should we call you?",
                    subtitle: "Choose a unique username for the community."
                )

                formSection
            }
            .padding(.horizontal, AuthStyles.horizontalPadding)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .scrollDisabled(true)
        .authBackground()
        .safeAreaInset(edge: .bottom) {
            continueButton
        }
        .onAppear { 
            fieldFocused = true 
            if viewModel.username.isEmpty {
                viewModel.username = AuthConstants.defaultUsernamePrefix + String(Int.random(in: 1000...9999))
            }
        }
    }

    // MARK: - Form

    private var formSection: some View {
        VStack(spacing: 16) {
            StyledTextField(
                placeholder: "Your Username",
                text: $viewModel.username,
                isFocused: $fieldFocused
            )

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
    }

    // MARK: - Continue Button

    private var continueButton: some View {
        VStack(spacing: 0) {
            ActionButton(
                title: "Continue",
                isLoading: viewModel.isLoading,
                isDisabled: !viewModel.isUsernameValid
            ) {
                viewModel.createProfile()
            }
        }
        .padding(.horizontal, AuthStyles.horizontalPadding)
        .padding(.bottom, 8)
        .background(Color.black)
    }
}

#Preview {
    let factory = MockAppContainer()
    let viewModel = factory.auth.makeAuthViewModel()
    AuthUsernameInputView(viewModel: viewModel)
        .withAppContainer(factory)
}
