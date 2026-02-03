import Foundation

public protocol HabitInsightGenerating {
    func insight(
        for context: HabitInsightContext,
        policy: HabitInsightRefreshPolicy
    ) async throws -> HabitInsight?
}
