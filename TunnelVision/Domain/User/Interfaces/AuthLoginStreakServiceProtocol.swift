import Foundation

public protocol AuthLoginStreakServiceProtocol: Sendable {
    @discardableResult
    func recordAppOpen() async throws -> Int
    
    @discardableResult
    func recalculateStreak() async throws -> Int
}
