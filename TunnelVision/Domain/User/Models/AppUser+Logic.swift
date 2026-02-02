import Foundation

public extension AppUser {
    /// Pure logic to determine if a profile is considered "complete" for onboarding purposes.
    var isProfileComplete: Bool {
        let trimmedUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDisplayName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        
        let isDefaultUsername = trimmedUsername.lowercased().hasPrefix("user_")
        let isDefaultDisplay: Bool = {
            let lowered = trimmedDisplayName.lowercased()
            return lowered.isEmpty || lowered == "new user"
        }()
        
        return !trimmedUsername.isEmpty && 
               !trimmedDisplayName.isEmpty && 
               !isDefaultUsername && 
               !isDefaultDisplay
    }
}
