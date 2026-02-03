import Foundation

@MainActor
extension HabitDetailViewModel {
    enum InsightRefreshReason {
        case daily
        case completion
    }

    func refreshInsightIfNeeded(reason: InsightRefreshReason) {
        insightAvailability = insightAvailabilityProvider.currentAvailability()
        guard insightAvailability == .available else {
            clearInsight()
            return
        }

        guard meetsInsightThreshold else {
            clearInsight()
            return
        }

        let dayKey = dayKeyProvider.dayKey(for: Date(), timeZone: nil)
        let forceRefresh = shouldForceInsightRefresh(for: reason)

        if !forceRefresh, let insight, insight.dayKey == dayKey {
            return
        }

        insightTask?.cancel()
        insightTask = Task { [weak self] in
            guard let self else { return }
            guard let context = self.makeInsightContext(dayKey: dayKey) else { return }

            let policy: HabitInsightRefreshPolicy = forceRefresh ? .forceRefresh : .useCache
            do {
                if let generated = try await self.insightGenerator.insight(for: context, policy: policy) {
                    await MainActor.run {
                        self.applyInsight(generated)
                    }
                }
            } catch {
                // Silent fail: insights are optional
            }
        }
    }

    private var meetsInsightThreshold: Bool {
        completionsCount >= 3 || momentumCount >= 3
    }

    private func shouldForceInsightRefresh(for reason: InsightRefreshReason) -> Bool {
        guard reason == .completion else { return false }
        return completionsCount > lastInsightCompletionCount
    }

    private func makeInsightContext(dayKey: String) -> HabitInsightContext? {
        guard title.isEmpty == false else { return nil }

        var facts: [String] = [
            "Momentum: \(momentumCount)",
            "Total completions: \(completionsCount)",
            "Frequency: \(frequencyLabel)"
        ]

        switch kind {
        case .track:
            if trackGoalValue > 1 {
                facts.append("Goal: \(trackGoalValue) \(trackGoalUnitValue)")
            }
            if let done = Int(windowStart), let total = Int(windowEnd), total > 1, done > 0 {
                facts.append("Progress for this day: \(done) of \(total)")
            }
        case .timer:
            if let instance = currentInstance, case .time(let total, _) = instance.progress {
                facts.append("Session length: \(TimeFormatters.prettyHM(total))")
            }
        case .schedule:
            break
        }

        return HabitInsightContext(
            habitId: habitId,
            dayKey: dayKey,
            habitTitle: title,
            facts: facts
        )
    }

    private func applyInsight(_ insight: HabitInsight) {
        self.insight = insight
        self.insightText = Self.formatInsightText(insight.text)
        self.lastInsightCompletionCount = completionsCount
    }

    private func clearInsight() {
        insight = nil
        insightText = nil
    }

    private static func formatInsightText(_ text: String) -> AttributedString {
        if let attributed = try? AttributedString(markdown: text) {
            return attributed
        }
        return AttributedString(text)
    }
}
