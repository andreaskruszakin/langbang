import Foundation

#if canImport(FoundationModels) && !targetEnvironment(simulator)
import FoundationModels

@available(iOS 26.0, *)
@Generable
public struct HabitSuggestionGenerable: Equatable, Sendable {
    @Guide(description: "A compelling, actionable habit title")
    public let title: String

    @Guide(description: "Detailed description of why this habit matters")
    public let description: String

    @Guide(description: "SF Symbol name for the habit icon")
    public let iconName: String

    @Guide(.count(3))
    public let benefits: [String]

    @Guide(description: "Difficulty level: easy, medium, or hard")
    public let difficulty: String

    @Guide(description: "Estimated time commitment in minutes")
    public let timeCommitment: Int
}

@available(iOS 26.0, *)
public extension HabitSuggestion {
    init(generable: HabitSuggestionGenerable) {
        self.init(
            title: generable.title,
            description: generable.description,
            iconName: generable.iconName,
            benefits: generable.benefits,
            difficulty: generable.difficulty,
            timeCommitment: generable.timeCommitment
        )
    }
}
#endif
