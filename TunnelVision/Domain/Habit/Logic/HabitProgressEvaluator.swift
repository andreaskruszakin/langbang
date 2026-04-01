import Foundation

// MARK: - Input/Output Models

public struct HabitProgressEvaluationInput: Sendable {
    public let habitId: UUID
    public let type: HabitType
    public let dayKey: String
    public let value: Double?
    public let unit: String?
    public let startAt: Date?
    public let endAt: Date?
    public let completed: Bool
    public let isSkipped: Bool
    
    public init(
        habitId: UUID,
        type: HabitType,
        dayKey: String,
        value: Double?,
        unit: String?,
        startAt: Date?,
        endAt: Date?,
        completed: Bool,
        isSkipped: Bool
    ) {
        self.habitId = habitId
        self.type = type
        self.dayKey = dayKey
        self.value = value
        self.unit = unit
        self.startAt = startAt
        self.endAt = endAt
        self.completed = completed
        self.isSkipped = isSkipped
    }
}

public struct HabitProgressEvaluationResult: Sendable {
    public let progress: HabitProgress
    public let effectiveStartAt: Date?
    public let effectiveEndAt: Date?
    public let hasBeenStarted: Bool
    public let autoStartRequest: ScheduleAutoStartRequest?
}

public struct TrackGoalSummary: Sendable {
    public let value: Int
    public let unit: String?
    
    public init(value: Int, unit: String?) {
        self.value = value
        self.unit = unit
    }
}

public struct ScheduleWindow: Sendable {
    public let fromSeconds: Int
    public let toSeconds: Int
    
    public init(fromSeconds: Int, toSeconds: Int) {
        self.fromSeconds = fromSeconds
        self.toSeconds = toSeconds
    }
}

// MARK: - Evaluator Service

public struct HabitProgressEvaluator: Sendable {
    private let shieldRepository: ShieldRepositoryProtocol
    
    public init(shieldRepository: ShieldRepositoryProtocol) {
        self.shieldRepository = shieldRepository
    }
    
