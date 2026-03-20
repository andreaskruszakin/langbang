import Foundation

// MARK: - Track Progress & Stats Extension

/// Extension containing track habit progress updates and stats management
@MainActor
extension HabitDetailViewModel {
    
    // MARK: - Update Track Progress
    
    /// Update track habit progress to a specific value (called from draggable slider)
    func updateTrackProgress(to newValue: Int) {
        guard kind == .track, !isMutating else { return }
        let wasCompletedBefore = isCompleted
        
        let total = max(trackGoalValue, 1)
        let clampedValue = max(0, min(newValue, total))
        let ratio = Double(clampedValue) / Double(total)
        let isComplete = clampedValue >= total
        
        #if DEBUG
        print("📊 [HabitDetailVM] updateTrackProgress: \(clampedValue)/\(total), ratio=\(ratio)")
        #endif
        
        // Optimistic UI update
        progressFraction = ratio
        windowStart = "\(clampedValue)"
        windowEnd = "\(total)"
        isCompleted = isComplete
        
        // Update currentInstance to prevent stale data override
        if var instance = currentInstance {
            instance.progress = .reps(done: clampedValue, total: total)
            instance.completed = isComplete
            currentInstance = instance
        }
        
        // Notify HabitsView for optimistic UI
        let progressPayload = HabitProgressUpdatePayloadNotification( // Was HabitProgressUpdatePayload
            habitId: habitId,
            progress: .reps(done: clampedValue, total: total),
            completed: isComplete
        )
        #if DEBUG
        print("📤 [HabitDetailVM] Posting habitProgressUpdated: \(habitId), \(clampedValue)/\(total)")
        #endif
        NotificationCenter.default.post(name: .habitProgressUpdated, object: progressPayload)
        
        // Persist to backend
        isMutating = true
        Task {
            do {
                try await feedService.setTrackProgress(habitId: habitId, date: date, ratio: ratio, ifUnchangedSince: nil)
                
                // Small delay for backend propagation
                try? await Task.sleep(nanoseconds: 200_000_000)
                
                await loadProgressSnapshot()
                await refreshHabitStats()
                if isComplete {
                    await refreshInsightCards()
                    refreshInsightIfNeeded(reason: .completion)
                }
                
                // Track completion milestones for review prompt logic.
                if isComplete && !wasCompletedBefore {
                    #if DEBUG
                    print("✅ [ReviewPrompt] HabitDetail track reached complete. Calling giftCardManager.onHabitCompleted() habitId=\(habitId)")
                    #endif
                    giftCardManager.onHabitCompleted()
                }
            } catch {
                #if DEBUG
                print("❌ [HabitDetailVM] updateTrackProgress failed: \(error.localizedDescription)")
                #endif
                errorMessage = error.localizedDescription
            }
            isMutating = false
        }
    }
    
    // MARK: - Refresh Streak Count
    
    /// Refresh the day streak count from the query service
    func refreshStreakCount() async {
        streakCount = await queryService.dayStreak(asOf: date)
    }
    
    // MARK: - Refresh Habit Stats
    
