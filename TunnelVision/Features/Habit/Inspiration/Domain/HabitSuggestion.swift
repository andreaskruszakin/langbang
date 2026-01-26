import Foundation

public struct HabitSuggestion: Equatable, Sendable {
    public let title: String
    public let description: String
    public let iconName: String
    public let benefits: [String]
    public let difficulty: String
    public let timeCommitment: Int
}
