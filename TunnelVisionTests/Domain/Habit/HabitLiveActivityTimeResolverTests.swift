import XCTest
@testable import TunnelVision

final class HabitLiveActivityTimeResolverTests: XCTestCase {
    func testTimerResolvesStartAndEnd() {
        let resolver = HabitLiveActivityTimeResolver()
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let instance = HabitInstance(
            id: UUID(),
            occurrenceDayKey: "2026-02-03",
            visionGroupId: nil,
            name: "Timer",
            emoji: "⏱️",
            type: .timer,
            startAt: start,
            endAt: nil,
            progress: .time(total: 1800, remaining: 1800),
            completed: false,
            skipped: false,
            friends: []
        )

        let result = resolver.resolve(for: instance)
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.start, start)
        XCTAssertEqual(result?.end, start.addingTimeInterval(1800))
    }

    func testScheduleResolvesStartAndEnd() {
        let resolver = HabitLiveActivityTimeResolver()
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let end = start.addingTimeInterval(3600)
        let instance = HabitInstance(
            id: UUID(),
            occurrenceDayKey: "2026-02-03",
            visionGroupId: nil,
            name: "Schedule",
            emoji: "📅",
            type: .schedule,
            startAt: start,
            endAt: end,
            progress: .time(total: 3600, remaining: 1800),
            completed: false,
            skipped: false,
            friends: []
        )

        let result = resolver.resolve(for: instance)
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.start, start)
        XCTAssertEqual(result?.end, end)
    }

    func testMissingStartOrEndReturnsNil() {
        let resolver = HabitLiveActivityTimeResolver()
        let start = Date(timeIntervalSince1970: 1_700_000_000)

        let noStart = HabitInstance(
            id: UUID(),
            occurrenceDayKey: "2026-02-03",
            visionGroupId: nil,
            name: "NoStart",
            emoji: "",
            type: .timer,
            startAt: nil,
            endAt: nil,
            progress: .time(total: 900, remaining: 900),
            completed: false,
            skipped: false,
            friends: []
        )

        let noEnd = HabitInstance(
            id: UUID(),
            occurrenceDayKey: "2026-02-03",
            visionGroupId: nil,
            name: "NoEnd",
            emoji: "",
            type: .schedule,
            startAt: start,
            endAt: nil,
            progress: .time(total: 900, remaining: 900),
            completed: false,
            skipped: false,
            friends: []
        )

        XCTAssertNil(resolver.resolve(for: noStart))
        XCTAssertNil(resolver.resolve(for: noEnd))
    }
}
