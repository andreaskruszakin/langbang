import UIKit

@MainActor
protocol RemoteNotificationRegistering {
    func registerForRemoteNotifications()
}

@MainActor
struct SystemRemoteNotificationRegistrar: RemoteNotificationRegistering {
    func registerForRemoteNotifications() {
        UIApplication.shared.registerForRemoteNotifications()
    }
}
