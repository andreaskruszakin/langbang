import XCTest
@testable import TunnelVision

final class HabitInspirationViewModelTests: XCTestCase {

    @MainActor
    func testNotEnabledFallsBackToStaticSuggestions() async {
        let generator = MockGenerator(
            suggestions: [
                HabitSuggestion(
                    title: "Morning stretch",
                    description: "A short mobility routine to wake up the body.",
                    iconName: "figure.walk",
                    benefits: ["Looser joints", "Better posture", "More energy"],
                    difficulty: "easy",
                    timeCommitment: 5
                )
            ]
        )
        let vm = HabitInspirationViewModel(
            availabilityProvider: MockAvailabilityProvider(availability: .notEnabled),
            aiGenerator: generator,
            staticGenerator: generator
        )

        for _ in 0..<5 where vm.suggestions.isEmpty {
            await Task.yield()
        }

        XCTAssertTrue(vm.showUpgradePrompt)
        XCTAssertEqual(vm.phase, .results)
        XCTAssertEqual(vm.suggestions.count, 1)
    }

    @MainActor
    func testStreamingSuggestionsUpdatePhase() async {
        let generator = MockStreamingGenerator(
            batches: [
                [
                    HabitSuggestion(
                        title: "Evening walk",
                        description: "A short walk to unwind after work.",
                        iconName: "figure.walk",
                        benefits: ["Stress relief", "Better sleep", "Fresh air"],
                        difficulty: "easy",
                        timeCommitment: 15
                    )
                ]
            ]
        )
        let vm = HabitInspirationViewModel(
            availabilityProvider: MockAvailabilityProvider(availability: .available),
            aiGenerator: generator,
            staticGenerator: generator
        )

        vm.prompt = "sleep"
        vm.submitPrompt()

        try? await Task.sleep(nanoseconds: 200_000_000)

        XCTAssertEqual(vm.phase, .results)
        XCTAssertEqual(vm.suggestions.first?.title, "Evening walk")
    }
}

private struct MockAvailabilityProvider: AIModelAvailabilityProviding {
    let availability: AIModelAvailability
    func currentAvailability() -> AIModelAvailability { availability }
}

private final class MockGenerator: HabitInspirationGenerating, HabitInspirationPrewarming {
    private let suggestions: [HabitSuggestion]

    init(suggestions: [HabitSuggestion]) {
        self.suggestions = suggestions
    }

    func generateSuggestions(for prompt: String) async throws -> [HabitSuggestion] {
        suggestions
    }

    func prewarm(promptPrefix: String?) {}
}

private final class MockStreamingGenerator: HabitInspirationStreaming, HabitInspirationPrewarming {
    private let batches: [[HabitSuggestion]]

    init(batches: [[HabitSuggestion]]) {
        self.batches = batches
    }

    func generateSuggestions(for prompt: String) async throws -> [HabitSuggestion] {
        batches.last ?? []
    }

    func streamSuggestions(for prompt: String) -> AsyncThrowingStream<[HabitSuggestion], Error> {
        AsyncThrowingStream { continuation in
            for batch in batches {
                continuation.yield(batch)
            }
            continuation.finish()
        }
    }

    func prewarm(promptPrefix: String?) {}
}
