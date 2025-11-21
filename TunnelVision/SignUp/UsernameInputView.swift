import SwiftUI

struct UsernameInputView: View {
    @EnvironmentObject private var authManager: AuthFlowManager
    @State private var username = ""
    @State private var showError = false
    @State private var errorMessage = ""
    @State private var isCreatingProfile = false
    @FocusState private var isUsernameFieldFocused: Bool
    @State private var showCursor = false
    
    // Reference to SupabaseManager
    @ObservedObject private var supabaseManager = SupabaseManager.shared
    
    // Data passed from previous view
    let displayName: String
    
    var body: some View {
        ScrollView {
            VStack(spacing: 40.0) {
                Text("TUNNELVISION")
                    .font(.system(.title2, weight: .semibold))
                    .fixedSize()
                    .foregroundStyle(.primary)
                
                VStack(spacing: 16.0) {
                    Text("What should we call you?")
                        .font(.system(.title, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(.primary)
                    Text("Choose a unique username for the community.")
                        .font(.system(.body))
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(.white)
                }
                
                VStack(spacing: 16.0) {
                    VStack(spacing: 24.0) {
                        VStack(alignment: .leading, spacing: 12.0) {
                            TextField(
                                "Username",
                                text: $username,
                                prompt: Text("Your Username")
                                    .foregroundStyle(Color(red: 0.46382, green: 0.46429, blue: 0.47678))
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
                            .focused($isUsernameFieldFocused)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        
                        if showError {
                            Text(errorMessage)
                                .font(.system(.footnote))
                                .foregroundStyle(.red)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 16.0)
            .frame(maxWidth: .infinity, minHeight: 231.0, maxHeight: .infinity, alignment: .top)
        }
        .scrollDisabled(true)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
        .preferredColorScheme(.dark)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                Button(action: { createUserProfile() }) {
                    Text("Continue")
                        .font(.system(.body, weight: .medium))
                        .foregroundStyle(.black)
                        .padding(2.0)
                        .frame(maxWidth: .infinity)
                }
                .padding(12.0)
                .frame(maxWidth: .infinity)
                .background(.white)
                .clipShape(RoundedRectangle(cornerRadius: 64.0, style: .circular))
                .disabled(isCreatingProfile || username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .background(.black)
        }
        .onAppear {
            isUsernameFieldFocused = true
            startCursorBlink()
        }
    }
    
    private func createUserProfile() {
        hideKeyboard()
        isCreatingProfile = true
        showError = false
        
        print("Creating user profile - Username: \(username), Display Name: \(displayName)")
        
        supabaseManager.createUserProfile(username: username, displayName: displayName) { success, error in
            isCreatingProfile = false
            
            if success {
                print("✅ Profile created successfully!")
                // Update state to move to add friends screen
                authManager.proceedToNotificationPermission(username: username)
            } else {
                print("❌ Failed to create profile: \(error ?? "Unknown error")")
                showError = true
                errorMessage = error ?? "Failed to create profile. Please try again."
            }
        }
    }
    
    private func startCursorBlink() {
        showCursor = true
    }
    
    private func hideKeyboard() {
        #if canImport(UIKit)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }
}

#Preview {
    UsernameInputView(displayName: "David")
        .environmentObject(AuthFlowManager.shared)
} 
