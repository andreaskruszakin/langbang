import Foundation

public enum FocusAuthorizationStatus: Sendable {
    case approved
    case denied
    case notDetermined
}

/// The central coordinator for the Focus system.
@MainActor
public protocol FocusServiceProtocol: AnyObject {
    var state: FocusState { get }
    var authorizationStatus: FocusAuthorizationStatus { get }
    
    func requestAuthorization() async -> Bool
    func send(_ event: FocusEvent)
}
