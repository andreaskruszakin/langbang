import Foundation
import Combine

/// Observable state + validation for HabitCreation and editing.
final class HabitCreationViewModel: ObservableObject {
    @Published var draft: HabitDraft
    @Published var isSaving: Bool = false
    @Published var errorMessage: String? = nil
    @Published private var visionEmojiLocal: String?
    @Published private var visionIdLocal: UUID?
    @Published private(set) var isLoadingVision: Bool = false

    private let originalDraft: HabitDraft
    private let originalVisionEmoji: String?
    private let originalVisionId: UUID?
    private var didLoadDefaultVision = false

    private let commandService: HabitCommandServiceType
    private let reminderScheduler: ReminderScheduler
    private var cancellables: Set<AnyCancellable> = []

    /// True when editing an existing habit (vs creating new)
    var isEditing: Bool { draft.isEditing }

    init(
        commandService: HabitCommandServiceType = SupabaseHabitCommandService(),
        reminderScheduler: ReminderScheduler = LocalReminderScheduler(),
        initial: HabitDraft = HabitDraft()
    ) {
        self.commandService = commandService
        self.reminderScheduler = reminderScheduler
        self.draft = initial
        self.visionEmojiLocal = initial.visionEmoji
        self.visionIdLocal = initial.visionId
        self.originalDraft = initial
        self.originalVisionEmoji = initial.visionEmoji
        self.originalVisionId = initial.visionId
    }
    
    // MARK: - Vision Pre-population
    
    /// Loads the last used vision (or default "Better Me") when creating a new habit.
    /// Call this on view appear for new habit creation only.
    @MainActor
    func loadDefaultVisionIfNeeded() async {
        // Skip if editing, already has a vision, or already loaded
        guard !isEditing,
              visionIdLocal == nil,
              !didLoadDefaultVision else { return }
        
        didLoadDefaultVision = true
        isLoadingVision = true
        defer { isLoadingVision = false }
        
        do {
            let vision = try await SupabaseManager.shared.visionGroupsService.fetchLastUsedVision()
            // Only update if still no vision (user might have picked one while loading)
            if visionIdLocal == nil {
                visionIdLocal = vision.id
                visionEmojiLocal = vision.emoji
                draft.visionTag = vision.name
                draft.visionId = vision.id
                draft.visionEmoji = vision.emoji
            }
        } catch {
            #if DEBUG
            print("[HabitCreationVM] Failed to load default vision: \(error)")
            #endif
        }
    }

    var visionEmoji: String? {
        get { visionEmojiLocal }
        set { visionEmojiLocal = newValue }
    }

    var visionId: UUID? {
        get { visionIdLocal }
        set { visionIdLocal = newValue }
    }
    
    /// True when current draft differs from the original snapshot (ignores transient id)
    var hasUnsavedChanges: Bool {
        !draft.isSemanticallyEqual(to: originalDraft) ||
        visionEmojiLocal != originalVisionEmoji ||
        visionIdLocal != originalVisionId
    }

    // MARK: Validation
    var isValid: Bool {
        guard !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        guard !draft.selectedDays.isEmpty else { return false }
        switch draft.type {
        case .schedule:
            return isScheduleRangeValid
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
            if draft.type == .schedule && !isScheduleRangeValid {
                self.errorMessage = "Start and end times cannot be the same."
            } else {
                self.errorMessage = "Please complete all required fields."
            }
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
                let updated = try await commandService.updateHabit(id: existingId, from: draft)
                habitId = updated.id
                // Post notification so lists refresh
                NotificationCenter.default.post(name: .habitUpdated, object: habitId)
            } else {
                // CREATE new habit
                let created = try await commandService.createHabit(from: draft)
                habitId = created.id
                NotificationCenter.default.post(name: .habitCreated, object: habitId)
            }

            // Handle local notification reminders
            if draft.reminderOn {
                // For schedule, default to fromTime; else reminderAt; fallback 9:00
                let defaultTime = DateComponents(hour: 9, minute: 0)
                let time = draft.reminderAt ?? draft.fromTime ?? defaultTime
                await reminderScheduler.schedule(
                    id: habitId,
                    name: draft.name,
                        emoji: draft.emoji,
                        days: draft.selectedDays,
                    time: time
                    )
            } else {
                // Remove reminder if turned off (both for new and edited habits)
                await reminderScheduler.cancel(id: habitId)
            }
            return true
        } catch {
            self.errorMessage = error.localizedDescription
            return false
        }
    }
}

// MARK: - Helpers
private extension HabitCreationViewModel {
    var isScheduleRangeValid: Bool {
        guard let startMinutes = minutes(draft.fromTime),
              let endMinutes = minutes(draft.toTime) else { return false }
        // Allow overnight schedules (e.g., 22:00 to 06:00) - end can be "earlier" than start
        // Only invalid if they're exactly the same time
        return startMinutes != endMinutes
    }
    
    func minutes(_ components: DateComponents?) -> Int? {
        guard let hour = components?.hour else { return nil }
        let minute = components?.minute ?? 0
        return hour * 60 + minute
    }
}


