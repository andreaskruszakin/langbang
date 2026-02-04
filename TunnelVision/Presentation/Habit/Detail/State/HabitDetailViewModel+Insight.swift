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
        var forceRefresh = shouldForceInsightRefresh(for: reason)

        if let insight, insight.dayKey == dayKey, needsInsightCopyRefresh(insight) {
            forceRefresh = true
        }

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

        var primaryFacts: [String] = []
        var tertiaryFacts: [String] = []

        switch kind {
        case .track:
            if trackGoalValue > 1 {
                tertiaryFacts.append("P3: Goal: \(trackGoalValue) \(trackGoalUnitValue)")
            }
            if let done = Int(windowStart), let total = Int(windowEnd), total > 1, done > 0 {
                tertiaryFacts.append("P3: Progress today: \(done) of \(total)")
            }
        case .timer:
            if let instance = currentInstance, case .time(let total, _) = instance.progress {
                tertiaryFacts.append("P3: Session length: \(TimeFormatters.prettyHM(total))")
            }
        case .schedule:
            break
        }

        if !insightsDisplay.bestTimeWindow.isPlaceholder, let window = insightsDisplay.bestTimeWindow.windowText {
            primaryFacts.append("P1: Best time window: \(window)")
        }

        if !insightsDisplay.bestDay.isPlaceholder, let day = insightsDisplay.bestDay.dayText {
            primaryFacts.append("P1: Best day: \(day)")
        }

        if !insightsDisplay.fiveWeekCompletion.isPlaceholder,
           let percentText = insightsDisplay.fiveWeekCompletion.percentText,
           percentText != "0.0%" {
            primaryFacts.append("P1: This week completion rate: \(percentText)")
        }

        if !insightsDisplay.fiveWeekCompletion.isPlaceholder, insightsDisplay.fiveWeekCompletion.values.count >= 2 {
            let values = insightsDisplay.fiveWeekCompletion.values
            let last = values[values.count - 1]
            let prev = values[values.count - 2]
            if last + 0.05 < prev {
                primaryFacts.append("P1: Weekly trend: down")
                primaryFacts.append("P1: Tone hint: challenge")
            } else if last > prev + 0.05 {
                primaryFacts.append("P1: Weekly trend: up")
                primaryFacts.append("P1: Tone hint: support")
            } else {
                primaryFacts.append("P1: Weekly trend: steady")
            }
        }

        let facts = primaryFacts + tertiaryFacts
        guard facts.isEmpty == false else { return nil }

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

    private func needsInsightCopyRefresh(_ insight: HabitInsight) -> Bool {
        let text = insight.text.lowercased()
        return text.contains("momentum")
            || text.contains("completions")
            || text.contains("sessions daily")
            || text.contains("streak")
    }

    private static func formatInsightText(_ text: String) -> AttributedString {
        if let attributed = try? AttributedString(markdown: text) {
            return attributed
        }
        return AttributedString(text)
    }
}
