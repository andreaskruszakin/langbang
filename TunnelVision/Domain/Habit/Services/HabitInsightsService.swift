import Foundation

public protocol HabitInsightsServiceProtocol: Sendable {
    func loadInsights(habitId: UUID, asOf: Date) async throws -> HabitInsightsSummary
    func loadInsights(userId: UUID, asOf: Date) async throws -> HabitInsightsSummary
    func loadTopHabits(userId: UUID, asOf: Date, limit: Int) async throws -> [HabitTopStat]
}

public final class RemoteHabitInsightsService: HabitInsightsServiceProtocol {
    private let habitRepository: HabitRepositoryProtocol
    private let calendar: Calendar
    private let lookbackDays: Int
    private let bestWindowSize: Int
    private enum WeeklyCompletionMode {
        case occurrences
        case uniqueHabits
    }

    public init(
        habitRepository: HabitRepositoryProtocol,
        lookbackDays: Int = 60,
        bestWindowSize: Int = 3,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) {
        self.habitRepository = habitRepository
        self.lookbackDays = lookbackDays
        self.bestWindowSize = bestWindowSize
        var configured = calendar
        configured.locale = Locale(identifier: "en_US_POSIX")
        configured.timeZone = .autoupdatingCurrent
        self.calendar = configured
    }

    public func loadInsights(habitId: UUID, asOf: Date) async throws -> HabitInsightsSummary {
        let endDate = asOf
        guard let startDate = calendar.date(byAdding: .day, value: -lookbackDays, to: endDate) else {
            return emptySummary()
        }

        let fromKey = DomainDateUtils.dayKey(for: startDate)
        let toKey = DomainDateUtils.dayKey(for: endDate)
        let occurrences = try await habitRepository.fetchHabitOccurrences(
            habitId: habitId,
            fromDayKey: fromKey,
            toDayKey: toKey
        )

        let recurrence = try? await habitRepository.fetchHabitRecurrence(habitId: habitId)
        let expectedPerWeek = expectedWeeklyCount(recurrence: recurrence)
        return buildSummary(
            occurrences: occurrences,
            expectedPerWeek: expectedPerWeek,
            endDate: endDate,
            weeklyMode: .occurrences
        )
    }

    public func loadInsights(userId: UUID, asOf: Date) async throws -> HabitInsightsSummary {
        let endDate = asOf
        let overallLookbackDays = min(lookbackDays, 35)
        guard let startDate = calendar.date(byAdding: .day, value: -overallLookbackDays, to: endDate) else {
            return emptySummary()
        }

        let fromKey = DomainDateUtils.dayKey(for: startDate)
        let toKey = DomainDateUtils.dayKey(for: endDate)

        let occurrences = try await habitRepository.fetchHabitOccurrences(
            userId: userId,
            fromDayKey: fromKey,
            toDayKey: toKey
        )
        let habits = try await habitRepository.fetchHabits(userId: userId)
        let activeHabitIds: Set<UUID> = Set(occurrences.compactMap { occurrence in
            guard let progress = occurrence.progress, progress.completed else { return nil }
            return occurrence.habitId
        })
        var habitExpectedById: [UUID: Int] = [:]
        habitExpectedById.reserveCapacity(habits.count)
        for habit in habits {
            habitExpectedById[habit.id] = expectedWeeklyCount(recurrence: habit.recurrence)
        }
        let expectedPerWeek = max(
            1,
            habits
                .filter { activeHabitIds.contains($0.id) }
                .compactMap { habitExpectedById[$0.id] }
                .reduce(0, +)
        )

        return buildSummary(
            occurrences: occurrences,
            expectedPerWeek: expectedPerWeek,
            endDate: endDate,
            weeklyMode: .occurrences,
            habitExpectedById: habitExpectedById,
            activeWeekOnly: true
        )
    }

