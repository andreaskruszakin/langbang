import UIKit

@MainActor
final class SystemRemoteNotificationRegistrar: RemoteNotificationRegisteringProtocol {
    func registerForRemoteNotifications() {
        UIApplication.shared.registerForRemoteNotifications()
    }
}