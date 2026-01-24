import SwiftUI

struct HabitInspirationSuggestion: Identifiable, Equatable {
    let id = UUID()
    let emoji: String
    let title: String
    let detail: String
}

@MainActor
final class HabitInspirationViewModel: ObservableObject {
    enum Phase {
        case prompt
        case loading
        case results
    }

    // MARK: - State

    @Published var prompt: String = ""
    @Published var phase: Phase = .prompt
    @Published var suggestions: [HabitInspirationSuggestion] = []
    private var loadingTask: Task<Void, Never>?

    // MARK: - Actions

    func submitPrompt() {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        withAnimation(.easeOut(duration: 0.4)) {
            phase = .loading
        }
        let topic = trimmed
        
        // Generate immediately so they can be animated in "real-time"
        suggestions = Self.sampleSuggestions(for: topic)
        
        loadingTask = Task {
            try? await Task.sleep(for: .milliseconds(2500))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.4)) {
                phase = .results
            }
        }
    }

    func reset() {
        loadingTask?.cancel()
        withAnimation(.easeOut(duration: 0.3)) {
            prompt = ""
            suggestions = []
            phase = .prompt
        }
    }

    // MARK: - Helpers

    private static func sampleSuggestions(for topic: String) -> [HabitInspirationSuggestion] {
        [
            HabitInspirationSuggestion(
                emoji: "🛌",
                title: "Go to bed by 10 PM",
                detail: "Build a consistent sleep window to improve rest and recovery."
            ),
            HabitInspirationSuggestion(
                emoji: "🌙",
                title: "20-minute wind-down",
                detail: "Create a calming routine to signal it is time to sleep."
            ),
            HabitInspirationSuggestion(
                emoji: "📵",
                title: "No screens 1 hour before bed",
                detail: "Reduce blue light exposure and fall asleep faster."
            ),
            HabitInspirationSuggestion(
                emoji: "😴",
                title: "20-minute power nap",
                detail: "Recharge mid-day without entering deep sleep."
            )
        ].map { suggestion in
            HabitInspirationSuggestion(emoji: suggestion.emoji, title: suggestion.title, detail: suggestion.detail)
        }
    }
}
