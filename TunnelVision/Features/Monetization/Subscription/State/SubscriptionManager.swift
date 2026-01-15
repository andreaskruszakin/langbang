import Foundation
import SuperwallKit

/// Centralized subscription status manager.
/// Uses custom PaywallView for paywall presentation instead of Superwall placements.
@MainActor
final class SubscriptionManager: ObservableObject {
    static let shared = SubscriptionManager()
    
    /// Free tier limits
    static let freeHabitLimit = 3
    static let freeVisionLimit = 1
    
    private let visionRepository: VisionRepositoryProtocol
    private let profileRepository: ProfileRepositoryProtocol
    private let habitRepository: HabitRepositoryProtocol
    
    private init() {
        let supabase = SupabaseManager.shared
        self.visionRepository = supabase.repositoryRegistry.visionRepository
        self.profileRepository = supabase.repositoryRegistry.profileRepository
        self.habitRepository = supabase.repositoryRegistry.habitRepository
    }
    
    // MARK: - Subscription Status
    
    /// Check if user has an active subscription (premium access).
    var isPremium: Bool {
        Superwall.shared.subscriptionStatus.isActive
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
        guard let userId = AuthStore.shared.currentUser?.id else { return 0 }
        do {
            let habits = try await self.habitRepository.fetchHabits(userId: userId)
            return habits.count
        } catch {
            #if DEBUG
            print("[SubscriptionManager] Failed to fetch habit count: \(error)")
            #endif
            return 0
        }
    }
    
    /// Fetch total vision count for the current user.
    func fetchVisionCount() async -> Int {
        guard let userId = AuthStore.shared.currentUser?.id else { return 0 }
        do {
            let groups = try await self.visionRepository.fetchVisionGroups(userId: userId)
            return groups.count
        } catch {
            #if DEBUG
            print("[SubscriptionManager] Failed to fetch vision count: \(error)")
            #endif
            return 0
        }
    }
    
    // MARK: - Premium Status Sync
    
    /// Sync premium status to the database so other users can see the PRO badge.
    /// Call this after purchase success or on app launch when subscription is active.
    func syncPremiumStatusToDatabase() async {
        guard let userId = AuthStore.shared.currentUser?.id else { return }
        
        do {
            var profile = try await self.profileRepository.fetchProfile(id: userId)
            profile.isPremium = isPremium
            _ = try await self.profileRepository.updateProfile(profile)
            
            #if DEBUG
            print("[SubscriptionManager] Synced premium status: \(isPremium)")
            #endif
        } catch {
            #if DEBUG
            print("[SubscriptionManager] Failed to sync premium status: \(error)")
            #endif
        }
    }
}
