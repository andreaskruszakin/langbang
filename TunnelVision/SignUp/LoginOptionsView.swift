import SwiftUI

struct LoginOptionsView: View {
    @EnvironmentObject private var authManager: AuthFlowManager
    @State private var isAuthenticating = false
    @State private var errorMessage: String? = nil
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack {
                // App title
                Text("TUNNELVISION")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                    .padding(.top, 80)
                
                Spacer().frame(height: 60)
                
                // Welcome text
                Text("Welcome")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 8)
                
                Text("Sign in to continue")
                    .font(.system(size: 18))
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 60)
                
                // Error message if any
                if let errorMessage = errorMessage {
                    Text(errorMessage)
                        .font(.callout)
                        .foregroundColor(.red)
                        .padding(.bottom, 20)
                }
                
                // Login options
                VStack(spacing: 20) {
                    // Email login
                    Button(action: {
                        authManager.currentState = .emailEntry
                    }) {
                        HStack {
                            Image(systemName: "envelope.fill")
                                .foregroundColor(.white)
                                .frame(width: 24, height: 24)
                                .padding(.leading, 16)
                            
                            Text("Continue with Email")
                                .font(.headline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.trailing, 24)
                        }
                        .frame(height: 54)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(Color.white, lineWidth: 1)
                        )
                    }
                    
                    // Apple login
                    Button(action: {
                        signInWithApple()
                    }) {
                        HStack {
                            Image(systemName: "apple.logo")
                                .foregroundColor(.white)
                                .frame(width: 24, height: 24)
                                .padding(.leading, 16)
                            
                            if isAuthenticating {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                    .frame(maxWidth: .infinity, alignment: .center)
                                    .padding(.trailing, 24)
                            } else {
                                Text("Continue with Apple")
                                    .font(.headline)
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity, alignment: .center)
                                    .padding(.trailing, 24)
                            }
                        }
                        .frame(height: 54)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(Color.white, lineWidth: 1)
                        )
                    }
                    .disabled(isAuthenticating)
                }
                .padding(.horizontal, 28)
                
                Spacer()
                
                // Terms and privacy text
                Text("By continuing, you agree to TunnelVision's Terms of Service and Privacy Policy.")
                    .font(.caption)
                    .multilineTextAlignment(.center)
                    .foregroundColor(.gray)
                    .padding(.horizontal, 28)
                    .padding(.bottom, 28)
            }
        }
    }
    
    private func signInWithApple() {
        isAuthenticating = true
        errorMessage = nil
        
        // For now, we'll just simulate an Apple sign-in
        // In a real app, you'd implement Apple's Sign In flow
        SupabaseManager.shared.signInWithApple { success, error in
            isAuthenticating = false
            
            if success {
                print("✅ Signed in with Apple")
                // The normal auth flow will continue based on SupabaseManager.shared.$isAuthenticated
            } else {
                errorMessage = error ?? "Failed to sign in with Apple"
                print("❌ Failed to sign in with Apple: \(errorMessage ?? "unknown error")")
            }
        }
    }
}

#Preview {
    LoginOptionsView()
        .environmentObject(AuthFlowManager.shared)
} 