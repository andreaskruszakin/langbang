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
        
        // Configure a shared URLCache to avoid re-downloading images
        let memoryCapacity = 100 * 1024 * 1024 // 100 MB
        let diskCapacity = 500 * 1024 * 1024   // 500 MB
        let cache = URLCache(memoryCapacity: memoryCapacity, diskCapacity: diskCapacity, diskPath: "tunnelvision_urlcache")
        URLCache.shared = cache
        
        // Check for existing session on init
        Task { [weak self] in
            do {
                #if DEBUG
                print("🔍 SupabaseManager: Checking for existing session")
                #endif
                let session = try await self?.client.auth.session
                if let user = session?.user {
                    #if DEBUG
                    print("✅ SupabaseManager: Found existing session for user \(user.id)")
                    #endif
                    await self?.updateAuthState(user: user)
                } else {
                    #if DEBUG
                    print("❌ SupabaseManager: No user in existing session")
                    #endif
                    await self?.updateAuthState(user: nil)
                }
            } catch {
                // No active session
                #if DEBUG
                print("❌ SupabaseManager: No active session found - \(error.localizedDescription)")
                #endif
                await self?.updateAuthState(user: nil)
            }
            
            // Mark initialization as complete
            await MainActor.run {
                self?.isLoading = false
                self?.isInitialized = true
                #if DEBUG
                print("✅ SupabaseManager: Initialization complete")
                #endif
            }
        }
        
        // Start listening for auth changes
        setupAuthStateListener()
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

    // MARK: - Password reset
    func sendPasswordReset(email: String, completion: @escaping (Bool, String?) -> Void) {
        Task { [weak self] in
            do {
                try await self?.authService.resetPassword(email: email)
                await MainActor.run { completion(true, nil) }
            } catch {
                await MainActor.run { completion(false, error.localizedDescription) }
            }
        }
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
    
    /// Creates a user profile after registration (delegates to ProfileService)
    func createUserProfile(username: String, displayName: String, completion: @escaping (Bool, String?) -> Void) {
        // Check availability first to preserve existing UX
        checkUsernameAvailability(username) { [weak self] isAvailable, error in
            if let error = error { completion(false, error); return }
            if !isAvailable { completion(false, "Username already taken"); return }
            self?.isLoading = true
            Task { [weak self] in
                do {
                    let profile = try await self?.profileService.createProfile(username: username, displayName: displayName)
                    await MainActor.run { [weak self] in
                        if let p = profile { self?.userProfile = p }
                        self?.isLoading = false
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
    
    /// Check if username is available (delegates to ProfileService)
    private func checkUsernameAvailability(_ username: String, completion: @escaping (Bool, String?) -> Void) {
        Task {
            do { let ok = try await profileService.isUsernameAvailable(username); await MainActor.run { completion(ok, nil) } }
            catch { await MainActor.run { completion(false, error.localizedDescription) } }
        }
    }
    
    /// Fetches the user profile using ProfileService
    func fetchUserProfile() {
        guard let uid = currentUser?.id else { return }
        isLoading = true
        Task { [weak self] in
            do {
                let profile = try await self?.profileService.fetchProfile(id: uid)
                await MainActor.run { [weak self] in
                    if let p = profile { self?.userProfile = p }
                    self?.isLoading = false
                }
            } catch {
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
        guard !newDisplayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            completion(false, "Display name cannot be empty"); return
        }
        isLoading = true
        Task { [weak self] in
            do {
                try await self?.profileService.updateDisplayName(newDisplayName)
                await MainActor.run { [weak self] in
                    if let p = self?.userProfile {
                        self?.userProfile = UserProfile(id: p.id, username: p.username, displayName: newDisplayName, profileImageUrl: p.profileImageUrl, createdAt: p.createdAt, stats: p.stats)
                    }
                    self?.isLoading = false
                    completion(true, nil)
                }
            } catch {
                await MainActor.run { [weak self] in
                    self?.isLoading = false
                    completion(false, error.localizedDescription)
                }
            }
        }
    }
    
    /// Updates the user's username after checking availability
    func updateUsername(_ newUsername: String, completion: @escaping (Bool, String?) -> Void) {
        guard !newUsername.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            completion(false, "Username cannot be empty")
            return
        }
        
        if let currentProfile = userProfile, currentProfile.username == newUsername { completion(true, nil); return }
        isLoading = true
        checkUsernameAvailability(newUsername) { [weak self] isAvailable, error in
            guard let self else { return }
            if let e = error { completion(false, e); return }
            if !isAvailable { completion(false, "Username already taken"); return }
            Task { [weak self] in
                do {
                    try await self?.profileService.updateUsername(newUsername)
                    await MainActor.run { [weak self] in
                        if let p = self?.userProfile {
                            self?.userProfile = UserProfile(id: p.id, username: newUsername, displayName: p.displayName, profileImageUrl: p.profileImageUrl, createdAt: p.createdAt, stats: p.stats)
                        }
                        self?.isLoading = false
                        completion(true, nil)
                    }
                } catch {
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
        guard !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            completion(false, "Username and display name cannot be empty"); return
        }
        let needsUsernameCheck = userProfile?.username != username
        if needsUsernameCheck {
            checkUsernameAvailability(username) { [weak self] isAvailable, error in
                if let error = error { completion(false, error); return }
                if !isAvailable { completion(false, "Username already taken"); return }
                self?.performProfileUpdateDelegating(username: username, displayName: displayName, completion: completion)
            }
        } else {
            performProfileUpdateDelegating(username: username, displayName: displayName, completion: completion)
        }
    }

    private func performProfileUpdateDelegating(username: String, displayName: String, completion: @escaping (Bool, String?) -> Void) {
        isLoading = true
        Task { [weak self] in
            do {
                try await self?.profileService.updateProfile(username: username, displayName: displayName)
                await MainActor.run { [weak self] in
                    if let p = self?.userProfile {
                        self?.userProfile = UserProfile(id: p.id, username: username, displayName: displayName, profileImageUrl: p.profileImageUrl, createdAt: p.createdAt, stats: p.stats)
                    }
                    self?.isLoading = false
                    completion(true, nil)
                }
            } catch {
                await MainActor.run { [weak self] in
                    self?.isLoading = false
                    completion(false, error.localizedDescription)
                }
            }
        }
    }
    
    // MARK: - Profile Image Upload
    
    /// Uploads a profile image using ProfileService and updates local state
    func uploadProfileImage(_ image: UIImage, completion: @escaping (Bool, String?) -> Void) {
        guard let uid = currentUser?.id else { completion(false, "User not authenticated"); return }
        guard let imageData = image.compressedForProfile() else { completion(false, "Failed to process image"); return }
        isLoading = true
        let userFolder = uid.uuidString.lowercased()
        let fileName = "profile_\(userFolder)_\(Int(Date().timeIntervalSince1970)).jpg"
        let filePath = "\(userFolder)/\(fileName)"
        Task { [weak self] in
            do {
                let url = try await self?.profileService.uploadAvatar(imageData, filePath: filePath)
                if let s = url?.absoluteString {
                    try await self?.profileService.updateProfileImageURL(s)
                    await MainActor.run { [weak self] in
                        if let p = self?.userProfile {
                            self?.userProfile = UserProfile(id: p.id, username: p.username, displayName: p.displayName, profileImageUrl: s, createdAt: p.createdAt, stats: p.stats)
                        }
                        self?.isLoading = false
                        completion(true, s)
                    }
                } else {
                    await MainActor.run { [weak self] in
                        self?.isLoading = false
                        completion(false, "Upload failed")
                    }
                }
            } catch {
                await MainActor.run { [weak self] in
                    self?.isLoading = false
                    completion(false, error.localizedDescription)
                }
            }
        }
    }
    
    /// Updates the user's profile image URL (delegates to ProfileService)
    func updateProfileImageUrl(_ imageUrl: String, completion: @escaping (Bool, String?) -> Void) {
        isLoading = true
        Task { [weak self] in
            do {
                try await self?.profileService.updateProfileImageURL(imageUrl)
                await MainActor.run { [weak self] in
                    if let p = self?.userProfile {
                        self?.userProfile = UserProfile(id: p.id, username: p.username, displayName: p.displayName, profileImageUrl: imageUrl, createdAt: p.createdAt, stats: p.stats)
                    }
                    self?.isLoading = false
                    completion(true, nil)
                }
            } catch {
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
                try await self?.authService.signOut()
                await MainActor.run { [weak self] in
                    self?.currentUser = nil
                    self?.isAuthenticated = false
                    self?.userProfile = nil
                    completion(true, nil)
                }
            } catch {
                await MainActor.run { [weak self] in
                    self?.error = error.localizedDescription
                    completion(false, error.localizedDescription)
                }
            }
        }
    }
    
    // MARK: - Social Authentication
    
    /* Removing Google Sign-In per user request */
    
    /// Real Sign in with Apple → Supabase using ID token + nonce
    func signInWithApple(completion: @escaping (Bool, String?) -> Void) {
        let nonce = Self.randomNonceString()
        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.requestedScopes = [.fullName, .email]
        request.nonce = Self.sha256(nonce)

        let coordinator = AppleSignInCoordinator(owner: self, nonce: nonce, completion: completion)
        self.appleSignInCoordinator = coordinator

        let controller = ASAuthorizationController(authorizationRequests: [request])
        controller.delegate = coordinator
        controller.presentationContextProvider = coordinator
        DispatchQueue.main.async {
            controller.performRequests()
        }
    }

    // MARK: - Email/Password Auth
    func signUp(email: String, password: String, completion: @escaping (Bool, String?) -> Void) {
        Task { [weak self] in
            guard let self else { return }
            do {
                let res = try await client.auth.signUp(email: email, password: password)
                if let session = res.session {
                    let user = session.user
                    await MainActor.run {
                        self.currentUser = user
                        self.isAuthenticated = true
                        // New email/password signups should continue to onboarding
                        AuthFlowManager.shared.currentState = .profileName
                    }
                    completion(true, nil)
                } else if res.user != nil {
                    // If the project doesn't require email confirmations, no session means
                    // supabase-swift didn't return it yet. Try to sign in immediately.
                    do {
                        let session = try await client.auth.signIn(email: email, password: password)
                        await MainActor.run {
                            self.currentUser = session.user
                            self.isAuthenticated = true
                            AuthFlowManager.shared.currentState = .profileName
                        }
                        completion(true, nil)
                    } catch {
                        completion(false, error.localizedDescription)
                    }
                } else {
                    completion(false, "Sign up failed. Try again.")
                }
            } catch {
                completion(false, error.localizedDescription)
            }
        }
    }

    func signIn(email: String, password: String, completion: @escaping (Bool, String?) -> Void) {
        Task { [weak self] in
            guard let self else { return }
            do {
                let result = try await authService.signIn(email: email, password: password)
                await MainActor.run {
                    self.currentUser = result.user
                    self.isAuthenticated = true
                }
                completion(true, nil)
            } catch {
                completion(false, error.localizedDescription)
            }
        }
    }

    // Retain coordinator until callback completes
    private var appleSignInCoordinator: AppleSignInCoordinator?

    // Coordinator to bridge ASAuthorization callbacks
    private final class AppleSignInCoordinator: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
        weak var owner: SupabaseManager?
        let nonce: String
        let completion: (Bool, String?) -> Void

        init(owner: SupabaseManager, nonce: String, completion: @escaping (Bool, String?) -> Void) {
            self.owner = owner
            self.nonce = nonce
            self.completion = completion
        }

        func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
            UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .first?.windows.first ?? UIWindow()
        }

        func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let identityTokenData = credential.identityToken,
                  let idToken = String(data: identityTokenData, encoding: .utf8) else {
                completion(false, "Missing Apple ID token")
                owner?.appleSignInCoordinator = nil
                return
            }

            Task { [weak self] in
                guard let self, let owner = self.owner else { return }
                do {
                    let user = try await owner.authService.signInWithApple(idToken: idToken, nonce: self.nonce)
                    await MainActor.run {
                        owner.currentUser = user
                        owner.isAuthenticated = true
                    }
                    owner.checkIfUserProfileExists(userId: user.id.description) { ok, message in
                        DispatchQueue.main.async {
                            if ok, message == "profile_needed" {
                                AuthFlowManager.shared.currentState = .profileName
                            } else {
                                AuthFlowManager.shared.currentState = .complete
                            }
                        }
                    }
                    completion(true, nil)
            } catch {
                    await MainActor.run { owner.error = error.localizedDescription }
                    completion(false, error.localizedDescription)
                }
                owner.appleSignInCoordinator = nil
            }
        }

        func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
            completion(false, error.localizedDescription)
            owner?.appleSignInCoordinator = nil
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
        var image_url_front: String
        var caption: String?
        var created_at: Date?
        var is_pinned: Bool? // optional to avoid breaking older rows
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
    
    /// Uploads both post images (back and front camera) to Supabase Storage and creates a post record
    func createPost(backImage: UIImage, frontImage: UIImage, visionId: UUID, caption: String?, completion: @escaping (Bool, String?) -> Void) {
        guard let _ = currentUser?.id else {
            completion(false, "User not authenticated")
            return
        }
        
        isLoading = true
        Task { [weak self] in
            defer { Task { @MainActor in self?.isLoading = false } }
            do {
                guard let backData = ImageCompression.prepareImageForUpload(backImage),
                      let frontData = ImageCompression.prepareImageForUpload(frontImage) else {
                    completion(false, "Failed to process images"); return
                }
                try await postsService.createPost(backImageData: backData, frontImageData: frontData, visionId: visionId, caption: caption)
                        completion(true, nil)
            } catch {
                    self?.error = error.localizedDescription
                    completion(false, error.localizedDescription)
            }
        }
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
        
        #if DEBUG
        print("🔍 Searching for users with query: '\(query)'")
        print("🔍 Current user ID: \(currentUser?.id.description ?? "nil")")
        #endif
        
        Task { [weak self] in
            do {
                let users = try await friendsService.searchUsers(query: query)
                #if DEBUG
                print("🔍 Total users found before filtering: \(users.count)")
                for (index, user) in users.enumerated() {
                    print("🔍 User \(index + 1): ID=\(user.id), username=\(user.username), displayName=\(user.displayName)")
                }
                #endif

                // Filter out current user
                if let currentUserId = self?.currentUser?.id.description {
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
        guard let userId = currentUser?.id else {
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
                    print("❌ Failed to fetch today's friends' posts - Status: \(response?.status ?? -1)")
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
    
    /// Fetches the most recent post for a specific vision (user's own posts only)
    func fetchMostRecentPost(for visionId: UUID, completion: @escaping (PostModel?, String?) -> Void) {
        guard let uid = currentUser?.id else { completion(nil, "User not authenticated"); return }
        Task { do { let post = try await postsService.fetchMostRecentPost(visionId: visionId, userId: uid); completion(post, nil) } catch { completion(nil, error.localizedDescription) } }
    }
    
    /// Fetches all posts for a specific vision (user's own posts only) ordered by date (newest first)
    func fetchVisionPosts(for visionId: UUID, completion: @escaping ([PostModel]?, String?) -> Void) {
        guard let uid = currentUser?.id else { completion(nil, "User not authenticated"); return }
        Task { do { let posts = try await postsService.fetchVisionPosts(visionId: visionId, userId: uid); completion(posts, nil) } catch { completion(nil, error.localizedDescription) } }
    }
    
    // MARK: - Services
    lazy var commentsService: CommentsService = {
        CommentsService(client: client) { [weak self] in self?.currentUser?.id }
    }()
    
    lazy var postsService: PostsService = {
        PostsService(client: client) { [weak self] in
            guard let id = self?.currentUser?.id else { return nil }
            return (id: id, profileId: id)
        }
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
    
    // MARK: - Comment System
    
    /// Add a comment to a post
    func addComment(postId: UUID, commentText: String, completion: @escaping (Bool, String?) -> Void) {
        Task {
            do { try await commentsService.addComment(postId: postId, text: commentText); completion(true, nil) }
            catch { completion(false, error.localizedDescription) }
        }
    }
    
    /// Fetch comments for a specific post with user information
    func fetchCommentsForPost(postId: UUID, limit: Int = 20, completion: @escaping ([CommentModel]?, String?) -> Void) {
        Task { do { let r = try await commentsService.fetchComments(postId: postId, limit: limit); completion(r, nil) } catch { completion(nil, error.localizedDescription) } }
    }
    
    /// Get comment count for a post
    func fetchCommentCount(postId: UUID, completion: @escaping (Int, String?) -> Void) {
        Task { do { let c = try await commentsService.countComments(postId: postId); completion(c, nil) } catch { completion(0, error.localizedDescription) } }
    }
    
    /// Delete a comment (only by the comment author)
    func deleteComment(commentId: UUID, completion: @escaping (Bool, String?) -> Void) {
        guard let uid = currentUser?.id else { completion(false, "User not authenticated"); return }
        Task { do { try await commentsService.deleteComment(commentId: commentId, userId: uid); completion(true, nil) } catch { completion(false, error.localizedDescription) } }
        }
        
    // MARK: - Realtime: Comments
    func startCommentsStream(postId: UUID, onInsert: @escaping (CommentModel) -> Void) {
        Task {
            do { try await commentsService.startCommentsStream(postId: postId, onInsert: onInsert) }
            catch {
                #if DEBUG
                print("❌ Failed to start comments realtime: \(error)")
                #endif
            }
        }
    }

    func stopCommentsStream() {
        Task { await commentsService.stopCommentsStream() }
    }

    // MARK: - Realtime: Likes
    func startLikesStream(postId: UUID, onChange: @escaping () -> Void) {
        Task { await postsService.startLikesStream(postId: postId, onChange: onChange) }
    }

    func stopLikesStream() {
        Task { await postsService.stopLikesStream() }
    }

    // Likers list
    func fetchPostLikers(postId: UUID, limit: Int = 30, completion: @escaping ([UserSearchResult]?, String?) -> Void) {
        Task { do { let users = try await postsService.fetchPostLikers(postId: postId, limit: limit); completion(users, nil) } catch { completion(nil, error.localizedDescription) } }
    }

    // MARK: - Post management (delete)
    func deletePost(_ post: PostModel, completion: @escaping (Bool, String?) -> Void) {
        Task {
            do { try await postsService.deletePost(post: post); completion(true, nil) }
            catch { completion(false, error.localizedDescription) }
        }
    }

    // MARK: - Pin Post
    func pinPost(postId: UUID, isPinned: Bool = true, completion: @escaping (Bool, String?) -> Void) {
        Task {
            do { try await postsService.pinPost(postId: postId, isPinned: isPinned); completion(true, nil) }
            catch { completion(false, error.localizedDescription) }
        }
    }
}

// No UserProfile or UserStats model definitions here - they're in UserProfile.swift
