import Foundation
import Observation

// MARK: - Layout

enum HabitReflectionDesignLayout: Equatable {
    case compose
    case conversation
    case edit
}

// MARK: - Message Role

enum HabitReflectionDesignRole: Equatable {
    case user
    case coach
}

// MARK: - Deepening Mode

enum HabitReflectionDeepeningMode: String, CaseIterable, Identifiable {
    case reflect = "reflect"
    case challenge = "challenge"
    case nextStep = "next_step"
    case blocker = "blocker"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .reflect:
            return "Help me reflect"
        case .challenge:
            return "Challenge my assumptions"
        case .nextStep:
            return "Suggest next steps"
        case .blocker:
            return "Find my blocker"
        }
    }

    var promptDirective: String {
        switch self {
        case .reflect:
            return "MODE:REFLECT. Mirror emotion and ask one clarifying follow-up."
        case .challenge:
            return "MODE:CHALLENGE. Kindly challenge assumptions and offer an alternative framing."
        case .nextStep:
            return "MODE:NEXT_STEP. Give one practical next step for the next 24 hours."
        case .blocker:
            return "MODE:BLOCKER. Identify likely blocker and ask one focused question to confirm."
        }
    }
}

// MARK: - Message

struct HabitReflectionDesignMessage: Identifiable, Equatable {
    let id: UUID
    let role: HabitReflectionDesignRole
    let text: String

    init(id: UUID = UUID(), role: HabitReflectionDesignRole, text: String) {
        self.id = id
        self.role = role
        self.text = text
    }
}

@MainActor
@Observable
final class HabitReflectionDesignViewModel {
    // MARK: - Snapshot

    private struct ReflectionSnapshot: Equatable {
        let headline: String
        let draftText: String
        let messages: [HabitReflectionDesignMessage]
    }

    // MARK: - State

    var layout: HabitReflectionDesignLayout
    var habitId: UUID?
    var habitName: String
    var question: String
    var timestampText: String?
    var headline: String
    var draftText: String
    var messages: [HabitReflectionDesignMessage]
    var isThinking: Bool
    var isSaving: Bool
    var saveErrorMessage: String?
    var lastSavedReflectionID: UUID?
    private(set) var aiAvailability: AIModelAvailability
    private(set) var aiAvailable: Bool

    // MARK: - Dependencies

    @ObservationIgnored
    private let availabilityProvider: AIModelAvailabilityProviding
    @ObservationIgnored
    private let aiGenerator: HabitReflectionGenerating
    @ObservationIgnored
    private let fallbackGenerator: HabitReflectionGenerating
    @ObservationIgnored
    private let reflectionRepository: HabitReflectionRepositoryProtocol?
    @ObservationIgnored
    private let sessionProvider: AuthSessionProviding?

    // MARK: - Internal

    /// ID of the most recently appended AI coach message (for entrance animation).
    /// Not observed — the `messages` mutation already triggers the view update.
    @ObservationIgnored
    var lastInsertedCoachMessageID: UUID?

    @ObservationIgnored
    private var thinkingTask: Task<Void, Never>?
    private var undoSnapshots: [ReflectionSnapshot] = []
    private var redoSnapshots: [ReflectionSnapshot] = []

    // MARK: - Init

