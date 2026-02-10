import Foundation

struct StaticHabitReflectionService: HabitReflectionGenerating, Sendable {
    func followUp(for userText: String) async throws -> String {
        let lower = userText.lowercased()
        let rawReflection = extractUserReflection(from: userText)
        let reflectionLower = rawReflection.lowercased()

        if lower.contains("mode:challenge") {
            return """
            One assumption to test: are you treating this as all-or-nothing? What would "good enough today" look like for this goal?
            """
        }

        if lower.contains("mode:next_step") {
            return """
            Pick one tiny next step you can do in under 10 minutes right now, then define when you'll do the second step today.
            """
        }

        if lower.contains("mode:blocker") {
            return """
            The blocker might be unclear starting conditions. What exact cue should trigger this habit so you don’t need motivation to begin?
            """
        }

        if reflectionLower.contains("stuck") || reflectionLower.contains("hard") || reflectionLower.contains("struggle") {
            return """
            You are naming friction clearly, which is useful. What was the hardest part: getting started, staying focused, or finishing?
            """
        }

        if reflectionLower.contains("tired") || reflectionLower.contains("sleep") {
            return """
            That sounds like an energy issue more than a discipline issue. What is one smaller version of this goal you can still do on low-energy days?
            """
        }

        if reflectionLower.contains("team") || reflectionLower.contains("cofounder") || reflectionLower.contains("alone") {
            return """
            You are noticing that accountability changes your momentum. What is one repeatable solo ritual that can replace that external push this week?
            """
        }

        return """
        You gave a good signal about how it felt in the moment. If you replay that moment, what specific trigger would help you make the next attempt easier?
        """
    }

    private func extractUserReflection(from prompt: String) -> String {
        guard let markerRange = prompt.range(of: "USER_REFLECTION:") else {
            return prompt
        }

        return String(prompt[markerRange.upperBound...])
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
