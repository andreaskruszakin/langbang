import Foundation

#if canImport(FoundationModels)
import FoundationModels

final class AppleIntelligenceHabitInsightService: HabitInsightGenerating {
    private let sessionFactory: AISessionFactory
    private let instructions: String
    private let userDefaults: UserDefaults
    private let cachePrefix = "habit_insight_cache_v1"

    init(
        sessionFactory: AISessionFactory = SystemAISessionFactory(),
        instructions: String = """
        You are a supportive habit coach. Write a short insight about the user's habit.
        Use only the facts provided. Do not add numbers or claims beyond those facts.
        Keep it to 1–2 sentences, under 45 words. No emojis. Avoid medical or diagnostic claims.
        Be clear, concise, and conversational. Prefer "you" language.
        Highlight at most two key stats in **bold** (numbers or streaks).
        Avoid robotic phrasing like "has a momentum of" or "completions daily".
        Avoid repeating the habit name unless it improves clarity; prefer "this habit" or "your habit".
        Do not mention a progress fact if it is zero (e.g., "0 of 1").
        If the facts don't support a meaningful insight, return an empty string.
        """,
        userDefaults: UserDefaults = .standard
    ) {
        self.sessionFactory = sessionFactory
        self.instructions = instructions
        self.userDefaults = userDefaults
    }

    func insight(
        for context: HabitInsightContext,
        policy: HabitInsightRefreshPolicy
    ) async throws -> HabitInsight? {
        guard #available(iOS 26.0, *) else { return nil }
        let availability = SystemLanguageModel.default.availability
        guard case .available = availability else { return nil }

        if policy == .useCache, let cached = loadCachedInsight(habitId: context.habitId, dayKey: context.dayKey) {
            return cached
        }

        let prompt = buildPrompt(for: context)
        guard prompt.isEmpty == false else { return nil }

        let session = sessionFactory.makeSession(
            instructions: instructions,
            tools: [],
            useCase: .general,
            guardrails: .default
        )

        let stream = session.streamResponse(
            generating: [HabitInsightGenerable].self,
            includeSchemaInPrompt: true,
            options: GenerationOptions(sampling: .greedy)
        ) {
            prompt
        }

        let response = try await stream.collect()
        guard let generated = response.content.first else { return nil }

        let trimmed = generated.body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return nil }

        let insight = HabitInsight(generable: generated, dayKey: context.dayKey, createdAt: Date())
        saveCachedInsight(insight, habitId: context.habitId, dayKey: context.dayKey)
        return insight
    }

    private func buildPrompt(for context: HabitInsightContext) -> String {
        let facts = context.facts
            .map { "- \($0)" }
            .joined(separator: "\n")

        guard facts.isEmpty == false else { return "" }

        return """
        Write one short insight about "\(context.habitTitle)" using ONLY the facts below.

        Facts:
        \(facts)
        """
    }

    private func cacheKey(habitId: UUID, dayKey: String) -> String {
        "\(cachePrefix)_\(habitId.uuidString)_\(dayKey)"
    }

    private func loadCachedInsight(habitId: UUID, dayKey: String) -> HabitInsight? {
        let key = cacheKey(habitId: habitId, dayKey: dayKey)
        guard let data = userDefaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(HabitInsight.self, from: data)
    }

    private func saveCachedInsight(_ insight: HabitInsight, habitId: UUID, dayKey: String) {
        let key = cacheKey(habitId: habitId, dayKey: dayKey)
        guard let data = try? JSONEncoder().encode(insight) else { return }
        userDefaults.set(data, forKey: key)
    }
}
#else
final class AppleIntelligenceHabitInsightService: HabitInsightGenerating {
    func insight(
        for context: HabitInsightContext,
        policy: HabitInsightRefreshPolicy
    ) async throws -> HabitInsight? {
        nil
    }
}
#endif
