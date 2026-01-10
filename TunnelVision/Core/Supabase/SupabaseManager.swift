import Foundation
import Supabase
import SwiftUI
import Auth
// import TunnelVisionCore

/// Central manager for Supabase client and authentication state.
/// Methods are organized into extensions for modularity.
public final class SupabaseManager: ObservableObject {
    
    // MARK: - Singleton
    
    public static let shared = SupabaseManager()
    
    // MARK: - Supabase Client
    
    public let client: SupabaseClient
    let realtimeHub: RealtimeHub
    
    var realtimeDiagnostics: RealtimeDiagnostics { realtimeHub.diagnostics }
    var realtimeClient: RealtimeClientV2 { realtimeHub.client }
    var realtimeRegistry: RealtimeRegistry { realtimeHub.registry }
    
    // MARK: - Repositories
    
    public lazy var repositoryRegistry = RepositoryRegistry(client: client)
    
//    public var repository: RepositoryProtocol {
//        repositoryRegistry.repository
//    }
    
    // MARK: - Managers (Lazy)
    
    lazy var profileManager: ProfileManager = ProfileManager(owner: self)
    lazy var authManager: AuthSessionManager = AuthSessionManager(owner: self)
    
    // MARK: - Published State
    
    @Published public var isAuthenticated = false
    @Published public var currentUser: User?
    @Published public var userProfile: UserProfile?
    @Published public var isLoading = false
    @Published public var error: String?
    @Published public var isInitialized = false
    
    // MARK: - Constants
    
    static let profileImageCacheKey = "SupabaseManager.profileImageURL"
    
    // MARK: - Init
    
    private init() {
        #if DEBUG
        let startTime = CFAbsoluteTimeGetCurrent()
        print("🔍 SupabaseManager: Initializing")
        #endif
        
        isLoading = true
        
        // Create Supabase client
        self.client = SupabaseClient(
            supabaseURL: SupabaseConfig.url,
            supabaseKey: SupabaseConfig.anonKey
        )
        self.realtimeHub = RealtimeHub(client: client.realtimeV2)
        
        // Configure URLCache on background thread
        DispatchQueue.global(qos: .utility).async {
            let memoryCapacity = 100 * 1024 * 1024 // 100 MB
            let diskCapacity = 500 * 1024 * 1024   // 500 MB
            let cache = URLCache(
                memoryCapacity: memoryCapacity,
                diskCapacity: diskCapacity,
                diskPath: "tunnelvision_urlcache"
            )
            DispatchQueue.main.async {
                URLCache.shared = cache
            }
        }
        
        // Bootstrap auth asynchronously
        Task { [weak self] in
            guard let self else { return }
            let auth = self.authManager
            auth.bootstrapSession()
            auth.setupAuthStateListener()
        }
        
        #if DEBUG
        let elapsed = (CFAbsoluteTimeGetCurrent() - startTime) * 1000
        print("✅ SupabaseManager: Init completed in \(String(format: "%.1f", elapsed))ms")
        #endif
    }
    
    // MARK: - Services (Lazy)
    
    lazy var authService: AuthService = {
        AuthService(client: client)
    }()
    
    lazy var profileService: ProfileService = {
            ProfileService(
                profileRepository: repositoryRegistry.profileRepository,
                habitRepository: repositoryRegistry.habitRepository,
                getCurrentUserId: { [weak self] in self?.currentUser?.id }
            )
        }()
    
    
    lazy var habitsService: HabitService = {
        HabitService(
            habitRepository: repositoryRegistry.habitRepository,
            visionRepository: repositoryRegistry.visionRepository,
            getCurrentUserId: { [weak self] in self?.currentUser?.id }
        )
    }()
    
    
    lazy var visionGroupsService: VisionGroupsService = {
        VisionGroupsService(
            visionRepository: repositoryRegistry.visionRepository,
            getCurrentUserId: { [weak self] in self?.currentUser?.id }
        )
    }()
    
    lazy var habitsCrudService: HabitsCrudService = {
        HabitsCrudService(
            habitRepository: repositoryRegistry.habitRepository,
            getCurrentUserId: { [weak self] in self?.currentUser?.id }
        )
    }()
    
    lazy var commentsService: CommentsService = {
            CommentsService(
                socialRepository: repositoryRegistry.socialRepository,
                getCurrentUserId: { [weak self] in self?.currentUser?.id }
            )
        }()
    
    lazy var postsService: PostsService = {
            PostsService(
                socialRepository: repositoryRegistry.socialRepository,
                realtimeRegistry: realtimeRegistry,
                getCurrentUser: { [weak self] in
                    guard let id = self?.currentUser?.id else { return nil }
                    return (id: id, profileId: id)
                },
            )
        }()
        
        lazy var friendsService: FriendsService = {
            FriendsService(
                socialRepository: repositoryRegistry.socialRepository,
                profileRepository: repositoryRegistry.profileRepository,
                getCurrentUserId: { [weak self] in self?.currentUser?.id }
            )
        }()

    lazy var visionCaptureService: VisionCaptureService = {
        VisionCaptureService(
            visionRepository: repositoryRegistry.visionRepository,
            getCurrentUser: { [weak self] in self?.currentUser?.id }
        )
    }()

    lazy var visionFeedService: VisionFeedServiceProtocol = {
        VisionFeedService(
            client: client,
            habitRepository: repositoryRegistry.habitRepository,
            visionRepository: repositoryRegistry.visionRepository,
            profileRepository: repositoryRegistry.profileRepository,
            socialRepository: repositoryRegistry.socialRepository,
            getCurrentUser: { [weak self] in self?.currentUser?.id }
        )
    }()


}
