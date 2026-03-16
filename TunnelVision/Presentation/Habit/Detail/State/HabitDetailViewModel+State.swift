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
            self.hasBuddyLinkState = !inst.friends.isEmpty
            refreshVisionColor(for: inst.visionGroupId)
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
            if let instance = data.instance {
                let dayKey = dayKeyProvider.dayKey(for: date, timeZone: nil)
                let wasResetToday = shieldRepository.wasResetToday(habitId: habitId, dayKey: dayKey)
                let resolver = TimerStateResolver(shieldRepository: shieldRepository)
                self.isActive = resolver.resolve(
                    instance: instance,
                    dayKey: dayKey,
                    wasResetToday: wasResetToday
                ).isActive
            } else {
                self.isActive = false
            }
        } else {
            self.countdownText = "Ready"
        }
    }
    
    // MARK: - Break State Persistence
    
    func persistBreakState() {
        if isPaused, let startTime = breakStartTime {
            shieldRepository.setBreakState(
                habitId: habitId,
                startTime: startTime,
                endTime: breakEndTime,
                durationMinutes: breakDurationMinutes
            )
        } else {
            shieldRepository.removeBreakState(habitId: habitId)
        }
    }
    
    func restoreBreakState() {
        guard let state = shieldRepository.getBreakState(habitId: habitId) else { return }
        
        let startTime = state.startTime ?? Date() // Fallback if missing
        let cal = Calendar.current
        
        // Only restore if break started today
        guard cal.isDate(startTime, inSameDayAs: date) else {
            shieldRepository.removeBreakState(habitId: habitId)
            return
        }
        
        // Restore end time if available
        let minutesValue = state.durationMinutes
        let normalizedMinutes = minutesValue == 0 ? 5 : minutesValue
        let endTime: Date? = {
            if let et = state.endTime { return et }
            return startTime.addingTimeInterval(TimeInterval(normalizedMinutes * 60))
        }()
        
        // Check if break has expired
        if let end = endTime, Date() >= end {
            // Break is over - auto-resume
            shieldRepository.removeBreakState(habitId: habitId)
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
        blockingCoordinator.stopBlocking(habitId: habitId)
        
        #if DEBUG
        print("🔄 [Break] Restored break state: \(breakDurationMinutes) min, ends at \(endTime?.description ?? "unknown")")
        #endif
    }
    
    private func clearBreakStateFromDefaults() {
        shieldRepository.removeBreakState(habitId: habitId)
    }
}