    public func loadTopHabits(userId: UUID, asOf: Date, limit: Int) async throws -> [HabitTopStat] {
        let endDate = asOf
        guard
            let currentWeekStart = calendar.dateInterval(of: .weekOfYear, for: endDate)?.start,
            let currentWeekEnd = calendar.date(byAdding: .day, value: 7, to: currentWeekStart),
            let previousWeekStart = calendar.date(byAdding: .weekOfYear, value: -1, to: currentWeekStart),
            let lookbackStart = calendar.date(byAdding: .day, value: -14, to: endDate)
        else {
            return []
        }

        let fromKey = DomainDateUtils.dayKey(for: lookbackStart)
        let toKey = DomainDateUtils.dayKey(for: endDate)

        let occurrences = try await habitRepository.fetchHabitOccurrences(
            userId: userId,
            fromDayKey: fromKey,
            toDayKey: toKey
        )
        let habits = try await habitRepository.fetchHabits(userId: userId)
        var seenHabitIds = Set<UUID>()
        let uniqueHabits = habits.filter { seenHabitIds.insert($0.id).inserted }

        var habitExpectedById: [UUID: Int] = [:]
        habitExpectedById.reserveCapacity(uniqueHabits.count)
        for habit in uniqueHabits {
            habitExpectedById[habit.id] = expectedWeeklyCount(recurrence: habit.recurrence)
        }

        var completedEntries: [(date: Date, habitId: UUID)] = []
        completedEntries.reserveCapacity(occurrences.count)
        for occurrence in occurrences {
            guard let progress = occurrence.progress, progress.completed else { continue }
            let date = progress.completedAt
                ?? occurrence.endAt
                ?? occurrence.startAt
                ?? DomainDateUtils.date(fromDayKey: occurrence.dayKey)
            guard let date else { continue }
            completedEntries.append((date: date, habitId: occurrence.habitId))
        }

        let previousWeekEnd = currentWeekStart

        var currentCounts: [UUID: Int] = [:]
        var previousCounts: [UUID: Int] = [:]

        for entry in completedEntries {
            if entry.date >= currentWeekStart && entry.date < currentWeekEnd {
                currentCounts[entry.habitId, default: 0] += 1
            } else if entry.date >= previousWeekStart && entry.date < previousWeekEnd {
                previousCounts[entry.habitId, default: 0] += 1
            }
        }

        var results: [HabitTopStat] = []
        results.reserveCapacity(limit)

        for habit in uniqueHabits {
            let currentCount = currentCounts[habit.id] ?? 0
            guard currentCount > 0 else { continue }

            let expected = max(1, habitExpectedById[habit.id] ?? expectedWeeklyCount(recurrence: habit.recurrence))
            let currentExpected = expectedCountForWeek(
                start: currentWeekStart,
                end: currentWeekEnd,
                asOf: endDate,
                expectedPerWeek: expected
            )
            let previousExpected = expected
            let previousCount = previousCounts[habit.id] ?? 0

            let currentRate = min(1.0, Double(currentCount) / Double(max(1, currentExpected)))
            let previousRate = min(1.0, Double(previousCount) / Double(max(1, previousExpected)))

            results.append(
                HabitTopStat(
                    id: habit.id,
                    title: habit.title,
                    emoji: habit.emoji,
                    currentRate: currentRate,
                    previousRate: previousRate
                )
            )
        }

        return results
            .sorted { lhs, rhs in
                if lhs.currentRate == rhs.currentRate {
                    return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
                }
                return lhs.currentRate > rhs.currentRate
            }
            .prefix(max(0, limit))
            .map { $0 }
    }

