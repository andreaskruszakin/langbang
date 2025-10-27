import Foundation
import Combine

/// Observable state + validation for HabitCreation.
final class HabitCreationViewModel: ObservableObject {
    @Published var draft: HabitDraft
    @Published var isSaving: Bool = false
    @Published var errorMessage: String? = nil

    private let habitService: HabitService
    private var cancellables: Set<AnyCancellable> = []

    init(habitService: HabitService, initial: HabitDraft = HabitDraft()) {
        self.habitService = habitService
        self.draft = initial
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
        isSaving = true
        defer { isSaving = false }
        do {
            let created = try await habitService.createHabit(from: draft)
            if draft.reminderOn {
                // If reminderAt not provided fall back to fromTime (schedule default)
                let time = draft.reminderAt ?? draft.fromTime
                if let id = created.id?.uuidString, let t = time { await NotificationsManager.scheduleWeekdayReminder(identifier: id, days: draft.selectedDays, time: t) }
            }
            return true
        } catch {
            self.errorMessage = error.localizedDescription
            return false
        }
    }
}


