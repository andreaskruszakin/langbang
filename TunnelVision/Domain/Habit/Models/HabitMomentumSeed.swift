import Foundation

public struct HabitMomentumSeed: Codable, Equatable, Sendable {
    public let momentumCount: Int
    public let completionsCount: Int
    public let isMuted: Bool
    public let sharedMomentumSnapshot: HabitSharedMomentumSnapshot?
    public let hasBuddyLink: Bool

    public init(
        momentumCount: Int,
        completionsCount: Int,
        isMuted: Bool,
        sharedMomentumSnapshot: HabitSharedMomentumSnapshot?,
        hasBuddyLink: Bool
    ) {
        self.momentumCount = momentumCount
        self.completionsCount = completionsCount
        self.isMuted = isMuted
        self.sharedMomentumSnapshot = sharedMomentumSnapshot
        self.hasBuddyLink = hasBuddyLink
    }
}
