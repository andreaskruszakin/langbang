import Foundation

/// The pure logic "Brain" of the Focus system.
/// It takes the current state and an event, and returns the new state and a set of effects.
public struct FocusEngine {
    
    public static func reduce(state: FocusState, event: FocusEvent) -> (FocusState, [FocusEffect]) {
        switch (state, event) {
            
        case (_, .rehydrate(let newState)):
            return (newState, effectsForState(newState))
            
        case (let currentState, .syncSchedules(let newSchedules)):
            var sessions = currentState.activeSessions
            // Remove only habit-managed schedule sessions. Keep limits-based sessions intact.
            sessions.removeAll { $0.type == .schedule }
            // Add new ones
            sessions.append(contentsOf: newSchedules)

            if sessions == currentState.activeSessions {
                return (currentState, [])
            }
            
            if sessions.isEmpty {
                if currentState.activeSessions.isEmpty {
                    return (.idle, [])
                } else {
                    return (.idle, [.saveState(.idle), .clearShields])
                }
            } else {
                let newState = FocusState.active(sessions: sessions)
                return (newState, [.saveState(newState), .applyShields(sessions: sessions)])
            }

        case (let currentState, .syncLimits(let newLimits)):
            var sessions = currentState.activeSessions
            sessions.removeAll {
                $0.type == .limit
                    || $0.type == .limitSchedule
                    || $0.type == .limitThreshold
                    || $0.type == .exemption
            }
            sessions.append(contentsOf: newLimits)

            if sessions == currentState.activeSessions {
                return (currentState, [])
            }

            if sessions.isEmpty {
                if currentState.activeSessions.isEmpty {
                    return (.idle, [])
                } else {
                    return (.idle, [.saveState(.idle), .clearShields])
                }
            } else {
                let newState = FocusState.active(sessions: sessions)
                return (newState, [.saveState(newState), .applyShields(sessions: sessions)])
            }

        // MARK: - Temporary Access Exemptions

        case (let currentState, .grantAccess(let exemption)):
            // Add an exemption session — ShieldEffector will subtract these tokens from the union.
            var sessions = currentState.activeSessions
            sessions.removeAll { $0.id == exemption.id }
            sessions.append(exemption)
            let newState = FocusState.active(sessions: sessions)
            return (newState, [.saveState(newState), .applyShields(sessions: sessions)])

        case (.idle, .start(let session)):
            let newState = FocusState.active(sessions: [session])
            return (newState, [.saveState(newState), .applyShields(sessions: [session]), .scheduleNotification(session)])
            
        case (.active(var sessions), .start(let session)):
            // If already active, add or update the session
            sessions.removeAll { $0.id == session.id }
            sessions.append(session)
            let newState = FocusState.active(sessions: sessions)
            return (newState, [.saveState(newState), .applyShields(sessions: sessions), .scheduleNotification(session)])
            
        case (.active(var sessions), .stop(let id)):
            sessions.removeAll { $0.id == id }
            if sessions.isEmpty {
                return (.idle, [.saveState(.idle), .clearShields, .cancelNotification(id: id)])
            } else {
                let newState = FocusState.active(sessions: sessions)
                return (newState, [.saveState(newState), .applyShields(sessions: sessions), .cancelNotification(id: id)])
            }
            
        case (.active(let sessions), .pause):
            let newState = FocusState.paused(sessions: sessions, resumeAt: nil)
            return (newState, [.saveState(newState), .clearShields])
            
        case (.paused(let sessions, _), .resume):
            let newState = FocusState.active(sessions: sessions)
            return (newState, [.saveState(newState), .applyShields(sessions: sessions)])

        case (.paused(let sessions, _), .stop(let id)):
            var remaining = sessions
            remaining.removeAll { $0.id == id }
            if remaining.isEmpty {
                return (.idle, [.saveState(.idle), .clearShields, .cancelNotification(id: id)])
            } else {
                let newState = FocusState.paused(sessions: remaining, resumeAt: nil)
                return (newState, [.saveState(newState), .cancelNotification(id: id)])
            }

        case (.active(let sessions), .tick(let now)):
            // Check for expired timers
            let validSessions = sessions.filter { session in
                guard let expiry = session.expiry else { return true }
                return expiry > now
            }
            
            if validSessions.count != sessions.count {
                if validSessions.isEmpty {
                    return (.idle, [.saveState(.idle), .clearShields])
                } else {
                    let newState = FocusState.active(sessions: validSessions)
                    return (newState, [.saveState(newState), .applyShields(sessions: validSessions)])
                }
            }
            return (state, [])

        default:
            return (state, [])
        }
    }
    
    private static func effectsForState(_ state: FocusState) -> [FocusEffect] {
        switch state {
        case .idle:
            return [.clearShields]
        case .active(let sessions):
            return [.applyShields(sessions: sessions)]
        case .paused:
            return [.clearShields]
        }
    }
}
