import XCTest
@testable import TunnelVision

final class HabitsViewModelTests: XCTestCase {

    func testLoadTodayFromMock() async {
        let vm = await HabitsViewModel(service: MockHabitsFeedService())
        await vm.load()
        XCTAssertFalse(vm.nowItems.isEmpty, "Now items should not be empty with mock seed")
        XCTAssertFalse(vm.upcomingItems.isEmpty, "Upcoming items should not be empty with mock seed")
        XCTAssertFalse(vm.completedItems.isEmpty, "Completed items should not be empty with mock seed")
        XCTAssertGreaterThanOrEqual(vm.dailyStats.count, 1)
    }

    func testDaySwitchLoadsAndCaches() async throws {
        let vm = await HabitsViewModel(service: MockHabitsFeedService())
        await vm.load()
        let todayStatsCount = vm.dailyStats.count
        // Switch to another day (mock seeds only today, expect possibly empty but no crash)
        let other = Date.tv_calendar.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        await MainActor.run { vm.onChangeDay(other) }
        // Allow async load to run
        try? await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertGreaterThanOrEqual(vm.dailyStats.count, 0)
        // Switch back to today (should use cache path quickly)
        await MainActor.run { vm.onChangeDay(Date()) }
        try? await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertEqual(vm.dailyStats.count, todayStatsCount)
    }

    func testCompleteMovesItem() async throws {
        let vm = await HabitsViewModel(service: MockHabitsFeedService())
        await vm.load()
        let originalNow = vm.nowItems
        guard let first = originalNow.first else { return XCTFail("No now item to complete") }
        await MainActor.run { vm.complete(habitId: first.id) }
        // wait for refresh
        try? await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertFalse(vm.nowItems.contains(where: { $0.id == first.id }))
        XCTAssertTrue(vm.completedItems.contains(where: { $0.id == first.id }))
    }
}