    public func evaluate(
        input: HabitProgressEvaluationInput,
        goal: TrackGoalSummary?,
        timerDuration: Int?,
        scheduleWindow: ScheduleWindow?,
        dayStart: Date?,
        isViewingToday: Bool
    ) -> HabitProgressEvaluationResult {
        
        var startAt: Date? = input.startAt
        var endAt: Date? = input.endAt
        var hasBeenStarted: Bool = false
        var autoStartRequest: ScheduleAutoStartRequest? = nil
        
        // Use Resolver to derive canonical started state (handles local resets)
        let resolver = TimerStateResolver(shieldRepository: shieldRepository)
        // Create a temporary instance for resolver
        let tempInstance = HabitInstance(
            id: input.habitId,
            occurrenceDayKey: input.dayKey,
            visionGroupId: nil,
            name: "",
            emoji: "",
            type: input.type,
            startAt: input.startAt,
            endAt: input.endAt,
            progress: .reps(done: 0, total: 1), // Dummy progress
            completed: input.completed,
            skipped: input.isSkipped,
            friends: [],
            hasBeenStarted: input.startAt != nil,
            recurrenceDays: []
        )
        let wasReset = shieldRepository.wasResetToday(habitId: input.habitId, dayKey: input.dayKey)
        let resolvedState = resolver.resolve(instance: tempInstance, dayKey: input.dayKey, wasResetToday: wasReset)
        let canonicalStarted = resolvedState.isActive || (input.completed && input.startAt != nil)
        
        let progress: HabitProgress
        
        switch input.type {
        case .track:
            let total = goal?.value ?? 1
            let rawValue = input.value ?? 0
            let done: Int
            if input.unit == ProgressUnit.percent.rawValue {
                // Value may be a 0...1 ratio or 0...100 percent.
                let fraction = rawValue > 1.0 ? (rawValue / 100.0) : rawValue
                done = Int((fraction * Double(total)).rounded())
            } else {
                done = Int(rawValue.rounded())
            }
            progress = .reps(done: max(0, min(total, done)), total: total)
            
        case .timer:
            let total = timerDuration ?? 0
            let rawValue = input.value ?? 0
            let progressed: Int
            if input.unit == "percent" {
                progressed = Int((rawValue / 100.0) * Double(total))
            } else {
                progressed = Int(rawValue.rounded())
            }
            let remaining = max(0, total - progressed)
            hasBeenStarted = canonicalStarted
            progress = .time(total: TimeInterval(total), remaining: TimeInterval(remaining))
            
        case .schedule:
            guard let window = scheduleWindow, let dayMidnight = dayStart else {
                let done = input.completed ? 1 : 0
                progress = .reps(done: done, total: 1)
                break
            }
            
            let scheduledStartDate = dayMidnight.addingTimeInterval(TimeInterval(window.fromSeconds))
            var scheduledEndDate = dayMidnight.addingTimeInterval(TimeInterval(window.toSeconds))
            // If end time is before start time, it spans midnight → add 24 hours
            if scheduledEndDate <= scheduledStartDate {
                scheduledEndDate = scheduledEndDate.addingTimeInterval(86400) // 24 hours
            }
            let plannedDuration = scheduledEndDate.timeIntervalSince(scheduledStartDate)
            
            // Check if habit was started early (before scheduled start)
            // If so, use the actual start time for duration calculation
            let actualStartDate: Date
            let wasActuallyStarted: Bool
            let isLateStart: Bool
            
            // Use canonicalStarted instead of input.startAt check
            if canonicalStarted, let occurrenceStart = input.startAt {
                wasActuallyStarted = true
                if occurrenceStart < scheduledStartDate {
                    // Early start: use actual start time, extend total duration
                    actualStartDate = occurrenceStart
                    startAt = occurrenceStart
                    isLateStart = false
                } else if occurrenceStart > scheduledEndDate {
                    // LATE START (after schedule ended): use occurrence start + planned duration
                    // This supports make-up sessions for undone/reset habits
                    actualStartDate = occurrenceStart
                    startAt = occurrenceStart
                    isLateStart = true
                } else {
                    // Started within schedule window: anchor to scheduled start time
                    // This keeps the window fixed even if the user starts late.
                    actualStartDate = scheduledStartDate
                    startAt = scheduledStartDate
                    isLateStart = false
                }
            } else {
                // Not started yet: use scheduled start time for duration calculation
                // Set startAt to scheduled time for display purposes (countdown, time range)
                actualStartDate = scheduledStartDate
                if startAt == nil {
                    startAt = scheduledStartDate
                }
                wasActuallyStarted = false
                isLateStart = false
            }
            hasBeenStarted = wasActuallyStarted
            
            // Determine effective end date
            // For late starts, use actualStart + planned duration (not scheduled end)
            // For normal/early starts, use scheduled end (extended if early)
            let effectiveEndDate: Date
            if isLateStart {
                // Late start: end = actual start + planned duration
                effectiveEndDate = actualStartDate.addingTimeInterval(plannedDuration)
            } else {
                // Normal/early: use scheduled end
                effectiveEndDate = scheduledEndDate
            }
            
            // Auto-start the occurrence if we're within the schedule window
            if isViewingToday && !input.completed && input.startAt == nil {
                let now = Date.now
                if now >= scheduledStartDate && now < scheduledEndDate {
                    autoStartRequest = .init(habitId: input.habitId, dayKey: input.dayKey, startAt: scheduledStartDate)
                }
            }
            
            // Total duration: from actual start to effective end
            let total = effectiveEndDate.timeIntervalSince(actualStartDate)
            let now = Date.now
            let remaining: TimeInterval
            if now < actualStartDate { remaining = total }
            else if now >= effectiveEndDate { remaining = 0 }
            else { remaining = effectiveEndDate.timeIntervalSince(now) }
            
            if endAt == nil { endAt = effectiveEndDate }
            progress = .time(total: total, remaining: remaining)
        }
        
        return HabitProgressEvaluationResult(
            progress: progress,
            effectiveStartAt: startAt,
            effectiveEndAt: endAt,
            hasBeenStarted: hasBeenStarted,
            autoStartRequest: autoStartRequest
        )
    }
}
