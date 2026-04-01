import Foundation

// MARK: - Progress Display Extension

/// Extension containing progress card display logic
/// Moved from HabitDetailView+Progress.swift to keep Views dumb
@MainActor
extension HabitDetailViewModel {
    
    // MARK: - Progress Card Visibility
    
    /// Whether to show the progress card (track with goals > 1, timer, schedule)
    var hasProgressToShow: Bool {
        switch kind {
        case .track:
            if trackGoalValue > 1 { return true }
            if let inst = currentInstance, case .reps(_, let total) = inst.progress, total > 1 { return true }
            return false
        case .timer, .schedule:
            return true
        }
    }

    // MARK: - Health Summary Card

    var shouldShowHealthSummaryCard: Bool {
        kind == .track && healthLink?.isActive == true
    }

    var healthSummaryMetricTitle: String {
        healthLink?.metric.displayName ?? "Apple Health"
    }

    var healthSummaryValueText: String {
        formatHealthSummaryValue(
            healthCurrentDoneValue,
            unit: currentInstance?.trackGoalUnit ?? trackGoalUnitValue
        )
    }

    var healthSummaryUnitText: String {
        healthUnitDisplayName(from: currentInstance?.trackGoalUnit ?? trackGoalUnitValue)
    }

    var healthSummaryProgress: Double {
        if isCompleted || isSkipped { return 1.0 }
        return min(1, max(0, progressFraction))
    }
    
    // MARK: - Active State Detection
    
    /// Check if schedule/timer habit is actually active (has been started AND not reset)
    var isScheduleOrTimerActive: Bool {
        guard kind == .timer || kind == .schedule else { return false }
        guard !isCompleted && !isSkipped else { return false }
        guard let state = resolvedTimerState(for: currentInstance) else { return false }
        return state.isActive
    }
    
    /// Check if schedule/timer habit is upcoming (not yet started)
    var isScheduleOrTimerUpcoming: Bool {
        guard kind == .timer || kind == .schedule else { return false }
        guard !isCompleted && !isSkipped else { return false }
        guard let state = resolvedTimerState(for: currentInstance) else { return false }
        return state == .ready
    }
    
    // MARK: - Progress Card Kind
    
    /// Determines the kind of progress card to show based on habit type and state
    var progressCardKind: ProgressCardKind {
        switch kind {
        case .track:
            return .track(maxValue: trackGoalValue)
            
        case .schedule:
            return computeScheduleProgressCardKind()
            
        case .timer:
            return computeTimerProgressCardKind()
        }
    }
    
    // MARK: - Schedule Progress Card
    
    private func computeScheduleProgressCardKind() -> ProgressCardKind {
        guard let range = computeScheduleTimeRange() else {
            return .simple
        }
        
        let (scheduledStart, scheduledEnd, startLabel, endLabel) = range
        let resolvedState = resolvedTimerState(for: currentInstance)
        let isRunning = resolvedState?.isActive ?? false
        let resolvedStartAt: Date?
        if case .running(let startAt, _) = resolvedState {
            resolvedStartAt = startAt
        } else {
            resolvedStartAt = nil
        }
        let now = Date.now
        let plannedDuration = scheduledEnd.timeIntervalSince(scheduledStart)
        let dayKey = date.tv_dayKey()
        
        // Check if habit was reset/undone today
        let wasReset = shieldRepository.wasResetToday(habitId: habitId, dayKey: dayKey)
        
        // Use timer mode if reset or late start (after window ended)
        let shouldUseTimerMode = wasReset || (isRunning && now > scheduledEnd)
        
        if shouldUseTimerMode {
            return computeTimerModeForSchedule(
                isStarted: isRunning,
                plannedDuration: plannedDuration,
                now: now,
                startAt: resolvedStartAt
            )
        }
        
        // Normal schedule-based progress
        return .schedule(
            isStarted: isRunning,
            startTime: scheduledStart,
            endTime: scheduledEnd,
            startLabel: startLabel,
            endLabel: endLabel
        )
    }
    
