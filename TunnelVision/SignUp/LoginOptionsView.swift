import SwiftUI

struct LoginOptionsView: View {
    @EnvironmentObject private var authManager: AuthFlowManager
    @State private var email: String = ""
    @State private var password: String = ""
    @State private var isAuthenticating = false
    @State private var showSignIn: Bool = false
    @State private var showAlert: Bool = false
    @State private var alertMessage: String = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 40.0) {
                Text("TUNNELVISION")
                    .font(.system(.title2, weight: .semibold))
                    .fixedSize()
                    .foregroundStyle(.primary)

                VStack(alignment: .leading, spacing: 16.0) {
                    Text("Let's create your account")
                        .font(.system(.title, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(.primary)
                    Text("Join visionaries who make habits milestones")
                        .font(.system(.body))
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(.gray)
                }

                VStack(spacing: 16.0) {
                    VStack(alignment: .leading, spacing: 24.0) {
                        VStack(alignment: .leading, spacing: 12.0) {
                            TextField(
                                "Email",
                                text: $email,
                                prompt: Text("Your Email").foregroundStyle(Color(red: 0.46382, green: 0.46429, blue: 0.47678))
                            )
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled(true)
                            .foregroundStyle(.white)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .frame(height: 53.0)
                            .clipShape(RoundedRectangle(cornerRadius: 16.0, style: .circular))
                            .overlay {
                                RoundedRectangle(cornerRadius: 16.0, style: .circular)
                                    .stroke(Color(red: 0.46382, green: 0.46429, blue: 0.47678))
                            }

                            SecureField(
                                "Password",
                                text: $password,
                                prompt: Text("Your Password").foregroundStyle(Color(red: 0.46382, green: 0.46429, blue: 0.47678))
                            )
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled(true)
                            .foregroundStyle(.white)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .frame(height: 53.0)
                            .clipShape(RoundedRectangle(cornerRadius: 16.0, style: .circular))
                            .overlay {
                                RoundedRectangle(cornerRadius: 16.0, style: .circular)
                                    .stroke(Color(red: 0.46382, green: 0.46429, blue: 0.47678))
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        Button(action: { createAccount() }) {
                            Text("Create account")
                                .font(.system(.body, weight: .medium))
                                .foregroundStyle(.black)
                                .padding(2.0)
                                .frame(maxWidth: .infinity)
                        }
                        .padding(12.0)
                        .frame(maxWidth: .infinity)
                        .background(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 64.0, style: .circular))
                        .disabled(isAuthenticating)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    HStack(spacing: 8.0) {
                        ZStack {}
                            .frame(maxWidth: .infinity, alignment: .top)
                            .frame(height: 1.0, alignment: .top)
                            .background(Color(red: 0.46382, green: 0.46429, blue: 0.47678))
                            .clipped()
                        Text("or")
                            .font(.system(.body))
                            .fixedSize()
                            .foregroundStyle(.white)
                        ZStack {}
                            .frame(maxWidth: .infinity, alignment: .top)
                            .frame(height: 1.0, alignment: .top)
                            .background(Color(red: 0.46382, green: 0.46429, blue: 0.47678))
                            .clipped()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .clipped()

                    VStack(spacing: 32.0) {
                        Button(action: { signInWithApple() }) {
                            HStack(spacing: 4.0) {
                                Image(systemName: "apple.logo")
                                    .font(.system(size: 17.0))
                                    .foregroundStyle(.white) // make logo white
                                    .frame(width: 20.0, height: 20.0)
                                Text("Sign Up With Apple")
                                    .font(.system(.body, weight: .medium))
                                    .foregroundStyle(.white)
                                    .padding(2.0)
                            }
                            .padding(12.0)
                            .frame(maxWidth: .infinity)
                            .background(Color(red: 0.14618, green: 0.14662, blue: 0.15795))
                            .clipShape(RoundedRectangle(cornerRadius: 64.0, style: .circular))
                        }

                        Button(action: { showSignIn = true }) {
                            Text("Already have an account?")
                                .font(.system(.body))
                                .foregroundStyle(.gray)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 16.0)
            .frame(maxWidth: .infinity, minHeight: 524.0, maxHeight: .infinity, alignment: .top)
        }
        .scrollDisabled(true)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
        .preferredColorScheme(.dark)
        .alert(isPresented: $showAlert) {
            Alert(title: Text("Couldn't Sign Up"), message: Text(alertMessage), dismissButton: .default(Text("OK")))
        }
        .sheet(isPresented: $showSignIn) {
            SignInView()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }

    private func createAccount() {
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPassword = password.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedEmail.isEmpty, isValidEmail(trimmedEmail) else {
            alertMessage = "Please enter a valid email address."
            showAlert = true
            return
        }

        guard !trimmedPassword.isEmpty, trimmedPassword.count >= 6 else {
            alertMessage = "Password must be at least 6 characters."
            showAlert = true
            return
        }

        isAuthenticating = true
        SupabaseManager.shared.signUp(email: trimmedEmail, password: trimmedPassword) { success, error in
            isAuthenticating = false
            if success {
                // AuthFlowManager will advance automatically via isAuthenticated sink
            } else {
                alertMessage = error ?? "Sign up failed. Please try again."
                showAlert = true
            }
        }
    }

    private func signInWithApple() {
        isAuthenticating = true
        SupabaseManager.shared.signInWithApple { success, error in
            isAuthenticating = false
            if !success {
                alertMessage = error ?? "Unable to sign up with Apple. Please try again."
                showAlert = true
            }
        }
    }
}

#Preview {
    LoginOptionsView()
        .environmentObject(AuthFlowManager.shared)
}

// MARK: - Validation
private func isValidEmail(_ email: String) -> Bool {
    // Simple but effective email pattern for UI validation
    let pattern = #"^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$"#
    return email.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
}
