import Foundation

/// Loads and caches full habit drafts for editing.
public final class HabitDraftService: Sendable {
    private let habitRepository: HabitRepositoryProtocol
    private let visionRepository: VisionRepositoryProtocol
    private let cache: HabitDraftCache
    private let cacheTTL: TimeInterval

    public init(
        habitRepository: HabitRepositoryProtocol,
        visionRepository: VisionRepositoryProtocol,
        cache: HabitDraftCache,
        cacheTTL: TimeInterval = 300
    ) {
        self.habitRepository = habitRepository
        self.visionRepository = visionRepository
        self.cache = cache
        self.cacheTTL = cacheTTL
    }

    func invalidateCache(for id: UUID) async {
        await cache.invalidate(id: id)
    }

    /// Loads all habit data needed for editing, including schedule/timer/track, recurrence, reminder, and vision.
    /// Returns a fully populated HabitDraft ready for the edit view.
    /// Uses caching for instant loading when data is fresh.
    func loadHabitForEdit(id: UUID) async throws -> HabitDraft {
        // Check cache first
        if let cached = await cache.getValid(id: id, ttl: cacheTTL) {
            #if DEBUG
            print("✅ [HabitDraftService] Using cached draft for habit \(id)")
            #endif
            return cached
        }

        // Fetch all data at once using standard fetchHabit (which joins everything)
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

        // Parse schedule data
        if let schedule = habit.schedule {
            draft.fromTime = schedule.fromTime.toDateComponents()
            draft.toTime = schedule.toTime.toDateComponents()
        }

        // Parse timer data
        if let timer = habit.timer {
            draft.durationSeconds = timer.durationSeconds
        }

        // Parse track goal data
        if let track = habit.trackGoal {
            draft.goalValue = track.goalValue
            draft.goalUnit = track.goalUnit
            draft.goalEnabled = track.goalValue > 1 || track.goalUnit != HabitUnit.times.rawValue
        }

        // Parse recurrence days - HabitDraft default is Set(1...7) if empty in some cases,
        // but here we faithfully use what's in the domain model.
        if draft.selectedDays.isEmpty {
            draft.selectedDays = Set(1...7)
        }

        // Parse reminder data
        if let reminder = habit.reminders.first {
            draft.reminderOn = reminder.enabled
            draft.reminderAt = reminder.atTime.toDateComponents()

            #if DEBUG
            print("📅 [HabitDraftService] Loaded reminder: enabled=\(draft.reminderOn), at_time=\(reminder.atTime.asString)")
            #endif
        }

        // Load vision group info if present
        if let vgId = habit.visionGroupId {
            // Fetch vision group details
            if let group = try? await visionRepository.fetchVisionGroup(id: vgId) {
                draft.visionTag = group.name
                draft.visionEmoji = group.emoji
            }
        }

        // Cache and return
        await cache.set(draft, for: id)
        return draft
    }
}
