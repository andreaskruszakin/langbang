import SwiftUI

/// Profile creation step 2: Username input.
struct UsernameInputView: View {
    @EnvironmentObject private var authManager: AuthFlowManager
    private let dependencies: AppDependencies
    @StateObject private var vm: AuthViewModel
    @FocusState private var isFocused: Bool

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        _vm = StateObject(wrappedValue: AuthViewModel(dependencies: dependencies))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 40) {
                AuthHeader(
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
            isFocused = true 
            if vm.username.isEmpty {
                vm.username = "Visionary" + String(Int.random(in: 1000...9999))
            }
        }
    }

    // MARK: - Form

    private var formSection: some View {
        VStack(spacing: 16) {
            AuthTextField(
                placeholder: "Your Username",
                text: $vm.username,
                isFocused: $isFocused
            )

            if let error = vm.errorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
    }

    // MARK: - Continue Button

    private var continueButton: some View {
        VStack(spacing: 0) {
            PrimaryButton(
                title: "Continue",
                isLoading: vm.isLoading,
                isDisabled: !vm.isUsernameValid
            ) {
                vm.createProfile()
            }
        }
        .padding(.horizontal, AuthStyles.horizontalPadding)
        .padding(.bottom, 8)
        .background(Color.black)
    }
}

#Preview {
    let deps = AppDependencies()
    return UsernameInputView(dependencies: deps)
        .environmentObject(AuthFlowManager.shared)
        .withAppDependencies(deps)
}
