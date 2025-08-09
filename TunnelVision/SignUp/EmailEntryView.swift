import SwiftUI
import UIKit // For keyboard handling
import AuthenticationServices // Added for auth-related functionality

struct EmailEntryView: View {
    @Environment(\.presentationMode) var presentationMode
    @EnvironmentObject private var authManager: AuthFlowManager
    @State private var email = ""
    @State private var isSubmitting = false
    @State private var showError = false
    @State private var errorMessage = ""
    @FocusState private var isEmailFieldFocused: Bool
    @State private var showCursor = false
    
    // Reference to Supabase manager
    @ObservedObject private var supabaseManager = SupabaseManager.shared
    
    // Email validation
    private var isValidEmail: Bool {
        let emailRegEx = "[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,64}"
        let emailPred = NSPredicate(format:"SELF MATCHES %@", emailRegEx)
        return emailPred.evaluate(with: email) && email.count > 5
    }
    
    private func hideKeyboard() {
        #if canImport(UIKit)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }
    
    private func startCursorBlink() {
        showCursor = true
    }
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header
                HStack {
                    Button(action: {
                        // Go back to login options
                        authManager.currentState = .login
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.title2)
                            .foregroundColor(.white)
                            .padding()
                    }
                    
                    Spacer()
                    
                    Text("TUNNELVISION")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    // Empty spacer for visual balance
                    Image(systemName: "chevron.left")
                        .font(.title2)
                        .foregroundColor(.clear)
                        .padding()
                }
                
                Spacer().frame(height: 50)
                
                // Title
                Text("Enter your email")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 20)
                
                // Subtitle
                Text("We'll send you a verification code")
                    .font(.system(size: 16))
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 40)
                
                // Email input field
                ZStack(alignment: .center) {
                    if email.isEmpty {
                        Text("Email address")
                            .font(.system(size: 24, weight: .medium))
                            .multilineTextAlignment(.center)
                            .foregroundColor(Color(red: 0.34, green: 0.34, blue: 0.34))
                    }
                    
                    HStack(spacing: 0) {
                        Text(email)
                            .font(.system(size: 24, weight: .medium))
                            .foregroundColor(.white)
                        
                        if isEmailFieldFocused {
                            Rectangle()
                                .fill(Color.white)
                                .frame(width: 2, height: 24)
                                .opacity(showCursor ? 1 : 0)
                                .animation(Animation.easeInOut(duration: 0.6).repeatForever(), value: showCursor)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    
                    TextField("", text: $email)
                        .keyboardType(.emailAddress)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                        .font(.system(size: 24))
                        .foregroundColor(.clear)
                        .focused($isEmailFieldFocused)
                        .opacity(0)
                        .multilineTextAlignment(.center)
                        .submitLabel(.continue)
                        .onSubmit {
                            if isValidEmail {
                                sendOTP()
                            }
                        }
                }
                
                // Error message if any
                if showError {
                    Text(errorMessage)
                        .foregroundColor(.red)
                        .font(.system(size: 14))
                        .padding(.top, 16)
                }
                
                Spacer()
                
                // Continue button
                Button(action: {
                    hideKeyboard()
                    sendOTP()
                }) {
                    if isSubmitting {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .black))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color.white)
                            .cornerRadius(16)
                    } else {
                        Text("Continue")
                            .font(.headline)
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                RoundedRectangle(cornerRadius: 16)
                                    .fill(!isValidEmail ? Color.gray.opacity(0.3) : Color.white)
                            )
                    }
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 20)
                .disabled(!isValidEmail || isSubmitting)
            }
            .padding(.bottom, 20)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                isEmailFieldFocused = true
                startCursorBlink()
            }
        }
        .onTapGesture {
            isEmailFieldFocused = true
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Continue") {
                    if isValidEmail {
                        sendOTP()
                    }
                }
                .foregroundColor(isValidEmail ? .white : .gray)
                .disabled(!isValidEmail)
            }
        }
    }
    
    private func sendOTP() {
        if !isValidEmail {
            showError = true
            errorMessage = "Please enter a valid email address"
            return
        }
        
        isSubmitting = true
        showError = false
        
        Task {
            do {
                // Send OTP to email (not a magic link)
                try await supabaseManager.client.auth.signInWithOTP(
                    email: email
                )
                
                await MainActor.run {
                    isSubmitting = false
                    // Update auth manager with the email and move to verification view
                    authManager.startEmailFlow(email: email)
                }
            } catch {
                await MainActor.run {
                    isSubmitting = false
                    showError = true
                    errorMessage = "Failed to send verification code: \(error.localizedDescription)"
                }
            }
        }
    }
}

struct EmailEntryView_Previews: PreviewProvider {
    static var previews: some View {
        EmailEntryView()
            .environmentObject(AuthFlowManager.shared)
    }
} 
 