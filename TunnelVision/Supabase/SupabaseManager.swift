import Foundation
import Supabase
import SwiftUI
import AuthenticationServices
import Auth
import PostgREST
import Realtime
import Storage
import Functions

// MARK: - Apple SignIn helpers
import CryptoKit

public class SupabaseManager: ObservableObject {
    public static let shared = SupabaseManager()

    public let client: SupabaseClient
    let realtimeHub: RealtimeHub
    var realtimeDiagnostics: RealtimeDiagnostics { realtimeHub.diagnostics }
    var realtimeClient: RealtimeClientV2 { realtimeHub.client }
    var realtimeRegistry: RealtimeRegistry { realtimeHub.registry }
    lazy var profileManager: ProfileManager = ProfileManager(owner: self)
    lazy var authManager: AuthSessionManager = AuthSessionManager(owner: self)
    
    // Published properties for UI updates
    @Published public var isAuthenticated = false
    @Published public var currentUser: User?
    @Published public var userProfile: UserProfile?
    @Published public var isLoading = false
    @Published public var error: String?
    @Published public var isInitialized = false // Track if initial auth check is complete
    
    private init() {
        #if DEBUG
        print("🔍 SupabaseManager: Initializing")
        #endif
        
        // Set loading state during initialization
        isLoading = true
        
        self.client = SupabaseClient(
            supabaseURL: SupabaseConfig.url,
            supabaseKey: SupabaseConfig.anonKey
        )
        self.realtimeHub = RealtimeHub(client: client.realtimeV2)
        
        // Configure a shared URLCache to avoid re-downloading images
        let memoryCapacity = 100 * 1024 * 1024 // 100 MB
        let diskCapacity = 500 * 1024 * 1024   // 500 MB
        let cache = URLCache(memoryCapacity: memoryCapacity, diskCapacity: diskCapacity, diskPath: "tunnelvision_urlcache")
        URLCache.shared = cache
        
        // Auth bootstrap + listener
        Task { [weak self] in
            guard let self else { return }
            let auth = self.authManager
            auth.bootstrapSession()
            auth.setupAuthStateListener()
        }
    }

    // MARK: - Nonce utilities
    static func randomNonceString(length: Int = 32) -> String {
        precondition(length > 0)
        let charset: [Character] = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var result = ""
        var remainingLength = length
        while remainingLength > 0 {
            var randoms = [UInt8](repeating: 0, count: 16)
            let errorCode = SecRandomCopyBytes(kSecRandomDefault, randoms.count, &randoms)
            if errorCode != errSecSuccess { fatalError("Unable to generate nonce. SecRandomCopyBytes failed with OSStatus \(errorCode)") }
            randoms.forEach { random in
                if remainingLength == 0 { return }
                if random < charset.count { result.append(charset[Int(random)]) ; remainingLength -= 1 }
            }
        }
        return result
    }

    static func sha256(_ input: String) -> String {
        let data = Data(input.utf8)
        let hashed = SHA256.hash(data: data)
        return hashed.compactMap { String(format: "%02x", $0) }.joined()
    }
    
    static let profileImageCacheKey = "SupabaseManager.profileImageURL"

    // MARK: - Password reset
    func sendPasswordReset(email: String, completion: @escaping (Bool, String?) -> Void) {
        authManager.sendPasswordReset(email: email, completion: completion)
    }
    
    @discardableResult
    func handleAuthURL(_ url: URL) async -> Bool {
        do {
            let isRecovery = url.absoluteString.lowercased().contains("type=recovery")
            if isRecovery {
                await MainActor.run {
                    AuthFlowManager.shared.currentState = .passwordReset
                }
            }
            let session = try await client.auth.session(from: url)
            await authManager.updateAuthState(user: session.user)
            return true
        } catch {
            #if DEBUG
            print("❌ handleAuthURL failed: \(error.localizedDescription)")
            #endif
            return false
        }
    }
    
    func updatePassword(_ newPassword: String) async throws {
        try await client.auth.update(user: UserAttributes(password: newPassword))
    }
    
    // MARK: - User Profile
    