    private func buildSummary(
        occurrences: [HabitOccurrence],
        expectedPerWeek: Int,
        endDate: Date,
        weeklyMode: WeeklyCompletionMode,
        habitExpectedById: [UUID: Int]? = nil,
        activeWeekOnly: Bool = false
    ) -> HabitInsightsSummary {
        let completedEntries: [(date: Date, habitId: UUID)] = occurrences.compactMap { occurrence in
            guard let progress = occurrence.progress, progress.completed else { return nil }
            let date = progress.completedAt
                ?? occurrence.endAt
                ?? occurrence.startAt
                ?? DomainDateUtils.date(fromDayKey: occurrence.dayKey)
            guard let date else { return nil }
            return (date: date, habitId: occurrence.habitId)
        }
        let completed = completedEntries.map(\.date)

        let distinctDays = Set(occurrences.map(\.dayKey)).count
        let totalCompletions = completed.count

        var hourCounts = Array(repeating: 0, count: 24)
        var weekdayCounts = Array(repeating: 0, count: 7) // Mon...Sun

        for date in completed {
            let hour = calendar.component(.hour, from: date)
            hourCounts[min(max(hour, 0), 23)] += 1

            let weekday = calendar.component(.weekday, from: date) // 1=Sun
            let index = (weekday + 5) % 7 // Mon=0
            weekdayCounts[min(max(index, 0), 6)] += 1
        }

        let bestWindow = bestTimeWindow(hours: hourCounts)
        let bestDayIndex = weekdayCounts.enumerated().max(by: { $0.element < $1.element })?.offset

        let weeklySummary = weeklyCompletionRates(
            completedDates: completed,
            completedEntries: completedEntries,
            asOf: endDate,
            expectedPerWeek: expectedPerWeek,
            mode: weeklyMode,
            habitExpectedById: habitExpectedById,
            activeWeekOnly: activeWeekOnly
        )

        return HabitInsightsSummary(
            timeHistogram: hourCounts,
            bestWindowStartHour: bestWindow?.start,
            bestWindowEndHour: bestWindow?.end,
            weekdayCounts: weekdayCounts,
            bestWeekdayIndex: bestDayIndex,
            weeklyRates: weeklySummary.rates,
            weeklyCompletions: weeklySummary.completions,
            expectedPerWeek: expectedPerWeek,
            totalCompletions: totalCompletions,
            distinctDayCount: distinctDays
        )
    }

    private func bestTimeWindow(hours: [Int]) -> (start: Int, end: Int)? {
        guard hours.count == 24, bestWindowSize > 0 else { return nil }
        let maxStart = max(0, 24 - bestWindowSize)

        let peakHour = hours.enumerated().max(by: { $0.element < $1.element })?.offset
        var candidates: [(start: Int, sum: Int)] = []

        for start in 0...maxStart {
            let sum = (0..<bestWindowSize).reduce(0) { partial, offset in
                partial + hours[start + offset]
            }
            candidates.append((start: start, sum: sum))
        }

        var best = candidates.max(by: { $0.sum < $1.sum })
        if let peakHour {
            let peakCandidates = candidates.filter { start, _ in
                peakHour >= start && peakHour < start + bestWindowSize
            }
            if let peakBest = peakCandidates.max(by: { $0.sum < $1.sum }) {
                best = peakBest
            }
        }

        if let best {
            return (start: best.start, end: best.start + bestWindowSize)
        }
        return nil
    }

    private func expectedWeeklyCount(recurrence: Habit.RecurrenceData?) -> Int {
        guard let recurrence else { return 7 }
        if let target = recurrence.timesPerWeekTarget, target > 0 {
            return max(1, target)
        }
        if !recurrence.days.isEmpty {
            return max(1, recurrence.days.count)
        }
        switch recurrence.frequency {
        case .daily: return 7
        case .weekdays: return 5
        case .weekends: return 2
        case .weekly: return 1
        case .custom: return max(1, recurrence.days.count)
        case .none: return 7
        }
    }

