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
        } else if remaining > 0 {
            self.countdownText = TimeFormatters.hms(Int(remaining))
            self.isActive = data.startAt != nil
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
    
    // MARK: - Apply Cached Instance
    
    /// Try to hydrate the view model from cached day data for instant load
    func applyCachedInstanceIfAvailable() {
        guard !hasAppliedCachedInstance, initialData == nil, let cacheService else { return }
        
        let dayKey = dayKeyProvider.dayKey(for: date, timeZone: nil)
        guard let entry = cacheService.load(dayKey: dayKey) else { return }
        
        let all = entry.bundle.now + entry.bundle.upcoming + entry.bundle.completed + entry.bundle.skipped
        guard let instance = all.first(where: { $0.id == habitId }) else { return }
        
        let snapshot = InitialData(from: instance)
        currentInstance = instance
        applyInitialData(snapshot)
        hasAppliedCachedInstance = true
        shouldLoadMeta = false
        
        if !instance.recurrenceDays.isEmpty {
            shouldLoadRecurrence = false
        }
        
        lastSeenEtag = instance.etag
        updateSummaryText()
        refreshProgressUI(now: Date())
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
