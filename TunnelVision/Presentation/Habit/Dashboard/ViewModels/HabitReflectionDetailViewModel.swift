import Foundation
import Observation

@MainActor
@Observable
final class HabitReflectionDetailViewModel {
    // MARK: - Types

    struct DisplayMessage: Identifiable, Equatable {
        let id: UUID
        let role: HabitReflectionMessageRole
        let text: String
    }

    // MARK: - Immutable Context

    let habitName: String
    let habitEmoji: String

    // MARK: - State

    var question: String
    var headline: String
    var note: String
    var timestampText: String
    var createdAt: Date

    var messages: [DisplayMessage] = []
    var isLoading = false
    var isDeleting = false
    var errorMessage: String?

    // MARK: - Dependencies

    @ObservationIgnored
    private let reflectionId: UUID
    @ObservationIgnored
    private let repository: HabitReflectionRepositoryProtocol
    @ObservationIgnored
    private let sessionProvider: AuthSessionProviding

    // MARK: - Internal

    @ObservationIgnored
    private var hasLoaded = false

    // MARK: - Init

    init(
        reflection: HabitReflectionSummary,
        habitName: String,
        habitEmoji: String,
        repository: HabitReflectionRepositoryProtocol,
        sessionProvider: AuthSessionProviding
    ) {
        self.habitName = habitName
        self.habitEmoji = habitEmoji
        self.reflectionId = reflection.id
        self.question = reflection.question
        self.headline = reflection.headline
        self.note = reflection.note
        self.createdAt = reflection.createdAt
        self.timestampText = Self.timestamp(from: reflection.createdAt)
        self.repository = repository
        self.sessionProvider = sessionProvider
    }

    // MARK: - Derived

    var resolvedHeadline: String {
        let trimmed = headline.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? question : trimmed
    }

    var visibleMessages: [DisplayMessage] {
        if !messages.isEmpty {
            return messages
        }

        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedNote.isEmpty else { return [] }
        return [DisplayMessage(id: reflectionId, role: .user, text: trimmedNote)]
    }

    // MARK: - Actions

    func onAppear() async {
        guard !hasLoaded else { return }
        hasLoaded = true
        await refresh()
    }

    func refresh() async {
        guard let userId = sessionProvider.getCurrentSession()?.userId else {
            errorMessage = DomainError.notAuthenticated.localizedDescription
            return
        }

        isLoading = true
        errorMessage = nil

        defer { isLoading = false }

        do {
            let detail = try await repository.fetchReflectionDetail(userId: userId, reflectionId: reflectionId)
            question = detail.question
            headline = detail.headline
            note = detail.note
            createdAt = detail.createdAt
            timestampText = Self.timestamp(from: detail.createdAt)
            messages = detail.messages
                .sorted { $0.orderIndex < $1.orderIndex }
                .map { DisplayMessage(id: $0.id, role: $0.role, text: $0.text) }
        } catch {
            errorMessage = (error as? DomainError)?.localizedDescription ?? error.localizedDescription
        }
    }

    func deleteCurrentReflection() async -> Bool {
        guard let userId = sessionProvider.getCurrentSession()?.userId else {
            errorMessage = DomainError.notAuthenticated.localizedDescription
            return false
        }

        isDeleting = true
        errorMessage = nil
        defer { isDeleting = false }

        do {
            try await repository.deleteReflection(userId: userId, reflectionId: reflectionId)
            return true
        } catch {
            errorMessage = (error as? DomainError)?.localizedDescription ?? error.localizedDescription
            return false
        }
    }

    // MARK: - Formatting

    private static func timestamp(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "dd MMM yyyy 'at' HH:mm"
        return formatter.string(from: date).uppercased()
    }
}
