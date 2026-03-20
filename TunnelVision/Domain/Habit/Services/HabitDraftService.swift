import Foundation

/// Service for managing habit drafts during creation/edit flows.
/// Bridges between the UI's draft representation and the Domain Model.
public final class HabitDraftService: HabitDraftServiceProtocol {
    private let habitRepository: HabitRepositoryProtocol
    private let visionRepository: VisionRepositoryProtocol
    private let healthLinkRepository: HabitHealthLinkRepositoryProtocol
    
    public init(
        habitRepository: HabitRepositoryProtocol,
        visionRepository: VisionRepositoryProtocol,
        healthLinkRepository: HabitHealthLinkRepositoryProtocol
    ) {
        self.habitRepository = habitRepository
        self.visionRepository = visionRepository
        self.healthLinkRepository = healthLinkRepository
    }
    
    // MARK: - Public API
    
    /// Converts an existing habit into a draft for editing.
    public func loadHabitForEdit(id habitId: UUID) async throws -> HabitDraft {
        let habit = try await habitRepository.fetchHabit(id: habitId)
        let weeklyTarget = habit.recurrence.timesPerWeekTarget
        let selectedDaysForDraft: Set<Int> = {
            if weeklyTarget != nil {
                return Set(1...7)
            }
            if habit.recurrence.days.isEmpty {
                return Habit.defaultDays(for: habit.recurrence.frequency)
            }
            return habit.recurrence.days
        }()
        
        var draft = HabitDraft(
            existingHabitId: habit.id,
            name: habit.title,
            emoji: habit.emoji,
            type: habit.habitType,
            selectedDays: selectedDaysForDraft,
            frequencyPerWeekTarget: weeklyTarget,
            reminderOn: !habit.reminders.isEmpty,
            reminderAt: habit.reminders.first?.atTime.toDateComponents(),
            timezone: habit.timezone,
            visionId: habit.visionGroupId,
            fromTime: habit.schedule?.fromTime.toDateComponents(),
            toTime: habit.schedule?.toTime.toDateComponents(),
            goalEnabled: habit.trackGoal != nil,
            goalValue: habit.trackGoal?.goalValue,
            goalUnit: habit.trackGoal?.goalUnit,
            durationSeconds: habit.timer?.durationSeconds
        )
        
        // Populate vision metadata if present
        if let visionId = habit.visionGroupId {
            if let vision = try? await visionRepository.fetchVisionGroup(id: visionId) {
                draft.visionTag = vision.name
                draft.visionEmoji = vision.emoji
            }
        }

        if let healthLink = try? await healthLinkRepository.fetchHealthLink(habitId: habit.id) {
            draft.healthSync = HabitHealthSyncDraft(
                metric: healthLink.metric,
                isEnabled: healthLink.isActive
            )
        }
        
        return draft
    }
    
    /// Creates a fresh draft for a specific type.
    public func createFreshDraft(type: HabitType) -> HabitDraft {
        HabitDraft(type: type, selectedDays: Set(1...7))
    }
}