    /// Checks if a user's profile exists AND is complete. If incomplete or missing, returns "profile_needed".
    func checkIfUserProfileExists(userId: String, completion: @escaping (Bool, String?) -> Void) {
        Task { [weak self] in
            do {
                #if DEBUG
                print("🔍 Checking if user profile exists for: \(userId)")
                #endif
                
                guard let self = self else { return }
                
                // Fetch minimal fields to determine completeness
                let response = try await self.client.from("user_profiles")
                    .select("id, username, displayName")
                    .eq("id", value: userId)
                    .limit(1)
                    .execute()
                
                // Debug the response
                #if DEBUG
                print("Response status: \(response.status)")
                print("Response data length: \(response.data.count) bytes")
                #endif
                
                await MainActor.run { [weak self] in
                    if response.status == 200 || response.status == 201 {
                        let data = response.data
                        guard !data.isEmpty else {
                            #if DEBUG
                            print("ℹ️ No profile data found for user ID: \(userId)")
                            #endif
                            self?.isLoading = false
                            completion(true, "profile_needed")
                            return
                        }
                        do {
                            struct ProfileRow: Decodable { let username: String?; let displayName: String? }
                            let rows = try JSONDecoder.tv().decode([ProfileRow].self, from: data)
                            if let row = rows.first {
                                let username = row.username?.trimmingCharacters(in: .whitespacesAndNewlines)
                                let displayName = row.displayName?.trimmingCharacters(in: .whitespacesAndNewlines)
                                // Treat auto-generated placeholders as INCOMPLETE so new Apple users go to onboarding
                                let isDefaultUsername = (username?.lowercased().hasPrefix("user_") ?? true)
                                let isDefaultDisplay: Bool = {
                                    guard let dn = displayName else { return true }
                                    let lowered = dn.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                                    return lowered.isEmpty || lowered == "new user"
                                }()
                                let isComplete = (username?.isEmpty == false) && (displayName?.isEmpty == false) && !isDefaultUsername && !isDefaultDisplay
                                if isComplete {
                                    #if DEBUG
                                    print("✅ Profile complete for user ID: \(userId)")
                                    #endif
                                    self?.fetchUserProfile()
                                    completion(true, nil)
                                } else {
                                    #if DEBUG
                                    print("🧩 Profile incomplete → username='\(username ?? "nil")', displayName='\(displayName ?? "nil")'")
                                    #endif
                                    self?.isLoading = false
                                    completion(true, "profile_needed")
                                }
                            } else {
                                #if DEBUG
                                print("⚠️ Unexpected JSON format; treating as incomplete")
                                #endif
                                self?.isLoading = false
                                completion(true, "profile_needed")
                            }
                        } catch {
                            #if DEBUG
                            print("⚠️ JSON parse error: \(error.localizedDescription); treating as incomplete")
                            #endif
                            self?.isLoading = false
                            completion(true, "profile_needed")
                        }
                    } else {
                        // Non-200 status code
                        #if DEBUG
                        print("ℹ️ Error checking profile (status: \(response.status))")
                        #endif
                        self?.isLoading = false
                        completion(true, "profile_needed")
                    }
                }
            } catch {
                // Network error or other exception
                #if DEBUG
                print("❌ Error checking profile: \(error.localizedDescription)")
                #endif
                await MainActor.run { [weak self] in
                    self?.isLoading = false
                    self?.error = error.localizedDescription
                    completion(false, error.localizedDescription)
                }
            }
        }
    }
    