    /// Refresh momentum and completions count from server
    func refreshHabitStats() async {
        let previousMomentum = momentumCount
        
        do {
            async let habitTask = habitFacade.data.repository.fetchHabit(id: habitId)
            async let completionsTask = habitFacade.data.repository.fetchHabitCompletions(habitId: habitId)
            async let buddiesTask = habitFacade.data.repository.fetchHabitBuddies(habitIds: [habitId])

            let (habit, completions, buddiesByHabit) = try await (habitTask, completionsTask, buddiesTask)
            let completionsCount = completions.count
            let hasBuddyLink = buddiesByHabit[habitId] != nil
            let selectedDayKey = dayKeyProvider.dayKey(for: date, timeZone: nil)
            let isLocallyCompletedOnSelectedDay = isCompleted
                || currentInstance?.completed == true
                || initialData?.completed == true
                || momentumCompletedDayKeys.contains(selectedDayKey)
            let isLocallySkippedOnSelectedDay = isSkipped
                || currentInstance?.skipped == true
                || initialData?.skipped == true
                || momentumSkippedDayKeys.contains(selectedDayKey)

            if hasBuddyLink {
                let snapshot = try await sharedMomentumService.loadSnapshot(
                    habit: habit,
                    weekFromDayKey: weekDayKeys(for: date).first ?? dayKeyProvider.dayKey(for: date, timeZone: nil),
                    weekToDayKey: weekDayKeys(for: date).last ?? dayKeyProvider.dayKey(for: date, timeZone: nil)
                )
                var sharedCompletedDayKeys = snapshot.sharedCompletedDayKeys
                var sharedSkippedDayKeys = snapshot.sharedSkippedDayKeys
                var sharedMomentum = snapshot.momentum

                if isLocallyCompletedOnSelectedDay {
                    if !sharedCompletedDayKeys.contains(selectedDayKey) {
                        sharedMomentum += 1
                    }
                    sharedCompletedDayKeys.insert(selectedDayKey)
                    sharedSkippedDayKeys.remove(selectedDayKey)
                } else if isLocallySkippedOnSelectedDay {
                    sharedSkippedDayKeys.insert(selectedDayKey)
                    sharedCompletedDayKeys.remove(selectedDayKey)
                }

                let animationStyle = resolveSharedMomentumAnimationStyle(
                    habit: habit,
                    sharedCompletedDayKeys: sharedCompletedDayKeys,
                    sharedSkippedDayKeys: sharedSkippedDayKeys
                )
                updateMomentumPresentation(
                    momentumCount: sharedMomentum,
                    completionsCount: completionsCount,
                    tone: tone(for: animationStyle),
                    animationStyle: animationStyle,
                    completedDayKeys: sharedCompletedDayKeys,
                    skippedDayKeys: sharedSkippedDayKeys,
                    sharedMomentumSnapshot: snapshot,
                    hasBuddyLink: hasBuddyLink
                )
            } else {
                async let skipsTask = habitFacade.data.repository.fetchHabitSkips(habitId: habitId)
                let skips = try await skipsTask
                var completionDayKeys = Set(completions.map(\.dayKey))
                var skippedDayKeys = Set(skips.map(\.dayKey))
                
                // Preserve local completion/skip state during eventual backend consistency.
                if isLocallyCompletedOnSelectedDay {
                    completionDayKeys.insert(selectedDayKey)
                    skippedDayKeys.remove(selectedDayKey)
                } else if isLocallySkippedOnSelectedDay {
                    skippedDayKeys.insert(selectedDayKey)
                    completionDayKeys.remove(selectedDayKey)
                }

                let scheduledDays = resolvedMomentumScheduledDays(for: habit)
                let momentum = HabitMomentumCalculator.calculateMomentum(
                    createdAt: habit.createdAt,
                    scheduledDays: scheduledDays,
                    completedDays: completionDayKeys,
                    skippedDays: skippedDayKeys
                )
                let animationStyle = resolveMomentumAnimationStyle(
                    habit: habit,
                    scheduledDays: scheduledDays,
                    completedDayKeys: completionDayKeys,
                    skippedDayKeys: skippedDayKeys
                )

                updateMomentumPresentation(
                    momentumCount: momentum,
                    completionsCount: completionsCount,
                    tone: tone(for: animationStyle),
                    animationStyle: animationStyle,
                    completedDayKeys: completionDayKeys,
                    skippedDayKeys: skippedDayKeys,
                    sharedMomentumSnapshot: nil,
                    hasBuddyLink: false
                )
            }
            
            await refreshNotificationsOnMilestone(previousStreak: previousMomentum, newStreak: momentumCount)

            refreshInsightIfNeeded(reason: .daily)
            
            #if DEBUG
            print("📊 [HabitDetailVM] Stats loaded: momentum=\(momentumCount), completions=\(completions.count), animation=\(momentumAnimationStyle)")
            #endif
        } catch {
            #if DEBUG
            print("❌ [HabitDetailVM] Failed to load stats: \(error.localizedDescription)")
            #endif
        }
    }

    private func resolvedMomentumScheduledDays(for habit: Habit) -> Set<Int> {
        if habit.recurrence.frequency == .daily
            || habit.recurrence.days.isEmpty
            || isWeeklyTargetRecurrence(habit.recurrence) {
            return Set(1...7)
        }

        return habit.recurrence.days
    }

    private func isWeeklyTargetRecurrence(_ recurrence: Habit.RecurrenceData) -> Bool {
        if let target = recurrence.timesPerWeekTarget, target > 0 {
            return true
        }

        // Backward-compatible fallback for synthetic weekly-target encoding.
        guard recurrence.frequency == .weekly, recurrence.days.count > 1 else { return false }
        let clampedCount = min(6, recurrence.days.count)
        return recurrence.days == Set(1...clampedCount)
    }

    private func resolveMomentumAnimationStyle(
        habit: Habit,
        scheduledDays: Set<Int>,
        completedDayKeys: Set<String>,
        skippedDayKeys: Set<String>
    ) -> HabitMomentumDisplay.AnimationStyle {
        if shouldAnimateRecentMomentumIncrease(completedDayKeys: completedDayKeys) {
            return .increase
        }

        if shouldAnimateRecentMomentumDecrease(
            habit: habit,
            scheduledDays: scheduledDays,
            completedDayKeys: completedDayKeys,
            skippedDayKeys: skippedDayKeys
        ) {
            return .decrease
        }

        return .steady
    }

    private func resolveSharedMomentumAnimationStyle(
        habit: Habit,
        sharedCompletedDayKeys: Set<String>,
        sharedSkippedDayKeys: Set<String>
    ) -> HabitMomentumDisplay.AnimationStyle {
        let scheduledDays = resolvedMomentumScheduledDays(for: habit)

        if shouldAnimateRecentMomentumIncrease(completedDayKeys: sharedCompletedDayKeys) {
            return .increase
        }

        if shouldAnimateRecentMomentumDecrease(
            habit: habit,
            scheduledDays: scheduledDays,
            completedDayKeys: sharedCompletedDayKeys,
            skippedDayKeys: sharedSkippedDayKeys
        ) {
            return .decrease
        }

        return .steady
    }

