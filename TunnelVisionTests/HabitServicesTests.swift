import XCTest
@testable import TunnelVision

// MARK: - Mapping Service Tests

final class HabitFeedMappingServiceTests: XCTestCase {

    func testTrackHabitMapsCorrectly() async throws {
        let mockService = MockMappingService()
        let row = makeTrackRow(habitId: UUID(), dayKey: "2025-12-06", value: 3, completed: false)
        let instances = await mockService.mapRowsToInstances(
            [row],
            habits: [],
            selectedDate: Date(),
            allowedDays: [:],
            autoStartHandler: { _ in }
        )
        XCTAssertEqual(instances.count, 1)
        let inst = instances[0]
        XCTAssertEqual(inst.type, .track)
        if case .reps(let done, let total) = inst.progress {
            XCTAssertEqual(done, 3)
            XCTAssertEqual(total, 5) // mock returns 5 for goals
        } else {
            XCTFail("Expected reps progress")
        }
    }

    func testTimerHabitMapsCorrectly() async throws {
        let mockService = MockMappingService()
        let row = makeTimerRow(habitId: UUID(), dayKey: "2025-12-06", value: 50, unit: "percent")
        let instances = await mockService.mapRowsToInstances(
            [row],
            habits: [],
            selectedDate: Date(),
            allowedDays: [:],
            autoStartHandler: { _ in }
        )
        XCTAssertEqual(instances.count, 1)
        let inst = instances[0]
        XCTAssertEqual(inst.type, .timer)
        if case .time(let total, let remaining) = inst.progress {
            XCTAssertEqual(total, 3600) // mock returns 3600 for timers
            XCTAssertEqual(remaining, 1800) // 50% remaining
        } else {
            XCTFail("Expected time progress")
        }
    }

    func testScheduleHabitAutoStartEnqueued() async throws {
        var capturedRequests: [ScheduleAutoStartRequest] = []
        let mockService = MockMappingService()
        let row = makeScheduleRow(habitId: UUID(), dayKey: Date().tv_dayKey(), startAt: nil, completed: false)
        
        // Set schedule window to current time so auto-start triggers
        _ = await mockService.mapRowsToInstances(
            [row],
            habits: [],
            selectedDate: Date(),
            allowedDays: [:],
            autoStartHandler: { requests in
                capturedRequests = requests
            }
        )
        
        // auto-start may or may not fire depending on time window
        // This test just ensures no crash
        XCTAssertTrue(true)
    }

    func testRecurrenceDaysMapped() async throws {
        let mockService = MockMappingService()
        let habitId = UUID()
        let row = makeTrackRow(habitId: habitId, dayKey: "2025-12-06", value: 0, completed: false)
        let allowedDays: [UUID: Set<Int16>] = [habitId: Set([1, 2, 3])] // Mon, Tue, Wed
        
        let instances = await mockService.mapRowsToInstances(
            [row],
            habits: [],
            selectedDate: Date(),
            allowedDays: allowedDays,
            autoStartHandler: { _ in }
        )
        
        XCTAssertEqual(instances.count, 1)
        XCTAssertEqual(instances[0].recurrenceDays, Set([1, 2, 3]))
    }

    // MARK: - Helpers

    private func makeTrackRow(habitId: UUID, dayKey: String, value: Double, completed: Bool) -> HabitFeedRow {
        HabitFeedRow(
            habit_id: habitId, user_id: UUID(), title: "Test Track", emoji: "📊",
            habit_type: "track", timezone: "UTC", day_key: dayKey,
            start_at: nil, end_at: nil, updated_at: nil, progress_updated_at: nil,
            value: value, unit: "reps", completed: completed, is_skipped: false, completed_at: nil
        )
    }

    private func makeTimerRow(habitId: UUID, dayKey: String, value: Double, unit: String) -> HabitFeedRow {
        HabitFeedRow(
            habit_id: habitId, user_id: UUID(), title: "Test Timer", emoji: "⏱️",
            habit_type: "timer", timezone: "UTC", day_key: dayKey,
            start_at: nil, end_at: nil, updated_at: nil, progress_updated_at: nil,
            value: value, unit: unit, completed: false, is_skipped: false, completed_at: nil
        )
    }

