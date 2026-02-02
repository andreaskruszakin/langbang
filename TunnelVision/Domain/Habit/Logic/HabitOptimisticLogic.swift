import Foundation

/// Pure logic for optimistic habit updates.
/// Takes current lists and returns updated lists and habit objects.
public struct HabitOptimisticLogic {
    public struct MutationResult: Sendable {
        public let now: [HabitInstance]
        public let upcoming: [HabitInstance]
        public let completed: [HabitInstance]
        public let skipped: [HabitInstance]
        public let updatedHabit: HabitInstance?
        
        public init(
            now: [HabitInstance],
            upcoming: [HabitInstance],
            completed: [HabitInstance],
            skipped: [HabitInstance],
            updatedHabit: HabitInstance? = nil
        ) {
            self.now = now
            self.upcoming = upcoming
            self.completed = completed
            self.skipped = skipped
            self.updatedHabit = updatedHabit
        }
    }

    public static func toggle(
        habitId: UUID,
        now: [HabitInstance],
        upcoming: [HabitInstance],
        completed: [HabitInstance],
        isPastDay: Bool
    ) -> MutationResult {
        var newNow = now
        var newUpcoming = upcoming
        var newCompleted = completed
        
        // Was completed → move to now (undo)
        if let idx = completed.firstIndex(where: { $0.id == habitId }) {
            var habit = completed[idx]
            newCompleted.remove(at: idx)
            habit.completed = false
            newNow.append(habit)
            return MutationResult(now: newNow, upcoming: newUpcoming, completed: newCompleted, skipped: [], updatedHabit: habit)
        }
        
        // Was in now → move to completed (complete)
        if let idx = now.firstIndex(where: { $0.id == habitId }) {
            var habit = now[idx]
            newNow.remove(at: idx)
            habit.completed = true
            if habit.type == .track, case .reps(_, let total) = habit.progress {
                habit.progress = .reps(done: total, total: total)
            }
            newCompleted.append(habit)
            return MutationResult(now: newNow, upcoming: newUpcoming, completed: newCompleted, skipped: [], updatedHabit: habit)
        }
        
        // Was in upcoming
        if let idx = upcoming.firstIndex(where: { $0.id == habitId }) {
            var habit = upcoming[idx]
            newUpcoming.remove(at: idx)
            if isPastDay {
                habit.completed = true
                if habit.type == .track, case .reps(_, let total) = habit.progress {
                    habit.progress = .reps(done: total, total: total)
                }
                newCompleted.append(habit)
            } else {
                newNow.append(habit)
            }
            return MutationResult(now: newNow, upcoming: newUpcoming, completed: newCompleted, skipped: [], updatedHabit: habit)
        }
        
        return MutationResult(now: now, upcoming: upcoming, completed: completed, skipped: [])
    }

    public static func start(
        habitId: UUID,
        now: [HabitInstance],
        upcoming: [HabitInstance],
        currentTime: Date
    ) -> MutationResult {
        var newNow = now
        var newUpcoming = upcoming
        
        if let idx = upcoming.firstIndex(where: { $0.id == habitId }) {
            var habit = upcoming[idx]
            newUpcoming.remove(at: idx)
            habit.hasBeenStarted = true
            if habit.type == .schedule {
                if habit.startAt == nil { habit.startAt = currentTime }
            } else {
                habit.startAt = currentTime
            }
            newNow.append(habit)
            return MutationResult(now: newNow, upcoming: newUpcoming, completed: [], skipped: [], updatedHabit: habit)
        }
        
        if let idx = now.firstIndex(where: { $0.id == habitId }) {
            var habit = now[idx]
            habit.hasBeenStarted = true
            if habit.type == .schedule {
                if habit.startAt == nil { habit.startAt = currentTime }
            } else {
                habit.startAt = currentTime
            }
            newNow[idx] = habit
            return MutationResult(now: newNow, upcoming: newUpcoming, completed: [], skipped: [], updatedHabit: habit)
        }
        
        return MutationResult(now: now, upcoming: upcoming, completed: [], skipped: [])
    }
}
