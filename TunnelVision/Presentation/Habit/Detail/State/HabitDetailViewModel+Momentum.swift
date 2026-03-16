import Foundation

private enum HabitMomentumPresentationCache {
    static var storage: [String: HabitMomentumPresentationCacheEntry] = [:]
}

private struct HabitMomentumPresentationCacheEntry: Equatable {
    let momentumCount: Int
    let completionsCount: Int
    let tone: HabitMomentumDisplay.Tone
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
        if momentumCalendar.isDate(day, inSameDayAs: selectedDay) {
            if isCompleted {
                return .completed
            }
            if isSkipped {
                return .inactive
            }
            return .current
        }

        return recurrenceDays.contains(momentumISOWeekday(for: day)) ? .upcoming : .inactive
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
                    sharedMomentumSnapshot: seed.sharedMomentumSnapshot,
                    hasBuddyLink: seed.hasBuddyLink
                )
            }
        guard let cached else { return }

        momentumCount = cached.momentumCount
        completionsCount = cached.completionsCount
        momentumTone = cached.tone
        momentumAnimationStyle = .steady
        momentumPresentationSeed = nil
        sharedMomentumSnapshot = cached.sharedMomentumSnapshot
        hasBuddyLinkState = cached.hasBuddyLink
        hasResolvedMomentumPresentation = true
    }

    func updateMomentumPresentation(
        momentumCount newMomentumCount: Int,
        completionsCount newCompletionsCount: Int? = nil,
        tone newTone: HabitMomentumDisplay.Tone,
        animationStyle newAnimationStyle: HabitMomentumDisplay.AnimationStyle,
        sharedMomentumSnapshot newSharedMomentumSnapshot: HabitSharedMomentumSnapshot? = nil,
        hasBuddyLink newHasBuddyLink: Bool? = nil
    ) {
        let previousSeed: HabitMomentumPresentationSeed? = hasResolvedMomentumPresentation
            ? HabitMomentumPresentationSeed(momentumCount: momentumCount, tone: momentumTone)
            : nil

        if let newCompletionsCount {
            completionsCount = newCompletionsCount
        }
        if let newHasBuddyLink {
            hasBuddyLinkState = newHasBuddyLink
        }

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
            sharedMomentumSnapshot: sharedMomentumSnapshot,
            hasBuddyLink: hasBuddyLinkState
        )
        HabitMomentumPresentationCache.storage[momentumCacheKey] = cacheEntry
        momentumSeedStore.saveSeed(
            HabitMomentumSeed(
                momentumCount: cacheEntry.momentumCount,
                completionsCount: cacheEntry.completionsCount,
                isMuted: cacheEntry.tone == .muted,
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
}
