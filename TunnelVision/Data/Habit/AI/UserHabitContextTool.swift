import Foundation

#if canImport(FoundationModels) && !targetEnvironment(simulator)
import FoundationModels

@available(iOS 26.0, *)
struct UserHabitContextTool: Tool {
    let name = "get_user_habits"
    let description = "Retrieves the user's current habits for personalization."
    let contextProvider: HabitInspirationContextProviding

    @Generable
    struct Arguments: Sendable {
        @Guide(description: "Optional user identifier; unused when running on-device.")
        let userId: String?
    }

    struct Output: PromptRepresentable, Sendable {
        let content: String

        @PromptBuilder var promptRepresentation: Prompt {
            content
        }
    }

    var parameters: GenerationSchema {
        Arguments.generationSchema
    }

    func call(arguments: Arguments) async throws -> Output {
        let context = try await contextProvider.habitContext()
        let content = context ?? "Current habits: none"
        return Output(content: content)
    }
}
#endif
