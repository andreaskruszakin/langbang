import SwiftUI

private extension HabitReflectionDesignViewModel {
    // MARK: - Preview Dependencies

    static var previewAvailabilityProvider: AIModelAvailabilityProviding {
        PreviewAIAvailabilityProvider()
    }

    static var previewGenerator: HabitReflectionGenerating {
        PreviewHabitReflectionGenerator()
    }

    // MARK: - Preview Scenarios

    static func previewComposeEmpty() -> HabitReflectionDesignViewModel {
        HabitReflectionDesignViewModel(
            layout: .compose,
            question: "How did the goal go?",
            draftText: "",
            availabilityProvider: previewAvailabilityProvider,
            aiGenerator: previewGenerator,
            fallbackGenerator: previewGenerator
        )
    }

    static func previewComposeTyping() -> HabitReflectionDesignViewModel {
        HabitReflectionDesignViewModel(
            layout: .compose,
            question: "How did the goal go?",
            draftText: "I think it was amazing",
            availabilityProvider: previewAvailabilityProvider,
            aiGenerator: previewGenerator,
            fallbackGenerator: previewGenerator
        )
    }

    static func previewConversation() -> HabitReflectionDesignViewModel {
        HabitReflectionDesignViewModel(
            layout: .conversation,
            habitName: "READ BOOKS",
            question: "How did the goal go?",
            timestampText: "13 JAN 2026 AT 19:28",
            headline: "How did the goal go?",
            draftText: "",
            messages: [
                HabitReflectionDesignMessage(
                    role: .user,
                    text: """
                    I planned to read 20 pages tonight, but I opened social media and lost track of time.
                    """
                ),
                HabitReflectionDesignMessage(
                    role: .coach,
                    text: """
                    That is a clear insight. The challenge was not motivation, it was timing and distraction. What usually helps you start reading before your energy drops?
                    """
                ),
                HabitReflectionDesignMessage(
                    role: .user,
                    text: """
                    If I start right after dinner, I can read 10 pages. If I wait until bed, I almost always skip it.
                    """
                ),
                HabitReflectionDesignMessage(
                    role: .coach,
                    text: """
                    Great pattern recognition. Try a 10-minute reading block right after dinner and keep your phone in another room. Small, repeatable wins will rebuild your streak quickly.
                    """
                )
            ],
            availabilityProvider: previewAvailabilityProvider,
            aiGenerator: previewGenerator,
            fallbackGenerator: previewGenerator
        )
    }

    static func previewConversationThinking() -> HabitReflectionDesignViewModel {
        HabitReflectionDesignViewModel(
            layout: .conversation,
            timestampText: "13 JAN 2026 AT 19:28",
            headline: "I struggled with the work",
            draftText: "The hardest part is starting alone.",
            messages: [
                HabitReflectionDesignMessage(
                    role: .coach,
                    text: "You made the friction visible. What is one tiny start step you can do in under 5 minutes?"
                ),
                HabitReflectionDesignMessage(
                    role: .user,
                    text: "I can open the project and write one checklist item."
                )
            ],
            isThinking: true,
            availabilityProvider: previewAvailabilityProvider,
            aiGenerator: previewGenerator,
            fallbackGenerator: previewGenerator
        )
    }

    static func previewUnavailableAI() -> HabitReflectionDesignViewModel {
        HabitReflectionDesignViewModel(
            layout: .compose,
            question: "How did the goal go?",
            draftText: "I got distracted and did not finish.",
            availabilityProvider: previewAvailabilityProvider,
            aiGenerator: previewGenerator,
            fallbackGenerator: previewGenerator,
            aiAvailabilityOverride: .notEnabled
        )
    }

    static func previewUnsupportedAI() -> HabitReflectionDesignViewModel {
        HabitReflectionDesignViewModel(
            layout: .compose,
            question: "How did the goal go?",
            draftText: "I got distracted and did not finish.",
            availabilityProvider: previewAvailabilityProvider,
            aiGenerator: previewGenerator,
            fallbackGenerator: previewGenerator,
            aiAvailabilityOverride: .notSupported
        )
    }

    static func previewEdit() -> HabitReflectionDesignViewModel {
        HabitReflectionDesignViewModel(
            layout: .edit,
            headline: "I ldnsfmdmd",
            draftText: "Fmfnmfmfdidriekekdk",
            availabilityProvider: previewAvailabilityProvider,
            aiGenerator: previewGenerator,
            fallbackGenerator: previewGenerator
        )
    }
}

// MARK: - Preview Mocks

private struct PreviewAIAvailabilityProvider: AIModelAvailabilityProviding {
    func currentAvailability() -> AIModelAvailability { .available }
}

private struct PreviewHabitReflectionGenerator: HabitReflectionGenerating {
    func followUp(for userText: String) async throws -> String {
        "What is one small move you can make next?"
    }
}

#Preview("Reflection - Compose Empty") {
    NavigationStack {
        HabitReflectionDesignView(viewModel: .previewComposeEmpty())
    }
    .preferredColorScheme(.dark)
}

#Preview("Reflection - Compose Typing") {
    NavigationStack {
        HabitReflectionDesignView(viewModel: .previewComposeTyping())
    }
    .preferredColorScheme(.dark)
}

#Preview("Reflection - Conversation") {
    NavigationStack {
        HabitReflectionDesignView(viewModel: .previewConversation())
    }
    .preferredColorScheme(.dark)
}

#Preview("Reflection - Conversation Thinking") {
    NavigationStack {
        HabitReflectionDesignView(viewModel: .previewConversationThinking())
    }
    .preferredColorScheme(.dark)
}

#Preview("Reflection - AI Unavailable") {
    NavigationStack {
        HabitReflectionDesignView(viewModel: .previewUnavailableAI())
    }
    .preferredColorScheme(.dark)
}

#Preview("Reflection - AI Unsupported") {
    NavigationStack {
        HabitReflectionDesignView(viewModel: .previewUnsupportedAI())
    }
    .preferredColorScheme(.dark)
}

#Preview("Reflection - Edit") {
    NavigationStack {
        HabitReflectionDesignView(viewModel: .previewEdit())
    }
    .preferredColorScheme(.dark)
}
