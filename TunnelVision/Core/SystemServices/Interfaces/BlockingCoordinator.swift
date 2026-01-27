import Foundation

public enum AppBlockingAuthorizationStatus {
    case notDetermined
    case approved
    case denied
}

public protocol BlockingCoordinator: AnyObject {
    func startBlocking(habitId: UUID, payloads: [HabitBlockPayload], duration: TimeInterval?) async -> Bool
    func stopBlocking(habitId: UUID)
    func isBlockingActive(for habitId: UUID) -> Bool
    var authorizationStatus: AppBlockingAuthorizationStatus { get }
}