    init(
        layout: HabitReflectionDesignLayout,
        habitId: UUID? = nil,
        habitName: String = "",
        question: String = "How did the goal go?",
        timestampText: String? = nil,
        headline: String = "",
        draftText: String = "",
        messages: [HabitReflectionDesignMessage] = [],
        isThinking: Bool = false,
        isSaving: Bool = false,
        saveErrorMessage: String? = nil,
        lastSavedReflectionID: UUID? = nil,
        availabilityProvider: AIModelAvailabilityProviding,
        aiGenerator: HabitReflectionGenerating,
        fallbackGenerator: HabitReflectionGenerating,
        reflectionRepository: HabitReflectionRepositoryProtocol? = nil,
        sessionProvider: AuthSessionProviding? = nil,
        aiAvailabilityOverride: AIModelAvailability? = nil,
        aiAvailableOverride: Bool? = nil
    ) {
        self.layout = layout
        self.habitId = habitId
        self.habitName = habitName
        self.question = question
        self.timestampText = timestampText
        if layout == .compose, headline.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            self.headline = question
        } else {
            self.headline = headline
        }
        self.draftText = draftText
        self.messages = messages
        self.isThinking = isThinking
        self.isSaving = isSaving
        self.saveErrorMessage = saveErrorMessage
        self.lastSavedReflectionID = lastSavedReflectionID
        self.availabilityProvider = availabilityProvider
        self.aiGenerator = aiGenerator
        self.fallbackGenerator = fallbackGenerator
        self.reflectionRepository = reflectionRepository
        self.sessionProvider = sessionProvider
        let resolvedAvailability: AIModelAvailability = {
            if let aiAvailabilityOverride {
                return aiAvailabilityOverride
            }
            if let aiAvailableOverride {
                return aiAvailableOverride ? .available : .notSupported
            }
            return availabilityProvider.currentAvailability()
        }()
        self.aiAvailability = resolvedAvailability
        self.aiAvailable = resolvedAvailability == .available
    }

    // MARK: - Derived State

    var trimmedDraftText: String {
        draftText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var resolvedHeadline: String {
        let trimmed = headline.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? question : trimmed
    }

    var canGoDeeper: Bool {
        aiAvailable && !trimmedDraftText.isEmpty && !isThinking && layout != .edit
    }

    var canUndoAIDeepening: Bool {
        !isThinking && !undoSnapshots.isEmpty
    }

    var canRedoAIDeepening: Bool {
        !isThinking && !redoSnapshots.isEmpty
    }

    var canSave: Bool {
        guard !isSaving else { return false }
        let normalizedHeadline = headline.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedQuestion = question.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasCustomHeadline = !normalizedHeadline.isEmpty && normalizedHeadline != normalizedQuestion
        return hasCustomHeadline || !trimmedDraftText.isEmpty || !messages.isEmpty
    }

    var aiUnavailableMessage: String? {
        switch aiAvailability {
        case .available:
            return nil
        case .notSupported:
            return "Apple Intelligence isn't supported on this iPhone. You can still write and save your reflection."
        case .notEnabled:
            return "To use Go deeper, turn on Apple Intelligence in Settings. You can still write and save your reflection."
        case .modelNotReady:
            return "Apple Intelligence is still setting up on this iPhone. Try again soon, or keep writing and save your reflection."
        }
    }

    var inputPlaceholder: String {
        switch layout {
        case .compose:
            return "Write what happened..."
        case .conversation:
            return "Add more context..."
        case .edit:
            return "Write your note..."
        }
    }

    var clipboardText: String {
        var lines: [String] = [resolvedHeadline]

        let conversation = messages
            .map(\.text)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")
        let userNote = trimmedDraftText

        if !conversation.isEmpty || !userNote.isEmpty {
            lines.append("")
        }

        if !conversation.isEmpty {
            lines.append(conversation)
        }

        if !userNote.isEmpty {
            if !conversation.isEmpty {
                lines.append("")
            }
            lines.append(userNote)
        }

        return lines.joined(separator: "\n")
    }

    // MARK: - Actions

    func refreshAvailability() {
        let availability = availabilityProvider.currentAvailability()
        aiAvailability = availability
        aiAvailable = availability == .available
    }

    func goDeeper() {
        goDeeper(using: .reflect)
    }

    func goDeeper(using mode: HabitReflectionDeepeningMode) {
        guard canGoDeeper else { return }

        let userText = trimmedDraftText
        pushUndoSnapshot()
        ensureHeadline()

        layout = .conversation
        messages.append(HabitReflectionDesignMessage(role: .user, text: userText))
        draftText = ""

        isThinking = true
        thinkingTask?.cancel()
        thinkingTask = Task { [weak self] in
            guard let self else { return }
            try? await Task.sleep(for: .milliseconds(650))
            guard !Task.isCancelled else { return }
            let reply = await self.generateFollowUp(for: userText, mode: mode)
            guard !Task.isCancelled else { return }
            self.appendAIReplyToEditableNote(reply)
            self.isThinking = false
        }
    }

    func undoAIDeepening() {
        guard canUndoAIDeepening else { return }
        let current = snapshot()
        let previous = undoSnapshots.removeLast()
        redoSnapshots.append(current)
        apply(snapshot: previous)
    }

    func redoAIDeepening() {
        guard canRedoAIDeepening else { return }
        let current = snapshot()
        let next = redoSnapshots.removeLast()
        undoSnapshots.append(current)
        apply(snapshot: next)
    }

    func cancelThinking() {
        thinkingTask?.cancel()
        thinkingTask = nil
        isThinking = false
    }

    func saveDraft() {
        guard canSave else { return }
        ensureHeadline()
        ensureTimestamp()
        if layout == .compose {
            layout = .conversation
        }
    }

    func saveReflection() async -> Bool {
        guard canSave else { return false }
        saveErrorMessage = nil

        let normalizedHeadline = resolvedHeadline
        let normalizedQuestion = question.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedNote = trimmedDraftText
        let normalizedMessages = messages
            .map { HabitReflectionMessagePayload(role: mapMessageRole($0.role), text: $0.text) }
            .map { HabitReflectionMessagePayload(role: $0.role, text: $0.text.trimmingCharacters(in: .whitespacesAndNewlines)) }
            .filter { !$0.text.isEmpty }

        guard let reflectionRepository else {
            finalizeLocalSave(headline: normalizedHeadline, timestampDate: Date.now)
            return true
        }

        guard let habitId else {
            finalizeLocalSave(headline: normalizedHeadline, timestampDate: Date.now)
            return true
        }

        guard let userId = sessionProvider?.getCurrentSession()?.userId else {
            saveErrorMessage = DomainError.notAuthenticated.localizedDescription
            return false
        }

        isSaving = true
        defer { isSaving = false }

        let request = HabitReflectionCreateRequest(
            habitId: habitId,
            userId: userId,
            question: normalizedQuestion,
            headline: normalizedHeadline,
            note: normalizedNote,
            messages: normalizedMessages
        )

        do {
            let saved = try await reflectionRepository.createReflection(request)
            headline = saved.headline
            timestampText = Self.timestamp(from: saved.createdAt)
            lastSavedReflectionID = saved.id
            if layout == .compose {
                layout = .conversation
            }
            return true
        } catch {
            let domainError = error as? DomainError
            saveErrorMessage = domainError?.localizedDescription ?? error.localizedDescription
            return false
        }
    }

    func migrateMessagesIntoDraftIfNeeded() {
        guard !messages.isEmpty else { return }

        messages = messages
            .map { message in
                HabitReflectionDesignMessage(
                    id: message.id,
                    role: message.role,
                    text: message.text.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            }
            .filter { !$0.text.isEmpty }
    }

    // MARK: - Private

    private func ensureHeadline() {
        if headline.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            headline = question
        }
    }

    private func ensureTimestamp() {
        if timestampText == nil {
            timestampText = Self.timestamp(from: Date.now)
        }
    }

    private func generateFollowUp(for userText: String, mode: HabitReflectionDeepeningMode) async -> String {
        let modeAwarePrompt = buildModeAwarePrompt(userText: userText, mode: mode)

        if aiAvailable, let aiReply = try? await aiGenerator.followUp(for: modeAwarePrompt) {
            let trimmed = aiReply.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }

        if let fallbackReply = try? await fallbackGenerator.followUp(for: modeAwarePrompt) {
            let trimmed = fallbackReply.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }

        return "What part of this feels most in your control right now?"
    }

    private func buildModeAwarePrompt(userText: String, mode: HabitReflectionDeepeningMode) -> String {
        """
        \(mode.promptDirective)
        USER_REFLECTION:
        \(userText)
        """
    }

    private func appendAIReplyToEditableNote(_ reply: String) {
        let trimmedReply = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedReply.isEmpty else { return }

        let message = HabitReflectionDesignMessage(role: .coach, text: trimmedReply)
        messages.append(message)
        lastInsertedCoachMessageID = message.id
    }

    private func pushUndoSnapshot() {
        undoSnapshots.append(snapshot())
        redoSnapshots.removeAll()
    }

    private func mapMessageRole(_ role: HabitReflectionDesignRole) -> HabitReflectionMessageRole {
        switch role {
        case .user:
            return .user
        case .coach:
            return .coach
        }
    }

    private func finalizeLocalSave(headline: String, timestampDate: Date) {
        self.headline = headline
        timestampText = Self.timestamp(from: timestampDate)
        if layout == .compose {
            layout = .conversation
        }
    }

    private func snapshot() -> ReflectionSnapshot {
        ReflectionSnapshot(
            headline: headline,
            draftText: draftText,
            messages: messages
        )
    }

    private func apply(snapshot: ReflectionSnapshot) {
        thinkingTask?.cancel()
        isThinking = false
        lastInsertedCoachMessageID = nil
        headline = snapshot.headline
        draftText = snapshot.draftText
        messages = snapshot.messages
    }

    private static func timestamp(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "dd MMM yyyy 'at' HH:mm"
        return formatter.string(from: date).uppercased()
    }
}
