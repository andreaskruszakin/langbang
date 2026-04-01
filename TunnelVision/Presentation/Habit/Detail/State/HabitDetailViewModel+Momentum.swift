import Foundation

private enum HabitMomentumPresentationCache {
    static var storage: [String: HabitMomentumPresentationCacheEntry] = [:]
}

private struct HabitMomentumPresentationCacheEntry: Equatable {
    let momentumCount: Int
    let completionsCount: Int
    let tone: HabitMomentumDisplay.Tone
    let completedDayKeys: Set<String>
    let skippedDayKeys: Set<String>
    let sharedMomentumSnapshot: HabitSharedMomentumSnapshot?
    let hasBuddyLink: Bool
}

@MainActor
extension HabitDetailViewModel {
    var momentumDisplay: HabitMomentumDisplay {
        HabitMomentumDisplay(
            momentumCount: momentumCount,
            completionsCount: completionsCount,
            initialMomentumCount: initialMomentumCountForDisplay,
            initialTone: initialToneForDisplay,
            tone: momentumTone,
            animationStyle: effectiveMomentumAnimationStyle,
            sharedWeekDisplay: buddyUpDisplay,
            dayDisplays: momentumDayDisplays()
        )
    }

    private func momentumDayDisplays() -> [HabitMomentumDayDisplay] {
        let calendar = momentumCalendar
        let selectedDay = calendar.startOfDay(for: date)
        guard let weekStart = momentumWeekStart(containing: selectedDay, calendar: calendar) else {
            return []
        }

        return (0..<7).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: weekStart) else { return nil }
            return HabitMomentumDayDisplay(
                id: offset,
                label: momentumWeekdayLabel(for: day),
                state: momentumDayState(for: day, selectedDay: selectedDay)
            )
        }
    }

    private func momentumDayState(for day: Date, selectedDay: Date) -> HabitMomentumDayDisplay.State {
        let dayKey = dayKeyProvider.dayKey(for: day, timeZone: nil)

        if momentumCompletedDayKeys.contains(dayKey) {
            return .completed
        }

        if momentumSkippedDayKeys.contains(dayKey) {
            return .inactive
        }

        if momentumCalendar.isDate(day, inSameDayAs: selectedDay) {
            return .current
        }

        let isFutureDay = day > selectedDay
        let isScheduledDay = isMomentumScheduledDay(day)
        return isFutureDay && isScheduledDay ? .upcoming : .inactive
    }

    private func momentumWeekStart(containing day: Date, calendar: Calendar) -> Date? {
        let components = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: day)
        return calendar.date(from: components)
    }

    private func momentumWeekdayLabel(for day: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.setLocalizedDateFormatFromTemplate("EEE")
        let value = formatter.string(from: day)
        return String(value.prefix(2))
    }

    private func momentumISOWeekday(for day: Date) -> Int {
        let rawWeekday = momentumCalendar.component(.weekday, from: day)
        return rawWeekday == 1 ? 7 : rawWeekday - 1
    }

    private var momentumCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = .current
        calendar.timeZone = .current
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    private var initialMomentumCountForDisplay: Int {
        if let seed = momentumPresentationSeed {
            return seed.momentumCount
        }

        switch effectiveMomentumAnimationStyle {
        case .steady:
            return momentumCount
        case .increase:
            return max(0, momentumCount - 1)
        case .decrease:
            return momentumCount + 1
        }
    }

    private var initialToneForDisplay: HabitMomentumDisplay.Tone {
        if let seed = momentumPresentationSeed {
            return seed.tone
        }

        switch effectiveMomentumAnimationStyle {
        case .decrease:
            return .active
        case .steady, .increase:
            return momentumTone
        }
    }

    private var effectiveMomentumAnimationStyle: HabitMomentumDisplay.AnimationStyle {
        guard let seed = momentumPresentationSeed else {
            return momentumAnimationStyle
        }

        guard seed.momentumCount != momentumCount || seed.tone != momentumTone else {
            return .steady
        }

        switch momentumAnimationStyle {
        case .steady:
            return .steady
        case .increase:
            return .increase
        case .decrease:
            return .decrease
        }
    }

    func hydrateMomentumPresentationFromCacheIfAvailable() {
        let cached = HabitMomentumPresentationCache.storage[momentumCacheKey]
            ?? persistedMomentumPresentationSeed.map { seed in
                HabitMomentumPresentationCacheEntry(
                    momentumCount: seed.momentumCount,
                    completionsCount: seed.completionsCount,
                    tone: seed.isMuted ? .muted : .active,
                    completedDayKeys: seed.completedDayKeys,
                    skippedDayKeys: seed.skippedDayKeys,
                    sharedMomentumSnapshot: seed.sharedMomentumSnapshot,
                    hasBuddyLink: seed.hasBuddyLink
                )
            }
        guard let cached else { return }

        momentumCount = cached.momentumCount
        completionsCount = cached.completionsCount
        momentumTone = cached.tone
        momentumCompletedDayKeys = cached.completedDayKeys
        momentumSkippedDayKeys = cached.skippedDayKeys
        if shouldAnimateCachedMomentumDecrease(
            completedDayKeys: cached.completedDayKeys,
            skippedDayKeys: cached.skippedDayKeys
        ) {
            momentumAnimationStyle = .decrease
            momentumPresentationSeed = HabitMomentumPresentationSeed(
                momentumCount: cached.momentumCount + 1,
                tone: .active
            )
        } else if shouldAnimateCachedMomentumIncrease(completedDayKeys: cached.completedDayKeys) {
            momentumAnimationStyle = .increase
            momentumPresentationSeed = HabitMomentumPresentationSeed(
                momentumCount: max(0, cached.momentumCount - 1),
                tone: .active
            )
        } else {
            momentumAnimationStyle = .steady
            momentumPresentationSeed = nil
        }
        sharedMomentumSnapshot = cached.sharedMomentumSnapshot
        hasBuddyLinkState = cached.hasBuddyLink
        hasResolvedMomentumPresentation = true
    }

    func hydrateMomentumPresentationFromLocalStateIfNeeded() {
        let dayKey = dayKeyProvider.dayKey(for: date, timeZone: nil)
        let localCompletion = isCompleted || currentInstance?.completed == true || initialData?.completed == true
        let localSkip = isSkipped || currentInstance?.skipped == true || initialData?.skipped == true
        let shouldBootstrap = !hasResolvedMomentumPresentation
        let shouldRepairCompletedZero = localCompletion && momentumCount == 0

        guard shouldBootstrap || shouldRepairCompletedZero else { return }
        guard localCompletion || localSkip else { return }

        if localCompletion {
            let targetMomentum = max(1, momentumCount)
            momentumCompletedDayKeys.insert(dayKey)
            momentumSkippedDayKeys.remove(dayKey)
            momentumPresentationSeed = HabitMomentumPresentationSeed(
                momentumCount: max(0, targetMomentum - 1),
                tone: .active
            )
            momentumCount = targetMomentum
            momentumTone = .active
            momentumAnimationStyle = .increase
        } else if shouldBootstrap {
            momentumCompletedDayKeys.remove(dayKey)
            momentumSkippedDayKeys.insert(dayKey)
            momentumPresentationSeed = nil
            momentumTone = .active
            momentumAnimationStyle = .steady
        }

        hasResolvedMomentumPresentation = true
        cacheMomentumPresentation()
    }

    func updateMomentumPresentation(
        momentumCount newMomentumCount: Int,
        completionsCount newCompletionsCount: Int? = nil,
        tone newTone: HabitMomentumDisplay.Tone,
        animationStyle newAnimationStyle: HabitMomentumDisplay.AnimationStyle,
        completedDayKeys newCompletedDayKeys: Set<String>,
        skippedDayKeys newSkippedDayKeys: Set<String>,
        sharedMomentumSnapshot newSharedMomentumSnapshot: HabitSharedMomentumSnapshot? = nil,
        hasBuddyLink newHasBuddyLink: Bool? = nil
    ) {
        let previousSeed: HabitMomentumPresentationSeed?
        switch newAnimationStyle {
        case .increase:
            previousSeed = HabitMomentumPresentationSeed(
                momentumCount: max(0, newMomentumCount - 1),
                tone: .active
            )
        case .decrease:
            previousSeed = HabitMomentumPresentationSeed(
                momentumCount: newMomentumCount + 1,
                tone: .active
            )
        case .steady:
            // Steady updates should not replay non-semantic count transitions
            // (e.g. stale refresh shifting cached values).
            previousSeed = nil
        }

        if let newCompletionsCount {
            completionsCount = newCompletionsCount
        }
        if let newHasBuddyLink {
            hasBuddyLinkState = newHasBuddyLink
        }

        momentumCompletedDayKeys = newCompletedDayKeys
        momentumSkippedDayKeys = newSkippedDayKeys
        sharedMomentumSnapshot = newSharedMomentumSnapshot
        momentumPresentationSeed = previousSeed
        momentumCount = newMomentumCount
        momentumTone = newTone
        momentumAnimationStyle = previousSeed == HabitMomentumPresentationSeed(momentumCount: newMomentumCount, tone: newTone)
            ? .steady
            : newAnimationStyle
        hasResolvedMomentumPresentation = true

        cacheMomentumPresentation()
    }

    func cacheMomentumPresentation() {
        let cacheEntry = HabitMomentumPresentationCacheEntry(
            momentumCount: momentumCount,
            completionsCount: completionsCount,
            tone: momentumTone,
            completedDayKeys: momentumCompletedDayKeys,
            skippedDayKeys: momentumSkippedDayKeys,
            sharedMomentumSnapshot: sharedMomentumSnapshot,
            hasBuddyLink: hasBuddyLinkState
        )
        HabitMomentumPresentationCache.storage[momentumCacheKey] = cacheEntry
        momentumSeedStore.saveSeed(
            HabitMomentumSeed(
                momentumCount: cacheEntry.momentumCount,
                completionsCount: cacheEntry.completionsCount,
                isMuted: cacheEntry.tone == .muted,
                completedDayKeys: cacheEntry.completedDayKeys,
                skippedDayKeys: cacheEntry.skippedDayKeys,
                sharedMomentumSnapshot: cacheEntry.sharedMomentumSnapshot,
                hasBuddyLink: cacheEntry.hasBuddyLink
            ),
            habitId: habitId,
            dayKey: momentumDayKey
        )
    }

    func clearMomentumPresentationCache() {
        HabitMomentumPresentationCache.storage.removeValue(forKey: momentumCacheKey)
        momentumSeedStore.clearSeed(habitId: habitId, dayKey: momentumDayKey)
    }

    private var momentumCacheKey: String {
        "\(habitId.uuidString)|\(momentumDayKey)"
    }

    private var momentumDayKey: String {
        dayKeyProvider.dayKey(for: date, timeZone: nil)
    }

    private var persistedMomentumPresentationSeed: HabitMomentumSeed? {
        momentumSeedStore.loadSeed(habitId: habitId, dayKey: momentumDayKey)
    }

    private func shouldAnimateCachedMomentumIncrease(completedDayKeys: Set<String>) -> Bool {
        let calendar = momentumCalendar
        let selectedDay = calendar.startOfDay(for: date)
        let today = calendar.startOfDay(for: Date.now)
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return false }
        guard calendar.isDate(selectedDay, inSameDayAs: today) || calendar.isDate(selectedDay, inSameDayAs: yesterday) else {
            return false
        }

        let selectedDayKey = dayKeyProvider.dayKey(for: selectedDay, timeZone: nil)
        return completedDayKeys.contains(selectedDayKey)
    }

    private func shouldAnimateCachedMomentumDecrease(
        completedDayKeys: Set<String>,
        skippedDayKeys: Set<String>
    ) -> Bool {
        let calendar = momentumCalendar
        let today = calendar.startOfDay(for: Date.now)
        let selectedDay = calendar.startOfDay(for: date)
        guard calendar.isDate(selectedDay, inSameDayAs: today) else { return false }
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return false }

        let yesterdayKey = dayKeyProvider.dayKey(for: yesterday, timeZone: nil)
        guard isMomentumScheduledDay(yesterday) else { return false }
        guard !completedDayKeys.contains(yesterdayKey) else { return false }
        guard !skippedDayKeys.contains(yesterdayKey) else { return false }

        return true
    }

    private func isMomentumScheduledDay(_ day: Date) -> Bool {
        if isWeeklyTargetMomentumMode {
            return true
        }

        return recurrenceDays.contains(momentumISOWeekday(for: day))
    }

    private var isWeeklyTargetMomentumMode: Bool {
        if let target = currentInstance?.weeklyTargetPerWeek, target > 0 {
            return true
        }

        if let target = initialData?.instance?.weeklyTargetPerWeek, target > 0 {
            return true
        }

        return false
    }
}
