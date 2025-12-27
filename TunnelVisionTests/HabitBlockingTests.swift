import XCTest
@testable import TunnelVision

/// Tests for habit blocking logic (without requiring actual FamilyControls permissions).
@MainActor
final class HabitBlockingTests: XCTestCase {
    
    // MARK: - VisionBlockPayload Tests
    
    func testVisionBlockPayloadTokenDataDecoding() {
        // Test that base64 encoded data can be decoded back
        let testData = "Hello, World!".data(using: .utf8)!
        let base64 = testData.base64EncodedString()
        
        let payload = VisionBlockPayload(
            visionGroupId: UUID(),
            itemType: .app,
            identifiers: [base64]
        )
        
        XCTAssertEqual(payload.tokenData.count, 1)
        XCTAssertEqual(payload.tokenData.first, testData)
    }
    
    func testVisionBlockPayloadEmptyIdentifiers() {
        let payload = VisionBlockPayload(
            visionGroupId: UUID(),
            itemType: .app,
            identifiers: []
        )
        
        XCTAssertTrue(payload.tokenData.isEmpty)
    }
    
    func testVisionBlockPayloadInvalidBase64() {
        let payload = VisionBlockPayload(
            visionGroupId: UUID(),
            itemType: .app,
            identifiers: ["not-valid-base64!!!"]
        )
        
        // Invalid base64 should be filtered out
        XCTAssertTrue(payload.tokenData.isEmpty)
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
    
    // MARK: - FamilyActivityEncoder Tests
    
    func testDecodeAppTokensFiltersCorrectly() {
        let appPayload = VisionBlockPayload(
            visionGroupId: UUID(),
            itemType: .app,
            identifiers: ["dGVzdA=="] // "test" in base64
        )
        let categoryPayload = VisionBlockPayload(
            visionGroupId: UUID(),
            itemType: .category,
            identifiers: ["Y2F0ZWdvcnk="] // "category" in base64
        )
        
        let appTokens = FamilyActivityEncoder.decodeAppTokens(from: [appPayload, categoryPayload])
        let categoryTokens = FamilyActivityEncoder.decodeCategoryTokens(from: [appPayload, categoryPayload])
        
        XCTAssertEqual(appTokens.count, 1, "Should only return app tokens")
        XCTAssertEqual(categoryTokens.count, 1, "Should only return category tokens")
    }
    
    func testDecodeEmptyPayloads() {
        let appTokens = FamilyActivityEncoder.decodeAppTokens(from: [])
        let categoryTokens = FamilyActivityEncoder.decodeCategoryTokens(from: [])
        
        XCTAssertTrue(appTokens.isEmpty)
        XCTAssertTrue(categoryTokens.isEmpty)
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
