import SwiftUI

struct AuthFlowContainerView: View {
    @ObservedObject private var authManager = AuthFlowManager.shared
    @ObservedObject private var supabaseManager = SupabaseManager.shared
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            // Content based on current auth state
            switch authManager.currentState {
            case .login:
                LoginOptionsView()
                    .environmentObject(authManager)
                    .transition(.opacity)
                    .onAppear {
                        print("📱 AuthFlowContainerView: Showing LoginOptionsView")
                    }
                
            case .emailEntry:
                EmailEntryView()
                    .environmentObject(authManager)
                    .transition(.opacity)
                    .onAppear {
                        print("📱 AuthFlowContainerView: Showing EmailEntryView")
                    }
                
            case .verification:
                if let email = authManager.email {
                    VerificationView(emailAddress: email)
                        .environmentObject(authManager)
                        .transition(.opacity)
                        .onAppear {
                            print("📱 AuthFlowContainerView: Showing VerificationView for email")
                        }
                } else {
                    // Fallback if we somehow got to verification without contact info
                    Text("Verification Error")
                        .foregroundColor(.white)
                        .onAppear {
                            print("⚠️ AuthFlowContainerView: Verification error - no contact info")
                            authManager.reset()
                        }
                }
                
            case .profileName:
                NameInputView()
                .environmentObject(authManager)
                .transition(.opacity)
                .onAppear {
                    print("📱 AuthFlowContainerView: Showing NameInputView")
                }
                
            case .profileUsername:
                if let displayName = authManager.displayName {
                    UsernameInputView(displayName: displayName)
                        .environmentObject(authManager)
                        .transition(.opacity)
                        .onAppear {
                            print("📱 AuthFlowContainerView: Showing UsernameInputView")
                        }
                } else {
                    // Fallback if we somehow got to username without a display name
                    Text("Error: Missing Display Name")
                        .foregroundColor(.white)
                        .onAppear {
                            print("⚠️ AuthFlowContainerView: Username error - no display name")
                            authManager.currentState = .profileName
                        }
                }
                
            case .profileAddFriends:
                AddFriendsView()
                    .environmentObject(authManager)
                    .transition(.opacity)
                    .onAppear {
                        print("📱 AuthFlowContainerView: Showing AddFriendsView")
                    }
                
            case .complete:
                // This is just a transition state - TunnelVisionApp will handle navigation
                // to the main app when authentication is complete
                Color.clear.onAppear {
                    print("📱 AuthFlowContainerView: Auth flow complete")
                    // No-op - the TunnelVisionApp will respond to the authenticated state
                }
            }
        }
        .animation(.easeInOut, value: authManager.currentState)
    }
}

#Preview {
    AuthFlowContainerView()
} 
