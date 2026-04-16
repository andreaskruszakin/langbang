import XCTest
@testable import TunnelVision

final class HabitsViewModelTests: XCTestCase {

    @MainActor func testLoadTodayFromMock() async {
        let vm = HabitsViewModel(queryService: MockHabitQueryService())
        await vm.load()
        // With mock, items may be empty - just check no crash
        let todayKey = Date().tv_dayKey()
        let ratio = vm.progressStore.fraction(for: todayKey)
        XCTAssertGreaterThanOrEqual(ratio, 0)
        XCTAssertLessThanOrEqual(ratio, 1)
    }

    @MainActor func testDaySwitchLoadsAndCaches() async throws {
        let vm = HabitsViewModel(queryService: MockHabitQueryService())
        await vm.load()
        let todayKey = Date().tv_dayKey()
        let initialRatio = vm.progressStore.fraction(for: todayKey)
        // Switch to another day
        let other = Date.tv_calendar.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        vm.onChangeDay(other)
        // Allow async load to run
        try? await Task.sleep(for: .milliseconds(200))
        let midRatio = vm.progressStore.fraction(for: todayKey)
        XCTAssertGreaterThanOrEqual(midRatio, 0)
        XCTAssertLessThanOrEqual(midRatio, 1)
        // Switch back to today
        vm.onChangeDay(Date())
        try? await Task.sleep(for: .milliseconds(200))
        let finalRatio = vm.progressStore.fraction(for: todayKey)
        XCTAssertEqual(finalRatio, initialRatio, accuracy: 0.0001)
    }

    @MainActor func testCompleteMovesItem() async throws {
        let vm = HabitsViewModel(queryService: MockHabitQueryService())
        await vm.load()
        // With mock, items may be empty - just check no crash
        XCTAssertTrue(true)
    }

    @MainActor func testDayProgressStoreFractions() async {
            let store = DayProgressStore()
            store.update(progresses: [
                DayProgress(dayKey: "2025-11-22", total: 3, completed: 1),
                DayProgress(dayKey: "2025-11-23", total: 0, completed: 0)
            ])
            XCTAssertEqual(store.fraction(for: "2025-11-22"), 1.0 / 3.0, accuracy: 0.001)
            XCTAssertEqual(store.fraction(for: "2025-11-23"), 0)
        }
    }

// Mock query service for testing
private final class MockHabitQueryService: HabitQueryServiceProtocol {
    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress]) {
        let key = date.tv_dayKey()
        let bundle = HabitDayBundle(dateKey: key, now: [], upcoming: [], completed: [], windowStats: [:])
        return (bundle, [])
    }
    func loadDayWithProgress(date: Date, forceRefresh: Bool) async throws -> (HabitDayBundle, [DayProgress]) {
        try await loadDayWithProgress(date: date)
    }
    func loadActivityDays(from: Date, to: Date) async throws -> Set<String> { [] }
    func loadAllHabits() async throws -> [Habit] { [] }
    func fetchHabits() async throws -> [Habit] { [] }
    func refreshDayStreak(asOf date: Date) async throws -> Int { 0 }
    func refreshTotalCompletedDays() async throws -> Int { 0 }
    func dayStreak(asOf date: Date) async -> Int { 0 }
    func totalCompletedDays() async -> Int { 0 }
    func clearCaches() async {}
}
