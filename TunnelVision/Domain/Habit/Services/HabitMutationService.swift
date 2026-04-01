import Foundation

/// Coordinator for habit mutations.
/// Handles high-level business rules (e.g. vision resolution) and delegates 
/// technical persistence and offline queuing to the Repository.
public final class HabitMutationService: HabitMutationServiceProtocol {
    private let habitRepository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding
    private let defaultVisionProvider: DefaultVisionProviding
    private let shieldRepository: ShieldRepositoryProtocol
    private let calendar = DomainDateUtils.calendar

    public init(
        habitRepository: HabitRepositoryProtocol,
        sessionProvider: AuthSessionProviding,
        defaultVisionProvider: DefaultVisionProviding,
        shieldRepository: ShieldRepositoryProtocol
    ) {
        self.habitRepository = habitRepository
        self.sessionProvider = sessionProvider
        self.defaultVisionProvider = defaultVisionProvider
        self.shieldRepository = shieldRepository
    }

    // MARK: - Public API

    public func createHabit(from draft: HabitDraft, withId forcedId: UUID? = nil) async throws -> Habit {
        guard let userId = sessionProvider.getCurrentSession()?.userId else {
            throw DomainError.notAuthenticated
        }

        // Rule: Every habit must have a vision. If none provided, resolve or create the default vision.
        let sanitizedDraft = try await resolvedDraftWithVision(from: draft, userId: userId)
        let habitId = forcedId ?? UUID()

        // SyncingHabitRepository will handle the "try remote, then queue if offline" logic
        _ = try await habitRepository.createHabit(from: sanitizedDraft, userId: userId, habitId: habitId)
        
        // Handle auxiliary rows (schedule/timer/track)
        try await upsertAuxiliaryRows(for: habitId, with: sanitizedDraft)

        // Now that the type-specific row exists, set habit_type on the habit row.
        try await habitRepository.updateHabit(id: habitId, from: sanitizedDraft)
        
        // Ensure occurrences exist so the user sees the new habit immediately
        await ensureOccurrencesForCurrentWeek()

        return try await habitRepository.fetchHabit(id: habitId)
    }

    public func updateHabit(id: UUID, from draft: HabitDraft) async throws -> Habit {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { throw DomainError.notAuthenticated }

        let sanitizedDraft = try await resolvedDraftWithVision(from: draft, userId: userId)

        try await habitRepository.updateHabit(id: id, from: sanitizedDraft)
        try await upsertAuxiliaryRows(for: id, with: sanitizedDraft)

        return try await habitRepository.fetchHabit(id: id)
    }

    public func deleteHabit(id: UUID) async throws {
        try await habitRepository.deleteHabit(id: id)
        shieldRepository.clearAllResets(for: id)
    }

    // MARK: - Helpers (Private)
    
    private func resolvedDraftWithVision(from draft: HabitDraft, userId: UUID) async throws -> HabitDraft {
        var result = draft.ensuringDefaultEmoji()
        if result.visionId == nil {
            let defaultVision = try await defaultVisionProvider.ensureDefaultVisionGroup()
            result.visionId = defaultVision.id
        }
        return result
    }

    private func upsertAuxiliaryRows(for habitId: UUID, with draft: HabitDraft) async throws {
        // 1. Recurrence
        let recurrence = recurrenceData(from: draft)
        _ = try? await habitRepository.createHabitRecurrence(recurrence, habitId: habitId)
        try await habitRepository.updateHabitRecurrence(recurrence, habitId: habitId)

        // 2. Type-specific row
        switch draft.type {
        case .schedule:
            if let from = draft.fromTime, let to = draft.toTime,
               let fromTime = Habit.TimeOfDay(from: timeString(from: from)),
               let toTime = Habit.TimeOfDay(from: timeString(from: to)) {
                let schedule = Habit.ScheduleData(fromTime: fromTime, toTime: toTime)
                _ = try? await habitRepository.createHabitSchedule(schedule, habitId: habitId)
                _ = try? await habitRepository.updateHabitSchedule(schedule, habitId: habitId)
            }
        case .timer:
            let timer = Habit.TimerData(durationSeconds: draft.durationSeconds ?? 0)
            _ = try? await habitRepository.createHabitTimer(timer, habitId: habitId)
            _ = try? await habitRepository.updateHabitTimer(timer, habitId: habitId)
        case .track:
            let goalValue = draft.goalEnabled ? (draft.goalValue ?? 1) : 1
            let goalUnit = draft.goalEnabled ? (draft.goalUnit ?? HabitUnit.times.rawValue) : HabitUnit.times.rawValue
            let track = Habit.TrackGoalData(goalValue: goalValue, goalUnit: goalUnit)
            _ = try? await habitRepository.createHabitTrackGoal(track, habitId: habitId)
            _ = try? await habitRepository.updateHabitTrackGoal(track, habitId: habitId)
        }

        // 4. Reminders
        if draft.reminderOn {
            let time = draft.reminderAt ?? draft.fromTime ?? DateComponents(hour: 9, minute: 0)
            if let atTime = Habit.TimeOfDay(from: timeString(from: time)) {
                let reminder = Habit.ReminderData(id: UUID(), atTime: atTime, enabled: true)
                try? await habitRepository.deleteHabitReminders(habitId: habitId)
                _ = try await habitRepository.createHabitReminder(reminder, habitId: habitId)
            }
        } else {
            try? await habitRepository.deleteHabitReminders(habitId: habitId)
        }
    }

    private func frequencyType(from days: Set<Int>) -> String {
        if days.isEmpty { return "none" }
        if days.count == 7 { return "daily" }
        let weekdays: Set<Int> = [1, 2, 3, 4, 5]
        let weekends: Set<Int> = [6, 7]
        if days == weekdays { return "weekdays" }
        if days == weekends { return "weekends" }
        if days.count == 1 { return "weekly" }
        return "custom"
    }

    private func recurrenceData(from draft: HabitDraft) -> Habit.RecurrenceData {
        if let weeklyTarget = draft.frequencyPerWeekTarget, weeklyTarget > 0 {
            let clamped = min(6, max(1, weeklyTarget))
            // Persist target as weekly + synthetic day count marker. Feed logic interprets this as quota mode.
            return Habit.RecurrenceData(
                frequency: .weekly,
                days: Set(1...clamped),
                timesPerWeekTarget: clamped
            )
        }

        let freq = frequencyType(from: draft.selectedDays)
        return Habit.RecurrenceData(
            frequency: FrequencyType(rawValue: freq) ?? .daily,
            days: draft.selectedDays,
            timesPerWeekTarget: nil
        )
    }

    private func timeString(from comps: DateComponents) -> String {
        let h = String(format: "%02d", comps.hour ?? 0)
        let m = String(format: "%02d", comps.minute ?? 0)
        return "\(h):\(m):00"
    }
    
    private func ensureOccurrencesForCurrentWeek() async {
        let start = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: Date.now))
            ?? DomainDateUtils.midnightUTC(for: Date.now)
        let end = calendar.date(byAdding: .day, value: 6, to: start) ?? start
        _ = try? await habitRepository.ensureOccurrences(startDate: start, endDate: end)
    }
}
