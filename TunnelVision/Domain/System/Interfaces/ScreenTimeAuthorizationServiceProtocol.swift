import Foundation

public enum ScreenTimeAuthorizationStatus: String, Sendable {
    case notDetermined
    case denied
    case approved
}

public protocol ScreenTimeAuthorizationServiceProtocol: Sendable {
    var authorizationStatus: ScreenTimeAuthorizationStatus { get }
    func requestAuthorization() async throws
}
