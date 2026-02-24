import Foundation

#if canImport(FoundationModels) && !targetEnvironment(simulator)
import FoundationModels

@available(iOS 26.0, *)
@Generable
private struct HabitReflectionReplyGenerable: Equatable, Sendable {
    @Guide(description: "A concise coaching follow-up for habit reflection. Keep it supportive, specific, and actionable.")
    let body: String
}

final class AppleIntelligenceHabitReflectionService: HabitReflectionGenerating {
    // MARK: - Dependencies

    private let sessionFactory: AISessionFactory
    private let instructions: String

    // MARK: - Init

    init(
        sessionFactory: AISessionFactory = SystemAISessionFactory(),
        instructions: String = """
        You are a supportive habit reflection coach.
        Your job is to help a person reflect on habit completion or misses without judgment.
        Keep replies concise and practical:
        - 2-4 sentences max
        - mirror one concrete signal from their reflection
        - offer one actionable next step or one focused follow-up question
        - avoid diagnosis, medical, legal, or high-risk advice
        - avoid repeating the full user text
        """
    ) {
        self.sessionFactory = sessionFactory
        self.instructions = instructions
    }

    // MARK: - HabitReflectionGenerating

    func followUp(for userText: String) async throws -> String {
        let prompt = normalizedPrompt(from: userText)
        guard !prompt.isEmpty else { return "" }

        guard #available(iOS 26.0, *) else { return "" }
        guard case .available = SystemLanguageModel.default.availability else { return "" }

        let session = sessionFactory.makeSession(
            instructions: instructions,
            tools: [],
            useCase: .general,
            guardrails: .default
        )

        let stream = session.streamResponse(
            generating: [HabitReflectionReplyGenerable].self,
            includeSchemaInPrompt: true,
            options: GenerationOptions(sampling: .greedy)
        ) {
            """
            Write one follow-up reflection response for this user input.
            USER_REFLECTION:
            \(prompt)
            """
        }

        let response = try await stream.collect()
        let text = response.content.first?.body.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text
    }

    // MARK: - Prompt Budgeting

    private func normalizedPrompt(from raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }

        // Keep prompts compact for the on-device context window.
        let maxCharacters = 1200
        if trimmed.count <= maxCharacters {
            return trimmed
        }

        let endIndex = trimmed.index(trimmed.startIndex, offsetBy: maxCharacters)
        return String(trimmed[..<endIndex]).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
#else
final class AppleIntelligenceHabitReflectionService: HabitReflectionGenerating {
    func followUp(for userText: String) async throws -> String {
        ""
    }
}
#endif
