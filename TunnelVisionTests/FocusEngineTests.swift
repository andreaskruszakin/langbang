import XCTest
@testable import TunnelVision

final class FocusEngineTests: XCTestCase {
    
    func testStartSessionFromIdle() {
        let session = FocusSession(id: UUID(), name: "Test", emoji: "🚀", type: .timer, expiry: Date().addingTimeInterval(600))
        let (newState, effects) = FocusEngine.reduce(state: .idle, event: .start(session))
        
        XCTAssertEqual(newState, .active(sessions: [session]))
        XCTAssertTrue(effects.contains(.applyShields(sessions: [session])))
        XCTAssertTrue(effects.contains(.saveState(newState)))
    }
    
    func testAddSessionToActive() {
        let id1 = UUID()
        let session1 = FocusSession(id: id1, name: "Habit 1", emoji: "1", type: .timer)
        let id2 = UUID()
        let session2 = FocusSession(id: id2, name: "Habit 2", emoji: "2", type: .timer)
        
        let initialState = FocusState.active(sessions: [session1])
        let (newState, effects) = FocusEngine.reduce(state: initialState, event: .start(session2))
        
        if case .active(let sessions) = newState {
            XCTAssertEqual(sessions.count, 2)
            XCTAssertTrue(sessions.contains(session1))
            XCTAssertTrue(sessions.contains(session2))
        } else {
            XCTFail("State should be active")
        }
        
        XCTAssertTrue(effects.contains(.applyShields(sessions: newState.activeSessions)))
    }
    
    func testStopSessionClearsWhenEmpty() {
        let id = UUID()
        let session = FocusSession(id: id, name: "Test", emoji: "🚀", type: .timer)
        let initialState = FocusState.active(sessions: [session])
        
        let (newState, effects) = FocusEngine.reduce(state: initialState, event: .stop(id: id))
        
        XCTAssertEqual(newState, .idle)
        XCTAssertTrue(effects.contains(.clearShields))
    }
    
    func testTimerExpirationOnTick() {
        let now = Date()
        let expiredSession = FocusSession(id: UUID(), name: "Expired", emoji: "⌛", type: .timer, expiry: now.addingTimeInterval(-10))
        let activeSession = FocusSession(id: UUID(), name: "Active", emoji: "✅", type: .timer, expiry: now.addingTimeInterval(100))
        
        let initialState = FocusState.active(sessions: [expiredSession, activeSession])
        let (newState, effects) = FocusEngine.reduce(state: initialState, event: .tick(now: now))
        
        XCTAssertEqual(newState, .active(sessions: [activeSession]))
        XCTAssertTrue(effects.contains(.applyShields(sessions: [activeSession])))
    }
    
    func testPauseAndResume() {
        let session = FocusSession(id: UUID(), name: "Test", emoji: "🚀", type: .timer)
        let activeState = FocusState.active(sessions: [session])
        
        let (pausedState, pausedEffects) = FocusEngine.reduce(state: activeState, event: .pause)
        XCTAssertTrue(pausedEffects.contains(.clearShields))
        
        let (resumedState, resumedEffects) = FocusEngine.reduce(state: pausedState, event: .resume)
        XCTAssertEqual(resumedState, activeState)
        XCTAssertTrue(resumedEffects.contains(.applyShields(sessions: [session])))
    }

    func testSyncLimitsPreservesSchedulesAndReplacesExemptions() {
        let schedule = FocusSession(id: UUID(), name: "Schedule", emoji: "📅", type: .schedule)
        let staleExemption = FocusSession(id: UUID(), name: "Exemption", emoji: "🔓", type: .exemption)
        let limit = FocusSession(id: UUID(), name: "Limit", emoji: "🚫", type: .limit)

        let initialState = FocusState.active(sessions: [schedule, staleExemption])
        let (newState, effects) = FocusEngine.reduce(state: initialState, event: .syncLimits([limit]))

        XCTAssertEqual(newState, .active(sessions: [schedule, limit]))
        XCTAssertTrue(effects.contains(.applyShields(sessions: [schedule, limit])))
    }

    func testSyncLimitsReplacesExistingLimitScheduleSessions() {
        let limitSchedule = FocusSession(id: UUID(), name: "Windowed Limit", emoji: "🔒", type: .limitSchedule)
        let permanentLimit = FocusSession(id: UUID(), name: "Permanent Limit", emoji: "🚫", type: .limit)
        let thresholdLimit = FocusSession(id: UUID(), name: "Threshold Limit", emoji: "⏳", type: .limitThreshold)
        let newPermanentLimit = FocusSession(id: UUID(), name: "Updated Permanent Limit", emoji: "🚫", type: .limit)

        let initialState = FocusState.active(sessions: [limitSchedule, permanentLimit, thresholdLimit])
        let (newState, effects) = FocusEngine.reduce(state: initialState, event: .syncLimits([newPermanentLimit]))

        XCTAssertEqual(newState, .active(sessions: [newPermanentLimit]))
        XCTAssertTrue(effects.contains(.applyShields(sessions: [newPermanentLimit])))
    }

    func testSyncSchedulesPreservesLimitsAndExemptions() {
        let schedule = FocusSession(id: UUID(), name: "Schedule", emoji: "📅", type: .schedule)
        let exemption = FocusSession(id: UUID(), name: "Exemption", emoji: "🔓", type: .exemption)
        let limit = FocusSession(id: UUID(), name: "Limit", emoji: "🚫", type: .limit)

        let initialState = FocusState.active(sessions: [limit, exemption])
        let (newState, effects) = FocusEngine.reduce(state: initialState, event: .syncSchedules([schedule]))

        XCTAssertEqual(newState, .active(sessions: [limit, exemption, schedule]))
        XCTAssertTrue(effects.contains(.applyShields(sessions: [limit, exemption, schedule])))
    }

    func testEmptyScheduleSyncFromIdleDoesNotClearShields() {
        let (newState, effects) = FocusEngine.reduce(state: .idle, event: .syncSchedules([]))

        XCTAssertEqual(newState, .idle)
        XCTAssertTrue(effects.isEmpty)
    }

    func testEmptyLimitSyncFromIdleDoesNotClearShields() {
        let (newState, effects) = FocusEngine.reduce(state: .idle, event: .syncLimits([]))

        XCTAssertEqual(newState, .idle)
        XCTAssertTrue(effects.isEmpty)
    }

    func testGrantAccessReplacesExistingExemptionWithSameID() {
        let requestId = UUID()
        let existing = FocusSession(id: requestId, name: "Temporary Access", emoji: "🔓", type: .exemption, expiry: Date().addingTimeInterval(60))
        let replacement = FocusSession(id: requestId, name: "Temporary Access", emoji: "🔓", type: .exemption, expiry: Date().addingTimeInterval(120))

        let initialState = FocusState.active(sessions: [existing])
        let (newState, effects) = FocusEngine.reduce(state: initialState, event: .grantAccess(replacement))

        XCTAssertEqual(newState, .active(sessions: [replacement]))
        XCTAssertTrue(effects.contains(.applyShields(sessions: [replacement])))
    }
}