    private func computeTimerModeForSchedule(
        isStarted: Bool,
        plannedDuration: TimeInterval,
        now: Date,
        startAt: Date?
    ) -> ProgressCardKind {
        if isStarted, let actualStartTime = startAt {
            let elapsed = now.timeIntervalSince(actualStartTime)
            let remaining = max(0, plannedDuration - elapsed)
            let actualEndTime = actualStartTime.addingTimeInterval(plannedDuration)
            
            return .timer(
                isStarted: true,
                totalSeconds: plannedDuration,
                remainingSeconds: remaining,
                startLabel: formatDateAsTimeLabel(actualStartTime),
                endLabel: formatDateAsTimeLabel(actualEndTime)
            )
        } else {
            // Not started yet after reset
            return .timer(
                isStarted: false,
                totalSeconds: plannedDuration,
                remainingSeconds: plannedDuration,
                startLabel: "",
                endLabel: formatDuration(plannedDuration)
            )
        }
    }
    
    // MARK: - Timer Progress Card
    
    private func computeTimerProgressCardKind() -> ProgressCardKind {
        let progressData = extractTimerProgressData()
        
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
            let elapsed = Date.now.timeIntervalSince(startAt)
            actualRemaining = max(0, data.total - elapsed)
        } else {
            actualRemaining = data.total
        }
        
