import Foundation

/// Centralized subscription status manager.
/// Uses app-owned paywall presentation backed by RevenueCat subscription state.
@MainActor
final class SubscriptionManager: SubscriptionManagerProtocol {
    /// Free tier limits
    static let freeHabitLimit = 3
    static let freeVisionLimit = 1
    
    private let visionRepository: VisionRepositoryProtocol
    private let profileRepository: ProfileRepositoryProtocol
    private let habitRepository: HabitRepositoryProtocol
    private let authStore: AuthStoreProtocol
    private let subscriptionStatusProvider: SubscriptionStatusProviding
    
    init(
        visionRepository: VisionRepositoryProtocol,
        profileRepository: ProfileRepositoryProtocol,
        habitRepository: HabitRepositoryProtocol,
        authStore: AuthStoreProtocol,
        subscriptionStatusProvider: SubscriptionStatusProviding
    ) {
        self.visionRepository = visionRepository
        self.profileRepository = profileRepository
        self.habitRepository = habitRepository
        self.authStore = authStore
        self.subscriptionStatusProvider = subscriptionStatusProvider
    }
    
    // MARK: - Subscription Status
    
    /// Check if user has an active subscription (premium access).
    var isPremium: Bool {
        subscriptionStatusProvider.isActive
    }
    
    /// Check if user can create more habits (within free limit or premium).
    func canCreateHabit(currentCount: Int) -> Bool {
        isPremium || currentCount < Self.freeHabitLimit
    }
    
    /// Check if user can create more visions (within free limit or premium).
    func canCreateVision(currentCount: Int) -> Bool {
        isPremium || currentCount < Self.freeVisionLimit
    }
    
    /// Check if user can use app blocking for schedule habits (premium only).
    /// Timer habits always have app blocking access.
    var canUseScheduleAppBlocking: Bool {
        isPremium
    }
    
    // MARK: - Count Fetching
    
    /// Fetch total habit count for the current user.
    func fetchHabitCount() async -> Int {
        guard let userId = authStore.session?.userId else { return 0 }
        if let cachedCount = await habitRepository.fetchCachedHabitCount(userId: userId) {
            return cachedCount
        }
        do {
            let habits = try await habitRepository.fetchHabits(userId: userId)
            return habits.count
        } catch {
            return 0
        }
    }
    
    /// Fetch total vision count for the current user.
    func fetchVisionCount() async -> Int {
        guard let userId = authStore.session?.userId else { return 0 }
        do {
            let groups = try await visionRepository.fetchVisionGroups(userId: userId)
            return groups.count
        } catch {
            return 0
        }
    }
    
    // MARK: - Premium Status Sync
    
    /// Sync premium status to the database so other users can see the PRO badge.
    /// Call this after purchase success or on app launch when subscription is active.
    func syncPremiumStatusToDatabase() async {
        guard let userId = authStore.session?.userId else { return }
        
        do {
            var profile = try await profileRepository.fetchProfile(id: userId)
            profile.isPremium = isPremium
            _ = try await profileRepository.updateProfile(profile)
        } catch {
        }
    }
}
