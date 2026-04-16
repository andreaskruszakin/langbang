import XCTest
@testable import TunnelVision

/// Tests for TimerStateResolver - ensures consistent state derivation
/// and that reset + reload flows work correctly.
final class TimerStateResolverTests: XCTestCase {
    
    private let testHabitId = UUID()
    private let testDayKey = "2026-01-21"
    private let shieldRepository = ShieldRepository()
    private lazy var resolver = TimerStateResolver(shieldRepository: shieldRepository)
    
    override func setUp() {
        super.setUp()
        // Clear any persisted reset state before each test
        shieldRepository.clearReset(habitId: testHabitId, dayKey: testDayKey)
    }
    
    override func tearDown() {
        // Clean up after tests
        shieldRepository.clearReset(habitId: testHabitId, dayKey: testDayKey)
        super.tearDown()
    }
    
    // MARK: - Basic State Derivation
    
    func testReadyState_whenNotStarted() {
        let instance = makeInstance(hasBeenStarted: false, startAt: nil)
        
        let state = resolver.resolve(instance: instance, dayKey: testDayKey, wasResetToday: false)
        
        XCTAssertEqual(state, .ready)
    }
    
    func testRunningState_whenStarted() {
        let startAt = Date()
        let instance = makeInstance(hasBeenStarted: true, startAt: startAt)
        
        let state = resolver.resolve(instance: instance, dayKey: testDayKey, wasResetToday: false)
        
        if case .running(let resolvedStart, _) = state {
            XCTAssertEqual(resolvedStart, startAt)
        } else {
            XCTFail("Expected running state, got \(state)")
        }
    }
    
    func testCompletedState_overridesRunning() {
        let instance = makeInstance(hasBeenStarted: true, startAt: Date(), completed: true)
        
        let state = resolver.resolve(instance: instance, dayKey: testDayKey, wasResetToday: false)
        
        XCTAssertEqual(state, .completed)
    }
    
    func testSkippedState_overridesEverything() {
        let instance = makeInstance(hasBeenStarted: true, startAt: Date(), completed: true, skipped: true)
        
        let state = resolver.resolve(instance: instance, dayKey: testDayKey, wasResetToday: false)
        
        XCTAssertEqual(state, .skipped)
    }
    
    // MARK: - Reset Flow Tests
    
    func testResetOverridesStaleServerData() {
        // Server shows habit as started (stale data)
        let instance = makeInstance(hasBeenStarted: true, startAt: Date())
        
        // But we reset it locally
        let state = resolver.resolve(instance: instance, dayKey: testDayKey, wasResetToday: true)
        
        // Should show as ready, not running
        XCTAssertEqual(state, .ready)
    }
    
    func testResetThenReloadShouldStayReady() {
        // Scenario: User resets a timer, then page reloads with stale server data
        
        // 1. Mark as reset (simulating user tapping Reset button)
        shieldRepository.markAsReset(habitId: testHabitId, dayKey: testDayKey)
        
        // 2. Simulate reload with stale server data (still shows started)
        let staleInstance = makeInstance(hasBeenStarted: true, startAt: Date())
        
        // 3. Resolve state using the convenience method
        let state = resolver.resolve(
            instance: staleInstance,
            dayKey: testDayKey,
            wasResetToday: shieldRepository.wasResetToday(habitId: testHabitId, dayKey: testDayKey)
        )
        
        // 4. Should still show as ready (reset overrides stale data)
        XCTAssertEqual(state, .ready)
    }
    
    func testResetThenStartShouldShowRunning() {
        // Scenario: User resets timer, then starts it again
        
        // 1. Mark as reset
        shieldRepository.markAsReset(habitId: testHabitId, dayKey: testDayKey)
        
        // 2. User starts the habit - clear the reset marker
        shieldRepository.clearReset(habitId: testHabitId, dayKey: testDayKey)
        
        // 3. Server now shows started (fresh data)
        let freshInstance = makeInstance(hasBeenStarted: true, startAt: Date())
        
        // 4. Resolve state
        let state = resolver.resolve(
            instance: freshInstance,
            dayKey: testDayKey,
            wasResetToday: shieldRepository.wasResetToday(habitId: testHabitId, dayKey: testDayKey)
        )
        
        // 5. Should show as running (not reset anymore)
        XCTAssertTrue(state.isActive, "Expected running state after start, got \(state)")
    }
    
    func testResetThenStartThenReloadShouldStayRunning() {
        // Full scenario: reset → start → reload
        
        // 1. Reset
        shieldRepository.markAsReset(habitId: testHabitId, dayKey: testDayKey)
        XCTAssertTrue(shieldRepository.wasResetToday(habitId: testHabitId, dayKey: testDayKey))
        
        // 2. Start (clears reset)
        shieldRepository.clearReset(habitId: testHabitId, dayKey: testDayKey)
        XCTAssertFalse(shieldRepository.wasResetToday(habitId: testHabitId, dayKey: testDayKey))
        
        // 3. Reload with server data showing started
        let instance = makeInstance(hasBeenStarted: true, startAt: Date())
        let state = resolver.resolve(
            instance: instance,
            dayKey: testDayKey,
            wasResetToday: shieldRepository.wasResetToday(habitId: testHabitId, dayKey: testDayKey)
        )
        
        // 4. Should stay running
        XCTAssertTrue(state.isActive, "Expected running state after reload, got \(state)")
    }
    
    // MARK: - Helpers
    
    private func makeInstance(
        hasBeenStarted: Bool,
        startAt: Date?,
        endAt: Date? = nil,
        completed: Bool = false,
        skipped: Bool = false
    ) -> HabitInstance {
        HabitInstance(
            id: testHabitId,
            visionGroupId: nil,
            name: "Test Timer Habit",
            emoji: "⏱️",
            type: .timer,
            startAt: startAt,
            endAt: endAt,
            progress: .time(total: 900, remaining: 900),
            completed: completed,
            skipped: skipped,
            friends: [],
            hasBeenStarted: hasBeenStarted,
            recurrenceDays: [1, 2, 3, 4, 5, 6, 7],
            trackGoalUnit: nil,
            occurrenceUpdatedAt: nil,
            progressUpdatedAt: nil
        )
    }
}
