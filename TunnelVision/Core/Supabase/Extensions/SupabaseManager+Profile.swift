import Foundation
import SwiftUI

/// Profile-related methods for SupabaseManager.
extension SupabaseManager {
    
    // MARK: - Profile Check
    
    /// Checks if a user's profile exists AND is complete.
    /// Returns "profile_needed" if incomplete or missing.
    func checkIfUserProfileExists(userId: String, completion: @escaping (Bool, String?) -> Void) {
        Task { [weak self] in
            guard let self else { return }
            
            do {
                #if DEBUG
                print("🔍 Checking profile for: \(userId)")
                #endif
                
                struct ProfileRow: Decodable {
                    let username: String?
                    let displayName: String?
                }
                
                let rows: [ProfileRow] = try await client.from("user_profiles")
                    .select("id, username, displayName")
                    .eq("id", value: userId)
                    .limit(1)
                    .execute()
                    .value
                
                await MainActor.run { [weak self] in
                    guard let row = rows.first else {
                        #if DEBUG
                        print("ℹ️ No profile data for: \(userId)")
                        #endif
                        self?.isLoading = false
                        completion(true, "profile_needed")
                        return
                    }
                    
                    let isComplete = self?.isProfileComplete(username: row.username, displayName: row.displayName) ?? false
                    
                    if isComplete {
                        #if DEBUG
                        print("✅ Profile complete for: \(userId)")
                        #endif
                        self?.fetchUserProfile()
                        completion(true, nil)
                    } else {
                        #if DEBUG
                        print("🧩 Profile incomplete")
                        #endif
                        self?.isLoading = false
                        completion(true, "profile_needed")
                    }
                }
            } catch {
                #if DEBUG
                print("❌ Profile check error: \(error.localizedDescription)")
                #endif
                await MainActor.run { [weak self] in
                    self?.isLoading = false
                    self?.error = error.localizedDescription
                    completion(false, error.localizedDescription)
                }
            }
        }
    }
    
    /// Determines if profile fields indicate a complete profile.
    private func isProfileComplete(username: String?, displayName: String?) -> Bool {
        let trimmedUsername = username?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let trimmedDisplayName = displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        
        let isDefaultUsername = trimmedUsername.lowercased().hasPrefix("user_")
        let isDefaultDisplay = trimmedDisplayName.isEmpty || trimmedDisplayName.lowercased() == "new user"
        
        return !trimmedUsername.isEmpty && !trimmedDisplayName.isEmpty && !isDefaultUsername && !isDefaultDisplay
    }
    
    // MARK: - Profile Creation
    
    /// Creates or updates a user profile after registration.
    func createUserProfile(username: String, displayName: String, completion: @escaping (Bool, String?) -> Void) {
        profileManager.checkUsernameAvailability(username) { [weak self] isAvailable, error in
            if let error { completion(false, error); return }
            if !isAvailable { completion(false, "Username already taken"); return }
            
            self?.isLoading = true
            Task { [weak self] in
                do {
                    let profile = try await self?.profileService.upsertProfile(username: username, displayName: displayName)
                    await MainActor.run { [weak self] in
                        if let profile {
                            self?.userProfile = profile
                            AvatarStore.shared.upsert(
                                userId: profile.id,
                                url: profile.profileImageUrl,
                                username: profile.username,
                                displayName: profile.displayName
                            )
                        }
                        self?.isLoading = false
                        if let username = profile?.username {
                            AuthFlowManager.shared.proceedToNotificationPermission(username: username)
                        }
                        completion(true, nil)
                    }
                } catch {
                    await MainActor.run { [weak self] in
                        self?.isLoading = false
                        self?.error = error.localizedDescription
                        completion(false, error.localizedDescription)
                    }
                }
            }
        }
    }
    
    // MARK: - Profile Fetching
    
    /// Fetches the current user's profile.
    func fetchUserProfile() {
        profileManager.fetchUserProfile()
    }
    
    // MARK: - Profile Updates
    
    /// Updates the user's display name.
    func updateDisplayName(_ newDisplayName: String, completion: @escaping (Bool, String?) -> Void) {
        profileManager.updateDisplayName(newDisplayName, completion: completion)
    }
    
    /// Updates the user's username after checking availability.
    func updateUsername(_ newUsername: String, completion: @escaping (Bool, String?) -> Void) {
        profileManager.updateUsername(newUsername, completion: completion)
    }
    
    /// Checks if a username is available.
    func checkUsernameAvailability(_ username: String, completion: @escaping (Bool, String?) -> Void) {
        profileManager.checkUsernameAvailability(username, completion: completion)
    }
    
    /// Updates both display name and username.
    func updateProfile(username: String, displayName: String, completion: @escaping (Bool, String?) -> Void) {
        profileManager.updateProfile(username: username, displayName: displayName, completion: completion)
    }
    
    // MARK: - Profile Image
    
    /// Uploads a profile image.
    func uploadProfileImage(_ image: UIImage, completion: @escaping (Bool, String?) -> Void) {
        profileManager.uploadProfileImage(image, completion: completion)
    }
    
    /// Updates the user's profile image URL.
    func updateProfileImageUrl(_ imageUrl: String, completion: @escaping (Bool, String?) -> Void) {
        profileManager.updateProfileImageUrl(imageUrl, completion: completion)
    }
    
    /// Updates whether habits are shown on public profile.
    func updateShowHabitsOnPublicProfile(_ show: Bool, completion: @escaping (Bool, String?) -> Void) {
        profileManager.updateShowHabitsOnPublicProfile(show, completion: completion)
    }
}
