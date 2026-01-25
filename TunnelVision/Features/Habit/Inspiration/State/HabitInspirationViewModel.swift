import SwiftUI

struct HabitInspirationSuggestion: Identifiable, Equatable {
    let id = UUID()
    let emoji: String
    let title: String
    let detail: String
    let source: HabitSuggestion
}

@MainActor
final class HabitInspirationViewModel: ObservableObject {
    enum Phase {
        case prompt
        case loading
        case results
    }

    // MARK: - State

    @Published var prompt: String = "" {
        didSet {
            prewarmIfNeeded(promptPrefix: prompt)
        }
    }
    @Published private(set) var phase: Phase = .prompt
    @Published private(set) var suggestions: [HabitInspirationSuggestion] = []
    @Published private(set) var availability: AIModelAvailability = .notSupported
    @Published private(set) var showUpgradePrompt = false
    @Published private(set) var error: Error?

    private let availabilityProvider: AIModelAvailabilityProviding
    private let aiGenerator: HabitInspirationGenerating
    private let staticGenerator: HabitInspirationGenerating
    private var loadingTask: Task<Void, Never>?
    private var hasPrewarmed = false

    // MARK: - Init

    init(
        availabilityProvider: AIModelAvailabilityProviding = SystemAIModelAvailabilityProvider(),
        aiGenerator: HabitInspirationGenerating = AppleIntelligenceHabitInspirationService(),
        staticGenerator: HabitInspirationGenerating = StaticHabitInspirationService()
    ) {
        self.availabilityProvider = availabilityProvider
        self.aiGenerator = aiGenerator
        self.staticGenerator = staticGenerator
        refreshAvailability()
    }

    // MARK: - Computed

    var canPrompt: Bool {
        availability == .available && phase == .prompt
    }

    var availabilityMessage: String? {
        switch availability {
        case .notEnabled:
            return "Apple Intelligence is turned off. Enable it in Settings for personalized habit ideas."
        case .notSupported:
            return "Apple Intelligence isn’t available on this device. Showing curated suggestions instead."
        default:
            return nil
        }
    }

    // MARK: - Actions

    func submitPrompt() {
        guard availability == .available else { return }
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        loadingTask?.cancel()

        withAnimation(.easeOut(duration: 0.4)) {
            phase = .loading
        }

        loadingTask = Task { @MainActor [aiGenerator] in
            do {
                if let streaming = aiGenerator as? HabitInspirationStreaming {
                    for try await batch in streaming.streamSuggestions(for: trimmed) {
                        let mapped = batch.map(Self.mapSuggestion)
                        withAnimation(.easeOut(duration: 0.4)) {
                            suggestions = mapped
                        }
                        if phase != .results {
                            withAnimation(.easeOut(duration: 0.4)) {
                                phase = .results
                            }
                        }
                    }
                    if suggestions.isEmpty {
                        await loadFallbackSuggestions()
                        return
                    }
                } else {
                    let generated = try await aiGenerator.generateSuggestions(for: trimmed)
                    if generated.isEmpty {
                        await loadFallbackSuggestions()
                        return
                    }
                    suggestions = generated.map(Self.mapSuggestion)
                }

                if phase != .results {
                    withAnimation(.easeOut(duration: 0.4)) {
                        phase = .results
                    }
                }
            } catch {
                await loadFallbackSuggestions()
                self.error = error
            }
        }
    }

    func reset() {
        loadingTask?.cancel()
        prompt = ""
        error = nil
        refreshAvailability()
    }

    // MARK: - Availability

    private func refreshAvailability() {
        availability = availabilityProvider.currentAvailability()
        showUpgradePrompt = availability == .notEnabled

        switch availability {
        case .available:
            phase = .prompt
            suggestions = []
            prewarmIfNeeded(promptPrefix: nil)
        case .modelNotReady:
            phase = .loading
            suggestions = []
        case .notEnabled, .notSupported:
            phase = .results
            Task { await loadFallbackSuggestions() }
        }
    }

    // MARK: - Helpers

    private func loadFallbackSuggestions() async {
        let fallback = (try? await staticGenerator.generateSuggestions(for: prompt)) ?? []
        suggestions = fallback.map(Self.mapSuggestion)
        withAnimation(.easeOut(duration: 0.3)) {
            phase = .results
        }
    }

    private func prewarmIfNeeded(promptPrefix: String?) {
        guard availability == .available, hasPrewarmed == false else { return }
        let trimmed = promptPrefix?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let prewarmer = aiGenerator as? HabitInspirationPrewarming else { return }
        prewarmer.prewarm(promptPrefix: trimmed)
        hasPrewarmed = true
    }

