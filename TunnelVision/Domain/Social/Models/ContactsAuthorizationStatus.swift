import Foundation

public enum ContactsAuthorizationStatus: Sendable {
    case notDetermined
    case denied
    case restricted
    case limited
    case authorized
}
