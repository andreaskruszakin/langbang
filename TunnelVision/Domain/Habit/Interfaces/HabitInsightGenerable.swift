import Foundation

#if canImport(FoundationModels) && !targetEnvironment(simulator)
import FoundationModels

@available(iOS 26.0, *)
@Generable
public struct HabitInsightGenerable: Equatable, Sendable {
    @Guide(description: "A short, supportive insight about the habit based only on provided facts. Use **bold** around key stats.")
    public let body: String
}

@available(iOS 26.0, *)
public extension HabitInsight {
    init(generable: HabitInsightGenerable, dayKey: String, createdAt: Date = Date.now) {
        self.init(text: generable.body, dayKey: dayKey, createdAt: createdAt)
    }
}
#endif
