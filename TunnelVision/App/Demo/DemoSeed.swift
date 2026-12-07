import Foundation

/// What the demo user has: three visions, five habits and three weeks of history ending today.
///
/// History is worked out from the calendar at launch, so the demo never goes stale: yesterday is
/// always yesterday. It is a fixed pattern with no randomness, so two launches on the same day
/// show the same screen and a screenshot can be compared with the last one.
enum DemoSeed {
    static let historyDays = 21

    static let profile = AppUser(
        id: DemoMode.userId,
        username: "demo",
        displayName: "Demo",
        email: "demo@tunnelvision.invalid",
        phoneNumber: nil,
        profileImageUrl: nil,
        createdAt: daysAgo(historyDays),
        updatedAt: daysAgo(historyDays),
        isPremium: true,
        showHabitsOnPublicProfile: true,
        stats: UserStats(activeVisions: 3, identities: 3, loginStreak: 12, lastLoginDate: DomainDateUtils.dayKey(for: .now))
    )

    /// The person who just finished a first run: joined today, nothing done yet.
    static var newcomer: AppUser {
        AppUser(
            id: DemoMode.userId,
            username: "you",
            displayName: "You",
            email: profile.email,
            phoneNumber: nil,
            profileImageUrl: nil,
            createdAt: .now,
            updatedAt: .now,
            isPremium: true,
            showHabitsOnPublicProfile: false,
            stats: UserStats(loginStreak: 1, lastLoginDate: DomainDateUtils.dayKey(for: .now))
        )
    }

    private enum Vision {
        static let health = UUID(uuidString: "D0D0D0D0-0000-4000-8000-0000000000A1")!
        static let mind = UUID(uuidString: "D0D0D0D0-0000-4000-8000-0000000000A2")!
        static let work = UUID(uuidString: "D0D0D0D0-0000-4000-8000-0000000000A3")!
    }

    static let visions: [VisionGroup] = [
        VisionGroup(id: Vision.health, userId: DemoMode.userId, name: "Run a half marathon", emoji: "🏃", colorHex: "#34C759", createdAt: daysAgo(historyDays)),
        VisionGroup(id: Vision.mind, userId: DemoMode.userId, name: "Read 24 books this year", emoji: "📚", colorHex: "#5E5CE6", createdAt: daysAgo(historyDays)),
        VisionGroup(id: Vision.work, userId: DemoMode.userId, name: "Ship the side project", emoji: "🚀", colorHex: "#FF9F0A", createdAt: daysAgo(historyDays))
    ]

    /// One seeded habit and the days, counted back from today, on which it was missed.
    private struct Plan {
        let habit: Habit
        let missed: Set<Int>
        let skipped: Set<Int>
        /// Today's state: nil for untouched, otherwise how far along (1 is done).
        let today: Double?
    }

    private static let everyDay: Set<Int> = [1, 2, 3, 4, 5, 6, 7]
    private static let weekdays: Set<Int> = [1, 2, 3, 4, 5]

    private static let plans: [Plan] = [
        Plan(
            habit: habit(1, "Morning run", "🏃", .timer, Vision.health, days: [1, 3, 5, 6], timer: 30 * 60, reminderAt: (7, 0)),
            missed: [9, 16], skipped: [4], today: 1
        ),
        Plan(
            habit: habit(2, "Drink water", "💧", .track, Vision.health, days: everyDay, goal: (8, "glasses")),
            missed: [13], skipped: [], today: 0.5
        ),
        Plan(
            habit: habit(3, "Read 20 pages", "📚", .track, Vision.mind, days: everyDay, goal: (20, "pages"), reminderAt: (21, 30)),
            missed: [7, 8, 15, 19], skipped: [], today: nil
        ),
        Plan(
            habit: habit(4, "Meditate", "🧘", .timer, Vision.mind, days: everyDay, timer: 10 * 60),
            missed: [10, 11, 17, 18, 20], skipped: [3], today: 1
        ),
        Plan(
            habit: habit(5, "Deep work", "💻", .schedule, Vision.work, days: weekdays, schedule: ((9, 0), (11, 0))),
            missed: [14], skipped: [], today: nil
        )
    ]