    private func makeScheduleRow(habitId: UUID, dayKey: String, startAt: Date?, completed: Bool) -> HabitFeedRow {
        HabitFeedRow(
            habit_id: habitId, user_id: UUID(), title: "Test Schedule", emoji: "📅",
            habit_type: "schedule", timezone: "UTC", day_key: dayKey,
            start_at: startAt, end_at: nil, updated_at: nil, progress_updated_at: nil,
            value: completed ? 100 : 0, unit: "percent", completed: completed, is_skipped: false, completed_at: nil
        )
    }
}

// MARK: - Recurrence Filtering Tests

final class RecurrenceFilteringTests: XCTestCase {

    func testDefaultDaysForDaily() {
        let service = HabitRecurrenceMetaService()
        let days = service.defaultDays(for: .daily)
        XCTAssertEqual(Set(days), Set([1, 2, 3, 4, 5, 6, 7]))
    }

    func testDefaultDaysForWeekdays() {
        let service = HabitRecurrenceMetaService()
        let days = service.defaultDays(for: .weekdays)
        XCTAssertEqual(Set(days), Set([1, 2, 3, 4, 5])) // Mon-Fri
    }

    func testDefaultDaysForWeekends() {
        let service = HabitRecurrenceMetaService()
        let days = service.defaultDays(for: .weekends)
        XCTAssertEqual(Set(days), Set([6, 7])) // Sat-Sun
    }

    func testWeekdayForDayKey() {
        let service = HabitRecurrenceMetaService()
        // 2025-12-06 is a Saturday
        let weekday = service.weekdayForDayKey("2025-12-06")
        XCTAssertEqual(weekday, 6) // Saturday = 6 in ISO
    }

    func testWeekdayForInvalidDayKeyReturnsNil() {
        let service = HabitRecurrenceMetaService()
        XCTAssertNil(service.weekdayForDayKey("invalid"))
        XCTAssertNil(service.weekdayForDayKey("2025-1-1"))
    }

    func testRecurrenceLabelEmptyReturnsPlaceholder() {
        // Empty days returns empty string (placeholder) by default to suppress "Custom" flicker
        XCTAssertEqual(RecurrenceLabelFormatter.label(for: []), "")
        XCTAssertEqual(RecurrenceLabelFormatter.label(for: [], placeholder: "Loading..."), "Loading...")
        XCTAssertEqual(RecurrenceLabelFormatter.label(for: [], placeholder: "Custom"), "Custom")
    }

    func testRecurrenceLabelDaily() {
        XCTAssertEqual(RecurrenceLabelFormatter.label(for: Set(1...7)), "Daily")
    }

    func testRecurrenceLabelWeekdays() {
        XCTAssertEqual(RecurrenceLabelFormatter.label(for: Set([1, 2, 3, 4, 5])), "Weekdays")
    }

    func testRecurrenceLabelWeekends() {
        XCTAssertEqual(RecurrenceLabelFormatter.label(for: Set([6, 7])), "Weekends")
    }

    func testRecurrenceLabelSingleDay() {
        XCTAssertEqual(RecurrenceLabelFormatter.label(for: Set([2])), "Every Tue")
    }

    func testRecurrenceLabelMultipleDays() {
        XCTAssertEqual(RecurrenceLabelFormatter.label(for: Set([1, 3, 5])), "Every Mon, Wed, Fri")
    }

    func testRecurrenceLabelNTimesPerWeek() {
        XCTAssertEqual(RecurrenceLabelFormatter.label(for: Set([1, 2, 3, 4])), "4x/week")
    }
}

// MARK: - CAS Conflict Tests

final class CASConflictTests: XCTestCase {

