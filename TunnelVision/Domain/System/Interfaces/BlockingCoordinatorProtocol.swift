import Foundation

public enum AppBlockingAuthorizationStatus: Sendable {
    case notDetermined
    case approved
    case denied
}

@MainActor
public protocol BlockingCoordinatorProtocol: AnyObject, Sendable {
    func startBlocking(habitId: UUID, payloads: [HabitBlockPayload], duration: TimeInterval?) async -> Bool
    func startBlocking(instance: HabitInstance) async -> Bool
    func stopBlocking(habitId: UUID)
    func isBlockingActive(for habitId: UUID) -> Bool
    func requestAuthorization() async -> Bool
    var authorizationStatus: AppBlockingAuthorizationStatus { get }
}
