import XCTest
@testable import TunnelVision

final class HabitSharedMomentumCalculatorTests: XCTestCase {
    private let ownerId = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
    private let buddyId = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
    private let habitId = UUID(uuidString: "33333333-3333-3333-3333-333333333333")!

    func testSharedCompletionCountsOnceWhenBothUsersCompleteSameDay() {
        let snapshot = HabitSharedMomentumCalculator.calculateMomentum(
            createdAt: date("2026-03-10"),
            scheduledDays: Set(1...7),
            dayProgress: [
                row(userId: ownerId, dayKey: "2026-03-10", completed: true),
                row(userId: ownerId, dayKey: "2026-03-11", completed: true),
                row(userId: buddyId, dayKey: "2026-03-11", completed: true),
                row(userId: buddyId, dayKey: "2026-03-12", completed: true),
                row(userId: ownerId, dayKey: "2026-03-13", completed: true)
            ],
            today: date("2026-03-13"),
            calendar: utcCalendar
        )

        XCTAssertEqual(snapshot.momentum, 4)
        XCTAssertTrue(snapshot.sharedCompletedDayKeys.contains("2026-03-11"))
    }

    func testSharedSkipIsNeutralWhenNobodyCompletes() {
        let snapshot = HabitSharedMomentumCalculator.calculateMomentum(
            createdAt: date("2026-03-10"),
            scheduledDays: Set(1...7),
            dayProgress: [
                row(userId: ownerId, dayKey: "2026-03-10", completed: true),
                row(userId: buddyId, dayKey: "2026-03-11", completed: false, isSkipped: true)
            ],
            today: date("2026-03-13"),
            calendar: utcCalendar
        )

        XCTAssertEqual(snapshot.momentum, 0)
        XCTAssertTrue(snapshot.sharedSkippedDayKeys.contains("2026-03-11"))
    }

    func testMissedYesterdayDecreasesSharedMomentumByOne() {
        let snapshot = HabitSharedMomentumCalculator.calculateMomentum(
            createdAt: date("2026-03-10"),
            scheduledDays: Set(1...7),
            dayProgress: [
                row(userId: ownerId, dayKey: "2026-03-10", completed: true),
                row(userId: buddyId, dayKey: "2026-03-11", completed: true)
            ],
            today: date("2026-03-13"),
            calendar: utcCalendar
        )

        XCTAssertEqual(snapshot.momentum, 1)
    }

    func testTodayDoesNotDecreaseMomentumWhenNobodyCompletedYet() {
        let snapshot = HabitSharedMomentumCalculator.calculateMomentum(
            createdAt: date("2026-03-10"),
            scheduledDays: Set(1...7),
            dayProgress: [
                row(userId: ownerId, dayKey: "2026-03-10", completed: true),
                row(userId: ownerId, dayKey: "2026-03-11", completed: true),
                row(userId: buddyId, dayKey: "2026-03-12", completed: true)
            ],
            today: date("2026-03-13"),
            calendar: utcCalendar
        )

        XCTAssertEqual(snapshot.momentum, 3)
    }

    private func row(
        userId: UUID,
        dayKey: String,
        completed: Bool,
        isSkipped: Bool = false
    ) -> HabitBuddyDayProgress {
        HabitBuddyDayProgress(
            habitId: habitId,
            userId: userId,
            dayKey: dayKey,
            completed: completed,
            isSkipped: isSkipped
        )
    }

    private func date(_ dayKey: String) -> Date {
        guard let date = DomainDateUtils.date(fromDayKey: dayKey, timeZone: utcTimeZone) else {
            fatalError("Invalid test date \(dayKey)")
        }
        return date
    }

    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.timeZone = utcTimeZone
        return calendar
    }

    private var utcTimeZone: TimeZone {
        TimeZone(secondsFromGMT: 0)!
    }
}
