import Foundation
import UserNotifications

@MainActor
final class SystemNotificationAuthorizationService: NotificationAuthorizationProviding {
    private let center: UNUserNotificationCenter

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    func authorizationStatus() async -> AppNotificationAuthorizationStatus {
        await withCheckedContinuation { continuation in
            center.getNotificationSettings { settings in
                let status: AppNotificationAuthorizationStatus
                switch settings.authorizationStatus {
                case .notDetermined: status = .notDetermined
                case .denied: status = .denied
                case .authorized: status = .authorized
                case .provisional: status = .provisional
                case .ephemeral: status = .ephemeral
                @unknown default: status = .denied
                }
                continuation.resume(returning: status)
            }
        }
    }

    func requestAuthorization(options: AppNotificationOptions) async -> Bool {
        var unOptions: UNAuthorizationOptions = []
        if options.contains(.badge) { unOptions.insert(.badge) }
        if options.contains(.sound) { unOptions.insert(.sound) }
        if options.contains(.alert) { unOptions.insert(.alert) }
        
        return await withCheckedContinuation { continuation in
            center.requestAuthorization(options: unOptions) { granted, _ in
                continuation.resume(returning: granted)
            }
        }
    }
}