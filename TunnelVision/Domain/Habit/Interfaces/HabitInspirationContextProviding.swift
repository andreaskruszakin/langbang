import Foundation

public protocol HabitInspirationContextProviding: Sendable {
    func habitContext() async throws -> String?
}