    private func weeklyCompletionRates(
        completedDates: [Date],
        completedEntries: [(date: Date, habitId: UUID)],
        asOf: Date,
        expectedPerWeek: Int,
        mode: WeeklyCompletionMode,
        habitExpectedById: [UUID: Int]? = nil,
        activeWeekOnly: Bool = false
    ) -> (rates: [Double], completions: [Int]) {
        guard let weekStart = calendar.dateInterval(of: .weekOfYear, for: asOf)?.start else {
            return (rates: Array(repeating: 0, count: 5), completions: Array(repeating: 0, count: 5))
        }

        var weekStarts: [Date] = []
        for offset in stride(from: 4, through: 0, by: -1) {
            if let date = calendar.date(byAdding: .weekOfYear, value: -offset, to: weekStart) {
                weekStarts.append(date)
            }
        }

        var completions = Array(repeating: 0, count: 5)
        var expectedOverrides: [Int?] = Array(repeating: nil, count: 5)
        for (index, start) in weekStarts.enumerated() {
            guard let end = calendar.date(byAdding: .day, value: 7, to: start) else { continue }
            let count: Int
            switch mode {
            case .occurrences:
                count = completedDates.filter { $0 >= start && $0 < end }.count
            case .uniqueHabits:
                let weekHabitIds = Set(
                    completedEntries
                        .filter { $0.date >= start && $0.date < end }
                        .map(\.habitId)
                )
                count = weekHabitIds.count
            }
            completions[index] = count

            if activeWeekOnly, let habitExpectedById {
                let weekHabitIds = Set(
                    completedEntries
                        .filter { $0.date >= start && $0.date < end }
                        .map(\.habitId)
                )
                let expectedForWeek = weekHabitIds
                    .compactMap { habitExpectedById[$0] }
                    .reduce(0, +)
                expectedOverrides[index] = max(1, expectedForWeek)
            }
        }

        let expected = max(1, expectedPerWeek)
        let rates = completions.enumerated().map { index, value in
            let start = weekStarts[index]
            guard let end = calendar.date(byAdding: .day, value: 7, to: start) else {
                let baseExpected = expectedOverrides[index] ?? expected
                return min(1.0, Double(value) / Double(baseExpected))
            }
            let baseExpected = expectedOverrides[index] ?? expected
            let expectedForWeek = expectedCountForWeek(start: start, end: end, asOf: asOf, expectedPerWeek: baseExpected)
            return min(1.0, Double(value) / Double(expectedForWeek))
        }
        return (rates, completions)
    }

    private func expectedWeeklyCountForOverall(recurrence: Habit.RecurrenceData?) -> Int {
        guard let recurrence else { return 0 }
        if let target = recurrence.timesPerWeekTarget, target > 0 {
            return target
        }
        if !recurrence.days.isEmpty {
            return recurrence.days.count
        }
        switch recurrence.frequency {
        case .daily: return 7
        case .weekdays: return 5
        case .weekends: return 2
        case .weekly: return 1
        case .custom: return 0
        case .none: return 0
        }
    }

    private func expectedCountForWeek(
        start: Date,
        end: Date,
        asOf: Date,
        expectedPerWeek: Int
    ) -> Int {
        if asOf >= end {
            return max(1, expectedPerWeek)
        }
        let effectiveEnd = min(asOf, end)
        let daysElapsed = max(
            1,
            (calendar.dateComponents([.day], from: start, to: effectiveEnd).day ?? 0) + 1
        )
        let fraction = Double(daysElapsed) / 7.0
        let scaled = Int(ceil(Double(expectedPerWeek) * fraction))
        return max(1, scaled)
    }

    private func emptySummary() -> HabitInsightsSummary {
        HabitInsightsSummary(
            timeHistogram: Array(repeating: 0, count: 24),
            bestWindowStartHour: nil,
            bestWindowEndHour: nil,
            weekdayCounts: Array(repeating: 0, count: 7),
            bestWeekdayIndex: nil,
            weeklyRates: Array(repeating: 0, count: 5),
            weeklyCompletions: Array(repeating: 0, count: 5),
            expectedPerWeek: 7,
            totalCompletions: 0,
            distinctDayCount: 0
        )
    }
}
