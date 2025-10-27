import SwiftUI
import Combine

// Define possible authentication flow states
public enum AuthState {
    case login         // Initial login options screen
    case emailEntry    // Enter email screen
    case verification  // Verification code entry with associated data
    case profileName   // Profile creation - name input
    case profileUsername // Profile creation - username input
    case profileAddFriends // Profile creation - add friends
    case complete      // Auth flow complete
    
    // Helper variables to determine the current state
    public var isVerification: Bool { return self == .verification }
    public var isProfileCreation: Bool { 
        return self == .profileName || self == .profileUsername || self == .profileAddFriends
    }
}

// Define the possible contact info types for verification
public enum ContactInfo {
    case email(String)
    
    public var value: String {
        switch self {
        case .email(let email): return email
        }
    }
    
    public var isEmail: Bool {
        return true
    }
}

// Define profile creation steps
public enum ProfileCreationStep {
    case name
    case username(displayName: String)
    case addFriends(profile: UserProfile)
}

public class AuthFlowManager: ObservableObject {
    // Singleton instance for global access
    public static let shared = AuthFlowManager()
    
    // Published state to drive UI
    @Published public var currentState: AuthState = .login {
        didSet {
            print("🔄 AuthFlowManager: State changed from \(oldValue) to \(currentState)")
        }
    }
    
    // Track authentication data throughout the flow
    @Published public var email: String?
    @Published public var userId: String?
    @Published public var displayName: String?
    @Published public var username: String?
    
    // Reference to Supabase manager
    private let supabaseManager = SupabaseManager.shared
    private var cancellables = Set<AnyCancellable>()
    
    private init() {
        print("🔍 AuthFlowManager: Initializing with state = \(currentState)")
        
        // Explicitly set initial state to login at startup
        currentState = .login
        
        // Listen to authentication state changes from SupabaseManager
        supabaseManager.$isAuthenticated
            .sink { [weak self] isAuthenticated in
                    guard let self = self else { return }

                    print("🔄 AuthFlowManager: isAuthenticated changed to \(isAuthenticated)")

                    if isAuthenticated {
                        self.checkUserProfileStatus()
                    } else {
                        // 🛑 Don't reset if we're already mid-profile flow or already completed
                        if self.currentState != .profileName &&
                           self.currentState != .profileUsername &&
                           self.currentState != .profileAddFriends &&
                           self.currentState != .complete {
                            print("🔁 Not authenticated — resetting to login")
                            self.currentState = .login
                        } else {
                            print("🔒 Still mid-auth flow — skipping reset")
                        }
                    }
                }
                .store(in: &cancellables)
    }
    
    // Start the email sign-in flow (no verification step)
    func startEmailFlow(email: String) {
        self.email = email
        currentState = .profileName
    }
    
    // Complete verification and determine next step
    func completeVerification(userId: String) {
        self.userId = userId
        print("AuthFlowManager: Completing verification for user ID: \(userId)")
        checkUserProfileStatus()
    }
    
    // Check if user has a profile and set state accordingly
    private func checkUserProfileStatus() {
        print("🔄 AuthFlowManager: Checking user profile status")
        
        guard let userId = supabaseManager.currentUser?.id.description else {
            // No user ID available, reset to login
            print("⚠️ AuthFlowManager: currentUser is nil, resetting to login state")
            currentState = .login
            return
        }
        
        print("AuthFlowManager: Checking profile status for user ID: \(userId)")
        
        // Use the existing check method from SupabaseManager
        supabaseManager.checkIfUserProfileExists(userId: userId) { [weak self] checkSuccess, message in
            guard let self = self else { return }
            
            print("AuthFlowManager: Profile check result - success: \(checkSuccess), message: \(message ?? "nil")")
            
            if checkSuccess {
                if message == "profile_needed" {
                    // User needs to create a profile, redirect to name input step
                    print("AuthFlowManager: User needs to create profile, setting state to profile creation")
                    self.currentState = .profileName
                } else {
                    // User already has a profile, complete the flow
                    print("AuthFlowManager: User has profile, setting state to complete")
                    self.currentState = .complete
                }
            } else {
                // Only reset to login if there was an actual error with the check
                print("AuthFlowManager: Error checking profile status: \(message ?? "unknown error"). Resetting to login state")
                self.currentState = .login
            }
        }
    }
    
    // Progress to username input with the provided display name
    func progressToUsername(displayName: String) {
        self.displayName = displayName
        currentState = .profileUsername
    }
    
    // Progress to add friends with the created username
    func progressToAddFriends(username: String) {
        self.username = username
        currentState = .profileAddFriends
    }
    
    // Complete the profile creation flow
    func completeProfileCreation() {
        currentState = .complete
    }
    
    // Reset the flow
    func reset() {
        currentState = .login
        email = nil
        userId = nil
        displayName = nil
        username = nil
    }
} 
