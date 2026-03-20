import Foundation

// MARK: - Data Loading Extension

/// Extension containing data loading and refresh logic
@MainActor
extension HabitDetailViewModel {
    
    // MARK: - Refresh In Background
    
    /// Refresh data in background without showing loading indicator
    func refreshInBackground() {
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            guard let self else { return }
            await self.loadDetailData()
            await self.loadProgressSnapshot()
            self.updateSummaryText()
            self.refreshProgressUI(now: Date())
        }
    }
    
    // MARK: - Refresh All
    
    /// Full refresh with loading indicator if no cached data
    func refreshAll() {
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            guard let self else { return }
            
            if self.initialData == nil {
                self.isLoading = true
            }
            
            await self.loadDetailData()
            await self.loadProgressSnapshot()
            self.updateSummaryText()
            self.refreshProgressUI(now: Date())
            self.isLoading = false
        }
    }
    
    /// Force refresh after editing - always reloads meta (title, emoji, etc.)
    func refreshAfterEdit() {
        // Force meta and recurrence reload
        shouldLoadMeta = true
        shouldLoadRecurrence = true
        refreshAll()
    }
    
    // MARK: - Load Detail Data
    
    /// Load habit metadata, schedule, and track goal from backend
    func loadDetailData() async {
        do {
            let shouldFetchMeta = shouldLoadMeta || habitOwnerUserId == nil
            let meta = shouldFetchMeta ? try await dataService.loadMeta(habitId: habitId) : nil
            let schedule = try await dataService.loadSchedule(habitId: habitId)
            let trackGoal = try await dataService.loadTrackGoal(habitId: habitId)
            let recurrence = shouldLoadRecurrence ? try await dataService.loadRecurrenceDays(habitId: habitId) : nil
            
            if let meta {
                if shouldLoadMeta {
                    self.title = meta.title
                    self.emoji = meta.emoji
                    shouldLoadMeta = false
                }
                self.habitOwnerUserId = meta.ownerUserId
            }
            
            if let recurrence {
                self.recurrenceDays = recurrence
                shouldLoadRecurrence = false
                hasRequestedRecurrenceFallback = true
            }
            
            if let schedule = schedule {
                self.scheduleFromTime = schedule.from
                self.scheduleToTime = schedule.to
                self.windowStart = schedule.from.hourMinute
                self.windowEnd = schedule.to.hourMinute
            }
            
            if let trackGoal = trackGoal {
                self.trackGoalValue = trackGoal.value
                self.trackGoalUnitValue = trackGoal.unit
            }
            
            updateSummaryText()

            if kind == .track {
                await loadHealthLinkState()
            } else {
                healthLink = nil
                healthDailyComparableValue = nil
            }
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }

    private func loadHealthLinkState() async {
        do {
            let fetchedLink = try await healthLinkRepository.fetchHealthLink(habitId: habitId)
            if let fetchedLink, fetchedLink.isActive {
                healthLink = fetchedLink
                await loadHealthDailyComparableValue(metric: fetchedLink.metric)
            } else {
                healthLink = nil
                healthDailyComparableValue = nil
            }
        } catch {
            #if DEBUG
            print("⚠️ [HabitDetailVM] Failed to fetch health link: \(error)")
            #endif
            healthLink = nil
            healthDailyComparableValue = nil
        }
    }

    private func loadHealthDailyComparableValue(metric: HabitHealthMetric) async {
        guard healthDataService.isAvailable() else {
            healthDailyComparableValue = nil
            return
        }

        do {
            let rawValue = try await healthDataService.fetchDailyValue(
                for: metric,
                date: date,
                timeZone: .current
            )
            let unit = currentInstance?.trackGoalUnit ?? trackGoalUnitValue
            let converted = metric.convertDailyValueFromHealthBase(rawValue, goalUnit: unit)
            healthDailyComparableValue = max(0, converted)
        } catch {
            #if DEBUG
            print("⚠️ [HabitDetailVM] Failed to fetch health value: \(error)")
            #endif
            healthDailyComparableValue = nil
        }
    }
    
    // MARK: - Load Progress Snapshot
    
    /// Load the current progress snapshot from backend
    func loadProgressSnapshot() async {
        do {
            if let instance = try await progressService.loadProgressSnapshot(habitId: habitId, date: date) {
                let dayKey = dayKeyProvider.dayKey(for: date, timeZone: nil)
                
                // Use centralized TimerStateResolver for consistent state derivation
                let resolvedState: TimerState
                if kind == .schedule || kind == .timer {
                    let resolver = TimerStateResolver(shieldRepository: shieldRepository)
                    let wasReset = shieldRepository.wasResetToday(habitId: habitId, dayKey: dayKey)
                    resolvedState = resolver.resolve(instance: instance, dayKey: dayKey, wasResetToday: wasReset)
                } else {
                    // Track habits don't need timer state resolution
                    resolvedState = instance.completed ? .completed : .ready
                }
                
                // For reset habits, ignore stale server data showing started state
                // Resolver returns .ready if habit was reset but server shows started
                if case .ready = resolvedState, instance.hasBeenStarted {
                    #if DEBUG
                    print("📊 [HabitDetailVM] Ignoring stale server data for reset habit - keeping optimistic state")
                    #endif
                    // Keep the local optimistic state, just update etag for conflict detection
                    self.lastSeenEtag = instance.etag
                    // Don't update currentInstance, isActive, etc. - keep optimistic reset state
                    return
                }
                
                self.currentInstance = instance
                self.isCompleted = instance.completed
                self.isSkipped = instance.skipped
                self.hasBuddyLinkState = !instance.friends.isEmpty
                self.lastSeenEtag = instance.etag
                self.refreshVisionColor(for: instance.visionGroupId)
                
                if instance.completed || instance.skipped {
                    self.progressFraction = 1.0
                } else {
                    applyProgressFromInstance(instance)
                    self.refreshProgressUI(now: Date())
                }
            }
            
            // Fallback recurrence fetch if needed
            if recurrenceDays.isEmpty && !hasRequestedRecurrenceFallback {
                hasRequestedRecurrenceFallback = true
                Task { [weak self] in
                    guard let self else { return }
                    if let rec = try? await dataService.loadRecurrenceDays(habitId: habitId) {
                        await MainActor.run {
                            self.recurrenceDays = rec
                        }
                    }
                }
            }
        } catch {
            #if DEBUG
            print("❌ HabitDetailViewModel loadProgressSnapshot failed: \(error.localizedDescription)")
            #endif
        }
    }
    
    // MARK: - Apply Progress From Instance
    
    /// Apply progress values from a loaded instance
    private func applyProgressFromInstance(_ instance: HabitInstance) {
        switch instance.progress {
        case .reps(let done, let total):
            self.trackGoalValue = max(self.trackGoalValue, total)
            self.progressFraction = total > 0 ? Double(done) / Double(total) : 0
            self.windowStart = "\(done)"
            self.windowEnd = "\(total)"
            #if DEBUG
            print("📊 [HabitDetailVM] Reps: done=\(done), total=\(total), progressFraction=\(self.progressFraction)")
            #endif
            
        case .time(let total, let remaining):
            let elapsed = total - remaining
            self.progressFraction = total > 0 ? elapsed / total : 0
            #if DEBUG
            print("📊 [HabitDetailVM] Time: total=\(total), remaining=\(remaining), elapsed=\(elapsed), progressFraction=\(self.progressFraction)")
            #endif
        }
    }
}