    private func tone(for animationStyle: HabitMomentumDisplay.AnimationStyle) -> HabitMomentumDisplay.Tone {
        animationStyle == .decrease ? .muted : .active
    }

    private func shouldAnimateRecentMomentumIncrease(completedDayKeys: Set<String>) -> Bool {
        let calendar = momentumAnimationCalendar
        let selectedDay = calendar.startOfDay(for: date)
        guard isRecentMomentumAnimationDay(selectedDay, calendar: calendar) else { return false }

        let selectedDayKey = dayKeyProvider.dayKey(for: selectedDay, timeZone: nil)
        return isCompleted || completedDayKeys.contains(selectedDayKey)
    }

    private func shouldAnimateRecentMomentumDecrease(
        habit: Habit,
        scheduledDays: Set<Int>,
        completedDayKeys: Set<String>,
        skippedDayKeys: Set<String>
    ) -> Bool {
        let calendar = momentumAnimationCalendar
        let today = calendar.startOfDay(for: Date())
        let selectedDay = calendar.startOfDay(for: date)

        guard calendar.isDate(selectedDay, inSameDayAs: today) else { return false }
        guard !shouldAnimateRecentMomentumIncrease(completedDayKeys: completedDayKeys) else { return false }
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return false }

        let createdAt = calendar.startOfDay(for: habit.createdAt)
        guard yesterday >= createdAt else { return false }
        guard scheduledDays.contains(momentumAnimationISOWeekday(for: yesterday)) else { return false }

        let yesterdayKey = dayKeyProvider.dayKey(for: yesterday, timeZone: nil)
        guard !completedDayKeys.contains(yesterdayKey) else { return false }
        guard !skippedDayKeys.contains(yesterdayKey) else { return false }

        return true
    }

    private func isRecentMomentumAnimationDay(_ selectedDay: Date, calendar: Calendar) -> Bool {
        let today = calendar.startOfDay(for: Date())
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return false }

        return calendar.isDate(selectedDay, inSameDayAs: today)
            || calendar.isDate(selectedDay, inSameDayAs: yesterday)
    }

    private func momentumAnimationISOWeekday(for day: Date) -> Int {
        let rawWeekday = momentumAnimationCalendar.component(.weekday, from: day)
        return rawWeekday == 1 ? 7 : rawWeekday - 1
    }

    private var momentumAnimationCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = .current
        calendar.timeZone = .current
        return calendar
    }
    
    /// Refresh notifications when streak hits a milestone (7, 14, 21, 30, 60, 100)
    private func refreshNotificationsOnMilestone(previousStreak: Int, newStreak: Int) async {
        let milestones = [7, 14, 21, 30, 60, 100]
        
        // Check if we just crossed a milestone
        guard milestones.contains(newStreak) && previousStreak != newStreak else { return }
        
        #if DEBUG
        print("🎯 [HabitDetailVM] Streak milestone reached: \(newStreak) days! Refreshing notifications...")
        #endif
        
        // Load habit reminder settings and reschedule with updated streak
        await refreshHabitNotifications(currentStreak: newStreak)
    }
    
    /// Refresh notification for this habit with updated context
    private func refreshHabitNotifications(currentStreak: Int) async {
        // Load reminder settings from HabitDraftService
        guard let draft = try? await habitDraftService.loadHabitForEdit(id: habitId),
              draft.reminderOn,
              let reminderTime = draft.reminderAt else {
            return
        }
        
        // Build goal text if applicable
        var goalText: String?
        if draft.type == HabitType.track, draft.goalEnabled,
           let value = draft.goalValue, let unit = draft.goalUnit {
            goalText = "\(value) \(unit)"
        }
        
        await NotificationsManager.scheduleHabitReminder(
            identifier: habitId.uuidString,
            habitName: draft.name,
            emoji: draft.emoji,
            days: draft.selectedDays,
            time: reminderTime,
            habitType: HabitType.track,
            currentStreak: currentStreak,
            goal: goalText,
            visionTag: draft.visionTag
        )
        
        #if DEBUG
        print("📅 [HabitDetailVM] Notifications refreshed with streak \(currentStreak)")
        #endif
    }
    
    // MARK: - Recalculate Progress
    
    /// Recalculate progress display from an instance
    func recalcProgress(from instance: HabitInstance) {
        switch instance.progress {
        case .reps(let done, let total):
            progressFraction = total > 0 ? Double(done) / Double(total) : 0
            windowStart = total > 1 ? "\(done)" : ""
            windowEnd = total > 1 ? "\(total)" : ""
            countdownText = instance.completed ? "Completed" : (total > 1 ? "\(done) of \(total)" : "Today")
        case .time(let total, let remaining):
            let elapsed = total - remaining
            progressFraction = total > 0 ? elapsed / total : 0
            countdownText = instance.completed ? "Completed" : (remaining > 0 ? "Ends in \(TimeFormatters.hms(Int(remaining)))" : "Today")
        }
    }
}
