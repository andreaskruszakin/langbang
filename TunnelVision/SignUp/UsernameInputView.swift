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
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // App title
                Text("TUNNELVISION")
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                    .padding(.top, 50)
                
                Spacer().frame(height: 70)
                
                // Username heading
                Text("Next, create your username")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 60)
                
                // Username input field
                ZStack(alignment: .center) {
                    if username.isEmpty {
                        Text("Your username")
                            .font(.largeTitle.weight(.bold))
                            .multilineTextAlignment(.center)
                            .foregroundColor(Color(red: 0.34, green: 0.34, blue: 0.34))
                    }
                    
                    HStack(spacing: 0) {
                        Text(username)
                            .font(.largeTitle.weight(.bold))
                            .foregroundColor(.white)
                        
                        if isUsernameFieldFocused {
                            Rectangle()
                                .fill(Color.white)
                                .frame(width: 2, height: 42)
                                .opacity(showCursor ? 1 : 0)
                                .animation(Animation.easeInOut(duration: 0.6).repeatForever(), value: showCursor)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    
                    TextField("", text: $username)
                        .font(.largeTitle)
                        .foregroundColor(.clear)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                        .focused($isUsernameFieldFocused)
                        .opacity(0)
                        .multilineTextAlignment(.center)
                }
                
                // Error message
                if showError {
                    Text(errorMessage)
                        .font(.subheadline)
                        .foregroundColor(.red)
                        .padding(.top, 16)
                }
                
                // Helper text
                Text("Your username is unique.\nYou can always change it later.")
                    .font(.subheadline)
                    .foregroundColor(Color.gray)
                    .multilineTextAlignment(.center)
                    .padding(.top, 20)
                
                Spacer()
                
                // Continue button
                Button(action: {
                    createUserProfile()
                }) {
                    if isCreatingProfile {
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
                                .fill(username.isEmpty ? Color.gray.opacity(0.3) : Color.white)
                        )
                    }
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 20)
                .disabled(username.isEmpty || isCreatingProfile)
            }
            .padding(.bottom, 20)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                isUsernameFieldFocused = true
                startCursorBlink()
            }
        }
        .onTapGesture {
            isUsernameFieldFocused = true
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    hideKeyboard()
                }
                .foregroundColor(.white)
            }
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
                authManager.progressToAddFriends(username: username)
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
