import SwiftUI

/// Profile creation step 1: Name input.
struct NameInputView: View {
    @EnvironmentObject private var authManager: AuthFlowManager
    @StateObject private var vm = AuthViewModel()
    @FocusState private var isFocused: Bool

    var body: some View {
        ScrollView {
            VStack(spacing: 40) {
                AuthHeader(
                    headline: "What's your name?",
                    subtitle: "We'll use this for your profile."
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
        .onAppear { isFocused = true }
    }

    // MARK: - Form

    private var formSection: some View {
        VStack(spacing: 16) {
            AuthTextField(
                placeholder: "Your Name",
                text: $vm.name,
                autocapitalization: .words,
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
            AuthPrimaryButton(
                title: "Continue",
                isDisabled: !vm.isNameValid
            ) {
                vm.submitName()
            }
        }
        .padding(.horizontal, AuthStyles.horizontalPadding)
        .padding(.bottom, 8)
        .background(Color.black)
    }
}

#Preview {
    NameInputView()
        .environmentObject(AuthFlowManager.shared)
}

