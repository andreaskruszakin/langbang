import Foundation

@MainActor
public protocol HabitSystemEngineProtocol: Sendable {
    func performMaintenance() async
}
