import Foundation

// MARK: - State Management Extension

/// Extension containing state initialization and hydration logic
@MainActor
extension HabitDetailViewModel {
    
    // MARK: - Apply Initial Data
    
    /// Apply cached data immediately for instant UI
    func applyInitialData(_ data: InitialData) {
        if let inst = data.instance {
            self.currentInstance = inst
            self.lastSeenEtag = inst.etag
        }
        self.title = data.title
        self.emoji = data.emoji
        self.isCompleted = data.completed
        self.isSkipped = data.skipped
        self.recurrenceDays = data.recurrenceDays
        self.currentInstance?.recurrenceDays = data.recurrenceDays
        self.lastSeenEtag = currentInstance?.etag
        
        applyProgressFromInitialData(data)
    }
    
    // MARK: - Apply Progress From Initial Data
    
    private func applyProgressFromInitialData(_ data: InitialData) {
        switch kind {
        case .timer:
            applyTimerProgress(data)
        case .track:
            applyTrackProgress(data)
        case .schedule:
            applyScheduleProgress(data)
        }
    }
    
    private func applyTimerProgress(_ data: InitialData) {
        guard case .time(let total, let remaining) = data.progress else { return }
        
        let elapsed = total - remaining
        self.progressFraction = total > 0 ? elapsed / total : 0
        
        if let startAt = data.startAt {
            let endAt = startAt.addingTimeInterval(total)
            self.windowStart = Self.formatTime(startAt)
            self.windowEnd = Self.formatTime(endAt)
        } else {
            self.windowStart = "0m"
            self.windowEnd = TimeFormatters.prettyHM(total)
        }
        
        if data.completed {
            self.countdownText = "00:00:00"
            self.progressFraction = 1.0
        } else if data.startAt == nil {
            self.countdownText = "Ready"
            self.isActive = false
        } else if remaining > 0 {
            self.countdownText = TimeFormatters.hms(Int(remaining))
            self.isActive = true
        } else {
            self.countdownText = "Ready"
        }
    }
    
    private func applyTrackProgress(_ data: InitialData) {
        guard case .reps(let done, let total) = data.progress else { return }
        
        self.progressFraction = total > 0 ? Double(done) / Double(total) : 0
        self.trackGoalValue = max(self.trackGoalValue, total)
        
        if total > 1 {
            self.windowStart = "\(done)"
            self.windowEnd = "\(total)"
            self.countdownText = data.completed ? "Completed" : "\(done) of \(total)"
        } else {
            self.windowStart = ""
            self.windowEnd = ""
            self.countdownText = data.completed ? "Completed" : "Today"
        }
        
        if data.completed {
            self.progressFraction = 1.0
        } else {
            self.isActive = done > 0
        }
    }
    
    private func applyScheduleProgress(_ data: InitialData) {
        guard case .time(let total, let remaining) = data.progress else { return }
        
        let elapsed = total - remaining
        self.progressFraction = total > 0 ? elapsed / total : 0
        
        if let startAt = data.startAt, let endAt = data.endAt {
            self.windowStart = Self.formatTime(startAt)
            self.windowEnd = Self.formatTime(endAt)
        } else {
            self.windowStart = TimeFormatters.prettyHM(elapsed)
            self.windowEnd = TimeFormatters.prettyHM(total)
        }
        
        if data.completed {
            self.countdownText = "00:00:00"
            self.progressFraction = 1.0
        } else if remaining > 0 {
            self.countdownText = TimeFormatters.hms(Int(remaining))
            self.isActive = data.startAt != nil
        } else {
            self.countdownText = "Ready"
        }
    }
    
    // MARK: - Break State Persistence
    
    private var breakStateKey: String { HabitBreakStateReader.HabitBreakKeys.startKey(habitId) }
    private var breakEndTimeKey: String { HabitBreakStateReader.HabitBreakKeys.endKey(habitId) }
    private var breakDurationMinutesKey: String { HabitBreakStateReader.HabitBreakKeys.minutesKey(habitId) }
    
    func persistBreakState() {
        let defaults = UserDefaults.standard
        let appGroup = UserDefaults(suiteName: ShieldContextStore.appGroupId)
        
        func set(_ value: Any?, forKey key: String) {
            defaults.set(value, forKey: key)
            appGroup?.set(value, forKey: key)
        }
        
        func remove(_ key: String) {
            defaults.removeObject(forKey: key)
            appGroup?.removeObject(forKey: key)
        }
        
        if isPaused, let startTime = breakStartTime {
            set(startTime.timeIntervalSince1970, forKey: breakStateKey)
            if let endTime = breakEndTime {
                set(endTime.timeIntervalSince1970, forKey: breakEndTimeKey)
            }
            set(breakDurationMinutes, forKey: breakDurationMinutesKey)
        } else {
            remove(breakStateKey)
            remove(breakEndTimeKey)
            remove(breakDurationMinutesKey)
        }
    }
    
    func restoreBreakState() {
        let defaults = UserDefaults.standard
        guard let timestamp = defaults.object(forKey: breakStateKey) as? TimeInterval else { return }
        
        let startTime = Date(timeIntervalSince1970: timestamp)
        let cal = Calendar.current
        
        // Only restore if break started today
        guard cal.isDate(startTime, inSameDayAs: date) else {
            clearBreakStateFromDefaults()
            return
        }
        
        // Restore end time if available
        let minutesValue = defaults.integer(forKey: breakDurationMinutesKey)
        let normalizedMinutes = minutesValue == 0 ? 5 : minutesValue
        let endTime: Date? = {
            if let endTimestamp = defaults.object(forKey: breakEndTimeKey) as? TimeInterval {
                return Date(timeIntervalSince1970: endTimestamp)
            }
            return startTime.addingTimeInterval(TimeInterval(normalizedMinutes * 60))
        }()
        
        // Check if break has expired
        if let end = endTime, Date() >= end {
            // Break is over - auto-resume
            clearBreakStateFromDefaults()
            #if DEBUG
            print("⏰ [Break] Break expired while app was closed, auto-resuming")
            #endif
            return
        }
        
        // Restore break state
        breakStartTime = startTime
        breakEndTime = endTime
        breakDurationMinutes = normalizedMinutes
        isPaused = true
        breakDuration = Date().timeIntervalSince(startTime)
        
        // Stop blocking since we're on break
        blockingService.stopBlocking(for: habitId)
        
        #if DEBUG
        print("🔄 [Break] Restored break state: \(breakDurationMinutes) min, ends at \(endTime?.description ?? "unknown")")
        #endif
    }
    
    private func clearBreakStateFromDefaults() {
        let defaults = UserDefaults.standard
        let appGroup = UserDefaults(suiteName: ShieldContextStore.appGroupId)
        defaults.removeObject(forKey: breakStateKey)
        defaults.removeObject(forKey: breakEndTimeKey)
        defaults.removeObject(forKey: breakDurationMinutesKey)
        appGroup?.removeObject(forKey: breakStateKey)
        appGroup?.removeObject(forKey: breakEndTimeKey)
        appGroup?.removeObject(forKey: breakDurationMinutesKey)
    }
}
