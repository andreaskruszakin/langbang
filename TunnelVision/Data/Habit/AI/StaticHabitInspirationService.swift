import Foundation

struct StaticHabitInspirationService: HabitInspirationStreaming {
    func generateSuggestions(for prompt: String) async throws -> [HabitSuggestion] {
        Self.defaultSuggestions
    }

    func streamSuggestions(for prompt: String) -> AsyncThrowingStream<[HabitSuggestion], Error> {
        AsyncThrowingStream { continuation in
            continuation.yield(Self.defaultSuggestions)
            continuation.finish()
        }
    }

    private static var defaultSuggestions: [HabitSuggestion] {
        [
            HabitSuggestion(
                title: "Go to bed by 10 PM",
                description: "Build a consistent sleep window to improve rest and recovery.",
                iconName: "bed.double.fill",
                benefits: ["Better sleep quality", "More energy", "Improved focus"],
                difficulty: "easy",
                timeCommitment: 10
            ),
            HabitSuggestion(
                title: "20-minute wind-down",
                description: "Create a calming routine to signal it is time to sleep.",
                iconName: "moon.stars.fill",
                benefits: ["Lower stress", "Faster sleep onset", "Calmer evenings"],
                difficulty: "easy",
                timeCommitment: 20
            ),
            HabitSuggestion(
                title: "No screens 1 hour before bed",
                description: "Reduce blue light exposure and fall asleep faster.",
                iconName: "iphone.slash",
                benefits: ["Deeper sleep", "Better recovery", "Less late-night fatigue"],
                difficulty: "medium",
                timeCommitment: 60
            )
        ]
    }
}
