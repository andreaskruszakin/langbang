import Foundation
import Combine

/// Observable state + validation for HabitCreation and editing.
final class HabitCreationViewModel: ObservableObject {
    @Published var draft: HabitDraft
    @Published var isSaving: Bool = false
    @Published var errorMessage: String? = nil
    @Published private var visionEmojiLocal: String?
    @Published private var visionIdLocal: UUID?

    private let habitService: HabitService
    private var cancellables: Set<AnyCancellable> = []

    /// True when editing an existing habit (vs creating new)
    var isEditing: Bool { draft.isEditing }

    init(habitService: HabitService, initial: HabitDraft = HabitDraft()) {
        self.habitService = habitService
        self.draft = initial
        self.visionEmojiLocal = initial.visionEmoji
        self.visionIdLocal = initial.visionId
    }

    var visionEmoji: String? {
        get { visionEmojiLocal }
        set { visionEmojiLocal = newValue }
    }

    var visionId: UUID? {
        get { visionIdLocal }
        set { visionIdLocal = newValue }
    }

    // MARK: Validation
    var isValid: Bool {
        guard !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        guard !draft.selectedDays.isEmpty else { return false }
        switch draft.type {
        case .schedule:
            return draft.fromTime?.hour != nil && draft.toTime?.hour != nil
        case .track:
            if draft.goalEnabled {
                return (draft.goalValue ?? 0) > 0 && (draft.goalUnit?.isEmpty == false)
            }
            return true
        case .timer:
            return (draft.durationSeconds ?? 0) > 0
        }
    }

    // MARK: Actions
    @MainActor
    func save() async -> Bool {
        guard isValid else {
            self.errorMessage = "Please complete all required fields."
            return false
        }
        draft.ensureDefaultEmoji()
        isSaving = true
        defer { isSaving = false }
        do {
            // Sync local fields into draft before saving
            draft.visionEmoji = visionEmojiLocal
            draft.visionId = visionIdLocal

            let habitId: UUID
            if let existingId = draft.existingHabitId {
                // UPDATE existing habit
                let updated = try await habitService.updateHabit(id: existingId, from: draft)
                habitId = updated.id
                // Post notification so lists refresh
                NotificationCenter.default.post(name: .habitUpdated, object: habitId)
            } else {
                // CREATE new habit
                let created = try await habitService.createHabit(from: draft)
                habitId = created.id
                NotificationCenter.default.post(name: .habitCreated, object: habitId)
            }

            // Handle local notification reminders
            if draft.reminderOn {
                let time = draft.reminderAt ?? draft.fromTime
                if let t = time {
                    await NotificationsManager.scheduleHabitReminder(
                        identifier: habitId.uuidString,
                        habitName: draft.name,
                        emoji: draft.emoji,
                        days: draft.selectedDays,
                        time: t
                    )
                }
            } else {
                // Remove reminder if turned off (both for new and edited habits)
                NotificationsManager.cancelForHabit(identifier: habitId.uuidString)
            }
            return true
        } catch {
            self.errorMessage = error.localizedDescription
            return false
        }
    }
}


