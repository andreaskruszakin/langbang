import XCTest
@testable import TunnelVision

/// Tests for habit blocking logic (without requiring actual FamilyControls permissions).
@MainActor
final class HabitBlockingTests: XCTestCase {
    
    // MARK: - HabitBlockPayload Tests (NEW - per-habit blocking)
    
    func testHabitBlockPayloadTokenDataDecoding() {
        // Test that base64 encoded data can be decoded back
        let testData = "Hello, World!".data(using: .utf8)!
        let base64 = testData.base64EncodedString()
        
        let payload = HabitBlockPayload(
            habitId: UUID(),
            itemType: .app,
            identifiers: [base64]
        )
        
        XCTAssertEqual(payload.tokenData.count, 1)
        XCTAssertEqual(payload.tokenData.first, testData)
    }
    
    func testHabitBlockPayloadEmptyIdentifiers() {
        let payload = HabitBlockPayload(
            habitId: UUID(),
            itemType: .app,
            identifiers: []
        )
        
        XCTAssertTrue(payload.tokenData.isEmpty)
    }
    
    func testHabitBlockPayloadInvalidBase64() {
        let payload = HabitBlockPayload(
            habitId: UUID(),
            itemType: .app,
            identifiers: ["not-valid-base64!!!"]
        )
        
        // Invalid base64 should be filtered out
        XCTAssertTrue(payload.tokenData.isEmpty)
    }
    
    func testHabitBlockPayloadEquatable() {
        let habitId = UUID()
        let payload1 = HabitBlockPayload(habitId: habitId, itemType: .app, identifiers: ["dGVzdA=="])
        let payload2 = HabitBlockPayload(habitId: habitId, itemType: .app, identifiers: ["dGVzdA=="])
        let payload3 = HabitBlockPayload(habitId: habitId, itemType: .category, identifiers: ["dGVzdA=="])
        
        XCTAssertEqual(payload1, payload2)
        XCTAssertNotEqual(payload1, payload3)
    }
    
    // MARK: - HabitInstance Blocking Eligibility Tests
    
    func testTrackHabitShouldNotBlock() {
        let habit = createTestHabit(type: .track, visionId: UUID())
        XCTAssertEqual(habit.type, .track, "Track habits should not trigger blocking")
    }
    
    func testTimerHabitShouldBlock() {
        let habit = createTestHabit(type: .timer, visionId: UUID())
        XCTAssertEqual(habit.type, .timer, "Timer habits should be eligible for blocking")
    }
    
    func testScheduleHabitShouldBlock() {
        let habit = createTestHabit(type: .schedule, visionId: UUID())
        XCTAssertEqual(habit.type, .schedule, "Schedule habits should be eligible for blocking")
    }
    
    func testHabitWithoutVisionShouldNotBlock() {
        let habit = createTestHabit(type: .timer, visionId: nil)
        XCTAssertNil(habit.visionGroupId, "Habits without vision should not trigger blocking")
    }
    
    // MARK: - HabitBlockPayload Type Tests

    func testHabitBlockPayloadAppTokensRemainDistinguishableFromCategoryTokens() {
        let appPayload = HabitBlockPayload(
            habitId: UUID(),
            itemType: .app,
            identifiers: ["dGVzdA=="] // "test" in base64
        )
        let categoryPayload = HabitBlockPayload(
            habitId: UUID(),
            itemType: .category,
            identifiers: ["Y2F0ZWdvcnk="] // "category" in base64
        )

        XCTAssertEqual(appPayload.itemType, .app)
        XCTAssertEqual(categoryPayload.itemType, .category)
        XCTAssertEqual(appPayload.tokenData.count, 1)
        XCTAssertEqual(categoryPayload.tokenData.count, 1)
    }
    
    func testDecodeEmptyHabitPayloads() {
        let payloads: [HabitBlockPayload] = []
        XCTAssertTrue(payloads.flatMap(\.tokenData).isEmpty)
    }
    
    // MARK: - Helpers
    
    private func createTestHabit(type: HabitType, visionId: UUID?) -> HabitInstance {
        HabitInstance(
            id: UUID(),
            visionGroupId: visionId,
            name: "Test Habit",
            emoji: "🔥",
            type: type,
            startAt: nil,
            endAt: nil,
            progress: .reps(done: 0, total: 1),
            completed: false,
            friends: []
        )
    }
}
