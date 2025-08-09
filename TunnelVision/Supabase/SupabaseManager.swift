import Foundation
import Supabase
import SwiftUI
import AuthenticationServices
import Auth
import PostgREST
import Realtime
import Storage
import Functions

public class SupabaseManager: ObservableObject {
    public static let shared = SupabaseManager()

    public let client: SupabaseClient
    
    // Published properties for UI updates
    @Published public var isAuthenticated = false
    @Published public var currentUser: User?
    @Published public var userProfile: UserProfile?
    @Published public var isLoading = false
    @Published public var error: String?
    @Published public var isInitialized = false // Track if initial auth check is complete
    
    private init() {
        print("🔍 SupabaseManager: Initializing")
        
        // Set loading state during initialization
        isLoading = true
        
        self.client = SupabaseClient(
            supabaseURL: URL(string: "https://yblncmeaawxbltadiaio.supabase.co")!,
            supabaseKey: "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InlibG5jbWVhYXd4Ymx0YWRpYWlvIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NDY4MDYyNDUsImV4cCI6MjA2MjM4MjI0NX0.Ne4qPhf0JWfRW6M_U3hT1nK7XRBXSoCYIjTQ6JcdCOg"
        )
        
        // Check for existing session on init
        Task { [weak self] in
            do {
                print("🔍 SupabaseManager: Checking for existing session")
                let session = try await self?.client.auth.session
                if let user = session?.user {
                    print("✅ SupabaseManager: Found existing session for user \(user.id)")
                    await self?.updateAuthState(user: user)
                } else {
                    print("❌ SupabaseManager: No user in existing session")
                    await self?.updateAuthState(user: nil)
                }
            } catch {
                // No active session
                print("❌ SupabaseManager: No active session found - \(error.localizedDescription)")
                await self?.updateAuthState(user: nil)
            }
            
            // Mark initialization as complete
            await MainActor.run {
                self?.isLoading = false
                self?.isInitialized = true
                print("✅ SupabaseManager: Initialization complete")
            }
        }
        
        // Start listening for auth changes
        setupAuthStateListener()
    }
    
    private func setupAuthStateListener() {
        Task { [weak self] in
            guard let self = self else { return }
            for await (event, session) in self.client.auth.authStateChanges {
                switch event {
                case .initialSession, .signedIn, .tokenRefreshed:
                    if let user = session?.user {
                        await self.updateAuthState(user: user)
                    }
                case .signedOut, .userDeleted:
                    await self.updateAuthState(user: nil)
                default:
                    break
                }
            }
        }
    }
    
    @MainActor
    private func updateAuthState(user: User?) {
        self.currentUser = user
        self.isAuthenticated = user != nil
        
        if user != nil {
            fetchUserProfile()
        } else {
            userProfile = nil
        }
    }
    
    // MARK: - User Profile
    
    /// Checks if user profile exists, if not marks completion for profile creation
    func checkIfUserProfileExists(userId: String, completion: @escaping (Bool, String?) -> Void) {
        Task { [weak self] in
            do {
                print("🔍 Checking if user profile exists for: \(userId)")
                
                guard let self = self else { return }
                
                // Get the response with a try that can throw errors - using the specific query format requested
                let response = try await self.client.from("user_profiles")
                    .select("id")  // We only need the ID to check existence
                    .eq("id", value: userId)
                    .limit(1)
                    .execute()
                
                // Debug the response
                print("Response status: \(response.status)")
                print("Response data length: \(response.data.count) bytes")
                
                await MainActor.run { [weak self] in
                    if response.status == 200 || response.status == 201 {
                        // Simply check if data is empty to determine if profile exists
                        let data = response.data
                        let profileExists = !data.isEmpty
                        
                        if profileExists {
                            do {
                                // Confirm if there's actually a result by parsing JSON
                                if let jsonObject = try JSONSerialization.jsonObject(with: data) as? [[String: Any]],
                                   !jsonObject.isEmpty {
                                    
                                    print("✅ Profile exists for user ID: \(userId)")
                                    
                                    // Fetch the full profile details for display, but consider profile complete
                                    self?.fetchUserProfile()
                                    completion(true, nil)  // Profile exists - success=true, no error
                                } else {
                                    // Parse succeeded but no profile found
                                    print("ℹ️ No profile found in parsed JSON")
                                    self?.isLoading = false
                                    completion(true, "profile_needed")
                                }
                            } catch {
                                // Error parsing JSON but data exists - err on the side of caution
                                print("⚠️ JSON parse error, but data exists, assuming no profile: \(error.localizedDescription)")
                                self?.isLoading = false
                                completion(true, "profile_needed")
                            }
                        } else {
                            // Empty data means no profile exists
                            print("ℹ️ No profile data found for user ID: \(userId)")
                            self?.isLoading = false
                            completion(true, "profile_needed")
                        }
                    } else {
                        // Non-200 status code
                        print("ℹ️ Error checking profile (status: \(response.status))")
                        self?.isLoading = false
                        completion(true, "profile_needed")
                    }
                }
            } catch {
                // Network error or other exception
                print("❌ Error checking profile: \(error.localizedDescription)")
                await MainActor.run { [weak self] in
                    self?.isLoading = false
                    self?.error = error.localizedDescription
                    completion(false, error.localizedDescription)
                }
            }
        }
    }
    
    /// Creates a user profile after registration
    func createUserProfile(username: String, displayName: String, completion: @escaping (Bool, String?) -> Void) {
        guard let userId = currentUser?.id.description else {
            error = "User not authenticated"
            completion(false, "User not authenticated")
            return
        }
        
        print("👤 Creating profile for user: \(userId)")
        isLoading = true
        
        // Check if username is available
        checkUsernameAvailability(username) { [weak self] isAvailable, error in
            if let error = error {
                print("❌ Username check error: \(error)")
                self?.isLoading = false
                self?.error = error
                completion(false, error)
                return
            }
            
            if !isAvailable {
                print("❌ Username taken: \(username)")
                self?.isLoading = false
                self?.error = "Username already taken"
                completion(false, "Username already taken")
                return
            }
            
            print("✅ Username available: \(username)")
            
            // Create the user profile
            let createdAt = Date()
            let profile = UserProfile(
                id: userId,
                username: username,
                displayName: displayName,
                profileImageUrl: nil,
                createdAt: createdAt,
                stats: UserStats(activeVisions: 0, identities: 0)
            )
            
            // Save to Supabase
            Task { [weak self] in
                do {
                    print("💾 Saving profile to database")
                    // Direct insert of the profile object without manual JSON conversion
                    try await self?.client.from("user_profiles")
                        .upsert(profile)
                        .execute()
                    
                    print("✅ Profile created successfully")
                    await MainActor.run { [weak self] in
                        self?.isLoading = false
                        self?.userProfile = profile
                        completion(true, nil)
                    }
                } catch {
                    print("❌ Failed to save profile: \(error.localizedDescription)")
                    await MainActor.run { [weak self] in
                        self?.isLoading = false
                        self?.error = error.localizedDescription
                        completion(false, error.localizedDescription)
                    }
                }
            }
        }
    }
    
    /// Check if username is available
    private func checkUsernameAvailability(_ username: String, completion: @escaping (Bool, String?) -> Void) {
        Task {
            do {
                print("🔍 Checking username availability: \(username)")
                
                // First, let's print the username we're checking to make sure it's correct
                print("📝 Checking username: '\(username)'")
                
                let response = try await client.from("user_profiles")
                    .select("username")
                    .eq("username", value: username)
                    .execute()
                
                // Print full response for debugging
                print("📊 Username check response: \(response)")
                print("📊 Response status: \(response.status)")
                print("📊 Response data length: \(response.data.count) bytes")
                
                // Try to parse the data for better diagnostics
                if !response.data.isEmpty {
                    do {
                        if let json = try JSONSerialization.jsonObject(with: response.data) as? [[String: Any]] {
                            print("📊 Parsed JSON: \(json)")
                            print("📊 JSON count: \(json.count) items")
                            
                            // If the array has items, the username exists
                            let isTaken = !json.isEmpty
                            
                            await MainActor.run {
                                if isTaken {
                                    print("❌ Username is taken - found \(json.count) matches")
                                    completion(false, nil)
                                } else {
                                    print("✅ Username is available - no matches in parsed JSON")
                                    completion(true, nil)
                                }
                            }
                        } else {
                            // Could not parse as expected array format
                            print("⚠️ Response data couldn't be parsed as [[String: Any]]")
                            
                            // Assume available if we can't parse properly
                            await MainActor.run {
                                print("✅ Username availability indeterminate, assuming available")
                                completion(true, nil)
                            }
                        }
                    } catch {
                        print("⚠️ Error parsing username check response: \(error.localizedDescription)")
                        
                        // Assume available if we can't parse
                        await MainActor.run {
                            print("✅ Username availability couldn't be determined, assuming available")
                            completion(true, nil)
                        }
                    }
                } else {
                    // Empty data means no matches, so username is available
                    await MainActor.run {
                        print("✅ Username is available - empty response data")
                        completion(true, nil)
                    }
                }
            } catch {
                print("❌ Network error checking username: \(error.localizedDescription)")
                await MainActor.run {
                    completion(false, "Network error: \(error.localizedDescription)")
                }
            }
        }
    }
    
