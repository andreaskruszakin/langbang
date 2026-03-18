import Foundation

public struct HabitMomentumSeed: Codable, Equatable, Sendable {
    public let momentumCount: Int
    public let completionsCount: Int
    public let isMuted: Bool
    public let completedDayKeys: Set<String>
    public let skippedDayKeys: Set<String>
    public let sharedMomentumSnapshot: HabitSharedMomentumSnapshot?
    public let hasBuddyLink: Bool

    public init(
        momentumCount: Int,
        completionsCount: Int,
        isMuted: Bool,
        completedDayKeys: Set<String>,
        skippedDayKeys: Set<String>,
        sharedMomentumSnapshot: HabitSharedMomentumSnapshot?,
        hasBuddyLink: Bool
    ) {
        self.momentumCount = momentumCount
        self.completionsCount = completionsCount
        self.isMuted = isMuted
        self.completedDayKeys = completedDayKeys
        self.skippedDayKeys = skippedDayKeys
        self.sharedMomentumSnapshot = sharedMomentumSnapshot
        self.hasBuddyLink = hasBuddyLink
    }

    enum CodingKeys: String, CodingKey {
        case momentumCount
        case completionsCount
        case isMuted
        case completedDayKeys
        case skippedDayKeys
        case sharedMomentumSnapshot
        case hasBuddyLink
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        momentumCount = try container.decode(Int.self, forKey: .momentumCount)
        completionsCount = try container.decode(Int.self, forKey: .completionsCount)
        isMuted = try container.decode(Bool.self, forKey: .isMuted)
        completedDayKeys = try container.decodeIfPresent(Set<String>.self, forKey: .completedDayKeys) ?? []
        skippedDayKeys = try container.decodeIfPresent(Set<String>.self, forKey: .skippedDayKeys) ?? []
        sharedMomentumSnapshot = try container.decodeIfPresent(HabitSharedMomentumSnapshot.self, forKey: .sharedMomentumSnapshot)
        hasBuddyLink = try container.decodeIfPresent(Bool.self, forKey: .hasBuddyLink) ?? false
    }
}
