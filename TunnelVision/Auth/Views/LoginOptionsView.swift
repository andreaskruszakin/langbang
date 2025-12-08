import SwiftUI

/// Initial sign-up screen with email/password and Apple sign-in options.
struct LoginOptionsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var authManager: AuthFlowManager
    @StateObject private var vm = AuthViewModel()
    @State private var showSignIn: Bool = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 40) {
                    AuthHeader(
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
        .alert("Couldn't Sign Up", isPresented: .init(
            get: { vm.errorMessage != nil },
            set: { if !$0 { vm.errorMessage = nil } }
        )) {
            Button("OK") { vm.errorMessage = nil }
        } message: {
            Text(vm.errorMessage ?? "")
        }
        .sheet(isPresented: $showSignIn) {
            SignInView()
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
                        textContentType: .newPassword
                    )
                }

                AuthPrimaryButton(
                    title: "Create account",
                    isLoading: vm.isLoading,
                    isDisabled: !vm.canCreateAccount
                ) {
                    vm.createAccount()
                }
            }

            AuthDivider()

            VStack(spacing: 32) {
                AuthSecondaryButton(
                    title: "Sign Up With Apple",
                    systemImage: "apple.logo",
                    isLoading: vm.isLoading
                ) {
                    vm.signInWithApple()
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
    LoginOptionsView()
        .environmentObject(AuthFlowManager.shared)
}
