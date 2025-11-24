import XCTest
@testable import TunnelVision

final class HabitsViewModelTests: XCTestCase {

    func testLoadTodayFromMock() async {
        let vm = await HabitsViewModel(service: MockHabitsFeedService())
        await vm.load()
        XCTAssertFalse(vm.nowItems.isEmpty, "Now items should not be empty with mock seed")
        XCTAssertFalse(vm.upcomingItems.isEmpty, "Upcoming items should not be empty with mock seed")
        XCTAssertFalse(vm.completedItems.isEmpty, "Completed items should not be empty with mock seed")
        let todayKey = Date().tv_dayKey()
        let ratio = vm.progressStore.fraction(for: todayKey)
        XCTAssertGreaterThanOrEqual(ratio, 0)
        XCTAssertLessThanOrEqual(ratio, 1)
    }

    func testDaySwitchLoadsAndCaches() async throws {
        let vm = await HabitsViewModel(service: MockHabitsFeedService())
        await vm.load()
        let todayKey = Date().tv_dayKey()
        let initialRatio = vm.progressStore.fraction(for: todayKey)
        // Switch to another day (mock seeds only today, expect possibly empty but no crash)
        let other = Date.tv_calendar.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        await MainActor.run { vm.onChangeDay(other) }
        // Allow async load to run
        try? await Task.sleep(nanoseconds: 200_000_000)
        let midRatio = vm.progressStore.fraction(for: todayKey)
        XCTAssertGreaterThanOrEqual(midRatio, 0)
        XCTAssertLessThanOrEqual(midRatio, 1)
        // Switch back to today (should use cache path quickly)
        await MainActor.run { vm.onChangeDay(Date()) }
        try? await Task.sleep(nanoseconds: 200_000_000)
        let finalRatio = vm.progressStore.fraction(for: todayKey)
        XCTAssertEqual(finalRatio, initialRatio, accuracy: 0.0001)
        let otherKey = other.tv_dayKey()
        let cachedOther = vm.progressStore.fraction(for: otherKey)
        XCTAssertGreaterThanOrEqual(cachedOther, 0)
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

    func testDayProgressStoreFractions() async {
        await MainActor.run {
            let store = DayProgressStore()
            store.update(progresses: [
                DayProgress(dayKey: "2025-11-22", total: 3, completed: 1),
                DayProgress(dayKey: "2025-11-23", total: 0, completed: 0)
            ])
            XCTAssertEqual(store.fraction(for: "2025-11-22"), 1.0 / 3.0, accuracy: 0.001)
            XCTAssertEqual(store.fraction(for: "2025-11-23"), 0)
        }
    }
}