    /// Creates or updates a user profile after registration (delegates to ProfileService)
    func createUserProfile(username: String, displayName: String, completion: @escaping (Bool, String?) -> Void) {
        // Check availability first to preserve existing UX
        profileManager.checkUsernameAvailability(username) { [weak self] isAvailable, error in
            if let error = error { completion(false, error); return }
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
    
    /// Fetches the user profile using ProfileService
    func fetchUserProfile() {
        profileManager.fetchUserProfile()
    }
    
    // MARK: - Profile Updates
    
    /// Updates the user's display name
    func updateDisplayName(_ newDisplayName: String, completion: @escaping (Bool, String?) -> Void) {
        profileManager.updateDisplayName(newDisplayName, completion: completion)
    }
    
    /// Updates the user's username after checking availability
    func updateUsername(_ newUsername: String, completion: @escaping (Bool, String?) -> Void) {
        profileManager.updateUsername(newUsername, completion: completion)
    }
    
    /// Checks if a username is available
    func checkUsernameAvailability(_ username: String, completion: @escaping (Bool, String?) -> Void) {
        profileManager.checkUsernameAvailability(username, completion: completion)
    }
    
    /// Updates both display name and username in a single operation
    func updateProfile(username: String, displayName: String, completion: @escaping (Bool, String?) -> Void) {
        profileManager.updateProfile(username: username, displayName: displayName, completion: completion)
    }
    
    // MARK: - Profile Image Upload
    
    /// Uploads a profile image using ProfileService and updates local state
    func uploadProfileImage(_ image: UIImage, completion: @escaping (Bool, String?) -> Void) {
        profileManager.uploadProfileImage(image, completion: completion)
    }
    
    /// Updates the user's profile image URL (delegates to ProfileService)
    func updateProfileImageUrl(_ imageUrl: String, completion: @escaping (Bool, String?) -> Void) {
        profileManager.updateProfileImageUrl(imageUrl, completion: completion)
    }
    
    /// Updates whether habits are shown on public profile
    func updateShowHabitsOnPublicProfile(_ show: Bool, completion: @escaping (Bool, String?) -> Void) {
        profileManager.updateShowHabitsOnPublicProfile(show, completion: completion)
    }
    
    /// Signs out the current user
    func signOut(completion: @escaping (Bool, String?) -> Void) {
        authManager.signOut(completion: completion)
    }
    
    // MARK: - Social Authentication
    
    func signInWithApple(completion: @escaping (Bool, String?) -> Void) {
        #if DEBUG
        print("📲 [SupabaseManager] signInWithApple invoked")
        #endif
        authManager.signInWithApple { success, message in
            #if DEBUG
            print("📲 [SupabaseManager] signInWithApple completed success=\(success) error=\(message ?? "nil")")
            #endif
            completion(success, message)
        }
    }

    // MARK: - Email/Password Auth
    func signUp(email: String, password: String, completion: @escaping (Bool, String?) -> Void) {
        authManager.signUp(email: email, password: password, completion: completion)
    }

    func signIn(email: String, password: String, completion: @escaping (Bool, String?) -> Void) {
        authManager.signIn(email: email, password: password, completion: completion)
    }
    
    // MARK: - Session Refresh
    func refreshSession(completion: ((Bool, String?) -> Void)? = nil) {
        authManager.refreshSession(completion: completion)
    }

    func refreshSessionWithRetry(retries: Int = 1, delay: TimeInterval = 2, completion: ((Bool, String?) -> Void)? = nil) {
        refreshSession { [weak self] success, error in
            guard !success, retries > 0 else {
                completion?(success, error)
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                self?.refreshSession { successRetry, errorRetry in
                    completion?(successRetry, errorRetry)
                }
            }
        }
    }
    
    // MARK: - Push Notifications
    /// Registers this device's APNs token with Supabase so Edge Functions can target it.
    func registerPushDeviceToken(_ token: String) {
        #if DEBUG
        print("📲 [SupabaseManager] Registering device token with Supabase: \(token)")
        #endif
        Task { [client] in
            guard let userId = currentUser?.id else {
                #if DEBUG
                print("⚠️ [SupabaseManager] No user logged in; skipping device token registration.")
                #endif
                return
            }

            do {
                struct TokenPayload: Encodable {
                    let user_id: String
                    let token: String
                    let platform: String
                    let updated_at: String
                }

                let now = ISO8601DateFormatter().string(from: Date())
                let payload = TokenPayload(
                    user_id: userId.uuidString,
                    token: token,
                    platform: "ios",
                    updated_at: now
                )

                _ = try await client.from("device_tokens")
                    .upsert(payload, onConflict: "user_id,token")
                    .execute()

                #if DEBUG
                print("✅ [SupabaseManager] Device token registered successfully.")
                #endif
            } catch {
                #if DEBUG
                print("❌ [SupabaseManager] Failed to register device token: \(error.localizedDescription)")
                #endif
            }
        }
    }
    
    // MARK: - Storage Test Method
    
    // DEBUG-only storage tests were removed. Consider adding a StorageService helper if needed.
    
    // MARK: - Posts Management
    
    /// Model for posts matching Supabase table structure
    struct PostModel: Codable, Identifiable {
        var id: UUID?
        var user_id: UUID
        var vision_id: UUID
        var image_url_back: String
        var image_url_front: String?
        var created_at: Date?
        var vision_capture_id: UUID?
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
        Task { do { try await postsService.likePost(postId: postId); completion(true, nil) } catch { completion(false, error.localizedDescription) } }
    }
    
    /// Unlikes a post
    func unlikePost(postId: UUID, completion: @escaping (Bool, String?) -> Void) {
        Task { do { try await postsService.unlikePost(postId: postId); completion(true, nil) } catch { completion(false, error.localizedDescription) } }
    }
    
    /// Fetches like count and user's like status for a post
    func fetchPostLikeInfo(postId: UUID, completion: @escaping (PostLikeInfo?, String?) -> Void) {
        guard let uid = currentUser?.id else { completion(nil, "User not authenticated"); return }
        Task { do { let info = try await postsService.fetchLikeInfo(postId: postId, userId: uid); completion(info, nil) } catch { completion(nil, error.localizedDescription) } }
    }
    
    /// Uploads post images to Supabase Storage and creates a post record.
    /// - Parameters:
    ///   - backImage: Main/back camera image.
    ///   - frontImage: Optional front/selfie image.
    ///   - habitId: The underlying habit id (stored as `posts.vision_id`).
    ///   - visionGroupId: The vision group id used to derive `vision_captures`.
    func createPost(
        backImage: UIImage,
        frontImage: UIImage?,
        habitId: UUID,
        visionGroupId: UUID,
        completion: @escaping (Bool, String?) -> Void
    ) {
        Task {
            do {
                try await createPost(backImage: backImage, frontImage: frontImage, habitId: habitId, visionGroupId: visionGroupId)
                await MainActor.run { completion(true, nil) }
            } catch {
                await MainActor.run { completion(false, error.localizedDescription) }
            }
        }
    }
    
    /// Async variant used by Swift concurrency callers.
    func createPost(
        backImage: UIImage,
        frontImage: UIImage?,
        habitId: UUID,
        visionGroupId: UUID
    ) async throws {
        enum PostCreationError: LocalizedError {
            case imageProcessingFailed
            
            var errorDescription: String? {
                switch self {
                case .imageProcessingFailed: return "Unable to process images for upload."
                }
            }
        }
        
        guard currentUser?.id != nil else { throw ServiceError.notAuthenticated }
        
        await MainActor.run { self.isLoading = true }
        defer {
            Task { @MainActor in self.isLoading = false }
        }
        
        guard let backData = ImageCompression.prepareImageForUpload(backImage) else {
            throw PostCreationError.imageProcessingFailed
        }
        let frontData = frontImage.flatMap { ImageCompression.prepareImageForUpload($0) }
        if frontImage != nil && frontData == nil {
            throw PostCreationError.imageProcessingFailed
        }
        
        do {
            let dayKey = Date().tv_dayKey()
#if DEBUG
            print("[SupabaseManager] createPost dayKey=\(dayKey) tz=\(TimeZone.autoupdatingCurrent.identifier)")
#endif
            let capture = try await visionCaptureService.ensureCaptureForCurrentUser(
                visionGroupId: visionGroupId,
                dayKey: dayKey
            )
            
            try await postsService.createPost(
                backImageData: backData,
                frontImageData: frontData,
                visionId: habitId,
                visionCaptureId: capture.id
            )
        } catch {
            await MainActor.run { self.error = error.localizedDescription }
            throw error
        }
    }
    
    /// Optimized post creation with pre-compressed image data.
    /// Use this when images are already compressed (e.g., in PostCompletionView).
    func createPostOptimized(
        backImageData: Data,
        frontImageData: Data?,
        habitId: UUID,
        visionGroupId: UUID
    ) async throws {
        guard currentUser?.id != nil else { throw ServiceError.notAuthenticated }
        
        let dayKey = Date().tv_dayKey()
        
        // Run capture lookup and post creation - capture is usually cached/fast
        let capture = try await visionCaptureService.ensureCaptureForCurrentUser(
            visionGroupId: visionGroupId,
            dayKey: dayKey
        )
        
        try await postsService.createPost(
            backImageData: backImageData,
            frontImageData: frontImageData,
            visionId: habitId,
            visionCaptureId: capture.id
        )
        
        #if DEBUG
        print("[SupabaseManager] createPostOptimized completed for dayKey=\(dayKey)")
        #endif
    }
    
    /// Fetches posts for the home feed (friends only + user's own posts)
    func fetchFriendsPosts(completion: @escaping ([PostModel]?, String?) -> Void) {
        Task { do { let posts = try await postsService.fetchFriendsPosts(); completion(posts, nil) } catch { completion(nil, error.localizedDescription) } }
    }
    
    /// Fetches ALL posts (for admin/debug purposes - bypasses friends filter)
    /// Note: This should only be used for admin interfaces or debugging
    func fetchAllPosts(completion: @escaping ([PostModel]?, String?) -> Void) {
        Task { do { let posts = try await postsService.fetchAllPosts(); completion(posts, nil) } catch { completion(nil, error.localizedDescription) } }
    }
    
    // MARK: - Today's Visions and Posts
    
    /// Fetches today's posts for a specific vision
    func fetchTodaysPosts(for visionId: UUID, completion: @escaping ([PostModel]?, String?) -> Void) {
        guard let userId = currentUser?.id else { completion(nil, "User not authenticated"); return }
        Task { do { let posts = try await postsService.fetchTodaysPosts(for: visionId, userId: userId); completion(posts, nil) } catch { completion(nil, error.localizedDescription) } }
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
            friendRequestStatus = .some(.none) // Default value, will be set later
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
        
        #if DEBUG
        print("🔍 Searching for users with query: '\(query)'")
        print("🔍 Current user ID: \(currentUser?.id.description ?? "nil")")
        #endif
        
        Task { @MainActor in
            do {
                let users = try await friendsService.searchUsers(query: query)
                #if DEBUG
                print("🔍 Total users found before filtering: \(users.count)")
                for (index, user) in users.enumerated() {
                    print("🔍 User \(index + 1): ID=\(user.id), username=\(user.username), displayName=\(user.displayName)")
                }
                #endif

                // Filter out current user
                if let currentUserId = currentUser?.id.description {
                    let originalCount = users.count
                    let filteredUsers = users.filter { $0.id != currentUserId }
                    #if DEBUG
                    print("🔍 Filtered out current user (\(currentUserId)). Users after filtering: \(filteredUsers.count) (was \(originalCount))")
                    #endif
                    completion(filteredUsers, nil)
                } else {
                    #if DEBUG
                    print("❌ Failed to filter out current user")
                    #endif
                    completion([], "Failed to filter out current user")
                }
            } catch {
                #if DEBUG
                print("❌ Error searching users: \(error.localizedDescription)")
                #endif
                completion(nil, error.localizedDescription)
            }
        }
    }
    
    /// Sends a friend request
    func sendFriendRequest(to userId: String, completion: @escaping (Bool, String?) -> Void) {
        guard let addressee = UUID(uuidString: userId) else { completion(false, "Invalid user id"); return }
        Task { do { try await friendsService.sendFriendRequest(to: addressee); completion(true, nil) } catch { completion(false, error.localizedDescription) } }
    }
    
    /// Accepts a friend request
    func acceptFriendRequest(requestId: UUID, completion: @escaping (Bool, String?) -> Void) {
        Task { do { try await friendsService.accept(requestId: requestId); completion(true, nil) } catch { completion(false, error.localizedDescription) } }
    }
    
    /// Declines a friend request
    func declineFriendRequest(requestId: UUID, completion: @escaping (Bool, String?) -> Void) {
        Task { do { try await friendsService.decline(requestId: requestId); completion(true, nil) } catch { completion(false, error.localizedDescription) } }
    }
    
    /// Fetches accepted friends for the current user
    func fetchFriends(completion: @escaping ([UserSearchResult]?, String?) -> Void) {
        guard currentUser?.id != nil else { completion(nil, "User not authenticated"); return }
        Task { do { let users = try await friendsService.fetchFriends(); completion(users, nil) } catch { completion(nil, error.localizedDescription) } }
    }
    
    /// Removes a friend (unfriend)
    func removeFriend(friendUserId: String, completion: @escaping (Bool, String?) -> Void) {
        guard let fid = UUID(uuidString: friendUserId) else { completion(false, "Invalid user id"); return }
        Task { do { try await friendsService.remove(friendUserId: fid); completion(true, nil) } catch { completion(false, error.localizedDescription) } }
    }
    
    /// Enhanced fetchPendingFriendRequestsWithDetails with user details
    func fetchPendingFriendRequestsWithDetails(completion: @escaping ([(FriendRequest, UserSearchResult)]?, String?) -> Void) {
        guard currentUser?.id != nil else { completion(nil, "User not authenticated"); return }
        Task { do { let pairs = try await friendsService.fetchPendingRequestsWithDetails(); completion(pairs, nil) } catch { completion(nil, error.localizedDescription) } }
    }
    
    /// Fetches user's own posts for profile view (specific user)
    func fetchUserPosts(userId: UUID? = nil, completion: @escaping ([PostModel]?, String?) -> Void) {
        let target = userId ?? currentUser?.id
        guard let uid = target else { completion(nil, "User not authenticated"); return }
        Task { do { let posts = try await postsService.fetchUserPosts(userId: uid); completion(posts, nil) } catch { completion(nil, error.localizedDescription) } }
    }
    
    // MARK: - Today's Visions and Posts (Friends Only)
    
    /// Fetches today's posts for a specific vision (friends only + user's own)
    func fetchTodaysFriendsPosts(for visionId: UUID, completion: @escaping ([PostModel]?, String?) -> Void) {
        guard currentUser?.id != nil else {
            completion(nil, "User not authenticated")
            return
        }
        
        let calendar = Calendar.current
        let today = Date()
        let startOfDay = calendar.startOfDay(for: today)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
        
        #if DEBUG
        print("🔍 Fetching today's friends' posts for vision: \(visionId)")
        #endif
        
        Task {
            do {
                // The RLS policy will automatically filter to show only:
                // 1. User's own posts for this vision today
                // 2. Posts from accepted friends for this vision today
                let response = try await self.client.from("posts")
                    .select("""
                        id,
                        user_id,
                        vision_id,
                        image_url_back,
                        image_url_front,
                        created_at
                    """)
                    .eq("vision_id", value: visionId.uuidString)
                    .gte("created_at", value: ISO8601DateFormatter().string(from: startOfDay))
                    .lt("created_at", value: ISO8601DateFormatter().string(from: endOfDay))
                    .order("created_at", ascending: false)
                    .execute()
                
                if response.status == 200 {
                    do {
                        let posts = try JSONDecoder.tv().decode([PostModel].self, from: response.data)
                        #if DEBUG
                        print("✅ Successfully fetched \(posts.count) today's friends' posts for vision")
                        #endif
                        completion(posts, nil)
                    } catch {
                        #if DEBUG
                        print("❌ Error decoding today's friends' posts: \(error)")
                        #endif
                        completion([], nil)
                    }
                } else {
                    #if DEBUG
                    print("❌ Failed to fetch today's friends' posts - Status: \(response.status)")
                    #endif
                    completion(nil, "Failed to fetch today's posts")
                }
            } catch {
                #if DEBUG
                print("❌ Error fetching today's friends' posts: \(error.localizedDescription)")
                #endif
                completion(nil, error.localizedDescription)
            }
        }
    }
    
    // MARK: - Services
    lazy var commentsService: CommentsService = {
        CommentsService(client: client) { [weak self] in self?.currentUser?.id }
    }()
    
    lazy var visionCaptureService: VisionCaptureService = {
        VisionCaptureService(client: client) { [weak self] in self?.currentUser?.id }
    }()
    
    lazy var postsService: PostsService = {
        PostsService(
            client: client,
            realtimeRegistry: realtimeRegistry,
            getCurrentUser: { [weak self] in
                guard let id = self?.currentUser?.id else { return nil }
                return (id: id, profileId: id)
            },
            visionCaptureService: visionCaptureService
        )
    }()
    
    lazy var friendsService: FriendsService = {
        FriendsService(client: client) { [weak self] in self?.currentUser?.id }
    }()

    // New services
    lazy var authService: AuthService = {
        AuthService(client: client)
    }()

    lazy var profileService: ProfileService = {
        ProfileService(client: client) { [weak self] in self?.currentUser?.id }
    }()

    // Habit service wires through current user id
    lazy var habitsService: HabitService = {
        HabitService(client: client) { [weak self] in self?.currentUser?.id }
    }()

    // Boosts
    lazy var boostsService: BoostsService = {
        BoostsService(client: client) { [weak self] in self?.currentUser?.id }
    }()
    
    lazy var visionGroupsService: VisionGroupsService = {
        VisionGroupsService(client: client) { [weak self] in self?.currentUser?.id }
    }()
    
    // MARK: - Comment System
    
    /// Add a comment to a post
    func addComment(postId: UUID, commentText: String, visionCaptureId: UUID? = nil, completion: @escaping (Bool, String?) -> Void) {
        Task { @MainActor in
            do { _ = try await commentsService.addComment(postId: postId, text: commentText, visionCaptureId: visionCaptureId); completion(true, nil) }
            catch { completion(false, error.localizedDescription) }
        }
    }
    
    /// Fetch comments for a specific post with user information
    func fetchCommentsForPost(postId: UUID, visionCaptureId: UUID? = nil, limit: Int = 20, completion: @escaping ([CommentModel]?, String?) -> Void) {
        Task { @MainActor in
            do { let r = try await commentsService.fetchComments(postId: postId, visionCaptureId: visionCaptureId, limit: limit); completion(r, nil) }
            catch { completion(nil, error.localizedDescription) }
        }
    }
    
    /// Get comment count for a post
    func fetchCommentCount(postId: UUID, visionCaptureId: UUID? = nil, completion: @escaping (Int, String?) -> Void) {
        Task { @MainActor in
            do { let c = try await commentsService.countComments(postId: postId, visionCaptureId: visionCaptureId); completion(c, nil) }
            catch { completion(0, error.localizedDescription) }
        }
    }
    
    /// Delete a comment (only by the comment author)
    func deleteComment(commentId: UUID, completion: @escaping (Bool, String?) -> Void) {
        guard let uid = currentUser?.id else { completion(false, "User not authenticated"); return }
        Task { @MainActor in
            do { try await commentsService.deleteComment(commentId: commentId, userId: uid); completion(true, nil) }
            catch { completion(false, error.localizedDescription) }
        }
        }
        
    // MARK: - Realtime: Comments
    func startCommentsStream(postId: UUID, visionCaptureId: UUID? = nil, onInsert: @escaping (CommentModel) -> Void) {
        commentsService.startCommentsStream(postId: postId, visionCaptureId: visionCaptureId, onInsert: onInsert)
    }

    func stopCommentsStream() {
        commentsService.stopCommentsStream()
    }

    // MARK: - Realtime: Likes
    func startLikesStream(postId: UUID, onChange: @escaping () -> Void) {
        postsService.startLikesStream(postId: postId, onChange: onChange)
    }

    func stopLikesStream() {
        postsService.stopLikesStream()
    }

    // Likers list
    func fetchPostLikers(postId: UUID, limit: Int = 30, completion: @escaping ([UserSearchResult]?, String?) -> Void) {
        Task { @MainActor in
            do { let users = try await postsService.fetchPostLikers(postId: postId, limit: limit); completion(users, nil) }
            catch { completion(nil, error.localizedDescription) }
        }
    }

    // MARK: - Post management (delete)
    func deletePost(_ post: PostModel, completion: @escaping (Bool, String?) -> Void) {
        Task { @MainActor in
            do { try await postsService.deletePost(post: post); completion(true, nil) }
            catch { completion(false, error.localizedDescription) }
        }
    }

}

// No UserProfile or UserStats model definitions here - they're in UserProfile.swift
