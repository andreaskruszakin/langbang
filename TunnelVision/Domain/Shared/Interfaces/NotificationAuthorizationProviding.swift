import Foundation

public enum AppNotificationAuthorizationStatus: Sendable {
    case notDetermined
    case denied
    case authorized
    case provisional
    case ephemeral
}

public struct AppNotificationOptions: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    
    public static let badge = AppNotificationOptions(rawValue: 1 << 0)
    public static let sound = AppNotificationOptions(rawValue: 1 << 1)
    public static let alert = AppNotificationOptions(rawValue: 1 << 2)
}

@MainActor
public protocol NotificationAuthorizationProviding {
    func authorizationStatus() async -> AppNotificationAuthorizationStatus
    func requestAuthorization(options: AppNotificationOptions) async -> Bool
}
