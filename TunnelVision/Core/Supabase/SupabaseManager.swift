import Foundation
import Supabase
import SwiftUI
import Auth
import Combine
// import TunnelVisionCore

/// Central manager for Supabase client and authentication state.
/// Methods are organized into extensions for modularity.
@MainActor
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
    
    public let authStore: AuthStore
    public private(set) lazy var authCoordinator = AuthCoordinator(authStore: authStore)
    
    lazy var profileManager: ProfileManager = ProfileManager(store: authStore, service: profileService)
    lazy var authManager: AuthSessionManager = AuthSessionManager(client: client, store: authStore)
    
    // MARK: - Constants
    
    static let profileImageCacheKey = "SupabaseManager.profileImageURL"
    
    // MARK: - Init
    
    private init() {
        #if DEBUG
        let startTime = CFAbsoluteTimeGetCurrent()
        print("🔍 SupabaseManager: Initializing")
        #endif
        
        self.authStore = .shared
        
        // Create Supabase client
        self.client = SupabaseClient(
            supabaseURL: SupabaseConfig.url,
            supabaseKey: SupabaseConfig.anonKey
        )
        self.realtimeHub = RealtimeHub(client: client.realtimeV2)
        
        _ = authCoordinator // Trigger lazy init to start observation
        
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

    // Removed setupAuthStoreSync as properties are now computed
    
    // MARK: - Services (Lazy)
    
    lazy var authService: AuthService = {
        AuthService(client: client)
    }()
    
    lazy var profileService: ProfileService = {
            ProfileService(
                profileRepository: repositoryRegistry.profileRepository,
                habitRepository: repositoryRegistry.habitRepository,
                sessionProvider: authStore
            )
        }()
    
    
    lazy var habitsService: HabitService = {
        HabitService(
            habitRepository: repositoryRegistry.habitRepository,
            visionRepository: repositoryRegistry.visionRepository,
            sessionProvider: authStore,
            visionGroupsService: visionGroupsService
        )
    }()
    
    
    lazy var visionGroupsService: VisionGroupsService = {
        VisionGroupsService(
            visionRepository: repositoryRegistry.visionRepository,
            sessionProvider: authStore
        )
    }()
    
    lazy var habitsCrudService: HabitsCrudService = {
        HabitsCrudService(
            habitRepository: repositoryRegistry.habitRepository,
            sessionProvider: authStore
        )
    }()
    
    lazy var friendsService: FriendsService = {
            FriendsService(
                socialRepository: repositoryRegistry.socialRepository,
                profileRepository: repositoryRegistry.profileRepository,
                sessionProvider: authStore
            )
        }()

    lazy var visionCaptureService: VisionCaptureService = {
        VisionCaptureService(
            visionRepository: repositoryRegistry.visionRepository,
            sessionProvider: authStore
        )
    }()

//    lazy var visionFeedService: VisionFeedServiceProtocol = {
//        VisionFeedService(
//            client: client,
//            habitRepository: repositoryRegistry.habitRepository,
//            visionRepository: repositoryRegistry.visionRepository,
//            profileRepository: repositoryRegistry.profileRepository,
//            socialRepository: repositoryRegistry.socialRepository,
//            getCurrentUser: { [weak self] in self?.currentUser?.id }
//        )
//    }()


}
