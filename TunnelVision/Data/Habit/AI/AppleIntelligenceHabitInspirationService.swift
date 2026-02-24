import Foundation

#if canImport(FoundationModels) && !targetEnvironment(simulator)
import FoundationModels

final class AppleIntelligenceHabitInspirationService: HabitInspirationStreaming, HabitInspirationPrewarming {
    private let sessionFactory: AISessionFactory
    private let instructions: String
    private let contextProvider: HabitInspirationContextProviding?
    private enum GenerationFailure: Error {
        case emptySuggestions
    }

    init(
        sessionFactory: AISessionFactory = SystemAISessionFactory(),
        contextProvider: HabitInspirationContextProviding? = nil,
        instructions: String = """
        You are a personal habit-formation expert specializing in behavioral psychology and micro-habits.
        Design habits using the Fogg model (low friction + clear prompt + meaningful benefit) and
        implementation intentions ("after X, I will do Y"). Keep habits realistic and sustainable.
        Safety first: only suggest safe, appropriate, non-harmful habits.
        Match difficulty to the user's current load: 0–3 habits = normal difficulty, 4–7 = easy,
        8+ habits = micro-habits only. Avoid duplicates of existing habits.
        Each suggestion MUST be a concrete habit title, not generic advice.
        Titles should be short (3–8 words) and phrased as a habit (e.g. "Take vitamins after breakfast").
        Descriptions should be 1–2 concise sentences that explain the benefit.
        Do not include emojis in titles or descriptions. Use iconName for icon selection.
        Always choose a relevant SF Symbol icon name for the habit.
        Prefer common SF Symbols like: pill.fill, drop.fill, bed.double.fill, moon.stars.fill, sun.max.fill,
        figure.walk, figure.run, heart.fill, brain.head.profile, phone.slash, bell.fill, clock, bolt.fill,
        leaf.fill, book.fill, fork.knife.
        Avoid generic symbols like sparkles or wand unless the habit is explicitly about creativity.
        """
    ) {
        self.sessionFactory = sessionFactory
        self.instructions = instructions
        self.contextProvider = contextProvider
    }

    func generateSuggestions(for prompt: String) async throws -> [HabitSuggestion] {
        var latest: [HabitSuggestion] = []
        for try await batch in streamSuggestions(for: prompt) {
            latest = batch
        }
        return latest
    }

    func streamSuggestions(for prompt: String) -> AsyncThrowingStream<[HabitSuggestion], Error> {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard #available(iOS 26.0, *), !trimmed.isEmpty else {
            return AsyncThrowingStream { continuation in
                continuation.finish()
            }
        }

        return AsyncThrowingStream { continuation in
            Task {
                do {
                    let tools = makeTools()
                    let userContext = (try? await contextProvider?.habitContext()) ?? "No existing habits — new user."
                    let session = sessionFactory.makeSession(
                        instructions: instructions,
                        tools: tools,
                        useCase: .general,
                        guardrails: .default
                    )
                    session.prewarm(promptPrefix: nil)

                    let stream = session.streamResponse(
                        generating: [HabitSuggestionGenerable].self,
                        includeSchemaInPrompt: true,
                        options: GenerationOptions(sampling: .greedy)
                    ) {
                        """
                        Generate 3 personalized habit suggestions based on: "\(trimmed)"

                        ## User's Current Habits
                        \(userContext)

                        Make each suggestion:
                        - Concrete habit (not general advice)
                        - Evidence-based with clear benefits
                        - Appropriate difficulty level for the user's load
                        - Realistic time commitment
                        - Include an appropriate SF Symbol icon name
                        - Description limited to 1–2 sentences
                        - Concise, action-oriented title
                        - Include an "after X, do Y" trigger ONLY when it creates a clear, specific anchor (e.g., "after breakfast", "after shower")
                        - For standalone or scheduled habits, use frequency/timing instead (e.g., "Lift weights 3x per week")
                        - Avoid vague or tautological anchors (e.g., "lift weights after gym")
                        - Avoid duplicates or near-duplicates of current habits
                        - Do not suggest hydration or walking unless the prompt explicitly mentions them
                        - Avoid generic symbols like sparkles or wand unless the habit is explicitly about creativity
                        - Do not include emojis in titles or descriptions
                        """
                    }

                    let response = try await stream.collect()
                    let mapped = response.content.map { HabitSuggestion(generable: $0) }
                    guard mapped.isEmpty == false else {
                        throw GenerationFailure.emptySuggestions
                    }
                    try await yieldProgressive(mapped, continuation: continuation)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }

    func prewarm(promptPrefix: String?) {
        guard #available(iOS 26.0, *) else { return }
        let session = sessionFactory.makeSession(
            instructions: instructions,
            tools: makeTools(),
            useCase: .general,
            guardrails: .default
        )
        if let promptPrefix, !promptPrefix.isEmpty {
            session.prewarm(promptPrefix: Prompt(promptPrefix))
        } else {
            session.prewarm(promptPrefix: nil)
        }
    }

    @available(iOS 26.0, *)
    private func makeTools() -> [any Tool] {
        guard let contextProvider else { return [] }
        return [UserHabitContextTool(contextProvider: contextProvider)]
    }

    private func yieldProgressive(
        _ suggestions: [HabitSuggestion],
        continuation: AsyncThrowingStream<[HabitSuggestion], Error>.Continuation
    ) async throws {
        guard !suggestions.isEmpty else { return }
        for index in suggestions.indices {
            if Task.isCancelled { return }
            continuation.yield(Array(suggestions.prefix(index + 1)))
            try await Task.sleep(nanoseconds: 220_000_000)
        }
    }
}
#else
final class AppleIntelligenceHabitInspirationService: HabitInspirationStreaming, HabitInspirationPrewarming {
    init(
        sessionFactory: AISessionFactory = SystemAISessionFactory(),
        contextProvider: HabitInspirationContextProviding? = nil,
        instructions: String = ""
    ) {}

    func generateSuggestions(for prompt: String) async throws -> [HabitSuggestion] {
        []
    }

    func streamSuggestions(for prompt: String) -> AsyncThrowingStream<[HabitSuggestion], Error> {
        AsyncThrowingStream { continuation in
            continuation.finish()
        }
    }

    func prewarm(promptPrefix: String?) {}
}
#endif
