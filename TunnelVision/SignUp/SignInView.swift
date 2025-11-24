import SwiftUI

struct SignInView: View {
    @EnvironmentObject private var authManager: AuthFlowManager
    @Environment(\.dismiss) private var dismiss
    @State private var email: String = ""
    @State private var password: String = ""
    @State private var isAuthenticating = false
    @State private var showForgot: Bool = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 40.0) {
                Text("TUNNELVISION")
                    .font(.system(.title2, weight: .semibold))
                    .fixedSize()
                    .foregroundStyle(.primary)

                VStack(spacing: 16.0) {
                    Text("Welcome Back")
                        .font(.system(.title, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(.primary)
                    Text("Let's sign you in Tunnelvision.")
                        .font(.system(.body))
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(.white)
                }

                VStack(spacing: 16.0) {
                    VStack(spacing: 24.0) {
                        VStack(alignment: .leading, spacing: 12.0) {
                            TextField(
                                "Email",
                                text: $email,
                                prompt: Text("Your Email")
                            )
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled(true)
                            .foregroundStyle(.white)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .frame(height: 53.0)
                            .clipShape(RoundedRectangle(cornerRadius: 12.0, style: .circular))
                            .overlay {
                                RoundedRectangle(cornerRadius: 12.0, style: .circular)
                                    .stroke(Color(red: 0.3536, green: 0.35394, blue: 0.36296), lineWidth: 2.0)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        VStack(alignment: .leading, spacing: 12.0) {
                            SecureField(
                                "Password",
                                text: $password,
                                prompt: Text("Your Password")
                            )
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled(true)
                            .foregroundStyle(.white)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .frame(height: 53.0)
                            .clipShape(RoundedRectangle(cornerRadius: 12.0, style: .circular))
                            .overlay {
                                RoundedRectangle(cornerRadius: 12.0, style: .circular)
                                    .stroke(Color(red: 0.3536, green: 0.35394, blue: 0.36296), lineWidth: 2.0)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        Button(action: { showForgot = true }) {
                            Text("Forgot password?")
                                .font(.system(.body, weight: .semibold))
                                .foregroundStyle(Color(red: 0.46382, green: 0.46429, blue: 0.47678))
                        }

                        if let errorMessage {
                            Text(errorMessage)
                                .font(.footnote)
                                .foregroundStyle(.red)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        Button(action: { signIn() }) {
                            HStack {
                                if isAuthenticating {
                                    ProgressView()
                                        .progressViewStyle(.circular)
                                        .tint(.black)
                                }
                                Text(isAuthenticating ? "Signing in…" : "Sign in")
                                    .font(.system(.body, weight: .medium))
                                    .foregroundStyle(.black)
                                    .padding(2.0)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .disabled(isAuthenticating)
                        .padding(12.0)
                        .frame(maxWidth: .infinity)
                        .background(.white.opacity(isAuthenticating ? 0.5 : 1))
                        .clipShape(RoundedRectangle(cornerRadius: 64.0, style: .circular))
                    }
                    .frame(maxWidth: .infinity)

                    HStack(spacing: 8.0) {
                        ZStack {}
                            .frame(maxWidth: .infinity, alignment: .top)
                            .frame(height: 1.0, alignment: .top)
                            .background(
                                .linearGradient(colors: [
                                    Color(red: 0.46371, green: 0.46431, blue: 0.478, opacity: 0.0),
                                    Color(red: 0.46274, green: 0.46275, blue: 0.47689)
                                ], startPoint: .top, endPoint: .bottom)
                            )
                            .clipped()
                        Text("or")
                            .font(.system(.body))
                            .fixedSize()
                            .foregroundStyle(.white)
                        ZStack {}
                            .frame(maxWidth: .infinity, alignment: .top)
                            .frame(height: 1.0, alignment: .top)
                            .background(
                                .linearGradient(colors: [
                                    Color(red: 0.46274, green: 0.46275, blue: 0.47689),
                                    Color(red: 0.46371, green: 0.46431, blue: 0.478, opacity: 0.0)
                                ], startPoint: .top, endPoint: .bottom)
                            )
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
                                Text("Continue With Apple")
                                    .font(.system(.body, weight: .medium))
                                    .foregroundStyle(.white)
                                    .padding(2.0)
                            }
                            .padding(12.0)
                            .frame(maxWidth: .infinity)
                            .background(Color(red: 0.14618, green: 0.14662, blue: 0.15795))
                            .clipShape(RoundedRectangle(cornerRadius: 64.0, style: .circular))
                        }

                        Button(action: { dismiss() }) {
                            Text("Don’t have an account?")
                                .font(.system(.body, weight: .semibold))
                                .foregroundStyle(Color(red: 0.46382, green: 0.46429, blue: 0.47678))
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 16.0)
            .frame(maxWidth: .infinity, minHeight: 581.0, maxHeight: .infinity, alignment: .top)
        }
        .scrollDisabled(true)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showForgot) {
            ForgotPasswordView()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }

    private func signIn() {
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedEmail.isEmpty else {
            errorMessage = "Email is required."
            return
        }
        guard !password.isEmpty else {
            errorMessage = "Password is required."
            return
        }
        errorMessage = nil
        isAuthenticating = true
        SupabaseManager.shared.signIn(email: trimmedEmail, password: password) { success, error in
            DispatchQueue.main.async {
                self.isAuthenticating = false
                if success {
                    self.errorMessage = nil
                } else {
                    self.errorMessage = error ?? "Invalid email or password."
                }
            }
        }
    }

    private func signInWithApple() {
        isAuthenticating = true
        SupabaseManager.shared.signInWithApple { success, error in
            isAuthenticating = false
            if !success {
                errorMessage = error ?? "Unable to sign in with Apple. Please try again."
            }
        }
    }
}

#Preview {
    SignInView()
        .environmentObject(AuthFlowManager.shared)
}
