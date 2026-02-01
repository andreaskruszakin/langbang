import Foundation

public protocol HabitInspirationGenerating {
    func generateSuggestions(for prompt: String) async throws -> [HabitSuggestion]
}

public protocol HabitInspirationStreaming: HabitInspirationGenerating {
    func streamSuggestions(for prompt: String) -> AsyncThrowingStream<[HabitSuggestion], Error>
}

public protocol HabitInspirationPrewarming {
    func prewarm(promptPrefix: String?)
}