    static var habits: [Habit] { plans.map(\.habit) }

    /// One occurrence per habit for each day it was due in the last three weeks.
    static func occurrences() -> [HabitOccurrence] {
        var result: [HabitOccurrence] = []
        for plan in plans {
            for offset in 0...historyDays {
                let day = daysAgo(offset)
                guard plan.habit.recurrence.days.contains(weekdayNumber(of: day)) else { continue }

                let progress: HabitOccurrence.ProgressData?
                if offset == 0 {
                    progress = plan.today.map { made(value: $0, completed: $0 >= 1, skipped: false, on: day) }
                } else if plan.skipped.contains(offset) {
                    progress = made(value: 0, completed: false, skipped: true, on: day)
                } else if plan.missed.contains(offset) {
                    progress = nil
                } else {
                    progress = made(value: 1, completed: true, skipped: false, on: day)
                }

                result.append(HabitOccurrence(
                    id: UUID(),
                    habitId: plan.habit.id,
                    dayKey: DomainDateUtils.dayKey(for: day),
                    startAt: progress == nil ? nil : day,
                    endAt: progress?.completed == true ? day : nil,
                    updatedAt: day,
                    progress: progress
                ))
            }
        }
        return result
    }

    // MARK: - Builders

    private static func habit(
        _ number: Int,
        _ title: String,
        _ emoji: String,
        _ type: HabitType,
        _ vision: UUID,
        days: Set<Int>,
        timer: Int? = nil,
        goal: (value: Int, unit: String)? = nil,
        schedule: (from: (Int, Int), to: (Int, Int))? = nil,
        reminderAt: (hour: Int, minute: Int)? = nil
    ) -> Habit {
        Habit(
            id: UUID(uuidString: String(format: "D0D0D0D0-0000-4000-8000-0000000000%02d", number))!,
            userId: DemoMode.userId,
            title: title,
            emoji: emoji,
            habitType: type,
            timezone: TimeZone.current.identifier,
            visibility: .public,
            visionGroupId: vision,
            // Staggered so the list keeps this order.
            createdAt: daysAgo(historyDays).addingTimeInterval(TimeInterval(number)),
            updatedAt: daysAgo(historyDays),
            schedule: schedule.map {
                Habit.ScheduleData(
                    fromTime: .init(hour: $0.from.0, minute: $0.from.1),
                    toTime: .init(hour: $0.to.0, minute: $0.to.1)
                )
            },
            timer: timer.map { Habit.TimerData(durationSeconds: $0) },
            trackGoal: goal.map { Habit.TrackGoalData(goalValue: $0.value, goalUnit: $0.unit) },
            recurrence: Habit.RecurrenceData(
                frequency: days.count == 7 ? .daily : (days == weekdays ? .weekdays : .custom),
                days: days
            ),
            reminders: reminderAt.map {
                [Habit.ReminderData(id: UUID(), atTime: .init(hour: $0.hour, minute: $0.minute), enabled: true)]
            } ?? []
        )
    }

    /// The app stores progress as a fraction of the goal, in percent units, for every habit type.
    private static func made(value: Double, completed: Bool, skipped: Bool, on day: Date) -> HabitOccurrence.ProgressData {
        HabitOccurrence.ProgressData(
            id: UUID(),
            value: value,
            unit: .percent,
            completed: completed,
            completedAt: completed ? day : nil,
            isSkipped: skipped,
            updatedAt: day
        )
    }

    /// Eight in the morning, that many days back, so a seeded completion never lands in the future.
    private static func daysAgo(_ days: Int) -> Date {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: .now)
        let day = calendar.date(byAdding: .day, value: -days, to: start) ?? start
        return calendar.date(byAdding: .hour, value: 8, to: day) ?? day
    }

    /// 1 is Monday and 7 is Sunday, the numbering `Habit.RecurrenceData.days` uses.
    private static func weekdayNumber(of date: Date) -> Int {
        (Calendar.current.component(.weekday, from: date) + 5) % 7 + 1
    }
}
