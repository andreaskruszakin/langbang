import Foundation

@MainActor
protocol SubscriptionManagerProtocol: AnyObject {
    var isPremium: Bool { get }
    func canCreateHabit(currentCount: Int) -> Bool
    func canCreateVision(currentCount: Int) -> Bool
    var canUseScheduleAppBlocking: Bool { get }
    func fetchHabitCount() async -> Int
    func fetchVisionCount() async -> Int
    func syncPremiumStatusToDatabase() async
}
