import Foundation

@MainActor
extension HabitDetailViewModel {
    func refreshInsightCards() async {
        do {
            let summary = try await insightsService.loadInsights(habitId: habitId, asOf: Date())
            insightsDisplay = HabitInsightsDisplayBuilder.makeDisplay(summary: summary, scope: .habit)
        } catch {
            insightsDisplay = .placeholder
        }
    }
}
