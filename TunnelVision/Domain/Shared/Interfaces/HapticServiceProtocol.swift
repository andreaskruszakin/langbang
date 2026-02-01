import Foundation

public enum HapticStyle: Sendable {
    case light
    case medium
    case heavy
    case selection
    case success
    case warning
    case error
}

public protocol HapticServiceProtocol: Sendable {
    func impact(_ style: HapticStyle)
}