    private static func mapSuggestion(_ suggestion: HabitSuggestion) -> HabitInspirationSuggestion {
        let sanitizedTitle = stripEmojis(from: suggestion.title)
        let sanitizedDetail = stripEmojis(from: suggestion.description)
        let fallbackText = "\(sanitizedTitle) \(sanitizedDetail)"
        return HabitInspirationSuggestion(
            emoji: emoji(for: suggestion.iconName, fallbackText: fallbackText),
            title: sanitizedTitle.isEmpty ? suggestion.title : sanitizedTitle,
            detail: sanitizedDetail.isEmpty ? suggestion.description : sanitizedDetail,
            source: suggestion
        )
    }

    private static func emoji(for iconName: String, fallbackText: String) -> String {
        let lower = iconName.lowercased()
        let context = "\(iconName) \(fallbackText)".lowercased()
        let useIconName = !(lower.contains("sparkles") || lower.contains("wand") || lower.contains("star"))

        if useIconName {
            if lower.contains("pill") || lower.contains("capsule") || lower.contains("cross.case") {
                return "💊"
            }
            if lower.contains("drop") || lower.contains("water") {
                return "💧"
            }
            if lower.contains("bed") {
                return "🛌"
            }
            if lower.contains("moon") {
                return "🌙"
            }
            if lower.contains("sun") {
                return "☀️"
            }
            if lower.contains("bell") || lower.contains("alarm") || lower.contains("clock") {
                return "⏰"
            }
            if lower.contains("figure.walk") {
                return "🚶"
            }
            if lower.contains("figure.run") {
                return "🏃"
            }
            if lower.contains("heart") {
                return "❤️"
            }
            if lower.contains("brain") {
                return "🧠"
            }
            if lower.contains("book") {
                return "📚"
            }
            if lower.contains("leaf") {
                return "🌿"
            }
            if lower.contains("phone") || lower.contains("iphone") {
                return "📵"
            }
            if lower.contains("bolt") {
                return "⚡️"
            }
        }

        if context.contains("vitamin") || context.contains("supplement") {
            return "💊"
        }
        if context.contains("protein") || context.contains("shake") {
            return "🥤"
        }
        if context.contains("gym") || context.contains("lift") || context.contains("weights") || context.contains("strength") {
            return "🏋️"
        }
        if context.contains("walk") {
            return "🚶"
        }
        if context.contains("run") {
            return "🏃"
        }
        if context.contains("water") || context.contains("hydrate") {
            return "💧"
        }
        if context.contains("sleep") || context.contains("bed") {
            return "🛌"
        }
        if context.contains("meditat") || context.contains("breath") || context.contains("mindful") {
            return "🧘"
        }
        if context.contains("read") || context.contains("book") {
            return "📚"
        }
        if context.contains("journal") || context.contains("write") {
            return "📝"
        }
        if context.contains("sun") || context.contains("morning") {
            return "☀️"
        }
        return "✨"
    }

    // MARK: - Draft

    func makeDraft(for suggestion: HabitInspirationSuggestion) -> HabitDraft {
        let commitmentMinutes = suggestion.source.timeCommitment
        let context = "\(suggestion.title) \(suggestion.detail)".lowercased()
        var draft = HabitDraft(
            name: suggestion.title,
            emoji: suggestion.emoji,
            type: .track,
            selectedDays: Set(1...7),
            reminderOn: false,
            reminderAt: nil,
            visionId: nil,
            visionTag: nil,
            fromTime: nil,
            toTime: nil,
            goalEnabled: false,
            goalValue: 1,
            goalUnit: HabitUnit.times.rawValue,
            durationSeconds: nil
        )

        let sessionKeywords = [
            "minute", "minutes", "session", "focus", "workout", "meditat", "practice",
            "wind-down", "nap", "timer", "deep work", "reading"
        ]
        let isSessionHabit = sessionKeywords.contains { context.contains($0) }

        if commitmentMinutes >= 5 && isSessionHabit {
            draft.type = .timer
            draft.durationSeconds = commitmentMinutes * 60
        }

        return draft
    }

    // MARK: - Formatting

    private static func stripEmojis(from text: String) -> String {
        let filtered = text.filter { character in
            !character.unicodeScalars.contains { scalar in
                scalar.properties.isEmojiPresentation || scalar.properties.isEmoji
            }
        }
        let trimmed = filtered
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? text.trimmingCharacters(in: .whitespacesAndNewlines) : trimmed
    }
}
