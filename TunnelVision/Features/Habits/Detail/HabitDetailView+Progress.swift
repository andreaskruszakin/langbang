import SwiftUI

// MARK: - Progress Helpers Extension

/// Extension containing progress-related computed properties and helpers
extension HabitDetailView {
    
    // MARK: - Progress Card Visibility
    
    /// Whether to show the progress card (track with goals, timer, schedule)
    var hasProgressToShow: Bool {
        switch vm.kind {
        case .track:
            // Show when goal > 1, or when the instance reports a total > 1
            if vm.trackGoalValue > 1 { return true }
            if let inst = vm.currentInstance, case .reps(_, let total) = inst.progress, total > 1 { return true }
            return false
        case .timer, .schedule:
            return true
        }
    }
    
    // MARK: - Active State
    
    /// Check if schedule/timer habit is actually active (has been started AND not reset)
    /// This checks hasBeenStarted flag which tracks whether user actually pressed Start
    var isScheduleOrTimerActive: Bool {
        guard vm.kind == .timer || vm.kind == .schedule else { return false }
        // Don't show active buttons if completed or skipped
        guard !vm.isCompleted && !vm.isSkipped else { return false }
        // A habit is "active" only if it has been started (hasBeenStarted is true)
        // After reset, hasBeenStarted should be false, so this will return false
        return vm.currentInstance?.hasBeenStarted == true
    }
    
    /// Check if schedule/timer habit is upcoming (not yet started)
    /// Used to ensure "Start" button is shown instead of "Complete" for upcoming habits
    var isScheduleOrTimerUpcoming: Bool {
        guard vm.kind == .timer || vm.kind == .schedule else { return false }
        guard !vm.isCompleted && !vm.isSkipped else { return false }
        // If hasBeenStarted is false or nil, this is an upcoming habit
        return vm.currentInstance?.hasBeenStarted != true
    }
    
    // MARK: - Progress Card Kind
    
    /// Determines the kind of progress card to show
    var progressCardKind: ProgressCardKind {
        switch vm.kind {
        case .track:
            return .track(maxValue: vm.trackGoalValue)
        case .schedule:
            // Convert schedule times to Date for live countdown
            guard let (scheduledStart, scheduledEnd, _, _) = scheduleTimeRange() else {
                return .simple
            }
            
            let isStarted = vm.currentInstance?.hasBeenStarted == true
            let now = Date()
            let plannedDuration = scheduledEnd.timeIntervalSince(scheduledStart)
            let dayKey = vm.date.tv_dayKey()
            
            // Check if habit was reset/undone today - always use timer mode after reset
            let wasReset = HabitResetStateTracker.wasResetToday(habitId: vm.habitId, dayKey: dayKey)
            
            // Use timer mode if:
            // 1. Habit was reset/undone (ignore original schedule, use timer)
            // 2. OR started after window ended (late start make-up session)
            let shouldUseTimerMode = wasReset || (isStarted && now > scheduledEnd)
            
            if shouldUseTimerMode {
                // Timer mode: use full planned duration from actual start time
                if isStarted, let actualStartTime = vm.currentInstance?.startAt {
                    let elapsed = now.timeIntervalSince(actualStartTime)
                    let remaining = max(0, plannedDuration - elapsed)
                    
                    // Format actual start/end times for the session
                    let actualEndTime = actualStartTime.addingTimeInterval(plannedDuration)
                    let timerStartLabel = formatDateAsTimeLabel(actualStartTime)
                    let timerEndLabel = formatDateAsTimeLabel(actualEndTime)
                    
                    return .timer(
                        isStarted: true,
                        totalSeconds: plannedDuration,
                        remainingSeconds: remaining,
                        startLabel: timerStartLabel,
                        endLabel: timerEndLabel
                    )
                } else {
                    // Not started yet after reset - show timer with full duration
                    return .timer(
                        isStarted: false,
                        totalSeconds: plannedDuration,
                        remainingSeconds: plannedDuration,
                        startLabel: "",
                        endLabel: formatDuration(plannedDuration)
                    )
                }
            }
            
            // Normal schedule-based progress (within or before window, not reset)
            let startLabel = formatDateAsTimeLabel(scheduledStart)
            let endLabel = formatDateAsTimeLabel(scheduledEnd)
            return .schedule(
                isStarted: isStarted,
                startTime: scheduledStart,
                endTime: scheduledEnd,
                startLabel: startLabel,
                endLabel: endLabel
            )
        case .timer:
            // Try to get progress from currentInstance first, then fallback to initialData
            let progressData: (total: TimeInterval, remaining: TimeInterval, isStarted: Bool, startAt: Date?)?
            
            if let instance = vm.currentInstance,
               case .time(let total, let remaining) = instance.progress {
                progressData = (total, remaining, instance.hasBeenStarted, instance.startAt)
            } else if let initialData = vm.initialData,
                      case .time(let total, let remaining) = initialData.progress {
                // Use initial data for instant rendering
                let isStarted = initialData.startAt != nil && initialData.instance?.hasBeenStarted == true
                progressData = (total, remaining, isStarted, initialData.startAt)
            } else {
                progressData = nil
            }
            
            guard let data = progressData else {
                return .timer(
                    isStarted: false,
                    totalSeconds: 0,
                    remainingSeconds: 0,
                    startLabel: "",
                    endLabel: ""
                )
            }
            
            let actualRemaining: TimeInterval
            if data.isStarted, let startAt = data.startAt {
                let elapsed = Date().timeIntervalSince(startAt)
                actualRemaining = max(0, data.total - elapsed)
            } else {
                actualRemaining = data.total
            }
            
            return .timer(
                isStarted: data.isStarted,
                totalSeconds: data.total,
                remainingSeconds: actualRemaining,
                startLabel: vm.windowStart,
                endLabel: vm.windowEnd
            )
        }
    }
    
