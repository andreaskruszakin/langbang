import Foundation

public protocol PushNotificationServiceProtocol {
    func registerDeviceToken(_ token: String, for userId: UUID)
    func registerWidgetToken(_ token: String, for userId: UUID)
}
