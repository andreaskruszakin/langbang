import Foundation
import Supabase
import SwiftUI

/// Central composition root for the application.
/// 
/// This class owns all core dependencies and wires them together at app launch.
/// It replaces the scattered SupabaseManager.shared usages with explicit dependency injection.
///
/// ## Usage
/// - Created once in TunnelVisionApp
/// - Injected via SwiftUI Environment
/// - ViewModels receive dependencies via init parameters or Environment
///
/// ## Architecture
/// ```
/// AppDependencies (composition root)
/// ├── SupabaseClientProvider (client + realtime)
/// ├── AuthStore (auth state)
/// ├── RepositoryRegistry (data access)
/// └── Feature Services (business logic)
/// ```
@MainActor
final class AppDependencies: ObservableObject {
    
    // MARK: - Core Infrastructure
    
    /// Supabase client and realtime hub
    let clientProvider: SupabaseClientProvider
    
    /// Auth state management
    let authStore: AuthStore
    
    /// Auth session manager
    lazy var authManager: AuthSessionManager = {
        AuthSessionManager(client: clientProvider.client, store: authStore)
    }()
    
    /// Auth bootstrapper (handles session restore and state listener)
    lazy var authBootstrapper: AuthBootstrapper = {
        AuthBootstrapper(authManager: authManager)
    }()
    
    /// Auth coordinator (handles auth flow state)
    lazy var authCoordinator: AuthCoordinator = {
        AuthCoordinator(authStore: authStore)
    }()
    
    // MARK: - Repositories
    
    /// Repository registry for data access
    lazy var repositoryRegistry: RepositoryRegistry = {
        RepositoryRegistry(client: clientProvider.client)
    }()
    
    // MARK: - Convenience Accessors
    
    var client: SupabaseClient { clientProvider.client }
    var realtimeHub: RealtimeHub { clientProvider.realtimeHub }
    var realtimeClient: RealtimeClientV2 { clientProvider.realtimeClient }
    var realtimeRegistry: RealtimeRegistry { clientProvider.realtimeRegistry }
    
    // MARK: - Feature Services
    
    lazy var authService: AuthService = {
        AuthService(client: clientProvider.client)
    }()
    
    lazy var profileService: ProfileService = {
        ProfileService(
            profileRepository: repositoryRegistry.profileRepository,
            habitRepository: repositoryRegistry.habitRepository,
            sessionProvider: authStore
        )
    }()
    
    lazy var profileManager: ProfileManager = {
        ProfileManager(store: authStore, service: profileService)
    }()
    
    lazy var visionService: VisionService = {
        VisionService(
            habitRepository: repositoryRegistry.habitRepository,
            visionRepository: repositoryRegistry.visionRepository,
            sessionProvider: authStore
        )
    }()
    
    lazy var habitService: HabitService = {
        HabitService(
            habitRepository: repositoryRegistry.habitRepository,
            visionRepository: repositoryRegistry.visionRepository,
            sessionProvider: authStore,
            visionService: visionService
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
            friendRepository: repositoryRegistry.friendRepository,
            profileRepository: repositoryRegistry.profileRepository,
            sessionProvider: authStore
        )
    }()
    
    lazy var blockConfigService: HabitBlockConfigService = {
        HabitBlockConfigService(
            habitRepository: repositoryRegistry.habitRepository
        )
    }()
    
    // MARK: - Init
    
    /// Creates the composition root with all dependencies.
    /// 
    /// - Parameters:
    ///   - clientProvider: Custom client provider (for testing)
    ///   - authStore: Custom auth store (for testing)
    init(
        clientProvider: SupabaseClientProvider? = nil,
        authStore: AuthStore? = nil
    ) {
        self.clientProvider = clientProvider ?? SupabaseClientProvider.shared
        self.authStore = authStore ?? .shared
        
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
        
        // Trigger lazy init of auth coordinator to start observation
        _ = authCoordinator
        
        // Bootstrap auth
        Task { [weak self] in
            guard let self else { return }
            self.authBootstrapper.bootstrap()
        }
    }
    
    // MARK: - Legacy Compatibility
    
    /// Provides access to SupabaseManager for legacy code during migration.
    /// ⚠️ DEPRECATED: Use specific dependencies instead.
    @available(*, deprecated, message: "Use specific dependencies (authStore, repositoryRegistry, etc.) instead")
    var supabaseManager: SupabaseManager { SupabaseManager.shared }
}

// MARK: - Environment Key

private struct AppDependenciesKey: EnvironmentKey {
    static let defaultValue: AppDependencies? = nil
}

extension EnvironmentValues {
    var appDependencies: AppDependencies {
        get {
            guard let deps = self[AppDependenciesKey.self] else {
                preconditionFailure("AppDependencies must be injected via .withAppDependencies(_:).")
            }
            return deps
        }
        set { self[AppDependenciesKey.self] = newValue }
    }
}

// MARK: - Convenience Extensions for Views

extension View {
    /// Injects app dependencies into the environment.
    func withAppDependencies(_ dependencies: AppDependencies) -> some View {
        self.environment(\.appDependencies, dependencies)
            .environmentObject(dependencies.authStore)
    }
}