        return .timer(
            isStarted: data.isStarted,
            totalSeconds: data.total,
            remainingSeconds: actualRemaining,
            startLabel: windowStart,
            endLabel: windowEnd
        )
    }
    
    private func extractTimerProgressData() -> (total: TimeInterval, remaining: TimeInterval, isStarted: Bool, startAt: Date?)? {
        // Priority 1: Current instance
        if let instance = currentInstance,
           case .time(let total, let remaining) = instance.progress {
            let state = resolvedTimerState(for: instance)
            let isStarted = state?.isActive ?? false
            let normalizedRemaining = isStarted ? remaining : total
            let startAt = isStarted ? instance.startAt : nil
            return (total, normalizedRemaining, isStarted, startAt)
        }
        
        // Priority 2: Initial data
        if let initialData = initialData,
           case .time(let total, let remaining) = initialData.progress {
            let isStarted = initialData.startAt != nil && initialData.instance?.hasBeenStarted == true
            let normalizedRemaining = isStarted ? remaining : total
            let startAt = isStarted ? initialData.startAt : nil
            return (total, normalizedRemaining, isStarted, startAt)
        }
        
        return nil
    }

    private func resolvedTimerState(for instance: HabitInstance?) -> TimerState? {
        guard (kind == .timer || kind == .schedule), let instance else { return nil }
        let dayKey = date.tv_dayKey()
        let resolver = TimerStateResolver(shieldRepository: shieldRepository)
        let wasReset = shieldRepository.wasResetToday(habitId: habitId, dayKey: dayKey)
        return resolver.resolve(instance: instance, dayKey: dayKey, wasResetToday: wasReset)
    }
    
    // MARK: - Schedule Time Range
    
    /// Compute schedule start/end times for the selected date
    /// Handles early starts and overnight schedules
    func computeScheduleTimeRange() -> (start: Date, end: Date, startLabel: String, endLabel: String)? {
        let cal = Calendar.current
        let selectedDate = date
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
        
        // Priority 1: Loaded schedule times
        if let fromTime = scheduleFromTime, !fromTime.isEmpty,
           let toTime = scheduleToTime, !toTime.isEmpty,
           let scheduledStart = makeDate(from: fromTime) {
            var end = makeDate(from: toTime) ?? Date.now
            
            // Handle overnight schedules
            if end <= scheduledStart {
                end = makeDate(from: toTime, dayOffset: 1) ?? end
            }
            
            // Check if habit was started early
            let actualStart: Date
            let startLabel: String
            if let instanceStart = currentInstance?.startAt, instanceStart < scheduledStart {
                actualStart = instanceStart
                startLabel = formatDateAsTimeLabel(instanceStart)
            } else {
                actualStart = scheduledStart
                startLabel = formatTimeLabel(fromTime)
            }
            
            return (actualStart, end, startLabel, formatTimeLabel(toTime))
        }
        
        // Priority 2: Instance startAt/endAt for instant rendering
        if let instance = currentInstance,
           let instanceStart = instance.startAt,
           let instanceEnd = instance.endAt {
            return (
                instanceStart,
                instanceEnd,
                formatDateAsTimeLabel(instanceStart),
                formatDateAsTimeLabel(instanceEnd)
            )
        }
        
        // Priority 3: Initial data fallback
        if let initialData = initialData,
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
    
    // MARK: - Progress Label
    
    /// Format the progress label (e.g., "1/2 l" or "30m/1h")
    var progressLabel: String {
        switch kind {
        case .track:
            if let instance = currentInstance, case .reps(let done, _) = instance.progress {
                let total = max(trackGoalValue, 1)
                return "\(done)/\(total) \(trackGoalUnitValue)"
            }
            return "\(windowStart)/\(windowEnd)"
        case .timer, .schedule:
            return ""
        }
    }

    private var healthCurrentDoneValue: Double {
        if let healthDailyComparableValue {
            return max(0, healthDailyComparableValue)
        }

        if let instance = currentInstance, case .reps(let done, let total) = instance.progress, total > 0 {
            let ratio = Double(done) / Double(total)
            return max(0, ratio * Double(total))
        }

        if let initialData, case .reps(let done, let total) = initialData.progress, total > 0 {
            let ratio = Double(done) / Double(total)
            return max(0, ratio * Double(total))
        }

        let fallbackTotal = max(trackGoalValue, 1)
        return max(0, min(1, progressFraction) * Double(fallbackTotal))
    }

    private func formatHealthSummaryValue(_ value: Double, unit: String) -> String {
        let normalizedUnit = unit.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let clamped = max(0, value)

        let fractionalUnits: Set<String> = ["km", "mi", "h", "l"]
        if fractionalUnits.contains(normalizedUnit) {
            return clamped.formatted(
                .number
                    .grouping(.automatic)
                    .precision(.fractionLength(0...2))
            )
        }

        return clamped.rounded().formatted(
            .number
                .grouping(.automatic)
                .precision(.fractionLength(0))
        )
    }

    private func healthUnitDisplayName(from unit: String) -> String {
        let fallbackNormalized = unit.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let metric = healthLink?.metric {
            return metric.normalizedGoalUnit(fallbackNormalized)
        }
        return fallbackNormalized.isEmpty ? "units" : fallbackNormalized
    }
    
    // MARK: - Early Start Detection
    
    /// Result of checking whether start should proceed immediately or show confirmation
    enum StartActionResult {
        case startImmediately
        case confirmEarlyStart(message: String)
    }
    
    /// Determines whether to start immediately or show early start confirmation
    func determineStartAction() -> StartActionResult {
        guard kind == .schedule,
              let fromTime = scheduleFromTime, !fromTime.isEmpty else {
            return .startImmediately
        }
        
        let cal = Calendar.current
        let now = Date.now
        let dayComponents = cal.dateComponents([.year, .month, .day], from: date)
        let parts = fromTime.split(separator: ":")
        
        guard parts.count >= 2,
              let hour = Int(parts[0]),
              let minute = Int(parts[1]) else {
            return .startImmediately
        }
        
        var components = dayComponents
        components.hour = hour
        components.minute = minute
        components.second = 0
        
        guard let scheduledStart = cal.date(from: components) else {
            return .startImmediately
        }
        
        if now < scheduledStart {
            let diff = scheduledStart.timeIntervalSince(now)
            let message = "This habit starts in \(formatTimeUntil(diff)). Start now?"
            return .confirmEarlyStart(message: message)
        }
        
        return .startImmediately
    }
    
    // MARK: - Time Formatting Helpers
    
    /// Format a Date as HH:MM time label
    func formatDateAsTimeLabel(_ date: Date) -> String {
        date.toTimeString()
    }
    
    /// Format time string as HH:MM
    func formatTimeLabel(_ timeString: String) -> String {
        timeString.hourMinute
    }
    
    /// Format time interval as "Xh Xm" or "Xm"
    func formatTimeUntil(_ interval: TimeInterval) -> String {
        TimeFormatters.startingIn(interval)
    }
    
    /// Format duration as "Xh Xm" for display
    func formatDuration(_ seconds: TimeInterval) -> String {
        TimeFormatters.prettyHM(seconds)
    }
}