    /// Fetches the user profile from Supabase
    func fetchUserProfile() {
        guard let userId = currentUser?.id.description else { return }
        
        print("🔍 Fetching profile for user: \(userId)")
        isLoading = true
        
        Task { [weak self] in
            do {
                guard let self = self else { return }
                
                let response = try await self.client.from("user_profiles")
                    .select()
                    .eq("id", value: userId)
                    .limit(1)
                    .execute()
                
                // For debugging - print the entire response
                print("Profile response: \(response)")
                print("Response type: \(type(of: response))")
                
                if response.status == 200 {
                    // Try to parse the response data
                    let data = response.data
                    if !data.isEmpty {
                        do {
                            // Try to decode the JSON data
                            if let jsonObject = try JSONSerialization.jsonObject(with: data) as? [[String: Any]],
                               let profileData = jsonObject.first {
                                
                                print("Parsed profile data: \(profileData)")
                                
                                // Extract profile fields with proper typing and fallbacks
                                let id = profileData["id"] as? String ?? userId
                                let username = profileData["username"] as? String ?? "user_\(userId.prefix(8))"
                                let displayName = profileData["displayName"] as? String ?? "User \(userId.prefix(5))"
                                let profileImageUrl = profileData["profile_image_url"] as? String
                                
                                // Parse date (or use current date as fallback)
                                var createdAt = Date()
                                if let createdAtString = profileData["created_at"] as? String {
                                    let dateFormatter = ISO8601DateFormatter()
                                    createdAt = dateFormatter.date(from: createdAtString) ?? Date()
                                }
                                
                                // Create stats (with defaults if missing)
                                let activeVisions = (profileData["active_visions"] as? Int) ?? 0
                                let identities = (profileData["identities"] as? Int) ?? 0
                                let stats = UserStats(activeVisions: activeVisions, identities: identities)
                                // First, capture all the values from the background thread
                                let safeId = id
                                let safeUsername = username
                                let safeDisplayName = displayName
                                let safeProfileImageUrl = profileImageUrl
                                let safeCreatedAt = createdAt
                                let safeStats = stats

                                // Then, switch to the main thread
                                await MainActor.run {
                                    // Create the UserProfile object on the main thread
                                    self.userProfile = UserProfile(
                                        id: safeId,
                                        username: safeUsername,
                                        displayName: safeDisplayName,
                                        profileImageUrl: safeProfileImageUrl,
                                        createdAt: safeCreatedAt,
                                        stats: safeStats
                                    )
                                    self.isLoading = false
                                }

                                print("✅ Profile successfully parsed")
                                await MainActor.run { [weak self] in
                                    self?.isLoading = false
                                    // The profile is already stored, no need to set it again
                                }
                            } else {
                                print("❌ Unable to parse profile JSON structure")
                                await MainActor.run { [weak self] in
                                    self?.isLoading = false
                                    self?.error = "Failed to parse profile data structure"
                                }
                            }
                        } catch {
                            print("❌ Error parsing profile JSON: \(error.localizedDescription)")
                            await MainActor.run { [weak self] in
                                self?.isLoading = false
                                self?.error = "Failed to parse profile data: \(error.localizedDescription)"
                            }
                        }
                    } else {
                        print("❌ No data in profile response")
                        await MainActor.run { [weak self] in
                            self?.isLoading = false
                            self?.error = "No profile data returned"
                        }
                    }
                } else {
                    print("❌ Profile not found (Status: \(response.status))")
                    await MainActor.run { [weak self] in
                        self?.isLoading = false
                        self?.error = "User profile not found"
                    }
                }
            } catch {
                print("❌ Error fetching profile: \(error.localizedDescription)")
                await MainActor.run { [weak self] in
                    self?.isLoading = false
                    self?.error = error.localizedDescription
                }
            }
        }
    }
    
    // MARK: - Profile Updates
    
    /// Updates the user's display name
    func updateDisplayName(_ newDisplayName: String, completion: @escaping (Bool, String?) -> Void) {
        guard let userId = currentUser?.id.description else {
            completion(false, "User not authenticated")
            return
        }
        
        guard !newDisplayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            completion(false, "Display name cannot be empty")
            return
        }
        
        print("🔄 Updating display name to: \(newDisplayName)")
        isLoading = true
        
