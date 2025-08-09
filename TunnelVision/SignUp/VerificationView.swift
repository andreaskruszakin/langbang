import SwiftUI
import Foundation // For NSError
import Supabase

struct VerificationView: View {
    @EnvironmentObject private var authManager: AuthFlowManager
    @State private var verificationCode = ""
    @State private var hasBeenSent = true // Default to true since we already sent the code before navigating here
    @State private var isVerifying = false
    @State private var errorMessage: String?
    @FocusState private var isInputFocused: Bool
    
    // Email address for verification
    var emailAddress: String
    
    // Reference to the Supabase manager
    @ObservedObject private var supabaseManager = SupabaseManager.shared
    
    // The maximum number of digits for the verification code
    private let codeLength = 6
    
    // Display contact information (masked for privacy)
    private var maskedContactInfo: String {
        // Mask email like a***@g****.com
        let parts = emailAddress.split(separator: "@")
        if parts.count == 2 {
            let username = String(parts[0])
            let domain = String(parts[1])
            
            let maskedUsername = username.count > 1 
                ? username.prefix(1) + String(repeating: "*", count: username.count - 1) 
                : username
            
            let domainParts = domain.split(separator: ".")
            
            // Simplify the complex expression by breaking it down
            let firstDomainPart = String(domainParts[0])
            let maskedFirstPart = firstDomainPart.prefix(1) + String(repeating: "*", count: firstDomainPart.count - 1)
            
            // Build the domain suffix (everything after the first dot)
            var domainSuffix = ""
            if domainParts.count > 1 {
                for i in 1..<domainParts.count {
                    if i > 1 {
                        domainSuffix += "."
                    }
                    domainSuffix += String(domainParts[i])
                }
            }
            
            // Combine all parts
            let maskedDomain = domainParts.count > 1 
                ? "\(maskedFirstPart).\(domainSuffix)"
                : domain
            
            return "\(maskedUsername)@\(maskedDomain)"
        }
        return emailAddress
    }
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // App title and back button
                HStack {
                    Button(action: {
                        // Go back to login options
                        authManager.reset()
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
                    
                    // Empty space for balance
                    Image(systemName: "chevron.left")
                        .font(.title2)
                        .foregroundColor(.clear)
                        .padding()
                }
                
                Spacer().frame(height: 30)
                
                // Verification title
                Text("Verify your email")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 20)
                
                // Subtitle with masked contact
                Text("Enter the 6-digit code sent to\n\(maskedContactInfo)")
                    .font(.system(size: 16))
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 40)
                
                // If code is being entered, show the large numbers
                if !verificationCode.isEmpty {
                    Text(verificationCode)
                        .font(.system(size: 50, weight: .bold))
                        .foregroundColor(.white)
                        .tracking(12) // Slightly reduced tracking to match screenshot
                        .padding(.bottom, 40)
                } else {
                    // Code indicator dots
                    HStack(spacing: 20) {
                        ForEach(0..<codeLength, id: \.self) { index in
                            Circle()
                                .fill(index < verificationCode.count ? Color.white : Color.gray.opacity(0.5))
                                .frame(width: 12, height: 12)
                        }
                    }
                    .padding(.bottom, 40)
                }
                
                // If we have digits, also show dots (below the digits)
                if !verificationCode.isEmpty {
                    // Code indicator dots
                    HStack(spacing: 20) {
                        ForEach(0..<codeLength, id: \.self) { index in
                            Circle()
                                .fill(index < verificationCode.count ? Color.white : Color.gray.opacity(0.5))
                                .frame(width: 12, height: 12)
                        }
                    }
                }
                
                // Error message if verification fails
                if let errorMessage = errorMessage {
                    Text(errorMessage)
                        .foregroundColor(.red)
                        .font(.system(size: 14))
                        .padding(.top, 20)
                }
                
                Spacer()
                
                // Resend code button
                Button(action: {
                    resendCode()
                }) {
                    if isVerifying {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                    } else {
                        Text("Resend Code")
                        .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                    .stroke(Color.gray.opacity(0.5), lineWidth: 1)
                        )
                    }
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 20)
                .disabled(isVerifying)
                
                // Hidden TextField for capturing input
                TextField("", text: $verificationCode)
                    .keyboardType(.numberPad)
                    .focused($isInputFocused)
                    .opacity(0)
                    .onChange(of: verificationCode) { oldValue, newValue in
                        // Only allow digits and limit length
                        let filtered = String(newValue.filter { $0.isNumber }.prefix(codeLength))
                        if filtered != newValue {
                            verificationCode = filtered
                        }
                        
                        // Auto-verify when code is fully entered
                        if filtered.count == codeLength && !isVerifying {
                            verifyCode()
                        }
                    }
            }
            .padding(.bottom, 20)
        }
        .onAppear {
            // Focus the hidden text field for immediate keyboard input
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                isInputFocused = true
            }
        }
        .onTapGesture {
            // Allow tapping anywhere to focus input
            isInputFocused = true
        }
    }
    
    private func resendCode() {
        isVerifying = true
        errorMessage = nil
        
        Task<Void, Never> {
            do {
                // Resend email OTP
                try await supabaseManager.client.auth.signInWithOTP(
                    email: emailAddress
                )
                
                await MainActor.run {
                    isVerifying = false
                    errorMessage = "Verification code resent to your email"
                }
            } catch {
                await MainActor.run {
                    isVerifying = false
                    errorMessage = "Error resending code: \(error.localizedDescription)"
                }
            }
        }
    }
    
    private func verifyCode() {
        isVerifying = true
        errorMessage = nil
        
        Task<Void, Never> {
            do {
                print("🔐 Verifying verification code: \(verificationCode)")
                
                print("📧 Verifying email OTP for: \(emailAddress)")
                // Verify email OTP
                let authResponse = try await supabaseManager.client.auth.verifyOTP(
                    email: emailAddress,
                    token: verificationCode,
                    type: .email
                )
                
                // Handle successful verification
                let user = authResponse.user
                print("✅ Code verified successfully for user: \(user.id)")
                
                // Ensure the user is set in Supabase Manager
                await MainActor.run {
                    supabaseManager.currentUser = user
                    supabaseManager.isAuthenticated = true
                    isVerifying = false
                    print("🔄 Passing verification to AuthFlowManager for user: \(user.id)")
                    // Let the AuthFlowManager determine what happens next
                    authManager.completeVerification(userId: user.id.description)
                }
            } catch {
                print("❌ Failed to verify code: \(error.localizedDescription)")
                await MainActor.run {
                    isVerifying = false
                    errorMessage = "Failed to verify code: \(error.localizedDescription)"
                    verificationCode = "" // Clear code on error
                }
            }
        }
    }
}

#Preview {
    VerificationView(emailAddress: "example@email.com")
        .environmentObject(AuthFlowManager.shared)
} 