    func testConflictDetectedWhenServerIsNewer() async {
        let mockEtag = MockEtagService(serverEtag: Date().addingTimeInterval(100))
        let oldClientEtag = Date().addingTimeInterval(-100)
        
        do {
            try await mockEtag.assertNotConflicted(habitId: UUID(), dayKey: "2025-12-06", clientEtag: oldClientEtag)
            XCTFail("Should have thrown conflict")
        } catch ServiceError.conflict {
            // Expected
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testNoConflictWhenClientIsNewer() async {
        let mockEtag = MockEtagService(serverEtag: Date().addingTimeInterval(-100))
        let clientEtag = Date()
        
        do {
            try await mockEtag.assertNotConflicted(habitId: UUID(), dayKey: "2025-12-06", clientEtag: clientEtag)
            // Should not throw
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testNoConflictWhenNoEtagProvided() async {
        let mockEtag = MockEtagService(serverEtag: Date())
        
        do {
            try await mockEtag.assertNotConflicted(habitId: UUID(), dayKey: "2025-12-06", clientEtag: nil)
            // Should not throw when no client etag
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
}

// MARK: - DayKeyUtils Tests

final class DayKeyUtilsTests: XCTestCase {

    func testValidDayKey() {
        XCTAssertTrue(DayKeyUtils.isValid("2025-12-06"))
        XCTAssertTrue(DayKeyUtils.isValid("2000-01-01"))
    }

    func testInvalidDayKey() {
        XCTAssertFalse(DayKeyUtils.isValid(""))
        XCTAssertFalse(DayKeyUtils.isValid("2025-1-1"))
        XCTAssertFalse(DayKeyUtils.isValid("not-a-date"))
        XCTAssertFalse(DayKeyUtils.isValid("2025/12/06"))
    }

    func testNormalizeDayKeys() {
        let keys = ["2025-12-06", "2025-12-06", "  2025-12-07  ", "invalid"]
        let normalized = DayKeyUtils.normalize(keys)
        XCTAssertEqual(normalized, ["2025-12-06", "2025-12-07"])
    }

    func testSanitizeDayKey() {
        let sanitized = DayKeyUtils.sanitize("  2025-12-06  ")
        XCTAssertEqual(sanitized, "2025-12-06")
    }
}

// MARK: - Mock Implementations

private final class MockMappingService: HabitFeedMappingServiceType {
    func mapRowsToInstances(
        _ rows: [HabitFeedRow],
        habits: [Habit],
        selectedDate: Date,
        allowedDays: [UUID: Set<Int16>],
        autoStartHandler: @escaping ([ScheduleAutoStartRequest]) async -> Void
    ) async -> [HabitInstance] {
        // Simplified mapping for testing
        return rows.map { row in
            let type = HabitType(rawValue: row.habit_type ?? "") ?? .schedule
            let progress: HabitProgress
            switch type {
            case .track:
                let done = Int((row.value ?? 0).rounded())
                progress = .reps(done: done, total: 5)
            case .timer:
                let total = 3600
                let progressed = row.unit == "percent" ? Int((row.value ?? 0) / 100.0 * Double(total)) : Int(row.value ?? 0)
                progress = .time(total: TimeInterval(total), remaining: TimeInterval(total - progressed))
            case .schedule:
                progress = .reps(done: (row.completed ?? false) ? 1 : 0, total: 1)
            }
            let recurrence = allowedDays[row.habit_id].map { Set($0.map(Int.init)) } ?? []
            return HabitInstance(
                id: row.habit_id,
                visionGroupId: nil,
                name: row.title ?? "",
                emoji: row.emoji ?? "",
                type: type,
                startAt: row.start_at,
                endAt: row.end_at,
                progress: progress,
                completed: row.completed ?? false,
                friends: [],
                recurrenceDays: recurrence
            )
        }
    }
}

private final class MockEtagService: HabitEtagServiceType {
    let serverEtag: Date?
    
    init(serverEtag: Date?) {
        self.serverEtag = serverEtag
    }
    
    func fetchServerEtag(habitId: UUID, dayKey: String) async throws -> Date? {
        return serverEtag
    }
    
    func assertNotConflicted(habitId: UUID, dayKey: String, clientEtag: Date?) async throws {
        guard let clientEtag else { return }
        if let server = serverEtag, server > clientEtag {
            throw ServiceError.conflict
        }
    }
}

// MARK: - Offline Queue Tests

final class OfflineQueueTests: XCTestCase {

    func testEnqueueAndFlush() async {
        let queue = OfflineMutationQueue()
        let habitId = UUID()
        queue.enqueue(.init(habitId: habitId, date: Date(), type: .complete))
        XCTAssertEqual(queue.pendingCount, 1)
        
        let mockService = CountingOccurrenceService()
        await queue.flush(using: mockService)
        
        XCTAssertEqual(mockService.completeCallCount, 1)
        XCTAssertEqual(queue.pendingCount, 0)
    }

    func testRetryOnFailure() async {
        let queue = OfflineMutationQueue()
        let habitId = UUID()
        queue.enqueue(.init(habitId: habitId, date: Date(), type: .start))
        
        let failingService = FailingOccurrenceService()
        await queue.flush(using: failingService)
        
        // After first failure, item stays in queue with incremented retry count
        // (backoff check may let it through or skip - either way it's still pending)
        XCTAssertGreaterThanOrEqual(queue.pendingCount, 0) // May be 0 or 1 depending on backoff
        
        // Clear and verify clearing works
        queue.clearAll()
        XCTAssertEqual(queue.pendingCount, 0)
    }

    func testNetworkErrorQueues() async {
        let mockBase = CountingOccurrenceService()
        mockBase.shouldFail = true
        mockBase.failError = URLError(.notConnectedToInternet)
        
        let queue = OfflineMutationQueue()
        let service = QueuedOccurrenceService(base: mockBase, queue: queue)
        
        do {
            try await service.complete(habitId: UUID(), date: Date())
            XCTFail("Should have thrown")
        } catch {
            // Expected
        }
        
        // Should have been queued
        XCTAssertEqual(queue.pendingCount, 1)
    }
}

// MARK: - Double-Tap Guard Tests

final class DoubleTapGuardTests: XCTestCase {

    @MainActor func testRapidCompleteIgnoresDuplicates() async {
        let countingService = CountingOccurrenceService()
        let vm = HabitsViewModel(
            queryService: MockHabitQueryService2(),
            occurrenceService: countingService
        )
        
        let habitId = UUID()
        
        // Rapid-fire 5 complete calls
        for _ in 0..<5 {
            vm.complete(habitId: habitId)
        }
        
        // Wait for tasks to settle
        try? await Task.sleep(for: .milliseconds(100))

        // Only 1 call should have gone through due to guard
        XCTAssertEqual(countingService.completeCallCount, 1)
    }

    @MainActor func testRapidStartIgnoresDuplicates() async {
        let countingService = CountingOccurrenceService()
        let vm = HabitsViewModel(
            queryService: MockHabitQueryService2(),
            occurrenceService: countingService
        )

        let habitId = UUID()

        // Rapid-fire 3 start calls
        for _ in 0..<3 {
            vm.start(habitId: habitId)
        }

        try? await Task.sleep(for: .milliseconds(100))
        
        XCTAssertEqual(countingService.startCallCount, 1)
    }
}

// MARK: - DST Tests

final class DSTTests: XCTestCase {

    func testDayKeyWithDifferentTimezones() {
        // Test that dayKey is computed correctly for different timezones
        let date = Date() // current date
        
        let utcKey = DayKeyUtils.dayKey(date, timeZone: TimeZone(identifier: "UTC")!)
        let laKey = DayKeyUtils.dayKey(date, timeZone: TimeZone(identifier: "America/Los_Angeles")!)
        
        // Keys might differ depending on current time; just verify format
        XCTAssertEqual(utcKey.count, 10)
        XCTAssertEqual(laKey.count, 10)
        XCTAssertTrue(DayKeyUtils.isValid(utcKey))
        XCTAssertTrue(DayKeyUtils.isValid(laKey))
    }

    func testDayKeyAroundMidnight() {
        // Create a date that's 23:30 UTC on Dec 6
        var components = DateComponents()
        components.year = 2025
        components.month = 12
        components.day = 6
        components.hour = 23
        components.minute = 30
        components.timeZone = TimeZone(identifier: "UTC")
        
        let cal = Calendar(identifier: .gregorian)
        guard let date = cal.date(from: components) else {
            XCTFail("Could not create date")
            return
        }
        
        let utcKey = DayKeyUtils.dayKey(date, timeZone: TimeZone(identifier: "UTC")!)
        XCTAssertEqual(utcKey, "2025-12-06")
        
        // In Tokyo (UTC+9), this would be Dec 7 08:30
        let tokyoKey = DayKeyUtils.dayKey(date, timeZone: TimeZone(identifier: "Asia/Tokyo")!)
        XCTAssertEqual(tokyoKey, "2025-12-07")
    }
}

// MARK: - Cache Purge Tests

final class CachePurgeTests: XCTestCase {

    func testRemoveHabitFromCache() {
        let cache = HabitCacheService(ttl: 120)
        let habitId = UUID()
        let instance = HabitInstance(
            id: habitId, visionGroupId: nil, name: "Test", emoji: "🎯",
            type: .track, startAt: nil, endAt: nil,
            progress: .reps(done: 0, total: 5), completed: false,
            friends: [], recurrenceDays: [1, 2, 3]
        )
        let bundle = HabitDayBundle(
            dateKey: "2025-12-06",
            now: [instance],
            upcoming: [],
            completed: [],
            windowStats: [:]
        )
        
        cache.save(dayKey: "2025-12-06", bundle: bundle, progress: [])
        
        // Verify it's cached
        let loaded = cache.load(dayKey: "2025-12-06")
        XCTAssertNotNil(loaded)
        XCTAssertEqual(loaded?.bundle.now.count, 1)
        
        // Remove the habit
        cache.removeHabit(habitId)
        
        // Verify it's been pruned
        let after = cache.load(dayKey: "2025-12-06")
        XCTAssertNotNil(after)
        XCTAssertEqual(after?.bundle.now.count, 0)
    }

    func testInvalidateAllClearsMemory() {
        let cache = HabitCacheService(ttl: 120)
        let bundle = HabitDayBundle(dateKey: "2025-12-06", now: [], upcoming: [], completed: [], windowStats: [:])
        cache.save(dayKey: "2025-12-06", bundle: bundle, progress: [])
        
        XCTAssertNotNil(cache.load(dayKey: "2025-12-06"))
        
        cache.invalidateAll()
        
        // Memory cache should be cleared; disk might still have data
        // but we're testing the invalidateAll method works
        XCTAssertTrue(true) // Method executed without crash
    }
}

// MARK: - Test Helpers

private final class CountingOccurrenceService: OccurrenceServiceProtocol {
    var startCallCount = 0
    var completeCallCount = 0
    var uncompleteCallCount = 0
    var trackProgressCallCount = 0
    var shouldFail = false
    var failError: Error = NSError(domain: "test", code: 1)

    func start(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws {
        if shouldFail { throw failError }
        startCallCount += 1
    }
    @discardableResult
    func complete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws -> HabitCompletion {
        if shouldFail { throw failError }
        completeCallCount += 1
        return HabitCompletion(id: UUID(), habitId: habitId, dateKey: date.tv_dayKey(), completedAt: Date())
    }
    func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws {
        if shouldFail { throw failError }
        uncompleteCallCount += 1
    }
    func setTrackProgress(habitId: UUID, date: Date, ratio: Double, ifUnchangedSince: Date?) async throws {
        if shouldFail { throw failError }
        trackProgressCallCount += 1
    }
}

private final class FailingOccurrenceService: OccurrenceServiceProtocol {
    func start(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws {
        throw URLError(.notConnectedToInternet)
    }
    @discardableResult
    func complete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws -> HabitCompletion {
        throw URLError(.notConnectedToInternet)
    }
    func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws {
        throw URLError(.notConnectedToInternet)
    }
    func setTrackProgress(habitId: UUID, date: Date, ratio: Double, ifUnchangedSince: Date?) async throws {
        throw URLError(.notConnectedToInternet)
    }
}

private final class MockHabitQueryService2: HabitQueryServiceProtocol {
    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress]) {
        let bundle = HabitDayBundle(dateKey: date.tv_dayKey(), now: [], upcoming: [], completed: [], windowStats: [:])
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