    // MARK: - Schedule Time Range
    
    /// Convert schedule from/to strings to actual Date objects for the selected date
    /// Handles early starts by using the actual start time if started before scheduled time
    /// Falls back to instance startAt/endAt for instant rendering before async data loads
    func scheduleTimeRange() -> (start: Date, end: Date, startLabel: String, endLabel: String)? {
        let cal = Calendar.current
        let selectedDate = vm.date
        let dayComponents = cal.dateComponents([.year, .month, .day], from: selectedDate)
        
        // Helper to create Date from time string
        func makeDate(from timeString: String, dayOffset: Int = 0) -> Date? {
            let parts = timeString.split(separator: ":")
            guard parts.count >= 2,
                  let hour = Int(parts[0]),
                  let minute = Int(parts[1]) else {
                return nil
            }
            var components = dayComponents
            components.day = (components.day ?? 0) + dayOffset
            components.hour = hour
            components.minute = minute
            components.second = 0
            return cal.date(from: components)
        }
        
        // Priority 1: Use loaded schedule times if available
        if let fromTime = vm.scheduleFromTime, !fromTime.isEmpty,
           let toTime = vm.scheduleToTime, !toTime.isEmpty,
           let scheduledStart = makeDate(from: fromTime) {
            var end = makeDate(from: toTime) ?? Date()
            
            // Handle overnight schedules
            if end <= scheduledStart {
                end = makeDate(from: toTime, dayOffset: 1) ?? end
            }
            
            // Check if habit was started early
            let actualStart: Date
            let startLabel: String
            if let instanceStart = vm.currentInstance?.startAt, instanceStart < scheduledStart {
                actualStart = instanceStart
                startLabel = formatDateAsTimeLabel(instanceStart)
            } else {
                actualStart = scheduledStart
                startLabel = formatTimeLabel(fromTime)
            }
            
            return (actualStart, end, startLabel, endLabel: formatTimeLabel(toTime))
        }
        
        // Priority 2: Fallback to instance startAt/endAt for instant rendering
        // This allows the progress card to render immediately before async load
        if let instance = vm.currentInstance,
           let instanceStart = instance.startAt,
           let instanceEnd = instance.endAt {
            return (
                instanceStart,
                instanceEnd,
                formatDateAsTimeLabel(instanceStart),
                formatDateAsTimeLabel(instanceEnd)
            )
        }
        
        // Priority 3: Fallback to initialData if available
        if let initialData = vm.initialData,
           let startAt = initialData.startAt,
           let endAt = initialData.endAt {
            return (
                startAt,
                endAt,
                formatDateAsTimeLabel(startAt),
                formatDateAsTimeLabel(endAt)
            )
        }
        
        return nil
    }
    
    // MARK: - Time Formatting
    
    /// Format a Date as HH:MM time label
    func formatDateAsTimeLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
    
    /// Format time string as HH:MM
    func formatTimeLabel(_ timeString: String) -> String {
        let parts = timeString.split(separator: ":")
        guard parts.count >= 2 else { return timeString }
        return "\(parts[0]):\(parts[1])"
    }
    
    /// Format the progress label (e.g., "1/2 l" or "30m/1h")
    var progressLabel: String {
        switch vm.kind {
        case .track:
            if let instance = vm.currentInstance, case .reps(let done, _) = instance.progress {
                let total = max(vm.trackGoalValue, 1)
                return "\(done)/\(total) \(vm.trackGoalUnitValue)"
            }
            return "\(vm.windowStart)/\(vm.windowEnd)"
        case .timer, .schedule:
            return ""
        }
    }
    
    /// Format time interval as "Xh Xm" or "Xm"
    func formatTimeUntil(_ interval: TimeInterval) -> String {
        let totalMinutes = Int(interval / 60)
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        
        if hours > 0 {
            return minutes > 0 ? "\(hours)h \(minutes)m" : "\(hours)h"
        } else {
            return "\(max(1, minutes))m"
        }
    }
    
    /// Format duration as "Xh Xm" for display (e.g., "1h 30m" or "45m")
    func formatDuration(_ seconds: TimeInterval) -> String {
        let totalMinutes = Int(seconds / 60)
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        
        if hours > 0 {
            return minutes > 0 ? "\(hours)h \(minutes)m" : "\(hours)h"
        } else {
            return "\(minutes)m"
        }
    }
}
