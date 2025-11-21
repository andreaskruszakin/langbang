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
                // Legacy state no longer used → jump to name step
                Color.clear.onAppear { authManager.currentState = .profileName }
                
            case .verification:
                // Legacy state no longer used → jump to name step
                Color.clear.onAppear { authManager.currentState = .profileName }
                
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
                
            case .profileNotifications:
                NotificationPermissionView()
                    .environmentObject(authManager)
                    .transition(.opacity)
                    .onAppear {
                        print("📱 AuthFlowContainerView: Showing NotificationPermissionView")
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