        Task { [weak self] in
            do {
                guard let self = self else { return }
                
                let response = try await self.client.from("user_profiles")
                    .update(["displayName": newDisplayName])
                    .eq("id", value: userId)
                    .execute()
                
                await MainActor.run { [weak self] in
                    if response.status == 200 || response.status == 204 {
                        // Update local profile
                        if let currentProfile = self?.userProfile {
                            self?.userProfile = UserProfile(
                                id: currentProfile.id,
                                username: currentProfile.username,
                                displayName: newDisplayName,
                                profileImageUrl: currentProfile.profileImageUrl,
                                createdAt: currentProfile.createdAt,
                                stats: currentProfile.stats
                            )
                        }
                        self?.isLoading = false
                        print("✅ Display name updated successfully")
                        completion(true, nil)
                    } else {
                        self?.isLoading = false
                        let errorMsg = "Failed to update display name (Status: \(response.status))"
                        print("❌ \(errorMsg)")
                        completion(false, errorMsg)
                    }
                }
            } catch {
                print("❌ Error updating display name: \(error.localizedDescription)")
                await MainActor.run { [weak self] in
                    self?.isLoading = false
                    completion(false, error.localizedDescription)
                }
            }
        }
    }
    
    /// Updates the user's username after checking availability
    func updateUsername(_ newUsername: String, completion: @escaping (Bool, String?) -> Void) {
        guard let userId = currentUser?.id.description else {
            completion(false, "User not authenticated")
            return
        }
        
        guard !newUsername.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            completion(false, "Username cannot be empty")
            return
        }
        
        // First check if the new username is different from current
        if let currentProfile = userProfile, currentProfile.username == newUsername {
            completion(true, nil) // No change needed
            return
        }
        
        print("🔄 Updating username to: \(newUsername)")
        
        // Check username availability first
        checkUsernameAvailability(newUsername) { [weak self] isAvailable, error in
            if let error = error {
                completion(false, error)
                return
            }
            
            if !isAvailable {
                completion(false, "Username already taken")
                return
            }
            
            // Username is available, proceed with update
            self?.isLoading = true
            
            Task { [weak self] in
                do {
                    guard let self = self else { return }
                    
                    let response = try await self.client.from("user_profiles")
                        .update(["username": newUsername])
                        .eq("id", value: userId)
                        .execute()
                    
                    await MainActor.run { [weak self] in
                        if response.status == 200 || response.status == 204 {
                            // Update local profile
                            if let currentProfile = self?.userProfile {
                                self?.userProfile = UserProfile(
                                    id: currentProfile.id,
                                    username: newUsername,
                                    displayName: currentProfile.displayName,
                                    profileImageUrl: currentProfile.profileImageUrl,
                                    createdAt: currentProfile.createdAt,
                                    stats: currentProfile.stats
                                )
                            }
                            self?.isLoading = false
                            print("✅ Username updated successfully")
                            completion(true, nil)
                        } else {
                            self?.isLoading = false
                            let errorMsg = "Failed to update username (Status: \(response.status))"
                            print("❌ \(errorMsg)")
                            completion(false, errorMsg)
                        }
                    }
                } catch {
                    print("❌ Error updating username: \(error.localizedDescription)")
                    await MainActor.run { [weak self] in
                        self?.isLoading = false
                        completion(false, error.localizedDescription)
                    }
                }
            }
        }
    }
    
    /// Updates both display name and username in a single operation
    func updateProfile(username: String, displayName: String, completion: @escaping (Bool, String?) -> Void) {
        guard let userId = currentUser?.id.description else {
            completion(false, "User not authenticated")
            return
        }
        
        guard !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            completion(false, "Username and display name cannot be empty")
            return
        }
        
        // Check if username changed and needs validation
        let needsUsernameCheck = userProfile?.username != username
        
        if needsUsernameCheck {
            // Check username availability first
            checkUsernameAvailability(username) { [weak self] isAvailable, error in
                if let error = error {
                    completion(false, error)
                    return
                }
                
                if !isAvailable {
                    completion(false, "Username already taken")
                    return
                }
                
                // Username is available, proceed with update
                self?.performProfileUpdate(userId: userId, username: username, displayName: displayName, completion: completion)
            }
        } else {
            // Username unchanged, just update display name
            performProfileUpdate(userId: userId, username: username, displayName: displayName, completion: completion)
        }
    }
    
    /// Private helper method to perform the actual profile update
    private func performProfileUpdate(userId: String, username: String, displayName: String, completion: @escaping (Bool, String?) -> Void) {
        print("🔄 Updating profile - Username: \(username), Display Name: \(displayName)")
        isLoading = true
        
        Task { [weak self] in
            do {
                guard let self = self else { return }
                
                let response = try await self.client.from("user_profiles")
                    .update([
                        "username": username,
                        "displayName": displayName
                    ])
                    .eq("id", value: userId)
                    .execute()
                
                await MainActor.run { [weak self] in
                    if response.status == 200 || response.status == 204 {
                        // Update local profile
                        if let currentProfile = self?.userProfile {
                            self?.userProfile = UserProfile(
                                id: currentProfile.id,
                                username: username,
                                displayName: displayName,
                                profileImageUrl: currentProfile.profileImageUrl,
                                createdAt: currentProfile.createdAt,
                                stats: currentProfile.stats
                            )
                        }
                        self?.isLoading = false
                        print("✅ Profile updated successfully")
                        completion(true, nil)
                    } else {
                        self?.isLoading = false
                        let errorMsg = "Failed to update profile (Status: \(response.status))"
                        print("❌ \(errorMsg)")
                        completion(false, errorMsg)
                    }
                }
            } catch {
                print("❌ Error updating profile: \(error.localizedDescription)")
                await MainActor.run { [weak self] in
                    self?.isLoading = false
                    completion(false, error.localizedDescription)
                }
            }
        }
    }
    
    // MARK: - Profile Image Upload
    
    /// Uploads a profile image to Supabase Storage and updates the user's profile
    func uploadProfileImage(_ image: UIImage, completion: @escaping (Bool, String?) -> Void) {
        guard let userId = currentUser?.id.description else {
            completion(false, "User not authenticated")
            return
        }
        
        // Convert UIImage to compressed Data using our compression utility
        guard let imageData = image.compressedForProfile() else {
            completion(false, "Failed to process image")
            return
        }
        
        print("📸 Starting profile image upload for user: \(userId)")
        print("📸 Current user object: \(String(describing: currentUser))")
        print("📸 Compressed image data size: \(imageData.count) bytes")
        isLoading = true
        
        // Create a unique filename
        let uid = userId.lowercased()
        let fileName = "profile_\(uid)_\(Int(Date().timeIntervalSince1970)).jpg"
        let filePath = "\(uid)/\(fileName)"  
        print("🧠 DEBUG - Original userId: \(userId)")
        print("🧠 DEBUG - Lowercased uid: \(uid)")
        print("🧠 DEBUG - fileName: \(fileName)")
        print("🧠 DEBUG - filePath: \(filePath)")
        
        Task { [weak self] in
            do {
                guard let self = self else { return }
                
                print("🔄 Attempting to upload to bucket: 'profiles'")
                print("🔄 Upload path: \(filePath)")
                print("🔄 Content type: image/jpeg")
                print("🔄 Upsert: true")
                
                // Upload image to Supabase Storage
                print("🔄 Starting storage upload...")
                try await self.client.storage
                    .from("profiles")
                    .upload(
                        filePath,
                        data: imageData,
                        options: .init(
                            contentType: "image/jpeg",
                            upsert: true
                        )
                    )
                
                print("✅ Storage upload completed successfully!")
                
                // Get the public URL
                print("🔄 Getting public URL...")
                let imageUrl = try self.client.storage
                    .from("profiles")
                    .getPublicURL(path: filePath)
                
                print("✅ Public URL obtained: \(imageUrl)")
                
                // Update the user's profile with the new image URL
                print("🔄 Updating user profile in database...")
                print("🔄 Updating profile_image_url to: \(imageUrl.absoluteString)")
                let updateResponse = try await self.client.from("user_profiles")
                    .update(["profile_image_url": imageUrl.absoluteString])
                    .eq("id", value: userId)
                    .execute()
                
                print("✅ Database update response: \(updateResponse.status)")
                print("✅ Database update response data: \(String(data: updateResponse.data, encoding: .utf8) ?? "nil")")
                
                await MainActor.run { [weak self] in
                    // Update local profile
                    print("🔍 DEBUG: About to update local profile")
                    print("🔍 DEBUG: Current profile before update: \(String(describing: self?.userProfile))")
                    
                    if let currentProfile = self?.userProfile {
                        print("🔍 DEBUG: Current profile image URL: \(currentProfile.profileImageUrl ?? "nil")")
                        print("🔍 DEBUG: New image URL: \(imageUrl.absoluteString)")
                        
                        let updatedProfile = UserProfile(
                            id: currentProfile.id,
                            username: currentProfile.username,
                            displayName: currentProfile.displayName,
                            profileImageUrl: imageUrl.absoluteString,
                            createdAt: currentProfile.createdAt,
                            stats: currentProfile.stats
                        )
                        
                        print("🔍 DEBUG: About to set userProfile to new object")
                        self?.userProfile = updatedProfile
                        print("🔍 DEBUG: userProfile set complete")
                        print("🔍 DEBUG: New profile after update: \(String(describing: self?.userProfile))")
                        print("✅ Local profile updated with new image URL: \(imageUrl.absoluteString)")
                        
                        // Force objectWillChange to fire
                        print("🔍 DEBUG: Manually triggering objectWillChange")
                        self?.objectWillChange.send()
                    } else {
                        print("❌ Warning: currentProfile is nil, couldn't update local profile")
                    }
                    self?.isLoading = false
                    print("✅ Profile image upload process completed successfully")
                    completion(true, imageUrl.absoluteString)
                }
            } catch {
                print("❌ UPLOAD ERROR: \(error)")
                print("❌ Error type: \(type(of: error))")
                print("❌ Error localized description: \(error.localizedDescription)")
                
                // Try to get more specific error information
                if let supabaseError = error as? NSError {
                    print("❌ Error domain: \(supabaseError.domain)")
                    print("❌ Error code: \(supabaseError.code)")
                    print("❌ Error user info: \(supabaseError.userInfo)")
                }
                
                await MainActor.run { [weak self] in
                    self?.isLoading = false
                    completion(false, "Upload failed: \(error.localizedDescription)")
                }
            }
        }
    }
    
    /// Updates the user's profile image URL
    func updateProfileImageUrl(_ imageUrl: String, completion: @escaping (Bool, String?) -> Void) {
        guard let userId = currentUser?.id.description else {
            completion(false, "User not authenticated")
            return
        }
        
        print("🔄 Updating profile image URL: \(imageUrl)")
        isLoading = true
        
        Task { [weak self] in
            do {
                guard let self = self else { return }
                
                let response = try await self.client.from("user_profiles")
                    .update(["profile_image_url": imageUrl])
                    .eq("id", value: userId)
                    .execute()
                
                await MainActor.run { [weak self] in
                    if response.status == 200 || response.status == 204 {
                        // Update local profile
                        if let currentProfile = self?.userProfile {
                            self?.userProfile = UserProfile(
                                id: currentProfile.id,
                                username: currentProfile.username,
                                displayName: currentProfile.displayName,
                                profileImageUrl: imageUrl,
                                createdAt: currentProfile.createdAt,
                                stats: currentProfile.stats
                            )
                        }
                        self?.isLoading = false
                        print("✅ Profile image URL updated successfully")
                        completion(true, nil)
                    } else {
                        self?.isLoading = false
                        let errorMsg = "Failed to update profile image (Status: \(response.status))"
                        print("❌ \(errorMsg)")
                        completion(false, errorMsg)
                    }
                }
            } catch {
                print("❌ Error updating profile image URL: \(error.localizedDescription)")
                await MainActor.run { [weak self] in
                    self?.isLoading = false
                    completion(false, error.localizedDescription)
                }
            }
        }
    }
    
    /// Signs out the current user
    func signOut(completion: @escaping (Bool, String?) -> Void) {
        Task { [weak self] in
            do {
                print("🚪 Signing out user")
                try await self?.client.auth.signOut()
                
                print("✅ Sign out successful")
                await MainActor.run { [weak self] in
                    self?.currentUser = nil
                    self?.isAuthenticated = false
                    self?.userProfile = nil
                    completion(true, nil)
                }
            } catch {
                print("❌ Sign out failed: \(error.localizedDescription)")
                await MainActor.run { [weak self] in
                    self?.error = error.localizedDescription
                    completion(false, error.localizedDescription)
                }
            }
        }
    }
    
    // MARK: - Social Authentication
    
    /* Removing Google Sign-In per user request */
    
    /// Sign in with Apple (Note: In a real implementation, this would use Apple's OAuth flow)
    func signInWithApple(completion: @escaping (Bool, String?) -> Void) {
        Task { [weak self] in
            do {
                await MainActor.run { [weak self] in self?.isLoading = true }
                
                // In a real app, this would use Apple's Sign In flow
                // For now, just simulate the flow
                try await Task.sleep(nanoseconds: 1_000_000_000)
                
                // Mock successful sign-in
                let mockUserId = UUID()
                let mockUser = User(
                    id: mockUserId,
                    appMetadata: [:],
                    userMetadata: [:],
                    aud: "",
                    confirmationSentAt: nil,
                    email: "apple@example.com",
                    phone: nil,
                    createdAt: Date(),
                    emailConfirmedAt: nil,
                    phoneConfirmedAt: nil,
                    lastSignInAt: Date(),
                    role: nil,
                    updatedAt: Date()
                )
                
                await MainActor.run { [weak self] in
                    self?.currentUser = mockUser
                    self?.checkIfUserProfileExists(userId: mockUserId.description) { success, reason in
                        if success, reason == nil {
                            self?.isAuthenticated = true
                        }
                        completion(success, reason)
                    }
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
    
    // MARK: - Storage Test Method
    
    /// Test method to check storage permissions and path structure
    func testStorageUpload(completion: @escaping (Bool, String?) -> Void) {
        guard let userId = currentUser?.id.description else {
            completion(false, "User not authenticated")
            return
        }
        
        print("🧪 Testing storage upload for user: \(userId)")
        
        // Create simple test data
        let testData = "Hello from TunnelVision!".data(using: .utf8)!
        let uid = userId.lowercased()
        let testFileName = "test_\(uid).txt"
        let testFilePath = "\(uid)/\(testFileName)"  // Same structure as image upload
        
        print("🧪 Test file path: \(testFilePath)")
        print("🧪 Test data size: \(testData.count) bytes")
        
        Task {
            do {
                // Try to upload a simple text file
                print("🧪 Attempting test file upload...")
                try await self.client.storage
                    .from("profiles")
                    .upload(
                        testFilePath,
                        data: testData,
                        options: .init(
                            contentType: "text/plain",
                            upsert: true
                        )
                    )
                
                print("✅ Test upload successful!")
                
                // Try to get the public URL
                let publicUrl = try self.client.storage
                    .from("profiles")
                    .getPublicURL(path: testFilePath)
                
                print("✅ Test public URL: \(publicUrl)")
                
                await MainActor.run {
                    completion(true, "Test upload successful! URL: \(publicUrl)")
                }
            } catch {
                print("❌ Test upload failed: \(error)")
                print("❌ Error details: \(error.localizedDescription)")
                
                if let nsError = error as NSError? {
                    print("❌ Error domain: \(nsError.domain)")
                    print("❌ Error code: \(nsError.code)")
                    print("❌ Error userInfo: \(nsError.userInfo)")
                }
                
                await MainActor.run {
                    completion(false, "Test upload failed: \(error.localizedDescription)")
                }
            }
        }
    }
    
    // MARK: - Posts Management
    
    /// Model for posts matching Supabase table structure
    struct PostModel: Codable, Identifiable {
        var id: UUID?
        var user_id: UUID
        var vision_id: UUID
        var image_url_back: String
        var image_url_front: String
        var caption: String?
        var created_at: Date?
    }
    
    /// Model for likes/reactions on posts
    struct LikeModel: Codable, Identifiable {
        var id: UUID?
        var post_id: UUID
        var user_id: UUID
        var created_at: Date?
    }
    
    /// Model for comments on posts
    struct CommentModel: Codable, Identifiable {
        var id: UUID?
        var post_id: UUID
        var user_id: UUID
        var comment_text: String
        var created_at: Date?
        
        // Computed properties for display
        var displayName: String?
        var username: String?
        var profileImageUrl: String?
    }
    
    /// Model for like counts and user's like status
    struct PostLikeInfo {
        let likeCount: Int
        let isLikedByCurrentUser: Bool
    }
    
    /// Model for comment info
    struct PostCommentInfo {
        let commentCount: Int
        let recentComments: [CommentModel]
    }
    
    // MARK: - Like System
    
    /// Likes a post
    func likePost(postId: UUID, completion: @escaping (Bool, String?) -> Void) {
        guard let currentUserId = currentUser?.id else {
            completion(false, "User not authenticated")
            return
        }
        
        print("❤️ Liking post: \(postId)")
        
        Task { [weak self] in
            do {
                // Check if user has already liked this post
                let existingLikeResponse = try await self?.client.from("likes")
                    .select("id")
                    .eq("post_id", value: postId.uuidString)
                    .eq("user_id", value: currentUserId.uuidString)
                    .limit(1)
                    .execute()
                
                if let existingLikeResponse = existingLikeResponse, !existingLikeResponse.data.isEmpty {
                    print("⚠️ User has already liked this post")
                    completion(false, "You have already liked this post")
                    return
                }
                
                // Create new like
                let like = LikeModel(
                    post_id: postId,
                    user_id: currentUserId
                )
                
                let response = try await self?.client.from("likes")
                    .insert(like)
                    .execute()
                
                if let response = response, response.status == 201 || response.status == 200 {
                    print("✅ Post liked successfully")
                    completion(true, nil)
                } else {
                    print("❌ Failed to like post - Status: \(response?.status ?? -1)")
                    completion(false, "Failed to like post")
                }
            } catch {
                print("❌ Error liking post: \(error.localizedDescription)")
                completion(false, error.localizedDescription)
            }
        }
    }
    
    /// Unlikes a post
    func unlikePost(postId: UUID, completion: @escaping (Bool, String?) -> Void) {
        guard let currentUserId = currentUser?.id else {
            completion(false, "User not authenticated")
            return
        }
        
        print("💔 Unliking post: \(postId)")
        
        Task { [weak self] in
            do {
                let response = try await self?.client.from("likes")
                    .delete()
                    .eq("post_id", value: postId.uuidString)
                    .eq("user_id", value: currentUserId.uuidString)
                    .execute()
                
                if let response = response, response.status == 200 || response.status == 204 {
                    print("✅ Post unliked successfully")
                    completion(true, nil)
                } else {
                    print("❌ Failed to unlike post - Status: \(response?.status ?? -1)")
                    completion(false, "Failed to unlike post")
                }
            } catch {
                print("❌ Error unliking post: \(error.localizedDescription)")
                completion(false, error.localizedDescription)
            }
        }
    }
    
    /// Fetches like count and user's like status for a post
    func fetchPostLikeInfo(postId: UUID, completion: @escaping (PostLikeInfo?, String?) -> Void) {
        guard let currentUserId = currentUser?.id else {
            completion(nil, "User not authenticated")
            return
        }
        
        print("🔍 Fetching like info for post: \(postId)")
        
        Task { [weak self] in
            do {
                // Get total like count
                let countResponse = try await self?.client.from("likes")
                    .select("id", head: false, count: .exact)
                    .eq("post_id", value: postId.uuidString)
                    .execute()
                
                // Get user's like status
                let userLikeResponse = try await self?.client.from("likes")
                    .select("id")
                    .eq("post_id", value: postId.uuidString)
                    .eq("user_id", value: currentUserId.uuidString)
                    .limit(1)
                    .execute()
                
                let likeCount = countResponse?.count ?? 0
                let isLikedByUser = !(userLikeResponse?.data.isEmpty ?? true)
                
                let likeInfo = PostLikeInfo(
                    likeCount: likeCount,
                    isLikedByCurrentUser: isLikedByUser
                )
                
                print("✅ Like info fetched - Count: \(likeCount), User liked: \(isLikedByUser)")
                completion(likeInfo, nil)
                
            } catch {
                print("❌ Error fetching like info: \(error.localizedDescription)")
                completion(nil, error.localizedDescription)
            }
        }
    }
    
    /// Uploads both post images (back and front camera) to Supabase Storage and creates a post record
    func createPost(backImage: UIImage, frontImage: UIImage, visionId: UUID, caption: String?, completion: @escaping (Bool, String?) -> Void) {
        guard let userId = currentUser?.id else {
            completion(false, "User not authenticated")
            return
        }
        
        print("📝 Creating BeReal-style post for user: \(userId), vision: \(visionId)")
        isLoading = true
        
        Task { [weak self] in
            do {
                // Process both images using our compression utility
                guard let backImageData = ImageCompression.compressForUpload(
                    image: backImage,
                    targetSize: .medium,
                    quality: .medium
                ) else {
                    await MainActor.run {
                        self?.isLoading = false
                        completion(false, "Failed to process back camera image")
                    }
                    return
                }
                
                guard let frontImageData = ImageCompression.compressForUpload(
                    image: frontImage,
                    targetSize: .medium,
                    quality: .medium
                ) else {
                    await MainActor.run {
                        self?.isLoading = false
                        completion(false, "Failed to process front camera image")
                    }
                    return
                }
                
                // Generate unique post ID for consistent naming
                let postId = UUID().uuidString.lowercased()
                let userIdString = userId.uuidString.lowercased()
                
                let backFileName = "\(userIdString)/posts/\(postId)_back.jpg"
                let frontFileName = "\(userIdString)/posts/\(postId)_front.jpg"
                
                print("🔄 Uploading both images to storage bucket: 'posts'")
                print("🐛 DEBUG: Back image path = '\(backFileName)'")
                print("🐛 DEBUG: Front image path = '\(frontFileName)'")
                print("🐛 DEBUG: User ID = '\(userId)'")
                
                // Upload back camera image
                print("📸 Uploading back camera image...")
                do {
                    try await self?.client.storage
                        .from("posts")
                        .upload(path: backFileName, file: backImageData)
                    
                    print("✅ Back camera image uploaded successfully!")
                } catch {
                    print("❌ BACK IMAGE UPLOAD ERROR: \(error)")
                    throw error
                }
                
                // Upload front camera image
                print("📱 Uploading front camera image...")
                do {
                    try await self?.client.storage
                        .from("posts")
                        .upload(path: frontFileName, file: frontImageData)
                    
                    print("✅ Front camera image uploaded successfully!")
                } catch {
                    print("❌ FRONT IMAGE UPLOAD ERROR: \(error)")
                    // If front image fails, we should clean up the back image
                    // For now, we'll continue - in production you might want to delete the back image
                    throw error
                }
                
                // Get public URLs for both images
                let backImageUrl = try self?.client.storage
                    .from("posts")
                    .getPublicURL(path: backFileName)
                
                let frontImageUrl = try self?.client.storage
                    .from("posts")
                    .getPublicURL(path: frontFileName)
                
                guard let backImageUrlString = backImageUrl?.absoluteString,
                      let frontImageUrlString = frontImageUrl?.absoluteString else {
                    await MainActor.run {
                        self?.isLoading = false
                        completion(false, "Failed to get image URLs")
                    }
                    return
                }
                
                print("✅ Got back image URL: \(backImageUrlString)")
                print("✅ Got front image URL: \(frontImageUrlString)")
                
                // Create the post record with both images
                let post = PostModel(
                    user_id: userId,
                    vision_id: visionId,
                    image_url_back: backImageUrlString,
                    image_url_front: frontImageUrlString,
                    caption: caption
                )
                
                print("🔄 Creating post record in database")
                print("🐛 DEBUG: userId = \(userId)")
                print("🐛 DEBUG: visionId = \(visionId)")
                
                let response = try await self?.client.from("posts")
                    .insert(post)
                    .execute()
                
                await MainActor.run { [weak self] in
                    self?.isLoading = false
                    
                    if let response = response, response.status == 201 || response.status == 200 {
                        print("✅ BeReal-style post created successfully!")
                        completion(true, nil)
                    } else {
                        print("❌ Failed to create post record")
                        completion(false, "Failed to create post")
                    }
                }
                
            } catch {
                print("❌ Error creating BeReal-style post: \(error.localizedDescription)")
                await MainActor.run { [weak self] in
                    self?.isLoading = false
                    self?.error = error.localizedDescription
                    completion(false, error.localizedDescription)
                }
            }
        }
    }
    
    /// Fetches posts for the home feed (friends only + user's own posts)
    func fetchFriendsPosts(completion: @escaping ([PostModel]?, String?) -> Void) {
        guard let currentUserId = currentUser?.id else {
            completion(nil, "User not authenticated")
            return
        }
        
        print("🔍 Fetching friends' posts for user: \(currentUserId)")
        
        Task { [weak self] in
            do {
                // The RLS policy will automatically filter to show only:
                // 1. User's own posts
                // 2. Posts from accepted friends
                let response = try await self?.client.from("posts")
                    .select("""
                        id,
                        user_id,
                        vision_id,
                        image_url_back,
                        image_url_front,
                        caption,
                        created_at
                    """)
                    .order("created_at", ascending: false)
                    .limit(50)
                    .execute()
                
                print("🔍 Friends posts response status: \(response?.status ?? -1)")
                print("🔍 Friends posts response data size: \(response?.data.count ?? 0) bytes")
                
                if let response = response, response.status == 200 {
                    // Print raw response for debugging
                    if let rawString = String(data: response.data, encoding: .utf8) {
                        print("🔍 Raw friends posts data: \(rawString)")
                    }
                    
                    let decoder = JSONDecoder()
                    
                    // Use the same flexible date decoding strategy
                    decoder.dateDecodingStrategy = .custom { decoder in
                        let container = try decoder.singleValueContainer()
                        let dateString = try container.decode(String.self)
                        
                        // Try multiple date formats - Supabase specific format first
                        let formatters = [
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            ISO8601DateFormatter(),
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'Z'"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'+00:00'"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }()
                        ]
                        
                        for formatter in formatters {
                            if let iso8601Formatter = formatter as? ISO8601DateFormatter {
                                if let date = iso8601Formatter.date(from: dateString) {
                                    return date
                                }
                            } else if let dateFormatter = formatter as? DateFormatter {
                                if let date = dateFormatter.date(from: dateString) {
                                    return date
                                }
                            }
                        }
                        
                        // If all formatters fail, return current date as fallback
                        print("⚠️ Failed to parse date: \(dateString), using current date")
                        return Date()
                    }
                    
                    do {
                        let posts = try decoder.decode([PostModel].self, from: response.data)
                        print("✅ Successfully fetched \(posts.count) friends' posts")
                        for (index, post) in posts.enumerated() {
                            print("✅ Friends Post \(index + 1): ID=\(post.id?.uuidString ?? "nil"), User=\(post.user_id), Vision=\(post.vision_id)")
                        }
                        completion(posts, nil)
                    } catch {
                        print("❌ Error decoding friends posts: \(error)")
                        completion([], nil) // Return empty array instead of nil
                    }
                } else {
                    print("❌ Failed to fetch friends posts - Status: \(response?.status ?? -1)")
                    completion(nil, "Failed to fetch posts")
                }
            } catch {
                print("❌ Error fetching friends posts: \(error.localizedDescription)")
                completion(nil, error.localizedDescription)
            }
        }
    }
    
    /// Fetches ALL posts (for admin/debug purposes - bypasses friends filter)
    /// Note: This should only be used for admin interfaces or debugging
    func fetchAllPosts(completion: @escaping ([PostModel]?, String?) -> Void) {
        print("🔍 Fetching ALL posts (admin/debug mode)")
        
        Task { [weak self] in
            do {
                let response = try await self?.client.from("posts")
                    .select("""
                        id,
                        user_id,
                        vision_id,
                        image_url_back,
                        image_url_front,
                        caption,
                        created_at
                    """)
                    .order("created_at", ascending: false)
                    .limit(50)
                    .execute()
                
                print("🔍 All posts response status: \(response?.status ?? -1)")
                print("🔍 All posts response data size: \(response?.data.count ?? 0) bytes")
                
                if let response = response, response.status == 200 {
                    // Print raw response for debugging
                    if let rawString = String(data: response.data, encoding: .utf8) {
                        print("🔍 Raw all posts data: \(rawString)")
                    }
                    
                    let decoder = JSONDecoder()
                    
                    // Use the same flexible date decoding strategy
                    decoder.dateDecodingStrategy = .custom { decoder in
                        let container = try decoder.singleValueContainer()
                        let dateString = try container.decode(String.self)
                        
                        // Try multiple date formats - Supabase specific format first
                        let formatters = [
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            ISO8601DateFormatter(),
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'Z'"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'+00:00'"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }()
                        ]
                        
                        for formatter in formatters {
                            if let iso8601Formatter = formatter as? ISO8601DateFormatter {
                                if let date = iso8601Formatter.date(from: dateString) {
                                    return date
                                }
                            } else if let dateFormatter = formatter as? DateFormatter {
                                if let date = dateFormatter.date(from: dateString) {
                                    return date
                                }
                            }
                        }
                        
                        // If all formatters fail, return current date as fallback
                        print("⚠️ Failed to parse date: \(dateString), using current date")
                        return Date()
                    }
                    
                    do {
                        let posts = try decoder.decode([PostModel].self, from: response.data)
                        print("✅ Successfully fetched \(posts.count) total posts")
                        completion(posts, nil)
                    } catch {
                        print("❌ Error decoding all posts: \(error)")
                        completion([], nil) // Return empty array instead of nil
                    }
                } else {
                    print("❌ Failed to fetch all posts - Status: \(response?.status ?? -1)")
                    completion(nil, "Failed to fetch posts")
                }
            } catch {
                print("❌ Error fetching all posts: \(error.localizedDescription)")
                completion(nil, error.localizedDescription)
            }
        }
    }
    
    // MARK: - Today's Visions and Posts
    
    /// Fetches today's posts for a specific vision
    func fetchTodaysPosts(for visionId: UUID, completion: @escaping ([PostModel]?, String?) -> Void) {
        guard let userId = currentUser?.id else {
            completion(nil, "User not authenticated")
            return
        }
        
        let calendar = Calendar.current
        let today = Date()
        let startOfDay = calendar.startOfDay(for: today)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
        
        print("🔍 Fetching today's posts for vision: \(visionId)")
        
        Task { [weak self] in
            do {
                let response = try await self?.client.from("posts")
                    .select("""
                        id,
                        user_id,
                        vision_id,
                        image_url_back,
                        image_url_front,
                        caption,
                        created_at
                    """)
                    .eq("user_id", value: userId.uuidString)
                    .eq("vision_id", value: visionId.uuidString)
                    .gte("created_at", value: ISO8601DateFormatter().string(from: startOfDay))
                    .lt("created_at", value: ISO8601DateFormatter().string(from: endOfDay))
                    .order("created_at", ascending: false)
                    .execute()
                
                if let response = response, response.status == 200 {
                    let decoder = JSONDecoder()
                    
                    // Use the same flexible date decoding strategy
                    decoder.dateDecodingStrategy = .custom { decoder in
                        let container = try decoder.singleValueContainer()
                        let dateString = try container.decode(String.self)
                        
                        // Try multiple date formats - Supabase specific format first
                        let formatters = [
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            ISO8601DateFormatter(),
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'Z'"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'+00:00'"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }()
                        ]
                        
                        for formatter in formatters {
                            if let iso8601Formatter = formatter as? ISO8601DateFormatter {
                                if let date = iso8601Formatter.date(from: dateString) {
                                    return date
                                }
                            } else if let dateFormatter = formatter as? DateFormatter {
                                if let date = dateFormatter.date(from: dateString) {
                                    return date
                                }
                            }
                        }
                        
                        // If all formatters fail, return current date as fallback
                        print("⚠️ Failed to parse date: \(dateString), using current date")
                        return Date()
                    }
                    
                    do {
                        let posts = try decoder.decode([PostModel].self, from: response.data)
                        print("✅ Successfully fetched \(posts.count) today's posts for vision")
                        completion(posts, nil)
                    } catch {
                        print("❌ Error decoding today's posts: \(error)")
                        completion([], nil)
                    }
                } else {
                    print("❌ Failed to fetch today's posts - Status: \(response?.status ?? -1)")
                    completion(nil, "Failed to fetch today's posts")
                }
            } catch {
                print("❌ Error fetching today's posts: \(error.localizedDescription)")
                completion(nil, error.localizedDescription)
            }
        }
    }
    
    // MARK: - Friend System
    
    /// Model for friend requests
    struct FriendRequest: Codable, Identifiable {
        var id: UUID?
        var requester_id: UUID
        var addressee_id: UUID
        var status: String // "pending", "accepted", "declined"
        var created_at: Date?
    }
    
    /// Model for user search results
    struct UserSearchResult: Codable, Identifiable {
        var id: String
        var username: String
        var displayName: String
        var profile_image_url: String?
        
        var friendRequestStatus: FriendRequestStatus?
        
        enum FriendRequestStatus: Codable {
            case none
            case pending
            case accepted
            case sentRequest
        }
        
        enum CodingKeys: String, CodingKey {
            case id, username, displayName, profile_image_url
        }
        
        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            id = try container.decode(String.self, forKey: .id)
            username = try container.decode(String.self, forKey: .username)
            displayName = try container.decode(String.self, forKey: .displayName)
            profile_image_url = try container.decodeIfPresent(String.self, forKey: .profile_image_url)
            friendRequestStatus = .none // Default value, will be set later
        }
        
        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(id, forKey: .id)
            try container.encode(username, forKey: .username)
            try container.encode(displayName, forKey: .displayName)
            try container.encodeIfPresent(profile_image_url, forKey: .profile_image_url)
        }
    }
    
    /// Searches for users by username
    func searchUsers(query: String, completion: @escaping ([UserSearchResult]?, String?) -> Void) {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            completion([], nil)
            return
        }
        
        print("🔍 Searching for users with query: '\(query)'")
        print("🔍 Current user ID: \(currentUser?.id.description ?? "nil")")
        
        Task { [weak self] in
            do {
                let response = try await self?.client.from("user_profiles")
                    .select("id, username, displayName, profile_image_url")
                    .ilike("username", pattern: "%\(query)%")
                    .limit(20)
                    .execute()
                
                print("🔍 Search response status: \(response?.status ?? -1)")
                print("🔍 Search response data: \(String(data: response?.data ?? Data(), encoding: .utf8) ?? "nil")")
                
                if let response = response, response.status == 200 {
                    do {
                        let decoder = JSONDecoder()
                        var users = try decoder.decode([UserSearchResult].self, from: response.data)
                        
                        print("🔍 Total users found before filtering: \(users.count)")
                        for (index, user) in users.enumerated() {
                            print("🔍 User \(index + 1): ID=\(user.id), username=\(user.username), displayName=\(user.displayName)")
                        }
                        
                        // Filter out current user
                        if let currentUserId = self?.currentUser?.id.description {
                            let originalCount = users.count
                            users = users.filter { $0.id != currentUserId }
                            print("🔍 Filtered out current user (\(currentUserId)). Users after filtering: \(users.count) (was \(originalCount))")
                        }
                        
                        // Check friendship status for each user
                        if let currentUserId = self?.currentUser?.id {
                            for i in 0..<users.count {
                                let userId = users[i].id
                                
                                // Check if there's any friendship record with this user
                                let friendshipResponse = try await self?.client.from("friends")
                                    .select("status")
                                    .or("and(requester_id.eq.\(currentUserId.uuidString),addressee_id.eq.\(userId)),and(requester_id.eq.\(userId),addressee_id.eq.\(currentUserId.uuidString))")
                                    .execute()
                                
                                if let friendshipResponse = friendshipResponse,
                                   !friendshipResponse.data.isEmpty,
                                   let jsonArray = try? JSONSerialization.jsonObject(with: friendshipResponse.data) as? [[String: Any]],
                                   let friendship = jsonArray.first,
                                   let status = friendship["status"] as? String {
                                    
                                    switch status {
                                    case "pending":
                                        users[i].friendRequestStatus = .pending
                                    case "accepted":
                                        users[i].friendRequestStatus = .accepted
                                    default:
                                        users[i].friendRequestStatus = .none
                                    }
                                } else {
                                    users[i].friendRequestStatus = .none
                                }
                            }
                        }
                        
                        print("✅ Final search results: \(users.count) users matching '\(query)'")
                        completion(users, nil)
                    } catch {
                        print("❌ Error decoding search results: \(error)")
                        completion([], nil)
                    }
                } else {
                    print("❌ Failed to search users - Status: \(response?.status ?? -1)")
                    completion(nil, "Failed to search users")
                }
            } catch {
                print("❌ Error searching users: \(error.localizedDescription)")
                completion(nil, error.localizedDescription)
            }
        }
    }
    
    /// Sends a friend request
    func sendFriendRequest(to userId: String, completion: @escaping (Bool, String?) -> Void) {
        guard let currentUserId = currentUser?.id else {
            completion(false, "User not authenticated")
            return
        }
        
        guard let addresseeId = UUID(uuidString: userId) else {
            completion(false, "Invalid user ID")
            return
        }
        
        // Ensure lowercase UUIDs for database comparison
        let currentUserIdString = currentUserId.uuidString.lowercased()
        let addresseeIdString = addresseeId.uuidString.lowercased()
        
        print("📤 Sending friend request from \(currentUserIdString) to \(addresseeIdString)")
        
        Task { [weak self] in
            do {
                // Check if there's already a pending request or accepted friendship
                let existingRequest = try await self?.client.from("friends")
                    .select("id, status")
                    .or("and(requester_id.eq.\(currentUserIdString),addressee_id.eq.\(addresseeIdString)),and(requester_id.eq.\(addresseeIdString),addressee_id.eq.\(currentUserIdString))")
                    .execute()
                
                if let existingRequest = existingRequest, !existingRequest.data.isEmpty {
                    // Parse the existing friendship data
                    if let jsonArray = try? JSONSerialization.jsonObject(with: existingRequest.data) as? [[String: Any]],
                       let existingFriendship = jsonArray.first,
                       let status = existingFriendship["status"] as? String {
                        
                        switch status {
                        case "pending":
                            print("⚠️ Pending friend request already exists")
                            completion(false, "Friend request already exists")
                            return
                        case "accepted":
                            print("⚠️ Already friends")
                            completion(false, "You are already friends")
                            return
                        case "declined":
                            print("ℹ️ Previous request was declined, allowing new request")
                            // Continue to create new request - declined requests should allow retry
                            break
                        default:
                            print("ℹ️ Unknown status '\(status)', allowing new request")
                            break
                        }
                    }
                }
                
                // Create new friend request
                let friendRequest = FriendRequest(
                    requester_id: currentUserId,
                    addressee_id: addresseeId,
                    status: "pending"
                )
                
                // If there was an old declined request, delete it first to keep the database clean
                if let existingRequest = existingRequest, !existingRequest.data.isEmpty {
                    if let jsonArray = try? JSONSerialization.jsonObject(with: existingRequest.data) as? [[String: Any]],
                       let existingFriendship = jsonArray.first,
                       let status = existingFriendship["status"] as? String,
                       let existingId = existingFriendship["id"] as? String,
                       status == "declined" {
                        
                        print("🧹 Cleaning up old declined request")
                        try await self?.client.from("friends")
                            .delete()
                            .eq("id", value: existingId)
                            .execute()
                    }
                }
                
                let response = try await self?.client.from("friends")
                    .insert(friendRequest)
                    .execute()
                
                print("🔍 Insert response status: \(response?.status ?? -1)")
                print("🔍 Insert response data: \(String(data: response?.data ?? Data(), encoding: .utf8) ?? "nil")")
                
                if let response = response, response.status == 201 || response.status == 200 {
                    print("✅ Friend request sent successfully")
                    
                    // Verify the request was actually saved by querying it back
                    print("🔍 Verifying request was saved...")
                    let verifyResponse = try await self?.client.from("friends")
                        .select("id, requester_id, addressee_id, status, created_at")
                        .eq("requester_id", value: currentUserId.uuidString)
                        .eq("addressee_id", value: userId)
                        .eq("status", value: "pending")
                        .execute()
                    
                    print("🔍 Verification response: \(String(data: verifyResponse?.data ?? Data(), encoding: .utf8) ?? "nil")")
                    
                    completion(true, nil)
                } else {
                    print("❌ Failed to send friend request - Status: \(response?.status ?? -1)")
                    completion(false, "Failed to send friend request")
                }
            } catch {
                print("❌ Error sending friend request: \(error.localizedDescription)")
                completion(false, error.localizedDescription)
            }
        }
    }
    
    /// Accepts a friend request
    func acceptFriendRequest(requestId: UUID, completion: @escaping (Bool, String?) -> Void) {
        print("✅ Accepting friend request: \(requestId)")
        
        Task { [weak self] in
            do {
                let response = try await self?.client.from("friends")
                    .update(["status": "accepted"])
                    .eq("id", value: requestId.uuidString)
                    .execute()
                
                if let response = response, response.status == 200 || response.status == 204 {
                    print("✅ Friend request accepted successfully")
                    completion(true, nil)
                } else {
                    print("❌ Failed to accept friend request - Status: \(response?.status ?? -1)")
                    completion(false, "Failed to accept friend request")
                }
            } catch {
                print("❌ Error accepting friend request: \(error.localizedDescription)")
                completion(false, error.localizedDescription)
            }
        }
    }
    
    /// Declines a friend request
    func declineFriendRequest(requestId: UUID, completion: @escaping (Bool, String?) -> Void) {
        print("❌ Declining friend request: \(requestId)")
        
        Task { [weak self] in
            do {
                let response = try await self?.client.from("friends")
                    .update(["status": "declined"])
                    .eq("id", value: requestId.uuidString)
                    .execute()
                
                if let response = response, response.status == 200 || response.status == 204 {
                    print("✅ Friend request declined successfully")
                    completion(true, nil)
                } else {
                    print("❌ Failed to decline friend request - Status: \(response?.status ?? -1)")
                    completion(false, "Failed to decline friend request")
                }
            } catch {
                print("❌ Error declining friend request: \(error.localizedDescription)")
                completion(false, error.localizedDescription)
            }
        }
    }
    
    /// Fetches accepted friends for the current user
    func fetchFriends(completion: @escaping ([UserSearchResult]?, String?) -> Void) {
        guard let currentUserId = currentUser?.id else {
            completion(nil, "User not authenticated")
            return
        }
        
        // Ensure lowercase UUID for database comparison
        let currentUserIdString = currentUserId.uuidString.lowercased()
        
        print("👥 Fetching friends for user: \(currentUserId)")
        
        Task { [weak self] in
            do {
                // Fetch friendships where current user is either requester or addressee and status is accepted
                let response = try await self?.client.from("friends")
                    .select("""
                        id,
                        requester_id,
                        addressee_id,
                        status,
                        created_at
                    """)
                    .or("and(requester_id.eq.\(currentUserIdString),status.eq.accepted),and(addressee_id.eq.\(currentUserIdString),status.eq.accepted)")
                    .execute()
                
                if let response = response, response.status == 200 {
                    let decoder = JSONDecoder()
                    
                    // Use the same flexible date decoding strategy
                    decoder.dateDecodingStrategy = .custom { decoder in
                        let container = try decoder.singleValueContainer()
                        let dateString = try container.decode(String.self)
                        
                        let formatters = [
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            ISO8601DateFormatter()
                        ]
                        
                        for formatter in formatters {
                            if let iso8601Formatter = formatter as? ISO8601DateFormatter {
                                if let date = iso8601Formatter.date(from: dateString) {
                                    return date
                                }
                            } else if let dateFormatter = formatter as? DateFormatter {
                                if let date = dateFormatter.date(from: dateString) {
                                    return date
                                }
                            }
                        }
                        
                        return Date()
                    }
                    
                    do {
                        let friendships = try decoder.decode([FriendRequest].self, from: response.data)
                        
                        // Extract friend user IDs (the other person in each friendship)
                        let friendIds = friendships.compactMap { friendship -> String? in
                            if friendship.requester_id == currentUserId {
                                return friendship.addressee_id.uuidString
                            } else if friendship.addressee_id == currentUserId {
                                return friendship.requester_id.uuidString
                            }
                            return nil
                        }
                        
                        if friendIds.isEmpty {
                            print("✅ No friends found")
                            completion([], nil)
                            return
                        }
                        
                        // Fetch user profiles for all friends
                        let friendsResponse = try await self?.client.from("user_profiles")
                            .select("id, username, displayName, profile_image_url")
                            .in("id", values: friendIds)
                            .execute()
                        
                        if let friendsResponse = friendsResponse, friendsResponse.status == 200 {
                            do {
                                var friends = try decoder.decode([UserSearchResult].self, from: friendsResponse.data)
                                
                                // Set friend status
                                for i in 0..<friends.count {
                                    friends[i].friendRequestStatus = .accepted
                                }
                                
                                print("✅ Successfully fetched \(friends.count) friends")
                                completion(friends, nil)
                            } catch {
                                print("❌ Error decoding friends profiles: \(error)")
                                completion([], nil)
                            }
                        } else {
                            print("❌ Failed to fetch friends profiles")
                            completion(nil, "Failed to fetch friends profiles")
                        }
                    } catch {
                        print("❌ Error decoding friendships: \(error)")
                        completion([], nil)
                    }
                } else {
                    print("❌ Failed to fetch friendships - Status: \(response?.status ?? -1)")
                    completion(nil, "Failed to fetch friendships")
                }
            } catch {
                print("❌ Error fetching friends: \(error.localizedDescription)")
                completion(nil, error.localizedDescription)
            }
        }
    }
    
    /// Removes a friend (unfriend)
    func removeFriend(friendUserId: String, completion: @escaping (Bool, String?) -> Void) {
        guard let currentUserId = currentUser?.id else {
            completion(false, "User not authenticated")
            return
        }
        
        // Ensure lowercase UUIDs for database comparison
        let currentUserIdString = currentUserId.uuidString.lowercased()
        let friendUserIdString = friendUserId.lowercased()
        
        print("💔 Removing friend: \(friendUserIdString)")
        
        Task { [weak self] in
            do {
                // Find and delete the friendship record
                let response = try await self?.client.from("friends")
                    .delete()
                    .or("and(requester_id.eq.\(currentUserIdString),addressee_id.eq.\(friendUserIdString)),and(requester_id.eq.\(friendUserIdString),addressee_id.eq.\(currentUserIdString))")
                    .execute()
                
                if let response = response, response.status == 200 || response.status == 204 {
                    print("✅ Friend removed successfully")
                    completion(true, nil)
                } else {
                    print("❌ Failed to remove friend - Status: \(response?.status ?? -1)")
                    completion(false, "Failed to remove friend")
                }
            } catch {
                print("❌ Error removing friend: \(error.localizedDescription)")
                completion(false, error.localizedDescription)
            }
        }
    }
    
    /// Enhanced fetchPendingFriendRequestsWithDetails with user details
    func fetchPendingFriendRequestsWithDetails(completion: @escaping ([(FriendRequest, UserSearchResult)]?, String?) -> Void) {
        guard let currentUserId = currentUser?.id else {
            completion(nil, "User not authenticated")
            return
        }
        
        // Ensure lowercase UUID for database comparison
        let currentUserIdString = currentUserId.uuidString.lowercased()
        
        print("📥 Fetching pending friend requests with details for user: \(currentUserId)")
        print("📥 Looking for requests where addressee_id = \(currentUserIdString)")
        
        Task { [weak self] in
            do {
                let response = try await self?.client.from("friends")
                    .select("""
                        id,
                        requester_id,
                        addressee_id,
                        status,
                        created_at
                    """)
                    .eq("addressee_id", value: currentUserIdString)
                    .eq("status", value: "pending")
                    .order("created_at", ascending: false)
                    .execute()
                
                print("📥 Pending requests response status: \(response?.status ?? -1)")
                print("📥 Pending requests response data: \(String(data: response?.data ?? Data(), encoding: .utf8) ?? "nil")")
                
                if let response = response, response.status == 200 {
                    let decoder = JSONDecoder()
                    
                    // Use the same flexible date decoding strategy
                    decoder.dateDecodingStrategy = .custom { decoder in
                        let container = try decoder.singleValueContainer()
                        let dateString = try container.decode(String.self)
                        
                        let formatters = [
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            ISO8601DateFormatter()
                        ]
                        
                        for formatter in formatters {
                            if let iso8601Formatter = formatter as? ISO8601DateFormatter {
                                if let date = iso8601Formatter.date(from: dateString) {
                                    return date
                                }
                            } else if let dateFormatter = formatter as? DateFormatter {
                                if let date = dateFormatter.date(from: dateString) {
                                    return date
                                }
                            }
                        }
                        
                        return Date()
                    }
                    
                    do {
                        let requests = try decoder.decode([FriendRequest].self, from: response.data)
                        
                        if requests.isEmpty {
                            print("✅ No pending friend requests")
                            completion([], nil)
                            return
                        }
                        
                        // Fetch user details for requesters
                        let requesterIds = requests.map { $0.requester_id.uuidString }
                        
                        print("🔍 DEBUG: Need to fetch user details for requester IDs: \(requesterIds)")
                        
                        let usersResponse = try await self?.client.from("user_profiles")
                            .select("id, username, displayName, profile_image_url")
                            .in("id", values: requesterIds)
                            .execute()
                        
                        print("🔍 DEBUG: User profiles response status: \(usersResponse?.status ?? -1)")
                        print("🔍 DEBUG: User profiles response data: \(String(data: usersResponse?.data ?? Data(), encoding: .utf8) ?? "nil")")
                        
                        if let usersResponse = usersResponse, usersResponse.status == 200 {
                            do {
                                let users = try decoder.decode([UserSearchResult].self, from: usersResponse.data)
                                
                                print("🔍 DEBUG: Successfully decoded \(users.count) user profiles")
                                for (index, user) in users.enumerated() {
                                    print("🔍 DEBUG: User \(index + 1): ID=\(user.id), username=\(user.username), displayName=\(user.displayName)")
                                }
                                
                                // Combine requests with user details
                                var requestsWithDetails: [(FriendRequest, UserSearchResult)] = []
                                
                                for request in requests {
                                    print("🔍 DEBUG: Looking for user profile for requester ID: \(request.requester_id.uuidString)")
                                    if let user = users.first(where: { $0.id.lowercased() == request.requester_id.uuidString.lowercased() }) {
                                        print("🔍 DEBUG: Found matching user profile for \(request.requester_id.uuidString)")
                                        requestsWithDetails.append((request, user))
                                    } else {
                                        print("🔍 DEBUG: ❌ NO matching user profile found for requester ID: \(request.requester_id.uuidString)")
                                        print("🔍 DEBUG: Available user IDs: \(users.map { $0.id })")
                                    }
                                }
                                
                                print("✅ Successfully fetched \(requestsWithDetails.count) pending friend requests with details")
                                completion(requestsWithDetails, nil)
                            } catch {
                                print("❌ Error decoding user details: \(error)")
                                completion([], nil)
                            }
                        } else {
                            print("❌ Failed to fetch user details for friend requests")
                            completion(nil, "Failed to fetch user details")
                        }
                    } catch {
                        print("❌ Error decoding friend requests: \(error)")
                        completion([], nil)
                    }
                } else {
                    print("❌ Failed to fetch friend requests - Status: \(response?.status ?? -1)")
                    completion(nil, "Failed to fetch friend requests")
                }
            } catch {
                print("❌ Error fetching friend requests: \(error.localizedDescription)")
                completion(nil, error.localizedDescription)
            }
        }
    }
    
    /// Fetches user's own posts for profile view (specific user)
    func fetchUserPosts(userId: UUID? = nil, completion: @escaping ([PostModel]?, String?) -> Void) {
        let targetUserId = userId ?? currentUser?.id
        
        guard let targetUserId = targetUserId else {
            completion(nil, "User not authenticated")
            return
        }
        
        print("🔍 Fetching posts for user: \(targetUserId)")
        
        Task { [weak self] in
            do {
                let response = try await self?.client.from("posts")
                    .select("""
                        id,
                        user_id,
                        vision_id,
                        image_url_back,
                        image_url_front,
                        caption,
                        created_at
                    """)
                    .eq("user_id", value: targetUserId.uuidString)
                    .order("created_at", ascending: false)
                    .execute()
                
                if let response = response, response.status == 200 {
                    let decoder = JSONDecoder()
                    
                    // Use the same flexible date decoding strategy
                    decoder.dateDecodingStrategy = .custom { decoder in
                        let container = try decoder.singleValueContainer()
                        let dateString = try container.decode(String.self)
                        
                        // Try multiple date formats - Supabase specific format first
                        let formatters = [
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            ISO8601DateFormatter(),
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'Z'"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'+00:00'"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }()
                        ]
                        
                        for formatter in formatters {
                            if let iso8601Formatter = formatter as? ISO8601DateFormatter {
                                if let date = iso8601Formatter.date(from: dateString) {
                                    return date
                                }
                            } else if let dateFormatter = formatter as? DateFormatter {
                                if let date = dateFormatter.date(from: dateString) {
                                    return date
                                }
                            }
                        }
                        
                        // If all formatters fail, return current date as fallback
                        print("⚠️ Failed to parse date: \(dateString), using current date")
                        return Date()
                    }
                    
                    do {
                        let posts = try decoder.decode([PostModel].self, from: response.data)
                        print("✅ Successfully fetched \(posts.count) user posts")
                        completion(posts, nil)
                    } catch {
                        print("❌ Error decoding user posts: \(error)")
                        completion([], nil)
                    }
                } else {
                    print("❌ Failed to fetch user posts")
                    completion(nil, "Failed to fetch user posts")
                }
            } catch {
                print("❌ Error fetching user posts: \(error.localizedDescription)")
                completion(nil, error.localizedDescription)
            }
        }
    }
    
    // MARK: - Today's Visions and Posts (Friends Only)
    
    /// Fetches today's posts for a specific vision (friends only + user's own)
    func fetchTodaysFriendsPosts(for visionId: UUID, completion: @escaping ([PostModel]?, String?) -> Void) {
        guard let userId = currentUser?.id else {
            completion(nil, "User not authenticated")
            return
        }
        
        let calendar = Calendar.current
        let today = Date()
        let startOfDay = calendar.startOfDay(for: today)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
        
        print("🔍 Fetching today's friends' posts for vision: \(visionId)")
        
        Task { [weak self] in
            do {
                // The RLS policy will automatically filter to show only:
                // 1. User's own posts for this vision today
                // 2. Posts from accepted friends for this vision today
                let response = try await self?.client.from("posts")
                    .select("""
                        id,
                        user_id,
                        vision_id,
                        image_url_back,
                        image_url_front,
                        caption,
                        created_at
                    """)
                    .eq("vision_id", value: visionId.uuidString)
                    .gte("created_at", value: ISO8601DateFormatter().string(from: startOfDay))
                    .lt("created_at", value: ISO8601DateFormatter().string(from: endOfDay))
                    .order("created_at", ascending: false)
                    .execute()
                
                if let response = response, response.status == 200 {
                    let decoder = JSONDecoder()
                    
                    // Use the same flexible date decoding strategy
                    decoder.dateDecodingStrategy = .custom { decoder in
                        let container = try decoder.singleValueContainer()
                        let dateString = try container.decode(String.self)
                        
                        // Try multiple date formats - Supabase specific format first
                        let formatters = [
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            ISO8601DateFormatter(),
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'Z'"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'+00:00'"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }()
                        ]
                        
                        for formatter in formatters {
                            if let iso8601Formatter = formatter as? ISO8601DateFormatter {
                                if let date = iso8601Formatter.date(from: dateString) {
                                    return date
                                }
                            } else if let dateFormatter = formatter as? DateFormatter {
                                if let date = dateFormatter.date(from: dateString) {
                                    return date
                                }
                            }
                        }
                        
                        // If all formatters fail, return current date as fallback
                        print("⚠️ Failed to parse date: \(dateString), using current date")
                        return Date()
                    }
                    
                    do {
                        let posts = try decoder.decode([PostModel].self, from: response.data)
                        print("✅ Successfully fetched \(posts.count) today's friends' posts for vision")
                        completion(posts, nil)
                    } catch {
                        print("❌ Error decoding today's friends' posts: \(error)")
                        completion([], nil)
                    }
                } else {
                    print("❌ Failed to fetch today's friends' posts - Status: \(response?.status ?? -1)")
                    completion(nil, "Failed to fetch today's posts")
                }
            } catch {
                print("❌ Error fetching today's friends' posts: \(error.localizedDescription)")
                completion(nil, error.localizedDescription)
            }
        }
    }
    
    /// Fetches the most recent post for a specific vision (user's own posts only)
    func fetchMostRecentPost(for visionId: UUID, completion: @escaping (PostModel?, String?) -> Void) {
        guard let userId = currentUser?.id else {
            completion(nil, "User not authenticated")
            return
        }
        
        print("🔍 Fetching most recent post for vision: \(visionId)")
        
        Task { [weak self] in
            do {
                let response = try await self?.client.from("posts")
                    .select("""
                        id,
                        user_id,
                        vision_id,
                        image_url_back,
                        image_url_front,
                        caption,
                        created_at
                    """)
                    .eq("vision_id", value: visionId.uuidString)
                    .eq("user_id", value: userId.uuidString)
                    .order("created_at", ascending: false)
                    .limit(1)
                    .execute()
                
                if let response = response, response.status == 200 {
                    let decoder = JSONDecoder()
                    
                    // Use the same flexible date decoding strategy
                    decoder.dateDecodingStrategy = .custom { decoder in
                        let container = try decoder.singleValueContainer()
                        let dateString = try container.decode(String.self)
                        
                        // Try multiple date formats - Supabase specific format first
                        let formatters = [
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            ISO8601DateFormatter(),
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'Z'"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'+00:00'"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }()
                        ]
                        
                        for formatter in formatters {
                            if let iso8601Formatter = formatter as? ISO8601DateFormatter {
                                if let date = iso8601Formatter.date(from: dateString) {
                                    return date
                                }
                            } else if let dateFormatter = formatter as? DateFormatter {
                                if let date = dateFormatter.date(from: dateString) {
                                    return date
                                }
                            }
                        }
                        
                        // If all formatters fail, return current date as fallback
                        print("⚠️ Failed to parse date: \(dateString), using current date")
                        return Date()
                    }
                    
                    do {
                        let posts = try decoder.decode([PostModel].self, from: response.data)
                        let mostRecentPost = posts.first
                        print("✅ Successfully fetched most recent post for vision: \(mostRecentPost != nil ? "found" : "none")")
                        completion(mostRecentPost, nil)
                    } catch {
                        print("❌ Error decoding most recent post: \(error)")
                        completion(nil, error.localizedDescription)
                    }
                } else {
                    print("❌ Failed to fetch most recent post - Status: \(response?.status ?? -1)")
                    completion(nil, "Failed to fetch most recent post")
                }
            } catch {
                print("❌ Error fetching most recent post: \(error.localizedDescription)")
                completion(nil, error.localizedDescription)
            }
        }
    }
    
    /// Fetches all posts for a specific vision (user's own posts only) ordered by date (newest first)
    func fetchVisionPosts(for visionId: UUID, completion: @escaping ([PostModel]?, String?) -> Void) {
        guard let userId = currentUser?.id else {
            completion(nil, "User not authenticated")
            return
        }
        
        print("🔍 Fetching all posts for vision: \(visionId)")
        
        Task { [weak self] in
            do {
                let response = try await self?.client.from("posts")
                    .select("""
                        id,
                        user_id,
                        vision_id,
                        image_url_back,
                        image_url_front,
                        caption,
                        created_at
                    """)
                    .eq("vision_id", value: visionId.uuidString)
                    .eq("user_id", value: userId.uuidString)
                    .order("created_at", ascending: false)
                    .execute()
                
                if let response = response, response.status == 200 {
                    let decoder = JSONDecoder()
                    
                    // Use the same flexible date decoding strategy
                    decoder.dateDecodingStrategy = .custom { decoder in
                        let container = try decoder.singleValueContainer()
                        let dateString = try container.decode(String.self)
                        
                        // Try multiple date formats - Supabase specific format first
                        let formatters = [
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            ISO8601DateFormatter(),
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'Z'"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'+00:00'"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }()
                        ]
                        
                        for formatter in formatters {
                            if let iso8601Formatter = formatter as? ISO8601DateFormatter {
                                if let date = iso8601Formatter.date(from: dateString) {
                                    return date
                                }
                            } else if let dateFormatter = formatter as? DateFormatter {
                                if let date = dateFormatter.date(from: dateString) {
                                    return date
                                }
                            }
                        }
                        
                        // If all formatters fail, return current date as fallback
                        print("⚠️ Failed to parse date: \(dateString), using current date")
                        return Date()
                    }
                    
                    do {
                        let posts = try decoder.decode([PostModel].self, from: response.data)
                        print("✅ Successfully fetched \(posts.count) posts for vision")
                        for (index, post) in posts.enumerated() {
                            print("✅ Vision Post \(index + 1): ID=\(post.id?.uuidString ?? "nil"), Created=\(post.created_at?.description ?? "nil")")
                        }
                        completion(posts, nil)
                    } catch {
                        print("❌ Error decoding vision posts: \(error)")
                        completion([], nil)
                    }
                } else {
                    print("❌ Failed to fetch vision posts - Status: \(response?.status ?? -1)")
                    completion(nil, "Failed to fetch vision posts")
                }
            } catch {
                print("❌ Error fetching vision posts: \(error.localizedDescription)")
                completion(nil, error.localizedDescription)
            }
        }
    }
    
    // MARK: - Comment System
    
    /// Add a comment to a post
    func addComment(postId: UUID, commentText: String, completion: @escaping (Bool, String?) -> Void) {
        guard let userIdString = userProfile?.id else {
            completion(false, "User not authenticated")
            return
        }
        
        guard !commentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            completion(false, "Comment cannot be empty")
            return
        }
        
        Task {
            do {
                let trimmedComment = commentText.trimmingCharacters(in: .whitespacesAndNewlines)
                print("🔍 Adding comment - PostID: \(postId.uuidString), UserID: \(userIdString), Text: '\(trimmedComment)'")
                
                // Use the insert method with values directly instead of JSON
                let response = try await client.from("comments")
                    .insert([
                        "post_id": postId.uuidString,
                        "user_id": userIdString,
                        "comment_text": trimmedComment
                    ])
                    .execute()
                
                if response.status == 201 {
                    print("✅ Comment added successfully")
                    completion(true, nil)
                } else {
                    print("❌ Failed to add comment - Status: \(response.status)")
                    completion(false, "Failed to add comment")
                }
            } catch {
                print("❌ Error adding comment: \(error)")
                completion(false, error.localizedDescription)
            }
        }
    }
    
    /// Fetch comments for a specific post with user information
    func fetchCommentsForPost(postId: UUID, limit: Int = 20, completion: @escaping ([CommentModel]?, String?) -> Void) {
        Task {
            do {
                let response = try await client.from("comments")
                    .select("""
                        id, post_id, user_id, comment_text, created_at,
                        user_profiles!inner(displayName, username, profile_image_url)
                    """)
                    .eq("post_id", value: postId.uuidString)
                    .order("created_at", ascending: false)
                    .limit(limit)
                    .execute()
                
                if response.status == 200 {
                    let decoder = JSONDecoder()
                    decoder.dateDecodingStrategy = .iso8601
                    
                    if let jsonArray = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]] {
                        var comments: [CommentModel] = []
                        
                        for commentData in jsonArray {
                            if let id = commentData["id"] as? String,
                               let postIdString = commentData["post_id"] as? String,
                               let userIdString = commentData["user_id"] as? String,
                               let commentText = commentData["comment_text"] as? String,
                               let createdAtString = commentData["created_at"] as? String,
                               let postUUID = UUID(uuidString: postIdString),
                               let userUUID = UUID(uuidString: userIdString),
                               let commentUUID = UUID(uuidString: id) {
                                
                                let dateFormatter = ISO8601DateFormatter()
                                let createdAt = dateFormatter.date(from: createdAtString)
                                
                                var comment = CommentModel(
                                    id: commentUUID,
                                    post_id: postUUID,
                                    user_id: userUUID,
                                    comment_text: commentText,
                                    created_at: createdAt
                                )
                                
                                // Extract user profile data
                                if let userProfiles = commentData["user_profiles"] as? [String: Any] {
                                    comment.displayName = userProfiles["displayName"] as? String
                                    comment.username = userProfiles["username"] as? String
                                    comment.profileImageUrl = userProfiles["profile_image_url"] as? String
                                }
                                
                                comments.append(comment)
                            }
                        }
                        
                        print("✅ Loaded \(comments.count) comments for post")
                        completion(comments, nil)
                    } else {
                        completion([], nil)
                    }
                } else {
                    print("❌ Failed to fetch comments - Status: \(response.status)")
                    completion(nil, "Failed to fetch comments")
                }
            } catch {
                print("❌ Error fetching comments: \(error)")
                completion(nil, error.localizedDescription)
            }
        }
    }
    
    /// Get comment count for a post
    func fetchCommentCount(postId: UUID, completion: @escaping (Int, String?) -> Void) {
        Task {
            do {
                let response = try await client.from("comments")
                    .select("id", head: true, count: .exact)
                    .eq("post_id", value: postId.uuidString)
                    .execute()
                
                if response.status == 200 {
                    let count = response.count ?? 0
                    print("✅ Comment count for post: \(count)")
                    completion(count, nil)
                } else {
                    print("❌ Failed to fetch comment count - Status: \(response.status)")
                    completion(0, "Failed to fetch comment count")
                }
            } catch {
                print("❌ Error fetching comment count: \(error)")
                completion(0, error.localizedDescription)
            }
        }
    }
    
    /// Delete a comment (only by the comment author)
    func deleteComment(commentId: UUID, completion: @escaping (Bool, String?) -> Void) {
        guard let userIdString = userProfile?.id else {
            completion(false, "User not authenticated")
            return
        }
        
        Task {
            do {
                let response = try await client.from("comments")
                    .delete()
                    .eq("id", value: commentId.uuidString)
                    .eq("user_id", value: userIdString)
                    .execute()
                
                if response.status == 204 {
                    print("✅ Comment deleted successfully")
                    completion(true, nil)
                } else {
                    print("❌ Failed to delete comment - Status: \(response.status)")
                    completion(false, "Failed to delete comment")
                }
            } catch {
                print("❌ Error deleting comment: \(error)")
                completion(false, error.localizedDescription)
            }
        }
    }
}

// No UserProfile or UserStats model definitions here - they're in UserProfile.swift
