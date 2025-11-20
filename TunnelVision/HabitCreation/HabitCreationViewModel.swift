import Foundation
import Combine
import FamilyControls

/// Observable state + validation for HabitCreation.
final class HabitCreationViewModel: ObservableObject {
    @Published var draft: HabitDraft
    @Published var isSaving: Bool = false
    @Published var errorMessage: String? = nil
    @Published var visionSelection = FamilyActivitySelection()
    @Published private var visionEmojiLocal: String?
    @Published private var visionIdLocal: UUID?

    private let habitService: HabitService
    private var cancellables: Set<AnyCancellable> = []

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
            let created = try await habitService.createHabit(from: draft)
            NotificationCenter.default.post(name: .habitCreated, object: created.id)
            if draft.reminderOn {
                // If reminderAt not provided fall back to fromTime (schedule default)
                let time = draft.reminderAt ?? draft.fromTime
                if let t = time { await NotificationsManager.scheduleWeekdayReminder(identifier: created.id.uuidString, days: draft.selectedDays, time: t) }
            }
            return true
        } catch {
            self.errorMessage = error.localizedDescription
            return false
        }
    }
}


