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
}
