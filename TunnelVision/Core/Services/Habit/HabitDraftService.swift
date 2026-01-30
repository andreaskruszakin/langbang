import Foundation

/// Service for loading habit data into a mutable draft for editing.
/// Uses the repository's native caching for performance.
public final class HabitDraftService: Sendable {
    private let habitRepository: HabitRepositoryProtocol
    private let visionRepository: VisionRepositoryProtocol

    public init(
        habitRepository: HabitRepositoryProtocol,
        visionRepository: VisionRepositoryProtocol
    ) {
        self.habitRepository = habitRepository
        self.visionRepository = visionRepository
    }

    /// Loads all habit data needed for editing.
    /// Returns a fully populated HabitDraft ready for the edit view.
    public func loadHabitForEdit(id: UUID) async throws -> HabitDraft {
        // Fetch habit using SyncingHabitRepository (handles cache-first automatically)
        let habit = try await habitRepository.fetchHabit(id: id)

        var draft = HabitDraft(
            existingHabitId: habit.id,
            name: habit.title,
            emoji: habit.emoji,
            type: habit.habitType,
            selectedDays: habit.recurrence.days,
            timezone: habit.timezone,
            visionId: habit.visionGroupId
        )

        // Map schedule/timer/track data
        if let schedule = habit.schedule {
            draft.fromTime = schedule.fromTime.toDateComponents()
            draft.toTime = schedule.toTime.toDateComponents()
        }
        if let timer = habit.timer {
            draft.durationSeconds = timer.durationSeconds
        }
        if let track = habit.trackGoal {
            draft.goalValue = track.goalValue
            draft.goalUnit = track.goalUnit
            draft.goalEnabled = track.goalValue > 1 || track.goalUnit != HabitUnit.times.rawValue
        }

        // Map reminders
        if let reminder = habit.reminders.first {
            draft.reminderOn = reminder.enabled
            draft.reminderAt = reminder.atTime.toDateComponents()
        }

        // Map vision group info
        if let vgId = habit.visionGroupId {
            if let group = try? await visionRepository.fetchVisionGroup(id: vgId) {
                draft.visionTag = group.name
                draft.visionEmoji = group.emoji
            }
        }

        return draft
    }
}
