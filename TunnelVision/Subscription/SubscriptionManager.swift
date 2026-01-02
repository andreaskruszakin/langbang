import Foundation
import SuperwallKit

/// Centralized subscription status manager using Superwall.
@MainActor
final class SubscriptionManager: ObservableObject {
    static let shared = SubscriptionManager()
    
    /// Free tier limits
    static let freeHabitLimit = 3
    static let freeVisionLimit = 1
    
    private init() {}
    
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
    
    // MARK: - Count Fetching
    
    /// Fetch total habit count for the current user.
    func fetchHabitCount() async -> Int {
        guard let userId = SupabaseManager.shared.currentUser?.id else { return 0 }
        do {
            let response = try await SupabaseManager.shared.client
                .from("habits")
                .select("id", head: true, count: .exact)
                .eq("user_id", value: userId.uuidString.lowercased())
                .eq("is_archived", value: false)
                .execute()
            return response.count ?? 0
        } catch {
            #if DEBUG
            print("[SubscriptionManager] Failed to fetch habit count: \(error)")
            #endif
            return 0
        }
    }
    
    /// Fetch total vision count for the current user.
    func fetchVisionCount() async -> Int {
        guard let userId = SupabaseManager.shared.currentUser?.id else { return 0 }
        do {
            let response = try await SupabaseManager.shared.client
                .from("vision_groups")
                .select("id", head: true, count: .exact)
                .eq("user_id", value: userId.uuidString.lowercased())
                .execute()
            return response.count ?? 0
        } catch {
            #if DEBUG
            print("[SubscriptionManager] Failed to fetch vision count: \(error)")
            #endif
            return 0
        }
    }
    
    // MARK: - Paywall Triggers
    
    /// Register paywall placement for habit limit.
    /// - Parameter feature: Code to execute if user has access (premium or within limit).
    func registerHabitCreation(currentCount: Int, feature: @escaping () -> Void) {
        if canCreateHabit(currentCount: currentCount) {
            feature()
        } else {
            Superwall.shared.register(
                placement: "habit_limit_reached",
                params: ["current_count": currentCount, "limit": Self.freeHabitLimit]
            ) {
                // Feature executes after successful purchase
                feature()
            }
        }
    }
    
    /// Register paywall placement for vision limit.
    /// - Parameter feature: Code to execute if user has access (premium or within limit).
    func registerVisionCreation(currentCount: Int, feature: @escaping () -> Void) {
        if canCreateVision(currentCount: currentCount) {
            feature()
        } else {
            Superwall.shared.register(
                placement: "vision_limit_reached",
                params: ["current_count": currentCount, "limit": Self.freeVisionLimit]
            ) {
                // Feature executes after successful purchase
                feature()
            }
        }
    }
}
