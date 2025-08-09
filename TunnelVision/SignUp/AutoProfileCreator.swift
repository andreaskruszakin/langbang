import SwiftUI

struct AutoProfileCreator: View {
    @ObservedObject private var supabaseManager = SupabaseManager.shared
    @State private var isCreatingProfile = false
    @State private var errorMessage: String?
    
    var onProfileCreated: () -> Void
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack {
                if isCreatingProfile {
                    // Loading indicator
                    VStack(spacing: 24) {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .scaleEffect(1.5)
                        
                        Text("Setting up your account...")
                            .font(.headline)
                            .foregroundColor(.white)
                    }
                } else if let error = errorMessage {
                    // Error display
                    VStack(spacing: 20) {
                        Image(systemName: "exclamationmark.circle")
                            .font(.system(size: 50))
                            .foregroundColor(.red)
                        
                        Text("Account Setup Failed")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                        
                        Text(error)
                            .font(.body)
                            .foregroundColor(.gray)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                        
                        Button(action: {
                            createProfile()
                        }) {
                            Text("Try Again")
                                .font(.headline)
                                .foregroundColor(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(Color.white)
                                .cornerRadius(16)
                                .padding(.horizontal, 32)
                        }
                        .padding(.top, 16)
                    }
                }
            }
        }
        .onAppear {
            createProfile()
        }
    }
    
    private func createProfile() {
        guard let user = supabaseManager.currentUser else { return }
        
        isCreatingProfile = true
        
        // Generate a random username based on user ID
        let userId = user.id.description
        let username = "user_\(userId.prefix(8))"
        
        // Auto-generate a display name from the phone number
        let displayName = user.phone?.components(separatedBy: CharacterSet.decimalDigits.inverted).joined() ?? "User"
        
        supabaseManager.createUserProfile(username: username, displayName: displayName) { success, error in
            isCreatingProfile = false
            
            if success {
                onProfileCreated()
            } else {
                errorMessage = error
            }
        }
    }
}

struct AutoProfileCreator_Previews: PreviewProvider {
    static var previews: some View {
        AutoProfileCreator(onProfileCreated: {})
    }
} 