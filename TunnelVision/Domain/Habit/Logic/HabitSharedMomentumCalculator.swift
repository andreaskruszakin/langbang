import Foundation

public enum HabitSharedMomentumCalculator {
    public static func calculateMomentum(
        createdAt: Date,
        scheduledDays: Set<Int>,
        dayProgress: [HabitBuddyDayProgress],
        today: Date = Date.now,
        calendar: Calendar = {
            var cal = Calendar(identifier: .gregorian)
            cal.locale = Locale(identifier: "en_US_POSIX")
            cal.timeZone = .current
            return cal
        }()
    ) -> HabitSharedMomentumSnapshot {
        let progressByDay = Dictionary(grouping: dayProgress, by: \.dayKey)
        let todayStart = calendar.startOfDay(for: today)
        let startOfCreatedAt = calendar.startOfDay(for: createdAt)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: todayStart) ?? todayStart

        var cursor = startOfCreatedAt
        var momentum = 0
        var sharedCompletedDayKeys = Set<String>()
        var sharedSkippedDayKeys = Set<String>()

        while cursor <= yesterday {
            let isoWeekday = HabitMomentumCalculator.swiftWeekdayToISO(
                calendar.component(.weekday, from: cursor)
            )

            guard scheduledDays.contains(isoWeekday) else {
                guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
                cursor = next
                continue
            }

            let dayKey = DomainDateUtils.dayKey(for: cursor)
            let rows = progressByDay[dayKey] ?? []

            if rows.contains(where: \.completed) {
                sharedCompletedDayKeys.insert(dayKey)
                momentum += 1
            } else if rows.contains(where: \.isSkipped) {
                sharedSkippedDayKeys.insert(dayKey)
            } else {
                momentum = max(0, momentum - 1)
            }

            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }

        let todayIsoWeekday = HabitMomentumCalculator.swiftWeekdayToISO(
            calendar.component(.weekday, from: todayStart)
        )
        if scheduledDays.contains(todayIsoWeekday) {
            let todayKey = DomainDateUtils.dayKey(for: todayStart)
            let todayRows = progressByDay[todayKey] ?? []
            if todayRows.contains(where: \.completed) {
                sharedCompletedDayKeys.insert(todayKey)
                momentum += 1
            } else if todayRows.contains(where: \.isSkipped) {
                sharedSkippedDayKeys.insert(todayKey)
            }
        }

        return HabitSharedMomentumSnapshot(
            momentum: momentum,
            sharedCompletedDayKeys: sharedCompletedDayKeys,
            sharedSkippedDayKeys: sharedSkippedDayKeys,
            participantWeekCompletedDayKeys: [:]
        )
    }
}
