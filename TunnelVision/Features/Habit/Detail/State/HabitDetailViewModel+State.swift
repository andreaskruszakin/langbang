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
    
    var breakStateKey: String { "habitBreak_\(habitId.uuidString)" }
    
    func persistBreakState() {
        let defaults = UserDefaults.standard
        if isPaused, let startTime = breakStartTime {
            defaults.set(startTime.timeIntervalSince1970, forKey: breakStateKey)
        } else {
            defaults.removeObject(forKey: breakStateKey)
        }
    }
    
    func restoreBreakState() {
        let defaults = UserDefaults.standard
        if let timestamp = defaults.object(forKey: breakStateKey) as? TimeInterval {
            let startTime = Date(timeIntervalSince1970: timestamp)
            let cal = Calendar.current
            if cal.isDate(startTime, inSameDayAs: date) {
                breakStartTime = startTime
                isPaused = true
                breakDuration = Date().timeIntervalSince(startTime)
            } else {
                defaults.removeObject(forKey: breakStateKey)
            }
        }
    }
}
